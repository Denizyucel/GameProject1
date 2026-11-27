# Kamera kiplerini dener (izometrik ↔ TPS): sağ üstteki düğmeye gerçek tık, TPS'te tıklayarak yürüme (kamera
# arkasına döner mi), W tuşunun yönü, Q ile döndürme, V ile izometriğe dönüş. Her adımda ekran görüntüsü.
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/camera_test.gd -- <klasör>

extends SceneTree


func _initialize() -> void:
	var out_dir: String = OS.get_cmdline_user_args()[0]
	GameCamera.third_person = false
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var player: Node3D = main.get_node("Player")
	var camera: GameCamera = main.get_node("Kamera")
	var button: Button = main.get_node("HUD/KameraSecimi")
	for i in 40:
		await process_frame
	await shot(out_dir + "/1-izometrik.png")
	print("1. İzometrik: kip TPS mi %s, projeksiyon %d (1 = ortografik), düğme «%s»" % [GameCamera.third_person, camera.projection, button.text])

	# Düğmeye gerçek tık
	click(button.get_global_rect().get_center())
	await create_timer(0.6).timeout
	await shot(out_dir + "/2-tps.png")
	var gap := camera.global_position - player.global_position
	print("2. Düğmeye tık: kip TPS mi %s, projeksiyon %d (0 = perspektif), düğme «%s», kameranın uzaklığı %.1f m, yüksekliği %.1f m" % [
		GameCamera.third_person, camera.projection, button.text, Vector2(gap.x, gap.z).length(), gap.y])
	print("   Karakter hâlâ yerinde mi (düğmeye tık yürütmemeli): %s" % player.agent.is_navigation_finished())

	# TPS'te zemine tık: karakter ileri yürür, kamera arkasında kalır
	var yaw_before := camera.yaw
	click(Vector2(840, 330))
	await create_timer(2.0).timeout
	await shot(out_dir + "/3-tps-yuruyus.png")
	print("3. Zemine tık: yürüyor mu %s, karakterin yönü %.0f°, kameranın yönü %.0f° → %.0f° (karakterin arkasına dönmeli)" % [
		player.walking, rad_to_deg(player.rotation.y), rad_to_deg(yaw_before), rad_to_deg(camera.yaw)])

	# W: ekranın ilerisi = kameranın baktığı yön
	key(KEY_W, true)
	await physics_frame
	var forward := Vector3(-camera.global_basis.z.x, 0, -camera.global_basis.z.z).normalized()
	print("4. W basılı: yürüme yönü ile kameranın ilerisi arasındaki uyum %.2f (1 olmalı)" % player.keyboard_direction().dot(forward))
	var yaw_keys := camera.yaw
	await create_timer(1.0).timeout
	key(KEY_W, false)
	print("   W ile yürürken kamera dönmedi mi: %.1f° fark (0'a yakın olmalı)" % rad_to_deg(absf(angle_difference(yaw_keys, camera.yaw))))

	# Q: elle döndürme
	var yaw_q := camera.yaw
	key(KEY_Q, true)
	await create_timer(0.7).timeout
	key(KEY_Q, false)
	await shot(out_dir + "/4-tps-q.png")
	print("5. Q 0.7 sn: kamera %.0f° döndü (~88° beklenir)" % rad_to_deg(angle_difference(yaw_q, camera.yaw)))

	# V: izometriğe dön
	key(KEY_V, true)
	key(KEY_V, false)
	await create_timer(0.5).timeout
	await shot(out_dir + "/5-izometrik-geri.png")
	print("6. V: kip TPS mi %s, projeksiyon %d, bakış izometrik mi %s, düğme «%s»" % [
		GameCamera.third_person, camera.projection, camera.global_basis.is_equal_approx(camera.iso_basis), button.text])
	quit()


func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)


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
