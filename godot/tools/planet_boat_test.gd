# Tekneyi, deniz geçişini ve altın ışığı dener (planet/planet_act2.gd, planet_boat.gd, planet_light.gd): kıyılar uygun mu,
# Yüzbaşı'dan önce binilemiyor mu, gerçek tıkla tekneye gidiş, geçiş, iskelet ve golem de geçti mi, görevler, Nettlecombe'a
# yürüyüş, geri dönüş. Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_boat_test.gd -- <klasör> [izo]

extends SceneTree

var scene: Node3D
var player: PlanetPlayer
var act: PlanetActTwo
var out_dir := ""
var shots := 0


func _initialize() -> void:
	out_dir = OS.get_cmdline_user_args()[0]
	GameCamera.third_person = not "izo" in OS.get_cmdline_user_args()
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.start_act = 2
	root.add_child(scene)
	current_scene = scene
	await create_timer(1.0).timeout
	player = scene.player
	act = scene.get_node("Perde2")
	for i in 2:
		var shore: Dictionary = act.shores[i]
		var open := PlanetMove.open_at(player.planet, scene.objects, scene.decor, shore["land"])
		print("1. Kıyı %d: karası %.2f m (boş mu %s), teknenin altı %.2f m, açığı %.2f m" % [i, player.planet.height_at(shore["land"]), open, player.planet.height_at(shore["sea"]), player.planet.height_at((shore["sea"] * 1250.0 + shore["out"] * 26.0).normalized())])
	print("   Görev %s, altın oranı %.2f (0)" % [lines(), scene.light.golden])

	# Yüzbaşı yenilmeden binilmez
	QuestLog.active.quests[PlanetStory.CAPTAIN_QUEST]["done"] = false
	var start := player.direction
	player.place(act.shores[0]["land"])
	await create_timer(0.5).timeout
	print("2. Yüzbaşı'dan önce: yola çıktı mı %s (false), alt yazı «%s»" % [act.sailing, scene.hud.say_label.text])
	QuestLog.active.quests[PlanetStory.CAPTAIN_QUEST]["done"] = true
	var story: PlanetStory = scene.get_node("Hikaye")
	if is_instance_valid(story.captain): # görev açık görününce Yüzbaşı kondu
		story.captain.free()
		story.captain = null
	player.place(start)
	player.facing = PlanetMove.tangent(start, act.shores[0]["out"])
	scene.camera.ahead = player.facing
	scene.camera.snap()

	# İki iskelet ve golem
	for i in 2:
		var minion: PlanetMinion = load("res://planet/planet_minion.tscn").instantiate()
		minion.planet = player.planet
		minion.objects = scene.objects
		minion.decor = scene.decor
		minion.leader = player
		minion.slot_angle = i * 2.4
		minion.place(scene.free_spot((start * 1250.0 + PlanetMove.tangent(start, Vector3.UP) * (2 + i)).normalized()))
		scene.get_node("Iskeletler").add_child(minion)
	scene.spawn_golem(scene.free_spot((start * 1250.0 + act.shores[0]["out"].cross(start) * 4.0).normalized()))
	await create_timer(1.8).timeout
	await shot("kiyi")
	click(scene.camera.unproject_position(act.boat.global_position))
	print("   tık %s, hedef teknenin %.1f m yanında, yol %d köşe" % [scene.camera.unproject_position(act.boat.global_position), player.target.distance_to(act.boat.direction) * 1250, player.path.size()])
	var time := await until(func() -> bool: return act.sailing, 12.0)
	print("   tekneye kalan %.1f m, hazır %s, hedef %s, düşman %s" % [player.direction.distance_to(act.boat.direction) * 1250, act.armed, player.target, act.enemy_near()])
	print("3. Tekneye tık: %.1f sn'de bindi mi %s, görev %s" % [time, act.sailing, lines()])
	await create_timer(3.6).timeout
	await shot("acilma")
	await until(func() -> bool: return act.side == PlanetActTwo.GOLD, 10.0)
	await create_timer(2.6).timeout
	await shot("yanasma")
	time = await until(func() -> bool: return not act.sailing, 12.0)
	await create_timer(0.8).timeout
	var far := 0.0
	for minion in get_nodes_in_group("iskelet"):
		far = maxf(far, minion.global_position.distance_to(player.global_position))
	print("4. İndi mi %s, fenere %.0f m, altın oranı %.2f (1), iskelet ve golem %d, en uzağı %.1f m, kontrol geri geldi mi %s, görev %s, alt yazı «%s»" % [not act.sailing,
		player.global_position.distance_to(player.planet.surface_point(scene.get_node("Hikaye").places["Sisli Koy Feneri"])), scene.light.golden, get_nodes_in_group("iskelet").size(), far, player.is_physics_processing(), lines(), scene.hud.say_label.text])
	await shot("karada")

	# Nettlecombe'a yürü (hızlı: 4 kat; yoldaki düşmanlar öldürmesin)
	player.max_health = 100000.0
	player.health = 100000.0
	var from := player.global_position
	Engine.time_scale = 4.0
	Engine.physics_ticks_per_second = 240
	var town: Vector3 = scene.get_node("Hikaye").places["Nettlecombe"]
	var steps := 0
	while not QuestLog.active.is_done(PlanetActTwo.TOWN_QUEST) and steps < 14:
		steps += 1
		var left := player.direction.distance_to(town) * 1250.0
		player.go_to(player.direction.slerp(town, minf(1.0, 60.0 / left)))
		await until(func() -> bool: return player.target == Vector3.ZERO or QuestLog.active.is_done(PlanetActTwo.TOWN_QUEST), 25.0)
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	print("5. Nettlecombe: %d adımda vardı mı %s, %.0f m, altın oranı %.2f, alt yazı «%s»" % [steps, QuestLog.active.is_done(PlanetActTwo.TOWN_QUEST), from.distance_to(player.global_position), scene.light.golden, scene.hud.say_label.text])
	await create_timer(1.0).timeout
	await shot("kasaba")

	# Geri dönüş
	player.place(scene.free_spot((act.shores[1]["land"] * 1250.0 - act.shores[1]["out"] * 10.0).normalized()))
	scene.decor.build_now()
	scene.objects.build_now()
	await create_timer(0.5).timeout
	player.go_to(act.shores[1]["land"])
	await until(func() -> bool: return act.sailing, 10.0)
	await until(func() -> bool: return not act.sailing, 20.0)
	await create_timer(0.5).timeout
	print("6. Geri dönüş: kıyı %d (0), Son Işık'a %.0f m, altın oranı %.2f (0), yeniden yola çıktı mı %s (false)" % [act.side,
		player.global_position.distance_to(player.planet.surface_point(scene.get_node("Hikaye").places["Son Işık Feneri"])), scene.light.golden, act.sailing])
	quit()


func lines() -> Array:
	return QuestLog.active.lines()


func until(done: Callable, limit: float) -> float:
	var time := 0.0
	while not done.call() and time < limit:
		await physics_frame
		time += 1.0 / 60.0
	return time


func click(at: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		root.push_input(event)


func shot(name: String) -> void:
	shots += 1
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%d-%s.png" % [out_dir, shots, name])
