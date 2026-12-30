# Kayıt denemesi: her bölümde oyunu kurar, kaydeder, ana menüye döner, "Devam Et" gibi yükler ve iki hali karşılaştırır (ilerleme,
# açık görevler, oyuncunun yeri). Gerçek kayda dokunmaz (user://deneme-*.json, sonunda silinir).
# "act1": Act I'de gerçek ilerleme yapar (öldürme, isim sayfası, mektup, Şampiyon, golem, Lorelai), sonra aynı karşılaştırma.
# "menu": ana menüden gerçek tuşlarla: yeni oyun, Esc (her şey duruyor mu), konuşurken Esc, ana menü, devam et; bozuk kayıt; Act II'nin
# karşı kıyısı; kule yükselmeden çıkmak.
# Çalıştırma: godot --path godot --resolution 640x360 -s tools/planet_save_test.gd -- <klasör> <act1 | menu | bölümler: 2,3,4>
# Bölüm başına ~15 sn: dörde bölüp yan yana çalıştır (act1  /  menu  /  1,2,3,4  /  5,6,7,8  /  9,10,11 ve sonra 12,13).

extends SceneTree

const SIDE := ["act", "stop", "gold", "memories", "tower", "max_health", "max_mana", "golem", "golem_up", "skeletons", "groups", "wolves", "square", "mother", "names", "champion", "horse", "quests", "pin"]

var folder := ""
var bad := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	PlanetSave.path = "user://deneme-%s.json" % args[1].replace(",", "-")
	await process_frame # ilk dünya da hemen kurulsun (build)
	if args[1] == "act1":
		await act_one()
	elif args[1] == "menu":
		await menus()
	else:
		for part in args[1].split(","):
			await chapter(int(part))
	DirAccess.remove_absolute(PlanetSave.path)
	print("SONUÇ: %s" % ("hepsi aynı" if bad == 0 else "%d FARK" % bad))
	quit()


func build(act: int) -> Node3D:
	PlanetSave.recording = false # açılış sahnesi oynamasın (o sırada oyun da kaydetmez); kurulunca açılır
	PlanetSave.pending = {}
	if current_scene:
		current_scene.free()
	var world: Node3D = (load(PlanetSave.WORLD_SCENE) as PackedScene).instantiate()
	world.start_act = act
	root.add_child(world)
	current_scene = world
	PlanetSave.recording = true
	return world


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func chapter(act: int) -> void:
	var world := build(act)
	(world.get_node("Navigasyon") as PlanetNavigator).set_pin((world.get_node("Hikaye") as PlanetStory).places["Ashford"])
	await wait(4.5)
	await compare("%2d" % act, world)


## Kaydet → menü → devam et → karşılaştır
func compare(title: String, world: Node3D) -> void:
	var save: PlanetSave = world.get_node("Kayit")
	save.look()
	save.save()
	var before := save.state()
	var quests := open_quests(world)
	var at: Vector3 = world.player.direction
	await picture(title.strip_edges() + "-a")
	PlanetSave.leave(self)
	await wait(0.4)
	var data := PlanetSave.read()
	var menu := current_scene
	var offered: bool = menu.go_on.visible
	var card: String = menu.get_node("Sutun/Kayit/Satirlar/Yer").text + " / " + menu.get_node("Sutun/Kayit/Satirlar/Gorev").text
	var start := Time.get_ticks_msec()
	PlanetSave.play(self, data)
	await process_frame
	await process_frame
	await process_frame
	world = current_scene
	var loading := Time.get_ticks_msec() - start
	await wait(4.5)
	save = world.get_node("Kayit")
	var after := save.state()
	if world.player.ride.horse == null: # at baştan oyuncunun; "horse" bir kez binildi demek
		bad += 1
		print("    FARK at oyuncuda değil")
	print("%s. «%s» menüde: %s, yükleme %.1f sn" % [title, card, offered, loading / 1000.0])
	for key: String in SIDE:
		if JSON.stringify(before[key], "", true) != JSON.stringify(after[key], "", true):
			bad += 1
			print("    FARK %s: %s → %s" % [key, before[key], after[key]])
	if quests != open_quests(world):
		bad += 1
		print("    FARK açık görevler: %s → %s" % [quests, open_quests(world)])
	print("    açık görev %s, yer farkı %.1f m, can %d / %d, iskelet %d" % [open_quests(world), at.distance_to(world.player.direction) * world.planet.radius, world.player.health, world.player.max_health, world.minions.size()])
	await picture(title.strip_edges() + "-b")
	PlanetSave.leave(self)
	await wait(0.3)


func open_quests(world: Node3D) -> Array:
	var open := []
	for id: String in world.quests.order:
		if world.quests.is_open(id):
			open.append(String(world.quests.quests[id]["title"]).get_slice("  ", 0))
	open.sort()
	return open


func picture(title: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder + "/" + title + ".png")


func act_one() -> void:
	# Hiç ilerlemeden
	var world := build(1)
	await wait(1.5)
	await compare("bas", world)
	# Yarı yolda
	world = build(1)
	await wait(1.0)
	var story: PlanetStory = world.get_node("Hikaye")
	var player: PlanetPlayer = world.player
	go(world, story.group_place(1))
	await wait(1.5)
	(story.placed[1][0] as PlanetEnemy).hit(player.global_position, 999.0) # iki devriyeden biri
	go(world, story.village_spot(Vector2(-9, -30)))
	await wait(1.5)
	for enemy: PlanetEnemy in story.placed[2]:
		enemy.hit(player.global_position, 999.0)
	(story.square[0] as PlanetEnemy).hit(player.global_position, 999.0)
	story.mother_quest.talked = true
	world.quests.start("anne", "Lorelai'ın mührünü kır")
	story.mother_quest.daughter.hit(player.global_position, 999.0)
	var names: PlanetNames = world.get_node("IsimSayfalari")
	for page: Node in names.get_children().slice(0, 2):
		if page is NamePage:
			page.picked.emit(page)
			page.queue_free()
	world.quests.start(PlanetLetter.QUEST, PlanetLetter.TITLE)
	world.quests.finish(PlanetLetter.QUEST)
	player.raise_max_mana(PlanetLetter.REWARD)
	world.add_minion(world.free_spot(player.direction))
	world.add_minion(world.free_spot(player.direction))
	(world.get_node("Navigasyon") as PlanetNavigator).set_pin(story.places["Son Işık Feneri"]) # haritada işaret
	await wait(2.5)
	await compare("koy", world)
	# Şampiyon yenilmiş, golem kazanılmış, Sisli Orman'da
	world = build(1)
	await wait(1.0)
	var champion: PlanetChampion = world.get_node("Sampiyon")
	go(world, world.get_node("Hikaye").places["Coldharbour"])
	await wait(1.0)
	(world.get_node("BekleyenAt") as PlanetWaitingHorse).skip() # ata binmiş
	go(world, champion.champion_spot.global_position.normalized())
	await wait(1.5)
	champion.champion.hit(world.player.global_position, 9999.0)
	await wait(0.5)
	champion.on_key()
	champion.open_circle(world.player)
	await wait(3.5)
	await compare("sampiyon", world)


func go(world: Node3D, at: Vector3) -> void:
	world.stand(at, Vector3.UP * 1000.0)
	world.player.spawn_direction = world.player.direction


func check(title: String, right: bool, detail := "") -> void:
	if not right:
		bad += 1
	print("%s %s%s" % ["tamam" if right else "FARK ", title, "  (" + detail + ")" if detail else ""])


func press(key: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
		await process_frame


## Gerçek saatle bekle (oyun donmuşken de geçer)
func real_wait(seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		await process_frame


func world_ready() -> Node3D:
	while current_scene == null or current_scene.scene_file_path != PlanetSave.WORLD_SCENE:
		await process_frame
	await process_frame
	return current_scene


func menu_ready() -> Control:
	while current_scene == null or current_scene.scene_file_path != PlanetSave.MENU_SCENE:
		await process_frame
	await process_frame
	return current_scene


func menus() -> void:
	# Yeni oyun (kayıt yokken Enter)
	DirAccess.remove_absolute(PlanetSave.path)
	change_scene_to_file(PlanetSave.MENU_SCENE)
	var menu := await menu_ready()
	check("kayıt yokken Devam Et gizli", not menu.go_on.visible)
	await press(KEY_ENTER)
	var world := await world_ready()
	check("yeni oyun başladı", world.start_act == 1 and PlanetSave.recording)
	await real_wait(3.0)
	check("açılış sahnesi oynuyor, henüz kayıt yok", world.has_node("Acilis") and PlanetSave.read().is_empty())
	await press(KEY_ESCAPE)
	while world.has_node("Acilis"):
		await process_frame
	await real_wait(1.6)
	check("sahneden sonraki ilk saniyede kaydedildi", not PlanetSave.read().is_empty())
	# Yazma süresi
	var save: PlanetSave = world.get_node("Kayit")
	var longest := 0
	for i in 20:
		var start := Time.get_ticks_usec()
		save.look()
		save.save()
		longest = maxi(longest, Time.get_ticks_usec() - start)
	check("yazma takılma yapmıyor", longest < 4000, "en uzunu %.2f ms" % (longest / 1000.0))
	# Esc: her şey duruyor
	var rung := [false]
	create_timer(0.8).timeout.connect(func() -> void: rung[0] = true) # hikâyenin beklemeleri gibi
	await press(KEY_ESCAPE)
	var pause: CanvasLayer = world.get_node("Duraklatma")
	check("Esc menüyü açtı", pause.visible and paused)
	await real_wait(1.5)
	check("menü açıkken beklemeler sayılmıyor", not rung[0])
	await picture("menu-esc")
	await press(KEY_DOWN)
	await press(KEY_ENTER)
	check("Kontroller açıldı", pause.controls.visible)
	await picture("menu-esc-tuslar")
	await press(KEY_ESCAPE)
	check("Esc yalnızca paneli kapattı", pause.visible and not pause.controls.visible)
	await press(KEY_ESCAPE)
	check("Esc oyuna döndürdü", not pause.visible and not paused and Engine.time_scale == 1.0)
	await real_wait(1.0)
	check("beklemeler sürüyor", rung[0])
	# Konuşurken Esc konuşmanın
	paused = true
	world.hud.talk([["Ruh Kıran", "Bir."], ["Ruh Kıran", "İki."]])
	await real_wait(0.3)
	await press(KEY_ESCAPE)
	check("konuşurken Esc konuşmayı kapattı, menüyü açmadı", not world.hud.talk_open and not pause.visible)
	paused = false
	# Biraz yürü, menüye dön, devam et
	world.player.go_to((world.player.global_position + world.player.facing * 30.0).normalized())
	await real_wait(4.0)
	world.player.stop() if world.player.has_method("stop") else null
	await real_wait(1.2)
	var left_at: Vector3 = world.player.direction
	await press(KEY_ESCAPE)
	for i in 4: # Oyuna Dön, Kontroller, Tam ekran, Dil, Ana Menü
		await press(KEY_DOWN)
	await press(KEY_ENTER)
	menu = await menu_ready()
	check("ana menüde Devam Et var", menu.go_on.visible and menu.go_on.has_focus(), menu.get_node("Sutun/Kayit/Satirlar/Yer").text)
	check("oyun hızı normale döndü", not paused and Engine.time_scale == 1.0 and not PlanetSave.recording)
	await press(KEY_ENTER)
	world = await world_ready()
	var gap: float = left_at.distance_to(world.player.direction) * world.planet.radius
	check("kaldığı yerden sürdü", gap < 3.0, "%.1f m" % gap)
	# Kayıtlıyken Yeni Oyun sorar
	PlanetSave.leave(self)
	menu = await menu_ready()
	await press(KEY_DOWN)
	await press(KEY_ENTER)
	check("Yeni Oyun önce soruyor", menu.question.visible)
	await press(KEY_ESCAPE)
	check("Vazgeç kaydı bıraktı", not menu.question.visible and not PlanetSave.read().is_empty())
	# Bozuk kayıt
	var good := FileAccess.get_file_as_string(PlanetSave.path)
	for text: String in ["", "{ yarım", "[1, 2]", "{\"version\": 99, \"act\": 2}"]:
		FileAccess.open(PlanetSave.path, FileAccess.WRITE).store_string(text)
		check("bozuk kayıt yok sayılıyor", PlanetSave.read().is_empty(), text)
	FileAccess.open(PlanetSave.path, FileAccess.WRITE).store_string(good)
	# Act II: karşı kıyıda, Nettlecombe yolunda
	world = build(2)
	await real_wait(1.5)
	var two: PlanetActTwo = world.get_node("Perde2")
	two.restore(true, 2)
	await real_wait(1.0)
	await compare("2-karsi", world)
	# Ayna Tayfı yenildi, mahzenden çıkmadan kapatıldı: kule yükselişi yeniden oynamalı
	world = build(7)
	await real_wait(1.5)
	save = world.get_node("Kayit")
	save.reach(8)
	var data := PlanetSave.read()
	check("kule henüz yükselmedi diye kaydedildi", int(data["act"]) == 8 and not data["tower"])
	PlanetSave.leave(self)
	await menu_ready()
	PlanetSave.play(self, data)
	world = await world_ready()
	await real_wait(6.0)
	await picture("kule-yukselis")
	check("kule yükseliyor", (world.get_node("Perde3") as PlanetActThree).tower.body.visible)
	for i in 40: # sahne ~25 sn
		if world.quests.is_open(PlanetActFour.QUEST):
			break
		await real_wait(1.0)
	check("Act IV'ün görevi açıldı", world.quests.is_open(PlanetActFour.QUEST), str(open_quests(world)))
	check("artık kule yükselmiş diye kaydediliyor", world.get_node("Kayit").state()["tower"])
	await picture("kule-sonra")
	# F6: kaydedilmez
	PlanetSave.leave(self)
	await menu_ready()
	DirAccess.remove_absolute(PlanetSave.path)
	build(1)
	PlanetSave.recording = false
	await real_wait(2.5)
	check("F6 ile açılan oyun kaydedilmiyor", not FileAccess.file_exists(PlanetSave.path))
