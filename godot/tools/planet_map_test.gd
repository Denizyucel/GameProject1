# Gezegende dünya haritasını dener (gerçek M / Esc tuşları, tekerlek ve sürükleme): M açar ve oyunu durdurur, oyuncu
# ortadadır, haritanın yukarısı ekranın yukarısıdır, uzaklaşınca bütün gezegen görünür, sürükleyince tutulan yer
# imlecin altında kalır, M ya da Esc kapatır ve oyun sürer. Esc'i duraklatma menüsüyle paylaşır; harita açıkken hikâyenin
# beklemeleri sayılmaz; menü, konuşma ya da ara sahne varken açılmaz. Sonda İngilizce adlarla bir görüntü.
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_map_test.gd -- <klasör>

extends SceneTree

var out_dir: String
var failed := 0


func _initialize() -> void:
	out_dir = OS.get_cmdline_user_args()[0]
	var scene: Node3D = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await wait(20)
	var player: PlanetPlayer = scene.get_node("Oyuncu")
	var camera: PlanetCamera = scene.get_node("Kamera")
	var map: PlanetMap = scene.get_node("DunyaHaritasi")
	var menu: CanvasLayer = scene.get_node("Duraklatma")
	TranslationServer.set_locale("tr")
	check("açılışta harita kapalı", not map.visible and not paused)

	player.holding = true
	var rung := [false]
	create_timer(1.5).timeout.connect(func() -> void: rung[0] = true) # hikâyenin beklemeleri gibi
	var began := Time.get_ticks_usec()
	press(KEY_M)
	await wait(1)
	print("  ilk açılış karesi %.0f ms" % ((Time.get_ticks_usec() - began) / 1000.0))
	await wait(4)
	check("M açar, oyun durur", map.visible and paused and Engine.time_scale == 0.0)
	check("basılı fare bırakılmış sayılır", not player.holding)
	check("oyuncu ortada", map.to_map(player.direction).distance_to(map.marks.size * 0.5) < 1.0)
	# Ekranda sağa ve yukarı giden 100 m'lik adım haritada da sağa ve yukarı gitmeli
	for way: Array in [["sağı", camera.global_basis.x, Vector2.RIGHT], ["yukarısı", camera.global_basis.y, Vector2.UP]]:
		var step := (player.direction + PlanetMove.tangent(player.direction, way[1]) * 0.08).normalized()
		var on_map := (map.to_map(step) - map.to_map(player.direction)).normalized()
		check("ekranın %s haritanın da %s" % [way[0], way[0]], on_map.dot(way[2]) > 0.99)
	await shot("1-acilis")

	await scroll(MOUSE_BUTTON_WHEEL_DOWN, 20)
	check("en uzakta bütün gezegen görünür", map.globe_radius() * 2 < map.marks.size.y)
	await shot("2-gezegen")
	var held := map.center
	drag(Vector2(640, 360), Vector2(700, 330))
	await wait(3)
	check("sürükleyince tutulan yer imlecin altında", map.to_map(held).distance_to(map.marks.size * 0.5 + Vector2(60, -30)) < 4.0)
	for i in 6:
		drag(Vector2(640, 360), Vector2(760, 360))
	await wait(3)
	await shot("3-dondurulmus")

	check("harita açıkken beklemeler sayılmaz", not rung[0])
	press(KEY_M)
	await wait(2)
	check("M kapatır, oyun sürer", not map.visible and not paused and Engine.time_scale == 1.0)
	press(KEY_M)
	await wait(2)
	check("yeniden açılınca oyuncu ortada", map.to_map(player.direction).distance_to(map.marks.size * 0.5) < 1.0)
	await scroll(MOUSE_BUTTON_WHEEL_UP, 40)
	await shot("4-yakin")
	press(KEY_ESCAPE)
	await wait(2)
	check("Esc haritayı kapatır, menüyü açmaz", not map.visible and not menu.visible and not paused and Engine.time_scale == 1.0)
	check("tekerlek haritadayken oyunun kamerasını oynatmaz", camera.zoom_target == 1.0)

	press(KEY_ESCAPE)
	await wait(2)
	press(KEY_M)
	await wait(2)
	check("harita kapalıyken Esc menüyü açar, menüde M haritayı açmaz", menu.visible and not map.visible)
	press(KEY_ESCAPE)
	await wait(2)
	check("Esc menüyü kapatır, oyun sürer", not menu.visible and not paused and Engine.time_scale == 1.0)
	var hud: CanvasLayer = scene.get_node("HUD")
	hud.talk([["Ruh Kıran", "Bir."]])
	press(KEY_M)
	await wait(2)
	check("konuşurken açılmaz", not map.visible)
	hud.advance_talk(true)
	await create_timer(0.5).timeout
	hud.get_node("CanKuresi").visible = false # ara sahnelerdeki gibi
	press(KEY_M)
	await wait(2)
	check("ara sahnede açılmaz", not map.visible and not paused)
	hud.get_node("CanKuresi").visible = true
	TranslationServer.set_locale("en")
	map.zoom = 2.2
	map.zoom_target = 2.2
	press(KEY_M)
	await wait(3)
	await shot("5-ingilizce")
	press(KEY_M)
	print("SONUÇ: %s" % ("hepsi tamam" if failed == 0 else "%d HATA" % failed))
	quit(failed)


func check(what: String, ok: bool) -> void:
	print("%s %s" % ["  tamam:" if ok else "  HATA: ", what])
	if not ok:
		failed += 1


func wait(frames: int) -> void:
	for i in frames:
		await process_frame


func press(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		root.push_input(event)


func scroll(button: MouseButton, times: int) -> void:
	for i in times:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = true
		event.position = Vector2(640, 360)
		root.push_input(event)
	await create_timer(1.0, true, false, true).timeout # gerçek saatle: oyun hızı 0


func drag(from: Vector2, to: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = to
	event.relative = to - from
	root.push_input(event)


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
