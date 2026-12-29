# Başkent Ravensgate (Act II, 4. adım): taşlanmadan sonra Ruh Kıran altın başkente yürür. Yolda ve ana caddede X'in altın
# heykelleri (planet_statue.gd: başlarını ona çevirirler), caddede ve meydanda devriyeler: iki bekçi kolu ve bir ayin alayı
# (yürüyen Kutsayan + çevresindekiler). Hepsinin mührü kırılınca (cleared) katedralin kapısı kalır: Altın Engizisyoncu
# (planet_inquisition.gd). planet_act2.gd taşlanma bitince begin() çağırır.
# Yerler şehrin ortasından, Nettlecombe'dan gelen rotaya göre (sağ, ileri) m; ana cadde (14, -100) → (4, -28) → meydan.

class_name PlanetCapital
extends Node3D

signal cleared

const FROM := "Nettlecombe"
const CITY := "Ravensgate"
const QUEST := "act2-baskent"
const TITLE := "Başkent Ravensgate'e git"
const START_WAIT := 6.0 # taşlanmanın son sözünden sonra (sn)
const START_LINE := "Işık şuradan geliyor… Ravensgate. X'in en çok sevdiği şehir."
const ARRIVED := 122.0 # şehrin ortasına bu kadar kala varmış sayılır: caddenin başı (m)
const ARRIVAL_LINE := "Sokaklar süpürülmüş, lambalar yanıyor… ve tek bir çocuk sesi yok."
const SEAL_QUEST := "act2-baskent-muhurler"
const SEAL_TITLE := "Ravensgate'teki mühürleri kır"
const PLACE_RANGE := 215.0 # düşmanlar ve heykeller şehre bu kadar kala konur (m)
## Heykeller: [sağ, ileri, boy (m)]; caddedekiler karşılıklı, büyüğü meydanda. Hepsi rotadan gelene bakar
const STATUES := [[18.6, -92.0, 3.4], [7.6, -92.0, 3.4], [15.8, -70.0, 3.4], [4.6, -70.0, 3.4], [9.4, -26.0, 3.4], [-0.8, -26.0, 3.4], [3.0, 13.0, 7.0]]
const HERALD := Vector2(20, -160) # ilk heykel: şehre inen yamacın dibinde, yolun sağında tek başına
const HERALD_RANGE := 11.0
const HERALD_LINE := "Kendi heykelini dikmiş. Yüz onun yüzü… Bir dakika. Başı az önce bana dönük değildi."
const GIANT_RANGE := 24.0
const GIANT_LINE := "X: «Kardeşim. Bak… burada kimse ağlamıyor.»"
## Bekçi kolları: [kaç kişi, yürüdükleri noktalar (gidip dönerler)]
const PATROLS := [[3, [Vector2(12, -100), Vector2(8.5, -66)]], [3, [Vector2(5, -33), Vector2(5.5, -14.5)]]]
## Ayin alayı: Kutsayan + FLOCK kişi, meydanı enine geçer
const PROCESSION := [Vector2(-23, -4.5), Vector2(11, -4.5)]
const FLOCK := 4
const FLOCK_REACH := 2.2 # alaydakilerin Kutsayan'a uzaklığı (m)
const FILE_GAP := 1.9 # koldaki iki kişinin arası (m)
const DONE_WAIT := 3.0
const DONE_LINE := "Şehir sustu. Ama katedralin kapısının altından hâlâ altın ışık sızıyor… İçeride biri dua ediyor."

var world: Node3D
var story: PlanetStory
var running := false
var placed := false
var city := Node3D.new()
var statues: Array[PlanetStatue] = []
var herald: PlanetStatue
var enemies: Array[PlanetEnemy] = []
var broken := 0
var arrived := false
var greeted := false # X konuştu mu
var inquisition := PlanetInquisition.new()


func _ready() -> void:
	city.name = "Sehir"
	add_child(city)
	city.global_position = world.planet.surface_point(story.places[CITY])
	inquisition.name = "Engizisyon"
	inquisition.world = world
	inquisition.story = story
	inquisition.spot = spot
	add_child(inquisition)
	cleared.connect(inquisition.begin)


func begin() -> void:
	if running:
		return
	running = true
	herald = add_statue(spot(HERALD), spot(HERALD + Vector2(-10, -40)), 3.4)
	await get_tree().create_timer(START_WAIT).timeout
	QuestLog.active.start(QUEST, TITLE)
	world.hud.say(START_LINE)


## Şehir temizlenmiş gibi: meydandan, Engizisyoncu'nun önünden başla (planet_world.gd start_act = 4; 5 ise o da yenilmiş)
func skip_city(boss_too := false) -> void:
	if boss_too:
		inquisition.skip()
	running = true
	placed = true
	arrived = true
	greeted = true
	herald = add_statue(spot(HERALD), spot(HERALD + Vector2(-10, -40)), 3.4)
	herald.set_meta("soylendi", true)
	fill_city(false)
	for quest: Array in [[QUEST, TITLE], [SEAL_QUEST, SEAL_TITLE]]:
		QuestLog.active.start(quest[0], quest[1])
		QuestLog.active.finish(quest[0])
	if boss_too:
		inquisition.ended.emit()
	else:
		cleared.emit()


func spot(offset: Vector2) -> Vector3:
	return story.route_spot(FROM, CITY, 1.0, offset)


func add_statue(at: Vector3, toward: Vector3, height: float) -> PlanetStatue:
	var statue := PlanetStatue.new()
	statue.planet = world.planet
	statue.player = world.player
	statue.figure_height = height
	statue.place(at, toward - at)
	add_child(statue)
	statues.append(statue)
	world.objects.add_block(statue.block())
	return statue


func _physics_process(_delta: float) -> void:
	if not running:
		return
	var player: PlanetPlayer = world.player
	var left: float = player.direction.distance_to(story.places[CITY]) * world.planet.radius
	if not placed and left < PLACE_RANGE:
		placed = true
		fill_city()
	var walking := QuestLog.active.is_open(QUEST)
	story.set_target(city, walking)
	if walking:
		QuestLog.active.retitle(QUEST, TITLE + story.way_to(story.places[CITY]))
		if left < ARRIVED:
			arrive()
	if not herald.has_meta("soylendi") and near(herald, HERALD_RANGE):
		herald.set_meta("soylendi", true)
		world.hud.say(HERALD_LINE)
	if placed and not greeted and near(statues.back(), GIANT_RANGE):
		greeted = true
		world.hud.say(GIANT_LINE)


func near(node: Node3D, reach: float) -> bool:
	return node.global_position.distance_to(world.player.global_position) < reach


func arrive() -> void:
	arrived = true
	QuestLog.active.retitle(QUEST, TITLE)
	QuestLog.active.finish(QUEST)
	story.set_target(city, false)
	world.player.spawn_direction = world.player.direction
	world.hud.say(ARRIVAL_LINE)
	world.camera.face_ahead(story.places[CITY] - world.player.direction)
	QuestLog.active.start(SEAL_QUEST, SEAL_TITLE, seal_count())
	for i in broken: # görev açılmadan uzaktan kırılanlar
		QuestLog.active.advance(SEAL_QUEST)


func seal_count() -> int:
	var count := 1 + FLOCK
	for entry: Array in PATROLS:
		count += entry[0]
	return count


func fill_city(guarded := true) -> void:
	inquisition.prepare()
	for entry: Array in STATUES:
		var at := spot(Vector2(entry[0], entry[1]))
		add_statue(at, spot(Vector2(entry[0], entry[1] - 40.0)), entry[2])
	if not guarded:
		return
	for entry: Array in PATROLS:
		var line: Array[PlanetEnemy] = []
		for i: int in entry[0]:
			# Üçgen kol: biri önde, ikisi arkasında yanlarda
			line.append(add_walker(world.ENEMY_SCENE, entry[1], Vector2([0.0, -1.0, 1.0][i % 3] * 1.3, -FILE_GAP if i > 0 else 0.0)))
	var priest := add_walker(PlanetActTwo.BLESSER, PROCESSION, Vector2.ZERO)
	priest.name = "Kutsayan"
	for i in FLOCK:
		var around := Vector2.from_angle(TAU * (i + 0.5) / FLOCK) * FLOCK_REACH
		add_walker(world.ENEMY_SCENE, PROCESSION, around)


## Noktalar arasında gidip gelen düşman; offset: koldaki yeri (sağ, ileri; m)
func add_walker(scene: PackedScene, corners: Array, offset: Vector2) -> PlanetEnemy:
	var way := PackedVector3Array()
	for corner: Vector2 in corners:
		way.append(spot(corner + offset))
	for i in range(corners.size() - 2, 0, -1): # dönüş
		way.append(way[i])
	var enemy: PlanetEnemy = world.add_enemy(way[0], scene, func(walker: PlanetEnemy) -> void: walker.patrol = way)
	enemy.seal_broken.connect(on_seal_broken)
	enemies.append(enemy)
	return enemy


func on_seal_broken(_enemy: Node3D) -> void:
	broken += 1
	QuestLog.active.advance(SEAL_QUEST)
	if broken < seal_count():
		return
	if not arrived:
		arrive()
	world.player.spawn_direction = world.player.direction
	await get_tree().create_timer(DONE_WAIT).timeout
	world.hud.say(DONE_LINE)
	cleared.emit()
