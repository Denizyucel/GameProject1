# Act IV: Altın Kule (Hikaye.md). 1. adım: Sis Kulübesi'nden kuleye yürüyüş. Kule yükselince (planet_tower.gd revealed) görev
# açılır; yolda ve dış kapının önünde kuleye çağrılmış ölümsüzler var (GROUPS), yaklaştıkça hava altına döner (planet_light.gd
# tower). Dış kapı açık, avlu boş; kulenin kapısını üç mühür tutuyor. Kapıya varınca X konuşur. O sözlerden sonra
# büyük savaş başlar (planet_battle.gd). Yerler avlunun ortasından (x, z) m (PlanetTower.spot). planet_world.gd "Perde4" diye ekler.

class_name PlanetActFour
extends Node3D

signal at_the_door

const QUEST := "act4-kule"
const TITLE := "Altın Kule'ye yürü"
const START_WAIT := 6.0 # başlıktan sonra (sn)
const PLACE_RANGE := 150.0
## [kaç kişi, yürüdükleri noktalar]: önce yolda kuleye yürüyen kol, sonra dış kapının iki yanındaki nöbetçiler
const GROUPS := [
	[3, [Vector2(11, 108), Vector2(2, 88), Vector2(1, 68)]],
	[2, [Vector2(-7, 47), Vector2(-4, 58)]],
	[2, [Vector2(7, 47), Vector2(4, 58)]],
]
const FILE_GAP := 1.9
const MARCH_RANGE := 34.0
const MARCH_LINE := "Dönüp bakmıyorlar bile. Hepsi kuleye yürüyor… çağrılmış gibi."
const GATE_RANGE := 10.0 # dış kapıya (m)
const GATE_LINE := "Dış kapı ardına kadar açık. Sözünü tutmuş."
const DOOR_QUEST := "act4-kapi"
const DOOR_TITLE := "Avluyu geç, kulenin kapısına var"
const DOOR_RANGE := 9.0
const DOOR_TALK := [ # [bekleme (sn), söz]
	[0.0, "Kapı kapalı. Üç mühür tutuyor onu… Üçü de nefes alıyor gibi."],
	[5.0, "X: «Kapıyı açık bıraktım, Beth. Ama önce onların arasından geçmen gerekecek.»"],
	[5.5, "Öyleyse ben de yalnız gelmeyeceğim."],
]

var world: Node3D # planet_world.gd
var story: PlanetStory
var tower: PlanetTower
var target := Node3D.new()
var enemies: Array[PlanetEnemy] = []
var running := false
var marched := false
var battle: PlanetBattle
var ascent: PlanetClimb
var summit: PlanetSummit
var seal: PlanetBrokenSeal
var epilogue: PlanetEpilogue


func _ready() -> void:
	target.name = "Hedef"
	add_child(target)
	battle = PlanetBattle.new()
	battle.name = "Savas"
	battle.world = world
	battle.story = story
	add_child(battle)
	at_the_door.connect(battle.begin)
	ascent = PlanetClimb.new()
	ascent.name = "Tirmanis"
	ascent.world = world
	ascent.story = story
	add_child(ascent)
	battle.door_opened.connect(ascent.begin)
	summit = PlanetSummit.new()
	summit.name = "Zirve"
	summit.world = world
	summit.story = story
	summit.ascent = ascent
	add_child(summit)
	ascent.at_the_top.connect(summit.begin)
	seal = PlanetBrokenSeal.new()
	seal.name = "Veda"
	seal.world = world
	seal.story = story
	seal.summit = summit
	add_child(seal)
	summit.cracked.connect(seal.begin)
	epilogue = PlanetEpilogue.new()
	epilogue.name = "Epilog"
	epilogue.world = world
	epilogue.story = story
	epilogue.act = self
	add_child(epilogue)
	seal.farewell.connect(epilogue.begin)


func begin(risen: PlanetTower) -> void:
	tower = risen
	battle.tower = tower
	ascent.tower = tower
	summit.tower = tower
	await get_tree().create_timer(START_WAIT).timeout
	running = true
	target.global_position = tower.on_floor(Vector2(tower.details["gate"][0], tower.details["gate"][1]))
	QuestLog.active.start(QUEST, TITLE)


func _physics_process(_delta: float) -> void:
	if not running:
		return
	var player: PlanetPlayer = world.player
	var left := far_from(tower.gate())
	if enemies.is_empty() and left < PLACE_RANGE:
		place_groups()
	if not marched and not enemies.is_empty() and is_instance_valid(enemies[0]) and enemies[0].alive and far_from(enemies[0].direction) < MARCH_RANGE:
		marched = true
		world.hud.say(MARCH_LINE)
	var walking := QuestLog.active.is_open(QUEST)
	var crossing := QuestLog.active.is_open(DOOR_QUEST)
	if walking or crossing or not battle.running:
		story.set_target(target, walking or crossing)
	if walking:
		QuestLog.active.retitle(QUEST, TITLE + story.way_to(tower.gate()))
		if left < GATE_RANGE and player.alive:
			reach_gate()
	elif crossing and player.alive and not player.is_busy() and far_from(tower.spot(Vector2(0, tower.details["front"]))) < DOOR_RANGE:
		reach_door()


func far_from(at: Vector3) -> float:
	return world.player.direction.distance_to(at) * world.planet.radius


func place_groups() -> void:
	for group: Array in GROUPS:
		for i: int in group[0]:
			var offset := Vector2([0.0, -1.3, 1.3][i % 3], FILE_GAP if i > 0 else 0.0)
			var way := PackedVector3Array()
			for corner: Vector2 in group[1]:
				way.append(tower.spot(corner + offset))
			for q in range(way.size() - 2, 0, -1): # dönüş
				way.append(way[q])
			enemies.append(world.add_enemy(way[0], world.ENEMY_SCENE, func(walker: PlanetEnemy) -> void: walker.patrol = way))


func reach_gate() -> void:
	QuestLog.active.retitle(QUEST, TITLE)
	QuestLog.active.finish(QUEST)
	world.player.spawn_direction = tower.spot(Vector2(0, 44))
	world.hud.say(GATE_LINE)
	battle.prepare()
	world.camera.face_ahead(-tower.place.basis.z) # izometrikte avlu ve kule ekranın yukarısında kalsın
	target.global_position = tower.on_floor(Vector2(0, tower.details["front"]))
	QuestLog.active.start(DOOR_QUEST, DOOR_TITLE)


func reach_door() -> void:
	QuestLog.active.finish(DOOR_QUEST)
	world.player.spawn_direction = world.player.direction
	for line: Array in DOOR_TALK:
		await get_tree().create_timer(line[0]).timeout
		world.hud.say(line[1])
	at_the_door.emit()


## Act III bitmiş, kule ayakta: Sis Kulübesi'nin kumsalından başla (planet_world.gd start_act = 8)
func skip_to_start(act_three: PlanetActThree) -> void:
	act_three.skip_to_end()
	tower = act_three.tower
	tower.stand_up()
	var house: Vector3 = story.places[PlanetTower.FROM]
	var way := PlanetMove.tangent(house, tower.place.origin.normalized() - house).rotated(house, PlanetTower.STAND_TURN)
	world.stand((house * world.planet.radius + way * PlanetTower.STAND).normalized(), tower.place.origin)
	world.camera.face_now(world.player.facing)
	begin(tower)


## Ayna Tayfı yenilmiş, mahzenden henüz çıkılmamış (kayıttan): kumsalda, kulenin yükselişinden sürer
func skip_to_rise(act_three: PlanetActThree) -> void:
	act_three.skip_to_end()
	var house: Vector3 = story.places[PlanetTower.FROM]
	world.stand(house, act_three.tower.place.origin)
	await get_tree().create_timer(0.5).timeout
	await act_three.tower.reveal()
	begin(act_three.tower)


## Yürüyüş bitmiş, kulenin kapısının önünde: büyük savaş hemen başlar (planet_world.gd start_act = 9)
func skip_to_battle(act_three: PlanetActThree) -> void:
	act_three.skip_to_end()
	tower = act_three.tower
	tower.stand_up()
	battle.tower = tower
	ascent.tower = tower
	summit.tower = tower
	for quest: Array in [[QUEST, TITLE], [DOOR_QUEST, DOOR_TITLE]]:
		QuestLog.active.start(quest[0], quest[1])
		QuestLog.active.finish(quest[0])
	world.stand(tower.spot(Vector2(0, -19)), tower.place.basis.z)
	world.camera.face_now(-tower.place.basis.z if not world.camera.third_person else world.player.facing)
	battle.begin.call_deferred()


## Büyük savaş bitmiş, kapı açık (planet_world.gd start_act = 10)
func skip_to_climb(act_three: PlanetActThree) -> void:
	act_three.skip_to_end()
	tower = act_three.tower
	tower.stand_up()
	battle.tower = tower
	ascent.tower = tower
	summit.tower = tower
	for quest: Array in [[QUEST, TITLE], [DOOR_QUEST, DOOR_TITLE], [PlanetBattle.QUEST, PlanetBattle.TITLE]]:
		QuestLog.active.start(quest[0], quest[1])
		QuestLog.active.finish(quest[0])
	ascent.skip_to_door()


## Tırmanış da bitmiş, zirvede (planet_world.gd start_act = 11)
func skip_to_summit(act_three: PlanetActThree) -> void:
	skip_to_climb(act_three)
	ascent.open = false
	ascent.over = true
	story.set_target(ascent.target, false)
	for quest: Array in [[PlanetClimb.QUEST, PlanetClimb.TITLE], [PlanetClimb.UP_QUEST, PlanetClimb.UP_TITLE]]:
		QuestLog.active.start(quest[0], quest[1])
		QuestLog.active.finish(quest[0])
	summit.skip_to_summit()


## Işık Tiranı da yenilmiş: ikinci evrenin başı (planet_world.gd start_act = 12)
func skip_to_seal(act_three: PlanetActThree) -> void:
	skip_to_summit(act_three)
	seal.skip_to_seal()


## Veda da bitmiş: epilog (planet_world.gd start_act = 13)
func skip_to_epilogue(act_three: PlanetActThree) -> void:
	world.hud.blackout.color.a = 1.0
	skip_to_summit(act_three)
	summit.over = true
	story.set_target(summit.target, false)
	QuestLog.active.finish(PlanetSummit.QUEST)
	seal.show_interface(false)
	epilogue.begin.call_deferred()
