# Hafıza Mahzeni (planet_vault.gd): kapaktan iniş, ortaya yürüyüş, üç kanada yol, merdivenden çıkış, yeniden iniş.
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_vault_test.gd -- <klasör> [izo]   (~55 sn)

extends SceneTree

var out_dir := ""
var scene: Node3D
var player: PlanetPlayer
var act: PlanetActThree


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	GameCamera.third_person = "izo" not in args
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.start_act = 6
	root.add_child(scene)
	current_scene = scene
	await create_timer(1.5).timeout
	player = scene.player
	act = scene.get_node("Perde3")
	scene.spawn_golem(scene.free_spot(scene.player.direction))
	print("1. Kapağın önünde: %.1f m, görev %s" % [act.home.hatch_mouth().distance_to(player.global_position), scene.quests.lines().back()])
	await shot("1-kapak")
	player.go_to(act.home.hatch_mouth().normalized())
	await wait_until(func() -> bool: return act.inside and not act.moving, 8.0)
	await create_timer(2.2).timeout
	var golem_away: float = scene.golem.global_position.distance_to(player.global_position)
	print("2. İndi mi %s, girişe %.1f m, golem %.1f m, görev %s" % [act.inside, near("entry"), golem_away, scene.quests.lines().back()])
	await shot("2-giris")
	await create_timer(3.0).timeout
	print("   «%s»" % said())
	await walk(Vector2(0, 4), 8.0)
	print("3. Ortaya vardı mı %s, «%s»" % [QuestLog.active.is_done(PlanetActThree.VAULT_QUEST), said()])
	await create_timer(1.2).timeout
	await shot("3-orta")
	for i in 3:
		var wing: Array = act.vault.details["wings"][i]
		var at := Vector2(wing[0], wing[1])
		var left := await walk(at * 0.78, 10.0) # halkadan 4 m önce: anı uyanmasın
		scene.camera.ahead = act.vault.on_floor(at) - player.global_position
		await create_timer(0.8).timeout
		print("4. Kanat %d: hedefe %.1f m" % [i + 1, left])
		await shot("4-kanat%d" % (i + 1))
	# Duvarların içinden geçilemiyor mu: 12 yöne, salonun ve kanatların dışına yürü
	var out := 0
	for i in 12:
		var far := act.vault.on_floor(Vector2.from_angle(TAU * i / 12 + 0.26) * 34.0).normalized()
		var open := true
		for step in 60:
			if scene.objects.blocked_far(act.vault.on_floor(Vector2.from_angle(TAU * i / 12 + 0.26) * (step * 0.55)).normalized()):
				open = false
		out += int(open)
	print("5. Dışarı sızan yön: %d (0), ortadaki söz «%s»" % [out, said()])
	await walk(Vector2(0, 6), 10.0)
	player.go_to(act.vault.spot("exit"))
	await wait_until(func() -> bool: return not act.inside and not act.moving, 10.0)
	await create_timer(1.5).timeout
	print("6. Çıktı mı %s, kapağa %.1f m, sis %.2f, golem %.1f m, doğuş yeri evin önünde mi %s" % [not act.inside, act.home.hatch_mouth().distance_to(player.global_position), scene.light.mist, scene.golem.global_position.distance_to(player.global_position), player.spawn_direction.distance_to(player.direction) * 1250.0 < 5.0])
	await shot("6-disari")
	player.go_to(act.home.hatch_mouth().normalized())
	await wait_until(func() -> bool: return act.inside and not act.moving, 8.0)
	player.take_damage(1000)
	await create_timer(5.0).timeout
	print("7. Yeniden indi mi %s; ölünce mahzende mi kalktı: girişe %.1f m, canlı %s" % [act.inside, near("entry"), player.alive])
	quit()


func near(key: String) -> float:
	return act.vault.spot(key).distance_to(player.direction) * 1250.0


## Yerel noktaya yürü; kalan uzaklık
func walk(at: Vector2, limit: float) -> float:
	var goal: Vector3 = scene.free_spot(act.vault.on_floor(at).normalized())
	player.go_to(goal)
	Engine.time_scale = 2.0
	await wait_until(func() -> bool: return goal.distance_to(player.direction) * 1250.0 < 0.6, limit)
	Engine.time_scale = 1.0
	return goal.distance_to(player.direction) * 1250.0


func wait_until(done: Callable, limit: float) -> void:
	var from := Engine.get_physics_frames()
	while not done.call() and Engine.get_physics_frames() - from < limit * 60.0:
		await physics_frame


func said() -> String:
	return scene.hud.get_node("Konusma").text


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
