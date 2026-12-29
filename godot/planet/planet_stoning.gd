# Taşlanma (Hikaye.md, Act II'nin ikonik sahnesi): Nettlecombe'un son mührü de kırılınca kasabanın sağ kalanları sokağa çıkar
# ve onları kurtaran Ruh Kıran'ı taşlar. Oyuncu kuzey sokağından (STREET) kendisi yürür: kılıcı yok, başı eğik, yavaş; vuramaz,
# büyü yapamaz, iskelet kaldıramaz (player.bowed). İskeletler ve golem meydanda bekler. Taş yürütmez, öldürmez: can FLOOR'un
# altına inmez. Kasabadan çıkınca (sokağın sonu) sahne biter, her şey geri gelir.
# planet_act2.gd son mühürden sonra başlatır (begin); sözler bu dosyanın başında.

class_name PlanetStoning
extends Node3D

signal finished
## Ekran bütünüyle karanlık: ağır kurulumlar şimdi (Altın Engizisyoncu ~0.6 sn; planet_inquisition.gd)
signal dark

const QUEST := "act2-taslanma"
const TITLE := "Kasabadan çık"
const STAY_LINE := "Siz burada kalın. Onları korkutuyorsunuz."
const LAST_LINE := "Haklılar. Artık ölecekler… ama kendileri olarak."
## Sokağın köşeleri, meydandan kuzey çıkışına (kasabanın ortasından rotaya göre sağ, ileri; m)
const STREET := [Vector2(-5, 4), Vector2(-8, 11), Vector2(-12.5, 22), Vector2(-16.5, 38), Vector2(-21, 54)]
## Kasabalılar: [tür, yolun neresinde (0..1), yan (-1 sol, 1 sağ), yoldan uzaklık (m)]
const CROWD := [
	["kadin", 0.17, 1.0, 3.4], ["erkek", 0.22, -1.0, 3.6], ["yasli", 0.30, 1.0, 3.2], ["erkek", 0.33, 1.0, 4.4],
	["kadin", 0.38, -1.0, 3.3], ["yasli", 0.45, -1.0, 3.8], ["erkek", 0.50, 1.0, 3.3], ["kadin", 0.55, 1.0, 4.2],
	["erkek", 0.61, -1.0, 3.4], ["kadin", 0.66, -1.0, 4.4], ["yasli", 0.71, 1.0, 3.5], ["erkek", 0.79, -1.0, 3.6],
]
const BACK := 3.5 # sokağa çıkmadan önce bu kadar geride dururlar (m)
const STEP_OUT := 20.0 # Ruh Kıran bu kadar yaklaşınca kenara yürürler (m)
## Sözler: [yolun neresinde (0..1), kim, söz]
const WORDS := [
	[0.08, "kadin", "Kadın: «Çocuklarımızın hastalanmayacağı o kutlu ışığı bizden çaldın!»"],
	[0.26, "erkek", "Kasabalı: «Ellerim yine titriyor. Bunu sen yaptın!»"],
	[0.42, "yasli", "Yaşlı adam: «Bize ölümsüzlüğü çok gördün. Bizi yeniden ölüme mahkûm ettin!»"],
	[0.58, "kadin", "Kadın: «Kızım yine ateşlendi. Duyuyor musun? Yine!»"],
	[0.74, "erkek", "Kasabalı: «Git buradan, canavar!»"],
]
const THROW_RANGE := 13.0 # m
const THROW_GAP := Vector2(0.55, 1.2) # iki taş arası (sn)
const MISS := 0.3 # ıskalama olasılığı
const DAMAGE := 2.0
const FLOOR := 40.0 # can bunun altına inmez
const DONE_AT := 0.97

var world: Node3D
var story: PlanetStory
var spot: Callable # kasabada bir nokta: (sağ, ileri) → yön
var running := false
var people: Array[PlanetTownsfolk] = []
var corners := PackedVector3Array()
var lengths: Array[float] = [] # köşelere kadar yol (m)
var exit := Node3D.new()
var next_throw := 2.5
var said := 0
var hits := 0


func begin() -> void:
	running = true
	var player: PlanetPlayer = world.player
	await world.hud.fade(1.0, 0.8)
	dark.emit()
	corners.clear()
	lengths.clear()
	for corner: Vector2 in STREET:
		var at: Vector3 = spot.call(corner)
		lengths.append(0.0 if corners.is_empty() else lengths.back() + corners[-1].distance_to(at) * world.planet.radius)
		corners.append(at)
	clear_ground()
	for entry: Array in CROWD:
		people.append(add_person(entry))
	player.place(world.free_spot(corners[0]))
	player.facing = PlanetMove.tangent(player.direction, corners[1])
	player.apply_transform()
	player.set_bowed(true)
	leave_minions()
	world.camera.ahead = player.facing
	world.camera.north = player.facing.rotated(player.direction, -PI / 4) # izometrikte sokak ekranın yukarısına uzansın: evler örtmesin
	world.camera.snap()
	exit.name = "Cikis"
	add_child(exit)
	exit.global_position = world.planet.surface_point(corners[-1])
	story.set_target(exit, true)
	QuestLog.active.start(QUEST, TITLE)
	world.hud.get_node("Beceriler").visible = false
	await get_tree().create_timer(0.3).timeout
	world.hud.fade(0.0, 1.2)
	if not get_tree().get_nodes_in_group("iskelet").is_empty():
		world.hud.say(STAY_LINE)


## Sokaktaki cesetler kalkar: üstlerinden yürünmesin
func clear_ground() -> void:
	for corpse: Node3D in get_tree().get_nodes_in_group("ceset"):
		if corpse.global_position.distance_to(world.player.global_position) < 90.0:
			corpse.get_parent().queue_free()


func add_person(entry: Array) -> PlanetTownsfolk:
	var person: PlanetTownsfolk = preload("res://planet/planet_townsfolk.tscn").instantiate()
	person.kind = entry[0]
	person.tone = people.size()
	person.scale = Vector3.ONE
	person.planet = world.planet
	var at := at_way(entry[1])
	var side := way_ahead(entry[1]).cross(at) * float(entry[2])
	var home: Vector3 = (at * world.planet.radius + side * (float(entry[3]) + BACK)).normalized()
	person.set_meta("yer", world.free_spot((at * world.planet.radius + side * float(entry[3])).normalized()))
	person.place(world.free_spot(home), at * world.planet.radius)
	add_child(person)
	return person


## Yolun t'sindeki (0..1) nokta
func at_way(t: float) -> Vector3:
	var s: float = t * lengths.back()
	for i in range(1, corners.size()):
		if s <= lengths[i] or i == corners.size() - 1:
			return corners[i - 1].slerp(corners[i], clampf((s - lengths[i - 1]) / (lengths[i] - lengths[i - 1]), 0.0, 1.0))
	return corners[-1]


func way_ahead(t: float) -> Vector3:
	return PlanetMove.tangent(at_way(t), at_way(minf(t + 0.02, 1.0)) - at_way(maxf(t - 0.02, 0.0)))


## Oyuncu yolun neresinde (0..1): en yakın nokta
func progress() -> float:
	var here: Vector3 = world.player.direction
	var best := 0.0
	var nearest := INF
	for i in 101:
		var d := here.distance_to(at_way(i / 100.0))
		if d < nearest:
			nearest = d
			best = i / 100.0
	return best


## İskeletler ve golem oldukları yerde bekler
func leave_minions() -> void:
	for minion: PlanetMinion in get_tree().get_nodes_in_group("iskelet"):
		minion.set_physics_process(false)
		minion.play("hareket/idle")
		minion.animation_player.speed_scale = 1.0


func _physics_process(delta: float) -> void:
	if not running or people.is_empty():
		return
	var player: PlanetPlayer = world.player
	var way := progress()
	for person in people:
		if person.has_meta("yer") and person.global_position.distance_to(player.global_position) < STEP_OUT:
			person.step_out(person.get_meta("yer"))
			person.remove_meta("yer")
	if said < WORDS.size() and way >= WORDS[said][0]:
		speak(WORDS[said])
		said += 1
	next_throw -= delta
	if next_throw <= 0.0:
		next_throw = randf_range(THROW_GAP.x, THROW_GAP.y)
		throw_one()
	if way >= DONE_AT:
		finish()


## Sözü o türden en yakındaki söyler: söylerken taş da atar
func speak(word: Array) -> void:
	world.hud.say(word[2])
	var best: PlanetTownsfolk = null
	for person in people:
		if person.kind == word[1] and (best == null or distance(person) < distance(best)):
			best = person
	if best and distance(best) < THROW_RANGE:
		throw_from(best)


func distance(person: PlanetTownsfolk) -> float:
	return person.global_position.distance_to(world.player.global_position)


func throw_one() -> void:
	var ready := people.filter(func(p: PlanetTownsfolk) -> bool: return p.spot == Vector3.ZERO and p.throwing.is_empty() and not p.has_meta("yer") and distance(p) < THROW_RANGE)
	if not ready.is_empty():
		throw_from(ready.pick_random())


func throw_from(person: PlanetTownsfolk) -> void:
	person.throw_at(func() -> void:
		var player: PlanetPlayer = world.player
		var from := person.hand()
		# Yürüyen hedefin önüne at
		var lead: float = from.distance_to(player.global_position) / PlanetStone.SPEED
		var aim: Vector3 = player.global_position + player.direction * randf_range(1.0, 1.5)
		if player.walking:
			aim += player.facing * player.move_speed * lead
		var target: Node3D = player
		if randf() < MISS: # ıskalar: yanından geçip arkasına düşer
			target = null
			var past := PlanetMove.tangent(player.direction, aim - from)
			aim = world.planet.surface_point((aim + past * randf_range(0.6, 2.5) + past.cross(player.direction) * [-1.0, 1.0].pick_random() * randf_range(0.8, 1.5)).normalized())
		PlanetStone.throw(world, from, aim, target).struck.connect(on_struck))


func on_struck(_from: Vector3) -> void:
	hits += 1
	var player: PlanetPlayer = world.player
	player.bow.flinch()
	PlanetCamera.shake(0.3)
	if player.health - DAMAGE >= FLOOR:
		player.take_damage(DAMAGE)


func finish() -> void:
	running = false
	var player: PlanetPlayer = world.player
	QuestLog.active.finish(QUEST)
	story.set_target(exit, false)
	world.hud.say(LAST_LINE)
	player.set_bowed(false)
	player.spawn_direction = player.direction
	world.hud.get_node("Beceriler").visible = true
	for minion: PlanetMinion in get_tree().get_nodes_in_group("iskelet"):
		minion.set_physics_process(true)
	for person in people: # arkalarını dönerler
		person.home_facing = PlanetMove.tangent(person.direction, person.global_position - player.global_position)
		person.watches = false
	finished.emit()
