# Kayıt: oyun kendiliğinden kaydedilir, menüde "Devam Et" buradan sürer. Tek kayıt var: user://kayit.json (düz metin; macOS'ta
# ~/Library/Application Support/Godot/app_userdata/Ruh Kıran/).
# Ne saklanır: hikâyenin bölümü (planet_world.gd start_act; bir ana görev bitince ilerler: CHAPTERS), oyuncunun yeri, en fazla can ve
# mana, golem ve ayaktaki iskeletler, Act I'in yan görevleri (isimler, mektup, Şampiyon, Saklanan Anne), yolda kalan düşmanlar ve
# haritadaki işaret (rota saklanmaz, yüklenince yeniden aranır).
# Ne zaman: bu bilgilerden biri değişince (saniyede bir bakılır), WRITE_STEP metre yürüyünce ve oyundan çıkarken. Yarım kalan bir
# dövüş saklanmaz: bölümün başından ya da son güvenli yerden sürer.
# Yalnızca menüden başlatılan oyun kaydedilir (recording). Bir sahneyi F6 ile açmak ve denemeler kayda dokunmaz.
# planet_world.gd "Kayit" düğümü olarak ekler.

class_name PlanetSave
extends Node

const VERSION := 1 # kaydın biçimi değişirse artır: eski kayıt yok sayılır
const WORLD_SCENE := "res://planet/planet_walk.tscn"
const MENU_SCENE := "res://menu/main_menu.tscn"
const CHECK_EVERY := 1.0 # sn
const WRITE_STEP := 25.0 # m
const SAFE := 20.0 # bu kadar yakında canlı düşman yoksa oyuncunun durduğu yer saklanır (m)
const NOTE := "Kaydedildi"
## Biten ana görev → hikâyenin süreceği bölüm (start_act). 13 (epilog) veda sahnesi bitince.
const CHAPTERS := {
	PlanetStory.CAPTAIN_QUEST: 2,
	PlanetStoning.QUEST: 3,
	PlanetCapital.SEAL_QUEST: 4,
	PlanetInquisition.QUEST: 5,
	PlanetActThree.HATCH_QUEST: 6,
	PlanetMemories.QUEST: 7,
	PlanetReflection.QUEST: 8,
	PlanetActFour.DOOR_QUEST: 9,
	PlanetBattle.QUEST: 10,
	PlanetClimb.UP_QUEST: 11,
	PlanetSummit.QUEST: 12,
}
const EPILOGUE := 13
const OPEN_AIR := [1, 2, 3, 4, 5, 8] # bu bölümlerde saklanan yerden sürer; ötekilerin kendi başlangıç yeri var
const WITH_PARTY := 10 # bu bölümden sonra kuleye yalnız girilir: iskeletler geri verilmez
const SIDE_QUESTS := [PlanetLetter.QUEST, PlanetNames.QUEST, PlanetChampion.CHAMPION_QUEST, PlanetChampion.CIRCLE_QUEST, "anne"]
const MONTHS := ["Ocak", "Şubat", "Mart", "Nisan", "Mayıs", "Haziran", "Temmuz", "Ağustos", "Eylül", "Ekim", "Kasım", "Aralık"]

static var path := "user://kayit.json" # denemeler başka bir dosya verir
static var recording := false
static var pending := {} # menünün yüklenmesini istediği kayıt; planet_world.gd alır

var world: Node3D # planet_world.gd
var act := 1
var at := Vector3.ZERO # oyuna dönünce durulacak yer (yön)
var spawn := Vector3.ZERO
var seconds := 0.0 # oynanan süre
var check_left := 0.0
var written := {} # son yazılanın karşılaştırılan kısmı
var written_goal := ""
var written_at := Vector3.ZERO
var note := Label.new()


# ---- Dosya ----

## Kayıt; yoksa ya da okunamıyorsa boş
static func read() -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is Dictionary and data.get("version") == VERSION and int(data.get("act", 0)) in range(1, EPILOGUE + 1) \
			and data.get("at") is Array and data["at"].size() == 3:
		return data
	push_warning("Kayıt okunamadı, yok sayılıyor: " + ProjectSettings.globalize_path(path))
	return {}


static func write(data: Dictionary) -> bool:
	# Önce yanına yaz, sonra yerine geçir: yazarken elektrik kesilirse eski kayıt bozulmasın
	var fresh := path + ".yeni"
	var file := FileAccess.open(fresh, FileAccess.WRITE)
	if file == null:
		push_warning("Kayıt yazılamadı: " + error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(data, "\t", true, true))
	file.close()
	return DirAccess.rename_absolute(fresh, path) == OK


## Menüden oyuna: data boşsa yeni oyun
static func play(tree: SceneTree, data := {}) -> void:
	pending = data
	recording = true
	if data.has("tps"):
		GameCamera.third_person = data["tps"]
	swap.call_deferred(tree, WORLD_SCENE)


## Oyundan ana menüye
static func leave(tree: SceneTree) -> void:
	recording = false
	pending = {}
	tree.paused = false
	HitStop.normal = 1.0
	Engine.time_scale = 1.0
	swap.call_deferred(tree, MENU_SCENE)


## Eski sahne hemen silinir: Godot onu önce ağaçtan çıkarıp sonra siliyor, hikâyenin yarım kalan beklemeleri (await) o arada
## uyanıp hata veriyordu
static func swap(tree: SceneTree, scene: String) -> void:
	if tree.current_scene:
		tree.current_scene.free()
	tree.change_scene_to_file(scene)


## Menüde yazan: "Act I · Coldharbour"
static func place_name(data: Dictionary) -> String:
	match int(data["act"]):
		1: return "Act I · " + Language.of(["Yanık Kütüphane", "Coldharbour", "Sessizlik Manastırı", "Son Işık Feneri"][clampi(int(data["stop"]), 0, 3)])
		2: return "Act II · " + Language.of("Sisli Koy" if data["gold"] else "Son Işık Feneri")
		3: return Language.of("Act II · Ravensgate yolu")
		4: return "Act II · Ravensgate"
		5: return Language.of("Act III · Sis Kulübesi yolu")
		6, 7: return Language.of("Act III · Hafıza Mahzeni")
		8: return Language.of("Act IV · Altın Kule yolu")
		9: return Language.of("Act IV · Kulenin kapısı")
		10: return Language.of("Act IV · Altın Kule")
		11, 12: return Language.of("Act IV · Zirve")
	return Language.of("Epilog · Yıldızlı Gece")


## "24 Aralık 21.40 · 1 sa 12 dk"
static func when(data: Dictionary) -> String:
	var date: Dictionary = data["date"]
	var minutes := int(data["seconds"]) / 60
	var played := Language.of("%d dk") % minutes if minutes < 60 else Language.of("%d sa %d dk") % [minutes / 60, minutes % 60]
	return Language.of("%d %s %02d.%02d  ·  %s oynandı") % [date["day"], Language.of(MONTHS[int(date["month"]) - 1]), date["hour"], date["minute"], played]


# ---- Oyundan kayda ----

## Kurulum bitti (kayıt yüklendiyse o da): bundan sonrası izlenir
func start() -> void:
	act = world.start_act
	spawn = world.player.spawn_direction
	at = world.player.direction
	world.quests.completed.connect(func(id: String) -> void: reach(CHAPTERS.get(id, 1)))
	(world.get_node("Perde4") as PlanetActFour).seal.farewell.connect(reach.bind(EPILOGUE))
	note.text = NOTE
	note.add_theme_font_size_override("font_size", 14)
	note.add_theme_color_override("font_color", Color(0.9, 0.86, 0.78))
	note.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	note.add_theme_constant_override("outline_size", 5)
	note.position = Vector2(22, 16)
	note.modulate.a = 0.0
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world.hud.add_child(note)


## Hikâye bölüm atladı (yüklerken ve geç gelen eski görevlerde geriye gitmez)
func reach(chapter: int) -> void:
	if chapter > act:
		act = chapter
		save(true)


func _process(delta: float) -> void:
	if world.has_node("Acilis"): # açılış sahnesi oynarken yazılmaz: yarıda çıkan, eski kaydını kaybetmez
		return
	seconds += delta / maxf(Engine.time_scale, 0.01)
	check_left -= delta
	if check_left > 0:
		return
	check_left = CHECK_EVERY
	look()


## Yeri izle; saklanacak bir şey değiştiyse yaz
func look() -> void:
	var player: PlanetPlayer = world.player
	var arrived := player.spawn_direction != spawn
	if arrived:
		spawn = player.spawn_direction
		at = spawn
	if is_free():
		at = player.direction
	if arrived:
		save(true)
	elif state() != written or goal() != written_goal or at.distance_to(written_at) * world.planet.radius > WRITE_STEP:
		save()


## Oyuncu iki yer arasında, yolda mı: öyleyse tam durduğu yerden sürer. Kasaba, şehir ve ev kendi başından sürer
func is_free() -> bool:
	var player: PlanetPlayer = world.player
	var walking := false
	match act:
		1: walking = true
		2: walking = act_two().side == PlanetActTwo.HOME or world.quests.is_open(PlanetActTwo.TOWN_QUEST)
		3: walking = not act_two().capital.arrived
		5: walking = not world.quests.is_done(PlanetActThree.QUEST)
		8: walking = world.quests.is_open(PlanetActFour.QUEST)
	if not walking or not player.alive or player.bowed or act_two().sailing or player.sail.aboard() or world.get_node("Hikaye").talking or get_tree().paused:
		return false
	for enemy: Node3D in get_tree().get_nodes_in_group("dusman"):
		if enemy.alive and enemy.global_position.distance_to(player.global_position) < SAFE:
			return false
	return true


func save(tell := false) -> void:
	if not recording:
		return
	written = state()
	written_goal = goal()
	written_at = at
	var data := written.duplicate()
	var now := Time.get_datetime_dict_from_system()
	data.merge({"version": VERSION, "at": [at.x, at.y, at.z], "seconds": seconds, "goal": written_goal, "tps": GameCamera.third_person,
		"date": {"day": now["day"], "month": now["month"], "hour": now["hour"], "minute": now["minute"]}})
	if write(data) and tell and world.hud.globe.is_visible_in_tree(): # ara sahnelerde yazı çıkmasın
		var tween := note.create_tween()
		tween.tween_property(note, "modulate:a", 0.75, 0.4)
		tween.tween_interval(1.6)
		tween.tween_property(note, "modulate:a", 0.0, 1.0)


## İlerlemenin tamamı (yer, süre ve tarih dışında)
func state() -> Dictionary:
	var story: PlanetStory = world.get_node("Hikaye")
	var act_three: PlanetActThree = world.get_node("Perde3")
	var act_four: PlanetActFour = world.get_node("Perde4")
	var side: Array = []
	for id: String in world.quests.order:
		if id in SIDE_QUESTS:
			var quest: Dictionary = world.quests.quests[id]
			side.append([id, quest["title"], quest["progress"], quest["goal"], quest["done"]])
	return {
		"act": act,
		"stop": story.stop,
		"gold": act_two().side == PlanetActTwo.GOLD and not act_two().sailing,
		"memories": act_three.remembered_count(),
		"tower": act_four.tower != null,
		"max_health": world.player.max_health,
		"max_mana": world.player.max_mana,
		"golem": world.has_golem,
		"golem_up": is_instance_valid(world.golem),
		"skeletons": world.minions.size(),
		"groups": story.groups_left(),
		"wolves": story.wolves_left(),
		"square": story.square_left(),
		"mother": story.mother_progress(),
		"names": (world.get_node("IsimSayfalari") as PlanetNames).taken.duplicate(),
		"champion": (world.get_node("Sampiyon") as PlanetChampion).progress(),
		"horse": (world.get_node("BekleyenAt") as PlanetWaitingHorse).done,
		"quests": side,
		"pin": (world.get_node("Navigasyon") as PlanetNavigator).progress(),
	}


## Menüde hatırlatmak için: açık olan son ana görev (yön ve uzaklık olmadan)
func goal() -> String:
	var order: Array[String] = world.quests.order
	for i in range(order.size() - 1, -1, -1):
		if world.quests.is_open(order[i]) and not order[i] in SIDE_QUESTS:
			return String(world.quests.quests[order[i]]["title"]).get_slice("  ", 0)
	return ""


func act_two() -> PlanetActTwo:
	return world.get_node("Perde2")


## Pencere kapatılırken (kırmızı düğme, Cmd + Q)
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and world and is_inside_tree():
		if not world.has_node("Acilis"):
			save()
		PlanetPrepare.quit(get_tree())


# ---- Kayıttan oyuna ----

## Dünya start_act'e göre kuruldu; kaydın geri kalanını yerine koy
func restore(data: Dictionary) -> void:
	seconds = data["seconds"]
	var chapter := int(data["act"])
	var player: PlanetPlayer = world.player
	player.max_health = data["max_health"]
	player.max_mana = data["max_mana"]
	player.health = player.max_health
	player.mana = player.max_mana
	player.health_changed.emit(player.health, player.max_health)
	player.mana_changed.emit(player.mana, player.max_mana)
	world.has_golem = data["golem"]
	for quest: Array in data["quests"]:
		if quest[0] in SIDE_QUESTS: # eski kayıtlarda artık olmayan bir görev (altın at) kalmış olabilir
			world.quests.put(quest[0], quest[1], int(quest[2]), int(quest[3]), quest[4])
	var story: PlanetStory = world.get_node("Hikaye")
	story.restore(data)
	(world.get_node("IsimSayfalari") as PlanetNames).restore(data["names"])
	(world.get_node("Sampiyon") as PlanetChampion).restore(data["champion"])
	if data.get("horse", true): # ata daha önce binilmiş; binilmediyse kütüphanenin yanında bekler (planet_waiting_horse.gd)
		(world.get_node("BekleyenAt") as PlanetWaitingHorse).skip()
	if world.quests.is_done(PlanetLetter.QUEST):
		(story.get_node("Mektup") as PlanetLetter).skip()
	(world.get_node("Navigasyon") as PlanetNavigator).restore(data.get("pin", [])) # eski kayıtlarda yok
	(world.get_node("Perde3") as PlanetActThree).remembered_before = int(data["memories"])
	if chapter in OPEN_AIR and (chapter != 8 or data["tower"]):
		act_two().restore(data["gold"], chapter)
		var there := Vector3(data["at"][0], data["at"][1], data["at"][2]).normalized()
		if there.distance_to(player.direction) * world.planet.radius > 1.0: # yeni oyunun doğuş yerinde değilse
			world.stand(there, goal_place(chapter, data) - there * world.planet.radius)
	if chapter <= WITH_PARTY:
		give_party(data)


## Oyuna dönünce bakılacak yer
func goal_place(chapter: int, data: Dictionary) -> Vector3:
	var story: PlanetStory = world.get_node("Hikaye")
	var place: Vector3
	match chapter:
		1: place = story.places[PlanetStory.STOPS[mini(story.stop, PlanetStory.STOPS.size() - 1)][0]]
		2: place = story.places[PlanetActTwo.TOWN] if data["gold"] else act_two().boat.direction
		3, 4: place = story.places[PlanetCapital.CITY]
		5: place = story.places[PlanetActThree.HOUSE]
		_: place = (world.get_node("Perde4") as PlanetActFour).tower.gate()
	return place * world.planet.radius


func give_party(data: Dictionary) -> void:
	var player: PlanetPlayer = world.player
	for i in mini(int(data["skeletons"]), int(world.MAX_MINIONS)):
		var angle := TAU * i / float(world.MAX_MINIONS) + 0.6
		world.add_minion(world.free_spot((player.global_position + player.facing.rotated(player.direction, angle) * 2.0).normalized()))
	if data["golem_up"]:
		world.spawn_golem(world.free_spot((player.global_position - player.facing * world.GOLEM_DISTANCE).normalized()))
