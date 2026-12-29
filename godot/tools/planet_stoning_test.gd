# Taşlanma sahnesinin denemesi (planet_stoning.gd): son mühürden sonra kendiliğinden başlıyor mu; kasabalılar yerlerinde mi;
# Ruh Kıran yavaş ve başı eğik mi, vuramıyor mu (Shift + tık, sağ tık, 1 ve 2 tuşları); taşlar değiyor mu, can FLOOR'un
# altına iniyor mu; sokağın sonunda her şey geri geliyor mu. Sokağı oyuncu gibi (hedef vererek) yürür. ~60 sn.
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_stoning_test.gd -- <klasör> [izo]

extends SceneTree

var out_dir := ""
var scene: Node3D
var act: PlanetActTwo
var player: PlanetPlayer


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	GameCamera.third_person = "izo" not in args
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.start_act = 2
	root.add_child(scene)
	current_scene = scene
	await create_timer(0.5).timeout
	act = scene.get_node("Perde2")
	player = scene.player
	act.side = PlanetActTwo.GOLD
	act.moor()
	QuestLog.active.start(PlanetActTwo.TOWN_QUEST, PlanetActTwo.TOWN_TITLE)
	player.place(scene.free_spot(act.town_spot(PlanetActTwo.SQUARE_AT + Vector2(0, -12))))
	scene.decor.build_now()
	scene.objects.build_now()
	scene.planet.refine_now()
	scene.spawn_golem(scene.free_spot(player.direction))
	await create_timer(1.8).timeout
	# Dövüşü geç: Kutsayan'dan başlayarak hepsinin mührünü kır
	act.blesser.hit(player.global_position, 500.0)
	for enemy in get_nodes_in_group("dusman"):
		if enemy.global_position.distance_to(player.global_position) < 90.0:
			enemy.hit(player.global_position, 500.0)
	var stoning := act.stoning
	var time := await until(func() -> bool: return stoning.people.size() == PlanetStoning.CROWD.size(), 14.0)
	await create_timer(1.6).timeout
	print("1. Son mühürden %.1f sn sonra başladı mı %s, kasabalı %d (%d), görev %s, alt yazı «%s»" % [time, stoning.running, stoning.people.size(), PlanetStoning.CROWD.size(), QuestLog.active.lines().back(), scene.hud.say_label.text])
	for person in stoning.people:
		if not PlanetMove.open_at(scene.planet, scene.objects, scene.decor, person.direction):
			print("   YER KAPALI: ", person.kind)
	await shot("1-basi-egik")
	# Vuramamalı
	click(MOUSE_BUTTON_LEFT, true)
	click(MOUSE_BUTTON_RIGHT, false)
	key(KEY_1)
	key(KEY_2)
	await create_timer(0.3).timeout
	print("2. Kılıç görünüyor mu %s (false), vuruyor / büyü yapıyor mu %s (false), beceriler görünüyor mu %s (false)" % [player.sword.visible, player.is_busy(), scene.hud.get_node("Beceriler").visible])
	# Sokağı yürü
	var from := player.global_position
	var start := Time.get_ticks_msec()
	var lowest := player.health
	var shots := 0
	var corner := 1
	var spoken := {}
	while stoning.running and Time.get_ticks_msec() - start < 60000:
		if player.target == Vector3.ZERO and corner < stoning.corners.size():
			player.go_to(stoning.corners[corner])
			corner += 1
		await physics_frame
		lowest = minf(lowest, player.health)
		spoken[scene.hud.say_label.text] = true
		if shots < 6 and stoning.progress() > 0.12 + shots * 0.15:
			shots += 1
			await shot("2-yol-%d" % shots)
	var seconds := (Time.get_ticks_msec() - start) / 1000.0
	var thrown := 0
	for person in stoning.people:
		thrown += person.stones
	print("3. Sokak %.0f sn, %.0f m düz uzaklık; atılan taş %d, değen %d, en düşük can %.0f (en az %.0f), hiç taş atmayan %d" % [seconds, from.distance_to(player.global_position), thrown, stoning.hits, lowest, PlanetStoning.FLOOR, stoning.people.filter(func(p: PlanetTownsfolk) -> bool: return p.stones == 0).size()])
	print("   Sözler: ", spoken.size(), " ", spoken.keys())
	await create_timer(1.5).timeout
	print("4. Bitti mi %s, görev %s, kılıç %s, hız %.1f, beceriler %s, alt yazı «%s»" % [not stoning.running, QuestLog.active.lines().back(), player.sword.visible, player.move_speed, scene.hud.get_node("Beceriler").visible, scene.hud.say_label.text])
	await shot("3-cikis")
	print("   Golem yanına geldi mi: %.1f m" % scene.golem.global_position.distance_to(player.global_position))
	quit()


func until(done: Callable, limit: float) -> float:
	var start := Time.get_ticks_msec()
	while not done.call() and Time.get_ticks_msec() - start < limit * 1000.0:
		await physics_frame
	return (Time.get_ticks_msec() - start) / 1000.0


func click(button: MouseButton, shift: bool) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		event.shift_pressed = shift
		event.position = Vector2(700, 300)
		event.global_position = event.position
		root.push_input(event)


func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	root.push_input(event)


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
