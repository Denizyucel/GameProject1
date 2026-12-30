# Hikâyenin gezegendeki yerleri (Act I; Hikaye.md "Act I bölgeleri"). Yer adları planet_regions.json'dan.
# Rota: St. Aldric Manastırı (Yanık Kütüphane, doğuş, düşman yok) → tepeyi aşan Kül Yolu → Coldharbour (Harabe Köy) →
# Sessizlik Manastırı (Sisli Orman) → Son Işık Feneri (Eski Karakol; boss Dönüştürülmüş Yüzbaşı: planet_captain.gd).
# planet_world.gd "Hikaye" düğümü olarak ekler. Yaptıkları: Yanık Kütüphane'nin içini kurar (planet_library.gd), düşman gruplarını oyuncu yaklaşınca koyar,
# sıradaki durağı görev listesine ekrana göre okla ve uzaklıkla yazar, varılan durağı doğuş noktası yapar.

class_name PlanetStory
extends Node3D

const REGIONS_PATH := "res://planet/planet_regions.json"
const START := "St. Aldric Manastırı"
## Sıradaki duraklar: [yerin adı, görev metni, varınca Ruh Kıran'ın sözü]
const STOPS := [
	["Coldharbour", "Kül Yolu'ndan Coldharbour köyüne in", "Bu kapıları tanıyorum. Arkalarındakileri de."],
	["Sessizlik Manastırı", "Sisli Orman'daki Sessizlik Manastırı'nı bul", "Burada dua ederlerdi. Şimdi orman bile susuyor."],
	["Son Işık Feneri", "Son Işık Feneri'ndeki karakola ulaş", "Yüzbaşı… Sen de mi?"],
]
const FIRST_WORDS := "Buraya ne oldu böyle?"
## Düşman grupları: [nereden, nereye, yolun neresinde (0..1), kaç düşman]. Kütüphanede düşman yok (Hikaye.md).
const GROUPS := [
	[START, "Coldharbour", 0.22, 1], # Kül Yolu: önce tek
	[START, "Coldharbour", 0.55, 2], # sonra iki devriye
	[START, "Coldharbour", 0.88, 3], # köyün girişi (saklanan anneden uzakta)
	["Coldharbour", "Sessizlik Manastırı", 0.55, 3], # orman
	["Coldharbour", "Sessizlik Manastırı", 0.95, 5],
	["Sessizlik Manastırı", "Son Işık Feneri", 0.5, 2],
	["Sessizlik Manastırı", "Son Işık Feneri", 0.9, 4], # karakolun muhafızları
]
const ASH_SIDE := 24.0 # Kül Yolu'nun yarı genişliği (m): yamaçta kıvrılarak çıkılır
# Her düşmanın yanında 3 altın kurt gezer, bir grupta en çok 6 (kullanıcı istedi; davranışları planet_wolf.gd). Köy meydanında ve boss'larda yok
const WOLVES_EACH := 3
const WOLVES_MOST := 6
const WOLF := preload("res://planet/planet_wolf.tscn") # oyun açılırken yüklensin: ilk sürü konurken takılmasın
# Saklanan Anne (yan görev, planet_mother.gd): kadın köyün girişinde, rotanın solundaki evin arkasında (yoldan görünür,
# meydandan görünmez); kızı Lorelai meydandakilerin ortasında. Yerler köyün ortasından, rotaya göre: (sağ, ileri) m
const VILLAGER := preload("res://planet/planet_villager.tscn")
const LORELAI := preload("res://planet/planet_lorelai.tscn")
const MOTHER_QUEST := preload("res://planet/planet_mother.gd")
const MOTHER_PLACE := "Coldharbour"
const MOTHER_AT := Vector2(-9, -17)
const DAUGHTER_AT := Vector2(0, 10) # kuyunun arkasındaki açıklık; evlerin çatısı izometrikte örtmesin
const SQUARE_COUNT := 3 # Lorelai'ın çevresindeki düşmanlar
# Act I'in sonu. Yüzbaşı'ya TALK_RANGE kalınca oyun durur, konuşurlar, sonra dövüş başlar
const CAPTAIN := preload("res://planet/planet_captain.tscn")
const CAPTAIN_PLACE := "Son Işık Feneri"
const CAPTAIN_AHEAD := 14.0 # fenerin önünde, rotanın geldiği yanda bekler (m)
const CAPTAIN_QUEST := "yuzbasi"
const TALK_RANGE := 9.0
const HERO := "Ruh Kıran"
const CAPTAIN_NAME := "Yüzbaşı"
const CAPTAIN_TALK := [
	[HERO, "Bu feneri birlikte yakardık. Hatırlıyor musun?"],
	[CAPTAIN_NAME, "Fener… Hayır. Işık hiç sönmüyor artık. Kimse kaybolmuyor. Kimse ölmüyor."],
	[HERO, "Yüzünün yarısı hâlâ sensin. Ağlayan yarısı."],
	[CAPTAIN_NAME, "O… verdi bana bunu. Acı yok. Neden… neden canım yanıyor?"],
	[HERO, "Çünkü hâlâ içeridesin. Dayan, dostum. Seni çıkaracağım."],
]
const ROLL_HINT := "Boşluk tuşu: takla atıp kaç" # yer sarsmasından önce, dövüş başlarken
const PHASE_WORDS := "Yüzbaşı: «Vur! Mühür çatlıyor… Muhafızlar, durdurun beni!»"
const SOUL_WORDS := "Geleceğini biliyordum. Fener artık senin, dostum."
const LAST_WORDS := "Rahat uyu. Bunu sana yapanı bulacağım. Kardeşimi."
const SOUL_TIME := 5.0
const GUARD_DISTANCE := 7.0 # ikinci evrede gelen iki muhafızın Yüzbaşı'ya uzaklığı (m)
const TARGET_GROUP := "gorev_hedefi"
const GROUP_RANGE := 140.0 # oyuncu bu kadar yaklaşınca grup konur (m): ufuk ~90 m, belirdikleri görülmez
const GROUP_SPREAD := 6.0 # gruptakilerin arası (m)
const ARRIVED := 40.0 # durağın merkezine bu kadar kalınca varılmış sayılır (m)
const CHECK_EVERY := 0.25
const ARROWS := ["↑", "↗", "→", "↘", "↓", "↙", "←", "↖"]

var world: Node3D # planet_world.gd
var places := {} # ad → yön (birim vektör)
var waiting: Array = [] # henüz konmamış gruplar: [yön, sayı, GROUPS'taki sırası, kurt sayısı]
var placed := {} # GROUPS'taki sıra → konmuş düşmanlar
var packs := {} # GROUPS'taki sıra → yanlarındaki kurtlar
var square: Array[PlanetEnemy] = [] # Lorelai'ın çevresindekiler
var square_count := SQUARE_COUNT
var mother_saved := {} # kayıttan: Saklanan Anne'nin neresindeyiz (köye yaklaşınca uygulanır)
var stop := 0
var check_left := 0.0
var captain: PlanetCaptain
var talking := false
var mother_quest: Node
var target := Node3D.new() # sıradaki durağın yeri; küçük harita "gorev_hedefi" grubundakileri gösterir
var guards: Array = [] # ikinci evrede gelenler; oyuncu ölüp dövüş baştan başlayınca silinir


static func load_places() -> Dictionary:
	var result := {}
	var regions: Variant = JSON.parse_string(FileAccess.get_file_as_string(REGIONS_PATH))
	if regions is Array:
		for region: Dictionary in regions:
			var d: Array = region["d"]
			result[region["n"]] = Vector3(d[0], d[1], d[2]).normalized()
	return result


func _ready() -> void:
	places = load_places()
	for i in GROUPS.size():
		waiting.append([group_place(i), GROUPS[i][3], i, wolves_for(GROUPS[i][3])])
	var library := PlanetLibrary.new()
	library.name = "Kutuphane"
	library.world = world
	add_child(library)
	var letter := PlanetLetter.new()
	letter.name = "Mektup"
	letter.world = world
	letter.library = library
	add_child(letter)
	target.name = "Hedef"
	add_child(target)
	update_quest()
	if world.start_act == 1 and world.loaded.is_empty() and not world.opening and not world.with_horse: # açılış sahnesi bitince kendisi söyletir
		world.hud.say.call_deferred(FIRST_WORDS)


func _process(delta: float) -> void:
	check_left -= delta
	if check_left > 0:
		return
	check_left = CHECK_EVERY
	var here: Vector3 = world.player.direction
	for group: Array in waiting.duplicate():
		if here.distance_to(group[0]) * world.planet.radius < GROUP_RANGE:
			waiting.erase(group)
			placed[group[2]] = place_group(group[0], group[1])
			packs[group[2]] = PlanetWolf.place_pack(world, group[0], group[3], placed[group[2]])
	if mother_quest == null and here.distance_to(places[MOTHER_PLACE]) * world.planet.radius < GROUP_RANGE:
		place_mother()
	if captain == null and stop <= STOPS.size() and here.distance_to(places[CAPTAIN_PLACE]) * world.planet.radius < GROUP_RANGE and not QuestLog.active.is_done(CAPTAIN_QUEST):
		place_captain()
	if captain_alive():
		captain.golem_won = world.has_golem
	if is_instance_valid(captain) and captain.alive and not captain.fighting and not talking and world.player.alive and not world.player.is_busy() \
			and captain.global_position.distance_to(world.player.global_position) < TALK_RANGE:
		meet_captain()
	if stop < STOPS.size() and distance_to_stop() < ARRIVED:
		arrive()
	update_quest()


func distance_to_stop() -> float:
	return world.player.direction.distance_to(places[STOPS[stop][0]]) * world.planet.radius


func arrive() -> void:
	world.hud.say(STOPS[stop][2])
	world.player.spawn_direction = world.player.direction # ölünce buradan devam
	QuestLog.active.retitle(quest_id(), STOPS[stop][1])
	QuestLog.active.finish(quest_id())
	stop += 1
	if stop == STOPS.size():
		QuestLog.active.start(CAPTAIN_QUEST, "Yüzbaşı'nın mührünü kır")


func place_captain() -> void:
	var tower: Vector3 = places[CAPTAIN_PLACE]
	var toward := PlanetMove.tangent(tower, places[STOPS[STOPS.size() - 2][0]])
	captain = world.add_enemy((tower * world.planet.radius + toward * CAPTAIN_AHEAD).normalized(), CAPTAIN)
	captain.second_phase.connect(on_second_phase)
	captain.seal_broken.connect(on_captain_freed)
	world.player.respawned.connect(clear_guards)


func meet_captain() -> void:
	await converse(captain, CAPTAIN_TALK)
	captain.begin()
	world.hud.whisper(ROLL_HINT)


## Ruh Kıran durur, ikisi birbirine döner, oyun durur, konuşurlar; kutu kapanınca oyun sürer. other: face_now ve
## animation_player'ı olan biri (Yüzbaşı, köylü)
func converse(other: Node3D, lines: Array) -> void:
	talking = true
	var player: PlanetPlayer = world.player
	player.ride.get_off() # at üstünde konuşulmaz
	while player.ride.mounted():
		await get_tree().physics_frame
	player.target = Vector3.ZERO
	player.path.clear()
	player.attack_target = null
	player.holding = false
	player.facing = PlanetMove.tangent(player.direction, other.global_position)
	player.apply_transform()
	other.face_now(player.global_position)
	if world.camera.third_person: # ikisi de görünsün: omzunun üstünden, karşısındaki biraz yanda
		world.create_tween().tween_property(world.camera, "ahead", player.facing.rotated(player.direction, 0.3), 0.6).set_trans(Tween.TRANS_SINE)
		await get_tree().create_timer(0.65).timeout
	get_tree().paused = true
	var speakers: Array[AnimationPlayer] = [player.animation_player, other.animation_player]
	player.animation_player.play("hareket/idle", 0.2)
	for speaker in speakers:
		speaker.process_mode = Node.PROCESS_MODE_ALWAYS # konuşurken nefes alsınlar
	await world.hud.talk(lines)
	for speaker in speakers:
		speaker.process_mode = Node.PROCESS_MODE_INHERIT
	get_tree().paused = false
	talking = false


## Rotada bir nokta: from'dan to'ya giden yolun t'sinden (0..1), yolun (sağına, ilerisine) offset metre
func route_spot(from: String, to: String, t: float, offset: Vector2) -> Vector3:
	var a: Vector3 = places[from]
	var at := a.slerp(places[to], t)
	var ahead := a.cross(places[to]).normalized().cross(at)
	return (at * world.planet.radius + ahead.cross(at) * offset.x + ahead * offset.y).normalized()


## at Kül Yolu'nda mı: kütüphane ile köy arasındaki rotaya ASH_SIDE'dan yakın. Zemininde boyalı yol yok; at burada da yoldaki gibi koşar (planet_ride.gd)
func on_ash_road(at: Vector3) -> bool:
	var from: Vector3 = places[START]
	var to: Vector3 = places[MOTHER_PLACE]
	var side := from.cross(to).normalized()
	return absf(at.dot(side)) * world.planet.radius < ASH_SIDE and from.cross(at).dot(side) > 0.0 and at.cross(to).dot(side) > 0.0


## Köyde bir nokta: ortasından rotaya göre (sağ, ileri) metre
func village_spot(offset: Vector2) -> Vector3:
	return route_spot(START, MOTHER_PLACE, 1.0, offset)


func place_mother() -> void:
	var mother: PlanetVillager = VILLAGER.instantiate()
	mother.name = "Anne"
	mother.planet = world.planet
	mother.place(world.free_spot(village_spot(MOTHER_AT)), places[MOTHER_PLACE] * world.planet.radius) # kızının olduğu meydana bakar
	world.add_child(mother)
	square = place_group(village_spot(DAUGHTER_AT), square_count)
	mother_quest = MOTHER_QUEST.new()
	mother_quest.name = "SaklananAnne"
	mother_quest.story = self
	mother_quest.mother = mother
	if not mother_saved.get("freed", false):
		mother_quest.daughter = world.add_enemy(village_spot(DAUGHTER_AT), LORELAI, func(enemy: PlanetEnemy) -> void:
			enemy.custom_style = MOTHER_QUEST.DAUGHTER_STYLE
			enemy.soul_rises = true)
	world.add_child(mother_quest)
	if mother_saved:
		mother_quest.restore(mother_saved)


# ---- Kayıt (planet_save.gd) ----

func group_place(i: int) -> Vector3:
	return (places[GROUPS[i][0]] as Vector3).slerp(places[GROUPS[i][1]], GROUPS[i][2])


## Her grupta mührü kırılmamış kaç düşman var
func groups_left() -> Array:
	var left := GROUPS.map(func(_group: Array) -> int: return 0)
	for group: Array in waiting:
		left[group[2]] = group[1]
	for i: int in placed:
		left[i] = count_alive(placed[i])
	return left


static func wolves_for(count: int) -> int:
	return mini(count * WOLVES_EACH, WOLVES_MOST)


func wolves_left() -> Array:
	var left := GROUPS.map(func(_group: Array) -> int: return 0)
	for group: Array in waiting:
		left[group[2]] = group[3]
	for i: int in packs:
		left[i] = count_alive(packs[i])
	return left


func square_left() -> int:
	return count_alive(square) if mother_quest else square_count


static func count_alive(group: Array) -> int:
	return group.reduce(func(sum: int, enemy: Variant) -> int: return sum + (1 if is_instance_valid(enemy) and enemy.alive else 0), 0)


func mother_progress() -> Dictionary:
	return mother_quest.progress() if mother_quest else mother_saved


## Varılmış duraklar, yolda kalan düşmanlar, Saklanan Anne
func restore(data: Dictionary) -> void:
	waiting.clear()
	for i in mini(GROUPS.size(), data["groups"].size()):
		var count := int(data["groups"][i])
		var wolves: int = int(data["wolves"][i]) if data.has("wolves") else wolves_for(count) # kurtlardan önceki kayıt: kurallarıyla gelir
		if count + wolves > 0:
			waiting.append([group_place(i), count, i, wolves])
	square_count = int(data["square"])
	mother_saved = data["mother"]
	if world.start_act > 1:
		return
	stop = 0
	while stop < int(data["stop"]):
		QuestLog.active.start(quest_id(), STOPS[stop][1])
		QuestLog.active.retitle(quest_id(), STOPS[stop][1])
		QuestLog.active.finish(quest_id())
		stop += 1
	if stop == STOPS.size():
		QuestLog.active.start(CAPTAIN_QUEST, "Yüzbaşı'nın mührünü kır")


func on_second_phase() -> void:
	world.hud.say(PHASE_WORDS)
	var side := PlanetMove.tangent(captain.direction, captain.global_position - world.player.global_position)
	for turn: float in [-0.7, 0.7]: # Yüzbaşı'nın iki yanından, arkasından gelirler
		var guard: PlanetEnemy = world.add_enemy((captain.direction * world.planet.radius + side.rotated(captain.direction, turn) * GUARD_DISTANCE).normalized())
		guards.append(guard)
		guard.angry_until = guard.now() + 8.0 # hemen saldırsınlar
		for mesh: MeshInstance3D in guard.model.find_children("*", "MeshInstance3D", true, false):
			mesh.transparency = 1.0 # birden belirmesinler: saydamlıktan çıkarlar
			mesh.create_tween().tween_property(mesh, "transparency", 0.0, 0.7)


## Oyuncu öldü, dövüş baştan: çağrılan muhafızlar birikmesin
func clear_guards() -> void:
	if not captain_alive():
		return
	for guard in guards:
		if is_instance_valid(guard):
			guard.queue_free()
	guards.clear()


func captain_alive() -> bool:
	return is_instance_valid(captain) and captain.alive


func on_captain_freed(_enemy: Node3D) -> void:
	QuestLog.active.start(CAPTAIN_QUEST, "Yüzbaşı'nın mührünü kır")
	QuestLog.active.finish(CAPTAIN_QUEST)
	world.hud.whisper(SOUL_WORDS, SOUL_TIME)
	await get_tree().create_timer(SOUL_TIME * 0.8).timeout
	world.hud.say(LAST_WORDS)


func quest_id() -> String:
	return "act1-%d" % stop


## Sıradaki durak: "metin  ↗ 380 m". Ok ekrana göre (iki kamera kipinde de): yukarı = ekranın ilerisi
func update_quest() -> void:
	mark_target()
	if stop >= STOPS.size():
		return
	QuestLog.active.start(quest_id(), STOPS[stop][1])
	QuestLog.active.retitle(quest_id(), STOPS[stop][1] + way_to(places[STOPS[stop][0]]))


## Görev satırına eklenen "  ↗ 380 m"
func way_to(place: Vector3) -> String:
	var up: Vector3 = world.player.direction
	var to := PlanetMove.tangent(up, place)
	var right := PlanetMove.tangent(up, world.camera.global_basis.x)
	var ahead := up.cross(right)
	var angle := atan2(to.dot(right), to.dot(ahead))
	var arrow: String = ARROWS[posmod(roundi(angle / (TAU / 8)), 8)]
	return "  %s %d m" % [arrow, roundi(up.distance_to(place) * world.planet.radius / 5.0) * 5]


## Küçük haritadaki hedef: sıradaki durak; duraklar bitince Yüzbaşı (mührü kırılana kadar)
func mark_target() -> void:
	set_target(target, stop < STOPS.size())
	if stop < STOPS.size():
		target.global_position = world.planet.surface_point(places[STOPS[stop][0]])
	if is_instance_valid(captain):
		set_target(captain, stop >= STOPS.size() and captain.alive)


func set_target(node: Node3D, on: bool) -> void:
	if on and not node.is_in_group(TARGET_GROUP):
		node.add_to_group(TARGET_GROUP)
	elif not on and node.is_in_group(TARGET_GROUP):
		node.remove_from_group(TARGET_GROUP)


func place_group(center: Vector3, count: int) -> Array[PlanetEnemy]:
	var group: Array[PlanetEnemy] = []
	var east := PlanetMove.tangent(center, Vector3.UP)
	var north := center.cross(east)
	for i in count:
		var angle := TAU * i / count
		var reach := GROUP_SPREAD if count > 1 else 0.0
		group.append(world.add_enemy((center * world.planet.radius + (east * cos(angle) + north * sin(angle)) * reach).normalized()))
	return group
