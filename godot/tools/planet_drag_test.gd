# Gezegende sol tuşla sürükleyerek kamera döndürmeyi iki kipte de dener (gerçek fare olayları): sürükleyince görüş döner ve
# karakter yürümez; kısa tık yürütür; yerinde basılı tutunca farenin peşinden yürür ve kamera dönmez; yürürken de döner.
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_drag_test.gd -- <klasör>

extends SceneTree

var out_dir: String
var player: PlanetPlayer
var camera: PlanetCamera
var failed := 0
var longest := 0.0 # sürüklerken en uzun kare (sn): 0.25'i geçerse oyun bunu "basılı tutma" sayar


func _initialize() -> void:
	out_dir = OS.get_cmdline_user_args()[0]
	GameCamera.third_person = false
	var scene: Node3D = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.arena = true
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Oyuncu")
	camera = scene.get_node("Kamera")
	for i in 40:
		await process_frame
	for enemy in get_nodes_in_group("dusman"): # açılıştan sonra konuyorlar; tık onlara denk gelirse oyuncu yürümez, saldırır
		enemy.queue_free()
	for tps: bool in [false, true]:
		GameCamera.third_person = tps
		await create_timer(0.5).timeout
		await try_mode("tps" if tps else "izometrik")
	print("SONUÇ: %s" % ("hepsi tamam" if failed == 0 else "%d HATA" % failed))
	quit(failed)


func try_mode(mode: String) -> void:
	print("--- ", mode)
	while not player.path.is_empty(): # önceki kipin son yürüyüşü bitsin (çeşmenin çevresinden dolanabilir)
		await process_frame
	await shot(mode + "-1-once")
	var place := player.direction
	var angle := await drag(Vector2(500, 420), Vector2(320, 0))
	await shot(mode + "-2-surukledi")
	check("320 px sağa sürükle: %.0f° (-90 olmalı), karakter %.2f m gitti (0)" % [angle, walked(place)], absf(angle + 90.0) < 4.0 and walked(place) < 0.05)
	angle = await drag(Vector2(820, 420), Vector2(-320, 0))
	check("320 px sola sürükle: %.0f° (90 olmalı), karakter %.2f m gitti (0)" % [angle, walked(place)], absf(angle - 90.0) < 4.0 and walked(place) < 0.05)

	# Yavaş başlayan sürükleme değil, kısa tık: yürür
	button(Vector2(760, 400), true)
	await create_timer(0.08).timeout
	button(Vector2(760, 400), false)
	await create_timer(0.8).timeout
	check("kısa tık: %.2f m yürüdü (> 0.5)" % walked(place), walked(place) > 0.5)

	# Yürürken sürükle: hem yürür hem döner, TPS'te kamera hemen arkaya geri dönmez
	place = player.direction
	button(Vector2(760, 300), true)
	await create_timer(0.05).timeout
	button(Vector2(760, 300), false)
	await create_timer(0.3).timeout
	angle = await drag(Vector2(500, 420), Vector2(160, 0))
	var after := view()
	await create_timer(0.3).timeout
	check("yürürken sürükle: %.0f° (-45), %.2f m yürüdü, bırakınca %.0f° oynadı (0)" % [angle, walked(place), turned(after)],
		absf(angle + 45.0) < 6.0 and walked(place) > 0.5 and absf(turned(after)) < 4.0)
	await create_timer(1.5).timeout

	# Yerinde basılı tut: farenin peşinden yürür; sonra fare kaysa da sürükleme sayılmaz
	place = player.direction
	button(Vector2(760, 420), true)
	await create_timer(0.6).timeout
	var over := Rect2(Vector2.ZERO, root.size).has_point(root.get_mouse_position()) # basılı tutma gerçek farenin yerine bakar
	var held := player.holding
	move(Vector2(800, 400), Vector2(40, -20), true)
	await create_timer(0.3).timeout
	var stayed := player.holding and not camera.dragged
	button(Vector2(800, 400), false)
	await process_frame
	check("basılı tut: peşinden yürüyor %s, fare kayınca sürüyor %s, bırakınca bitti %s, %.2f m" % [held, stayed, not player.holding, walked(place)],
		held and stayed and not player.holding and (walked(place) > 0.5 or not over)) # fare pencerenin dışındaysa nereye yürüyeceği belli değil
	await create_timer(1.0).timeout


func check(text: String, good: bool) -> void:
	print(("tamam  " if good else "HATA   ") + text)
	if not good:
		failed += 1
		print("       basılı %s, yol köşesi %d, gerçek fare %s, en uzun kare %.0f ms" % [player.holding, player.path.size(), root.get_mouse_position(), longest * 1000])


func view() -> Vector3:
	return camera.ahead if camera.third_person else camera.north


## Kameranın o yönden bu yana dönüşü (derece)
func turned(from: Vector3) -> float:
	var up := camera.focus.normalized()
	return rad_to_deg(PlanetMove.tangent(up, from).signed_angle_to(PlanetMove.tangent(up, view()), up))


func walked(from: Vector3) -> float:
	return from.distance_to(player.direction) * player.planet.radius


## 20 karede sürükle; kameranın dönüşünü (derece) döndürür. İlk 8 piksel eşiğe gider
func drag(from: Vector2, by: Vector2) -> float:
	var before := view()
	longest = 0.0
	button(from, true)
	await process_frame
	for i in 20:
		longest = maxf(longest, root.get_process_delta_time())
		move(from + by * (i + 1) / 20.0, by / 20.0, true)
		await process_frame
	button(from + by, false)
	await process_frame
	await process_frame
	return turned(before)


func button(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	event.global_position = at
	Input.parse_input_event(event)


func move(at: Vector2, by: Vector2, held: bool) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.relative = by
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	Input.parse_input_event(event)


func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
