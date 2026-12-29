# Act II'nin sonu: Ravensgate Katedrali'nin önünde Altın Engizisyoncu (planet_inquisitor.gd). Şehrin mühürleri kırılınca
# (planet_capital.gd cleared) görev açılır, katedralin kapısı altın parlar; oyuncu yaklaşınca Engizisyoncu kapıdan çıkıp
# meydana yürür, konuşurlar, dövüş başlar. İkinci evrede iki Kutsayan gelir. Mührü kırılınca hiç batmayan güneş söner
# (planet_light.gd freed) ve X, Act III'e (Hafıza Mahzeni) kapı aralayan soruyu sorar. Sözler burada, hepsi değiştirilebilir.
# Boss gizli kurulur ve bu ~0.6 sn sürer (animasyonlar iskeletine uyarlanır): taşlanma başlarken ekran karanlıkken
# (planet_stoning.gd dark); o sahne atlandıysa (start_act) şehir kurulurken.

class_name PlanetInquisition
extends Node3D

signal ended # X sorusunu sordu: Act III (planet_act3.gd)

const BOSS := preload("res://planet/planet_inquisitor.tscn")
const QUEST := "act2-engizisyoncu"
const DOOR_TITLE := "Katedralin kapısına git"
const FIGHT_TITLE := "Altın Engizisyoncu'nun mührünü kır"
# Yerler şehrin ortasından rotaya göre (sağ, ileri) m
const DOOR := Vector2(-14.4, 13.1)
const WAY_OUT := [Vector2(-9.0, 13.0), Vector2(-5.5, 8.0)] # kapının önündeki lambanın çevresinden
const COME_RANGE := 17.0 # kapıya bu kadar kala çıkar (m)
const DOOR_WAIT := 4.0 # şehrin son sözünden sonra (sn)
const PRIEST_DISTANCE := 6.0 # Kutsayanların ona uzaklığı (m)
const PRIEST_HEALTH := 30.0 # sıradan Kutsayan 60: büyülerden kaçarken ikisini de indirmek çok uzun sürüyordu
const NAME := "Engizisyoncu"
const TALK := [
	[NAME, "On bir dua sustu. Her birini duydum… Ağzımda kül tadı kaldı."],
	[PlanetStory.HERO, "Dua etmiyorlardı. Ağızları açık kalmıştı."],
	[NAME, "Bu şehirde kimse ağlamıyor artık. Çocuklar bile. Sen buna ne diyorsun, mühür kıran?"],
	[PlanetStory.HERO, "Mezarlık."],
	[NAME, "Gözlerimi kendi ellerimle mühürledim; ışığı görmek için göz gerekmez. Diz çök. Senin de acın dinsin."],
	[PlanetStory.HERO, "Acım bana lazım. İsimleri onunla hatırlıyorum."],
]
const PHASE_WORDS := "Engizisyoncu: «Rahiplerim! Zincirleri bana bağlayın!»"
const SAVED_WORDS := "Yine o zincirler. Önce rahipler."
const SOUL_WORDS := "Karanlık… Unutmuşum. Ne güzelmiş."
const SOUL_TIME := 5.0
const SUNSET := 9.0 # sn
const SUNSET_WORDS := "Güneş batıyor. Bu şehir geceyi unutmuştu."
const X_WORDS := "X: «Işığımı söndürdün, kardeşim. Peki neden yaktığımı… hiç merak ettin mi?»"

var world: Node3D
var story: PlanetStory
var spot: Callable # planet_capital.gd spot
var boss: PlanetInquisitor
var priests: Array[PlanetEnemy] = []
var running := false
var skipped := false
var warned := false
var potion_given := false # bu denemede
var door := Node3D.new()
var door_light := OmniLight3D.new()


func _ready() -> void:
	door.name = "Kapi"
	add_child(door)
	door_light.light_color = PlanetBoss.GOLD
	door_light.light_energy = 0.0
	door_light.omni_range = 11.0
	door.add_child(door_light)


## Şehir kurulurken: gizli, kimse görmez ve vuramaz
func prepare() -> void:
	if boss or skipped:
		return
	var at: Vector3 = spot.call(DOOR)
	door.global_position = world.planet.surface_point(at)
	door_light.global_position = door.global_position + at * 2.2
	boss = world.add_enemy(at, BOSS)
	boss.player = world.player
	boss.remove_from_group("dusman")
	boss.visible = false
	boss.process_mode = Node.PROCESS_MODE_DISABLED
	boss.second_phase.connect(on_second_phase)
	boss.seal_broken.connect(on_freed)
	world.player.respawned.connect(on_respawned)


## Dövüş bitmiş gibi (planet_world.gd start_act = 5)
func skip() -> void:
	skipped = true
	world.light.freed = 1.0
	QuestLog.active.start(QUEST, FIGHT_TITLE)
	QuestLog.active.finish(QUEST)


func begin() -> void:
	await get_tree().create_timer(DOOR_WAIT).timeout
	running = true
	QuestLog.active.start(QUEST, DOOR_TITLE)
	door_light.create_tween().tween_property(door_light, "light_energy", 4.0, 2.0)


func _physics_process(_delta: float) -> void:
	if not running or not boss_alive():
		return
	boss.golem_won = world.has_golem
	var player: PlanetPlayer = world.player
	if not boss.visible:
		story.set_target(door, true)
		QuestLog.active.retitle(QUEST, DOOR_TITLE + story.way_to(door.global_position.normalized()))
		if player.alive and door.global_position.distance_to(player.global_position) < COME_RANGE:
			come_out()
	elif not boss.fighting and boss.is_out() and not story.talking and player.alive and not player.is_busy() \
			and boss.global_position.distance_to(player.global_position) < PlanetStory.TALK_RANGE:
		meet()


func come_out() -> void:
	story.set_target(door, false)
	story.set_target(boss, true)
	QuestLog.active.retitle(QUEST, FIGHT_TITLE)
	boss.visible = true
	boss.process_mode = Node.PROCESS_MODE_INHERIT
	boss.add_to_group("dusman")
	var stops: Array[Vector3] = []
	for corner: Vector2 in WAY_OUT:
		stops.append(spot.call(corner))
	boss.come_out(spot.call(DOOR), stops)
	var tween := door_light.create_tween()
	tween.tween_property(door_light, "light_energy", 9.0, 0.6)
	tween.tween_property(door_light, "light_energy", 0.0, 4.0)


func meet() -> void:
	world.player.spawn_direction = world.player.direction # ölünce meydanda kalkar
	await story.converse(boss, TALK)
	boss.begin()


func on_second_phase() -> void:
	world.hud.say(PHASE_WORDS)
	var away := PlanetMove.tangent(boss.direction, boss.global_position - world.player.global_position)
	for turn: float in [-1.2, 1.2]: # iki yanına
		var at: Vector3 = (boss.direction * world.planet.radius + away.rotated(boss.direction, turn) * PRIEST_DISTANCE).normalized()
		var priest: PlanetBlesser = world.add_enemy(at, PlanetActTwo.BLESSER)
		priest.style["health"] = PRIEST_HEALTH
		priest.health = PRIEST_HEALTH
		priest.saved.connect(on_saved)
		priest.buried.connect(func(_flat: Vector3) -> void: on_priest_buried(priest))
		priests.append(priest)
		for mesh: MeshInstance3D in priest.model.find_children("*", "MeshInstance3D", true, false):
			mesh.transparency = 1.0 # birden belirmesinler
			mesh.create_tween().tween_property(mesh, "transparency", 0.0, 0.7)


## İlk rahipten hep can iksiri düşer: dövüşün ikinci yarısına nefes
func on_priest_buried(priest: PlanetEnemy) -> void:
	if boss_alive() and not potion_given:
		potion_given = true
		world.drop_potion(priest.direction)


func on_saved(_enemy: PlanetEnemy) -> void:
	if not warned:
		warned = true
		world.hud.say(SAVED_WORDS)


## Oyuncu öldü, dövüş baştan: çağrılan rahipler birikmesin
func on_respawned() -> void:
	if not boss_alive():
		return
	for priest in priests:
		if is_instance_valid(priest):
			priest.queue_free()
	priests.clear()
	potion_given = false


func boss_alive() -> bool:
	return is_instance_valid(boss) and boss.alive


func on_freed(_enemy: Node3D) -> void:
	story.set_target(boss, false)
	QuestLog.active.finish(QUEST)
	world.player.spawn_direction = world.player.direction
	world.hud.whisper(SOUL_WORDS, SOUL_TIME)
	create_tween().tween_property(world.light, "freed", 1.0, SUNSET).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(0.8).timeout
	for priest in priests: # halkanın dışında kalan rahipler de çözülür
		if is_instance_valid(priest) and priest.alive:
			priest.hit(priest.global_position + priest.facing, 9999.0)
	await get_tree().create_timer(SOUL_TIME - 0.4).timeout
	world.hud.say(SUNSET_WORDS)
	await get_tree().create_timer(SUNSET - SOUL_TIME + 2.0).timeout
	world.hud.say(X_WORDS)
	ended.emit()
