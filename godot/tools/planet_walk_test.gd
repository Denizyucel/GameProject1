# Gezegende yürümeyi dener: doğuş, zemine gerçek tık (yürür mü, hedefe varır mı), fare basılı tutma, W tuşunun
# ekrana göre yönü, Q ile kamera dönüşü, uzun yürüyüşte denize girmeme. Her adımda ekran görüntüsü.
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_walk_test.gd -- <klasör>

extends SceneTree

var out_dir: String


func _initialize() -> void:
	out_dir = OS.get_cmdline_user_args()[0]
	var t0 := Time.get_ticks_msec()
	var scene: Node3D = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.arena = true
	root.add_child(scene)
	await process_frame
	print("Açılış: %d ms" % (Time.get_ticks_msec() - t0))
	var player: PlanetPlayer = scene.get_node("Oyuncu")
	var camera: PlanetCamera = scene.get_node("Kamera")
	var planet: Planet = scene.get_node("Arazi")
	for i in 30:
		await process_frame
	await shot("1-dogus")
	print("1. Doğuş: yükseklik %.1f m, zemin türü %s" % [planet.height_at(player.direction), Planet.GROUND[planet.type_at(player.direction)][1]])

	# Zemine tık: ekranın sağ üstüne
	var start := player.global_position
	click(Vector2(900, 220), true)
	click(Vector2(900, 220), false)
	var goal := player.target
	await create_timer(0.5).timeout
	print("2. Tık: yürüyor mu %s, hedef uzaklığı %.1f m" % [player.walking, goal_distance(player, goal, planet)])
	await create_timer(4.0).timeout
	await shot("2-tik-sonrasi")
	print("   4.5 sn sonra: yürüdüğü %.1f m, hedefe kalan %.2f m, yürüyor mu %s" % [
		start.distance_to(player.global_position), goal_distance(player, goal, planet), player.walking])

	# W: ekranın yukarısına yürümeli
	var before := player.global_position
	var before_screen := camera.unproject_position(before)
	key(KEY_W, true)
	await create_timer(1.0).timeout
	key(KEY_W, false)
	var after_screen := camera.unproject_position(player.global_position)
	var moved := (after_screen - before_screen)
	print("3. W 1 sn: %.1f m yürüdü, ekranda hareket yönü (%.2f, %.2f) (yukarı = (0, -1))" % [
		before.distance_to(player.global_position), moved.normalized().x, moved.normalized().y])

	# Q: kamera 45° döner
	var north := camera.north
	key(KEY_Q, true)
	key(KEY_Q, false)
	await create_timer(1.0).timeout
	await shot("3-q")
	print("4. Q: kamera %.0f° döndü (45 beklenir)" % rad_to_deg(north.angle_to(camera.north)))

	# Uzun yürüyüş: D basılı 25 sn; deniz/dik yamaca girmemeli
	var lowest := INF
	key(KEY_D, true)
	for i in 250:
		await create_timer(0.1).timeout
		lowest = minf(lowest, planet.height_at(player.direction))
	key(KEY_D, false)
	await shot("4-uzun")
	print("5. D 25 sn: başlangıçtan %.0f m uzakta, yürüdüğü en alçak zemin %.2f m (0.15'ten alçak olmamalı)" % [
		before.distance_to(player.global_position), lowest])
	quit()


func goal_distance(player: PlanetPlayer, goal: Vector3, planet: Planet) -> float:
	if goal == Vector3.ZERO:
		return -1
	return player.direction.distance_to(goal) * planet.radius


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])


func click(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	event.global_position = at
	Input.parse_input_event(event)


func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
