# Gezegende kamera kiplerini dener (izometrik ↔ TPS): sağ üstteki düğmeye gerçek tık, TPS'te zemine tık (kamera
# karakterin arkasına döner mi), W'nin yönü (kameranın baktığı yön), Q basılı (döner), V ile izometriğe dönüş.
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_camera_test.gd -- <klasör>

extends SceneTree

var out_dir: String


func _initialize() -> void:
	out_dir = OS.get_cmdline_user_args()[0]
	GameCamera.third_person = false
	var scene: Node3D = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.arena = true
	root.add_child(scene)
	current_scene = scene
	var player: PlanetPlayer = scene.get_node("Oyuncu")
	var camera: PlanetCamera = scene.get_node("Kamera")
	var button: Button = scene.get_node("HUD/KameraSecimi")
	for i in 40:
		await process_frame
	await shot("1-izometrik")
	print("1. İzometrik: düğme görünüyor mu %s «%s», projeksiyon %d (1 = ortografik)" % [button.is_visible_in_tree(), button.text, camera.projection])

	click(button.get_global_rect().get_center())
	await create_timer(0.6).timeout
	await shot("2-tps")
	var up := player.direction
	var gap := camera.global_position - player.global_position
	print("2. Düğmeye tık: TPS mi %s «%s», projeksiyon %d (0 = perspektif), karaktere uzaklık %.1f m, yükseklik %.1f m, karakter yürüyor mu %s" % [
		GameCamera.third_person, button.text, camera.projection, (gap - up * gap.dot(up)).length(), gap.dot(up), player.walking])

	# Zemine tık (ekranın sağ ilerisi): karakter yürür, kamera arkasına döner
	var before := camera.ahead
	click(Vector2(900, 380))
	await create_timer(2.5).timeout
	await shot("3-tps-yuruyus")
	print("3. Zemine tık: yürüyor mu %s, kameranın yönü %.0f° döndü, karakterle kamera yönü arasında %.0f° (küçük olmalı)" % [
		player.walking, rad_to_deg(before.angle_to(camera.ahead)), rad_to_deg(camera.ahead.angle_to(PlanetMove.tangent(player.direction, player.facing)))])

	# W: kameranın baktığı yönde yürümeli
	await create_timer(1.0).timeout
	var start := player.direction
	key(KEY_W, true)
	await create_timer(1.0).timeout
	key(KEY_W, false)
	var moved := PlanetMove.tangent(start, player.direction - start)
	print("4. W: gidilen yönle kameranın yönü arasında %.0f° (0'a yakın olmalı)" % rad_to_deg(moved.angle_to(PlanetMove.tangent(start, camera.ahead))))

	# Q basılı: kamera döner
	before = camera.ahead
	key(KEY_Q, true)
	await create_timer(0.7).timeout
	key(KEY_Q, false)
	await shot("4-tps-q")
	print("5. Q 0.7 sn: kamera %.0f° döndü (~88)" % rad_to_deg(before.angle_to(camera.ahead)))

	# V: izometriğe dön
	key(KEY_V, true)
	key(KEY_V, false)
	await create_timer(0.5).timeout
	await shot("5-izometrik")
	print("6. V: TPS mi %s, projeksiyon %d, düğme «%s»" % [GameCamera.third_person, camera.projection, button.text])
	quit()


func click(at: Vector2) -> void:
	for pressed in [true, false]:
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


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
