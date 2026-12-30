# Dünya haritasını dener (gerçek M / Esc tuşları, tekerlek ve sürükleme): M açar ve oyunu durdurur, masadaki küreden oyuncunun yerine
# yaklaşır, yukarısı kuzeydir, uzaklaşınca kürenin tamamı ve ayağı görünür, sürükleyince tutulan yer imlecin altında kalır, çizim (mürekkep
# dokusu) araziyle aynı yerdedir, M ya da Esc kapatır ve oyun sürer. Esc'i duraklatma menüsüyle paylaşır; harita açıkken hikâyenin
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
	var start := map.zoom
	await wait(1)
	print("  ilk açılış karesi %.0f ms" % ((Time.get_ticks_usec() - began) / 1000.0))
	await wait(4)
	check("M açar, oyun durur", map.visible and paused and Engine.time_scale == 0.0)
	check("basılı fare bırakılmış sayılır", not player.holding)
	check("masadaki küreden başlar", start == PlanetMap.MIN_ZOOM and map.zoom < 1.8)
	await shot("0-yaklasiyor")
	await landed(map)
	check("oyuncunun yerine yaklaşır, oyuncu ortada", map.zoom > 1.8 and map.to_map(player.direction).distance_to(map.marks.size * 0.5) < 1.0)
	var step := (player.direction + PlanetMove.tangent(player.direction, map.north) * 0.08).normalized()
	check("yukarısı kuzey", (map.to_map(step) - map.to_map(player.direction)).normalized().dot(Vector2.UP) > 0.999)
	check("çizimin denizi arazinin deniziyle aynı yerde", ink_matches(map) > 0.9)
	await shot("1-acilis")

	await scroll(MOUSE_BUTTON_WHEEL_DOWN, 20)
	check("en uzakta kürenin tamamı ve ayağı görünür", map.globe_at.y > map.globe_radius() * 1.4 and map.globe_at.y + map.globe_radius() * 3.3 < map.marks.size.y * 1.02)
	drag(Vector2(640, 360), Vector2(700, 360))
	await wait(3)
	await shot("2-masada-dondurulmus")
	press(KEY_M)
	await wait(2)
	press(KEY_M)
	await landed(map)
	check("masaya bakarken kapatılıp açılınca yine haritaya yaklaşır", map.zoom > 1.3)
	await scroll(MOUSE_BUTTON_WHEEL_UP, 6)
	var held := map.view.z
	drag(Vector2(640, 360), Vector2(700, 330))
	await wait(3)
	check("sürükleyince tutulan yer imlecin altında", map.to_map(held).distance_to(map.marks.size * 0.5 + Vector2(60, -30)) < 5.0)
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
	check("yeniden açılınca oyuncunun boylamı önde", map.facing(player.direction) > 0.5)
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
	map.zoom_target = 2.2
	press(KEY_M)
	await landed(map)
	await shot("5-ingilizce")
	press(KEY_M)
	print("SONUÇ: %s" % ("hepsi tamam" if failed == 0 else "%d HATA" % failed))
	quit(failed)


## Kıyı çizgisi çizimde de arazinin sıfır çizgisinde mi: kıyıdaki noktalarda mürekkep, açıktaki noktalardan çok olmalı (0..1)
func ink_matches(map: PlanetMap) -> float:
	var ink: CompressedCubemap = map.ground.material.get_shader_parameter("ink")
	var faces: Array[Image] = []
	for f in 6:
		var image := ink.get_layer_data(f)
		image.decompress()
		faces.append(image)
	var good := 0
	var total := 0
	var random := RandomNumberGenerator.new()
	random.seed = 5
	while total < 400:
		var d := Vector3(random.randfn(), random.randfn(), random.randfn()).normalized()
		if absf(map.planet.height_at(d)) > 0.12 or absf(d.dot(map.north)) > 0.9:
			continue
		total += 1
		var dark := 0.0
		for i in 9: # kıyı çizgisi elle çizilmiş gibi oynar: 6 m çevresine bakılır
			var near := (d * 1250.0 + PlanetMove.tangent(d, Vector3.UP).rotated(d, i * TAU / 8) * (6.0 if i < 8 else 0.0)).normalized()
			dark = maxf(dark, ink_at(faces, near))
		if dark > 0.5:
			good += 1
	return float(good) / total


## Küp dokunun bir yöndeki koyuluğu (ekran kartının kuralı: yüzler X+ X- Y+ Y- Z+ Z-)
func ink_at(faces: Array[Image], d: Vector3) -> float:
	var a := d.abs()
	var f := (0 if d.x > 0 else 1) if a.x >= a.y and a.x >= a.z else (2 if d.y > 0 else 3) if a.y >= a.z else (4 if d.z > 0 else 5)
	var s: Vector2 = [Vector2(-d.z, -d.y), Vector2(d.z, -d.y), Vector2(d.x, d.z), Vector2(d.x, -d.z), Vector2(d.x, -d.y), Vector2(-d.x, -d.y)][f] / maxf(a.x, maxf(a.y, a.z))
	var size := faces[f].get_width()
	var at := Vector2i(((s + Vector2.ONE) * 0.5 * size).clampf(0, size - 1))
	return faces[f].get_pixelv(at).r


func check(what: String, ok: bool) -> void:
	print("%s %s" % ["  tamam:" if ok else "  HATA: ", what])
	if not ok:
		failed += 1


## Masadan yaklaşma bitene kadar
func landed(map: PlanetMap) -> void:
	for i in 400:
		await process_frame
		if not map.flying:
			break
	await wait(2)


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
	await wait(40)


func drag(from: Vector2, to: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = to
	event.relative = to - from
	root.push_input(event)


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
