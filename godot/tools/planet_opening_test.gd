# Açılış sahnesinin denemesi (planet/planet_opening.gd). Pencereli çalışır:
#   resim: çizelgenin seçilmiş anlarından ve sahneden sonraki ilk saniyelerden görüntü (~40 sn):
#     godot --path godot --resolution 1280x720 --fixed-fps 30 -s tools/planet_opening_test.gd -- <klasör> resim [sn sn ...]
#   hiz: tam ekranda gerçek hızda oynatır; her çekimin kare süresi ve takılmalar (~65 sn, tek başına çalıştır):
#     godot --path godot --disable-vsync -s tools/planet_opening_test.gd -- <klasör> hiz
#   gec: menüden Yeni Oyun gibi başlatır, Esc ile geçer; oyunun düzgün başladığını denetler (~15 sn). Kayıt deneme dosyasına yazılır.
# Video: godot --path godot --resolution 1280x720 --write-movie <x.avi> --fixed-fps 30 --quit-after 1800 res://planet/planet_opening.tscn

extends SceneTree

const TIMES := [2.5, 6.0, 11.0, 16.0, 20.5, 24.0, 26.6, 28.2, 29.3, 30.6, 32.4, 34.2, 36.6, 38.8, 41.4, 43.5, 46.0, 51.5, 55.0, 59.3, 62.0]
const TEST_SAVE := "user://deneme-acilis.json"

var folder := ""
var world: Node3D
var failed := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	var mode: String = args[1] if args.size() > 1 else "resim"
	if mode == "gec":
		await skipping()
	else:
		world = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
		world.opening = true
		if mode == "hiz":
			await process_frame
			root.mode = Window.MODE_FULLSCREEN
			await create_timer(1.5).timeout
		root.add_child(world)
		current_scene = world
		if mode == "hiz":
			await speed()
		else:
			await pictures(args.slice(2))
	print("HATA: %d" % failed if failed else "tamam")
	quit(1 if failed else 0)


func film() -> PlanetOpening:
	return world.get_node_or_null("Acilis")


func pictures(wanted: PackedStringArray) -> void:
	var clock := 0.0
	for time: float in (Array(wanted).map(func(one: String) -> float: return float(one)) if wanted else TIMES):
		while clock < time:
			await process_frame
			clock = film().clock if film() else clock + 1.0 / 30.0
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/acilis-%04.1f.jpg" % [folder, time], 0.9)


func speed() -> void:
	print("pencere ", root.size)
	var last := Time.get_ticks_usec()
	var shots := {}
	while film():
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		if film() == null:
			break
		var at := film().shot
		if not shots.has(at):
			shots[at] = []
		shots[at].append(ms)
		if ms > 40.0:
			print("  takılma: %.1f. sn, %.0f ms" % [film().clock, ms])
	for at: int in shots:
		var list: Array = shots[at]
		list.sort()
		print("çekim %d: orta %.1f ms, en yavaş %%5'i %.1f ms (%d kare)" % [at, list[list.size() / 2], list[int(list.size() * 0.95)], list.size()])


func check(what: String, good: bool) -> void:
	print("  ", "ok  " if good else "YANLIŞ  ", what)
	if not good:
		failed += 1


func press(key: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame


func skipping() -> void:
	PlanetSave.path = TEST_SAVE
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	PlanetSave.play(self)
	while current_scene == null or not current_scene.has_node("Acilis"):
		await process_frame
	world = current_scene
	check("yeni oyunda sahne oynuyor", film() != null)
	await create_timer(3.0).timeout
	check("oyuncu gizli ve duruyor", not world.player.visible and not world.player.is_physics_processing())
	check("yıkıntı gizli", not world.objects.library_body.visible)
	check("mektup görevi açılmadı", not world.quests.is_open(PlanetLetter.QUEST))
	await press(KEY_ESCAPE)
	await create_timer(0.2).timeout
	check("Esc duraklatma menüsünü açmadı", not paused)
	await create_timer(1.5).timeout
	check("sahne bitti", film() == null)
	check("yıkıntı yerinde", world.objects.library_body.visible)
	check("oyuncu görünüyor ve yürüyebiliyor", world.player.visible and world.player.is_physics_processing())
	check("oyunun kamerası", world.camera.current)
	check("gündüz", world.light.night == 0.0 and world.light.moon == Vector3.ZERO)
	check("mektup kaidede", world.get_node("Hikaye/Mektup").page.visible)
	check("arayüz geri geldi", world.hud.get_node("CanKuresi").modulate.a == 1.0 and world.hud.get_node("Gorevler").modulate.a == 1.0)
	check("ilk söz", world.hud.say_label.text == PlanetStory.FIRST_WORDS)
	await create_timer(1.8).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(folder + "/acilis-sonrasi.jpg", 0.9)
	await press(KEY_ESCAPE)
	await process_frame
	check("artık Esc duraklatıyor", paused)
	await press(KEY_ESCAPE)
	var save: PlanetSave = world.get_node("Kayit")
	save.save()
	var data: Dictionary = PlanetSave.read()
	PlanetSave.play(self, data)
	await process_frame
	while current_scene == null or not current_scene.has_node("Kayit"):
		await process_frame
	world = current_scene
	check("Devam Et sahneyi yeniden oynatmıyor", film() == null)
	PlanetSave.recording = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
