# Altın kurt: düşmanların yanında gezen sürü (kullanıcı istedi: her düşmana 3 kurt, grupta en çok 6; planet_story.gd WOLVES_EACH, WOLVES_MOST). Zayıftır (iki hafif ya
# da bir ağır kılıç darbesi), ama hızlıdır ve çevreden saldırır. Dövüş tarzı planet_enemy.gd'dekinden farklı olduğu için sırasını kendi yürütür:
#   sezer (SMELL) → dişlerini gösterir (hirla) → koşup rakibin çevresinde halkaya dizilir (sar) → sırası gelince siner, gözü parlar, üstüne atılır
#   (atil; yakındaysa kısa ısırık: isir) → geri çekilir (cekil) → yeniden döner. Vurulunca savrulur (irkil), başladığı atılışı yarıda kalır.
# Aynı anda en çok MOST_LEAPING kurt atılır; bir atılışla sonrakinin arasında LEAP_GAP vardır (sürünün ortak bilgisi: Pack). Atılmadan önceki parıltı
# F ile karşılanır, Boşluk'la kaçılır. Mührü kırılınca küçük bir altın kırılma; ceset ve iskelet yok.
# Model: Meshy kurdu, `node tools/planet/wolf.mjs` (hareketleri de içinde). Kullanımı: PlanetWolf.place_pack(world, yer, sayı, sahipleri)

class_name PlanetWolf
extends PlanetEnemy

const FILE := "res://assets/enemies/kurt.glb"
const SCENE_FILE := "res://planet/planet_wolf.tscn"
const STYLE := {"name": "Altın Kurt", "health": 15.0, "damage": 4.0, "size": 1.0, "chase": "run", "chase_speed": 5.4,
	"attack_speed": 1.0, "cooldown": 2.6, "taunts": false}
const SIZES := [0.92, 1.08]
const PACE := {"walk": 1.0, "run": 5.85} # hareketin doğal hızı, boy 1 iken (m/sn; wolf.mjs yazar)
const LOOPS := ["idle", "walk", "run", "hirla"]
const GLOW := 1.7 # gözleri ve altının içten ışıması (dokusu wolf.mjs'de)

# Sezme
const SMELL := 11.0 # m
const ANGRY_SMELL := 20.0 # vurulduysa ya da sahibi dövüşüyorsa
const LOSES := 24.0
const SEEN_RANGE := 75.0 # bundan uzaktayken hareketi hesaplanmaz (yolda 39 kurt var)
const RAGE := 8.0 # sn
const GROWL := [0.45, 1.0] # ilk sezişte dişlerini gösterme süresi (sn)

# Halka
const RING := [3.1, 4.5] # rakibinden uzaklığı (m)
const RING_SLACK := 1.5 # bundan fazla uzaktaysa koşar
const PROWL := 1.8 # çevresinde dönerken (m/sn)
const RETREAT := 4.4
const RETREAT_TIME := [0.55, 1.0]

# Atılış. hold: sinip beklediği (sn), off / hit / to: klibin saniyeleri (havalanış, ısırık, bitiş), stop: rakibine bu kadar kala durur (m)
const LEAPS := {
	"atil": {"hold": 0.42, "off": 0.06, "hit": 0.46, "to": 0.95, "speed": 1.2, "stop": 0.85, "most": 4.2},
	"isir": {"hold": 0.0, "off": 0.3, "hit": 0.5, "to": 0.55, "speed": 0.9, "stop": 0.85, "most": 1.4},
}
const LEAP_FROM := [2.2, 4.8] # bu uzaklıktan atılır, daha yakından ısırır (m)
const BITE_REACH := 1.55
const MOST_LEAPING := 2
const LEAP_GAP := 0.75 # sn
const BUSY_MASTERS := 2 # sahiplerinden bu kadarı dövüşüyorsa kurtlar teker teker ve BUSY_GAP arayla atılır
const BUSY_GAP := 1.8

# Darbe
const KNOCK := {0: 1.6, 1: 3.4, 2: 5.0, 3: 11.0, 4: 13.0} # darbenin gücüne göre savrulma hızı (m/sn; giderek yavaşlar)
const KNOCK_FADE := 5.5
const HURT_TIME := 0.42
const DAZED_TIME := 1.2 # karşılanınca
const DEATH_FROM := 0.16 # klibin saniyesi
const DEATH_LANDS := 0.74

var pack: Pack
var mood := "" # "", hirla, sar, atil, isir, cekil, irkil
var mood_time := 0.0
var mood_for := 0.0
var ring := 3.8
var turn_way := 1.0
var leap_way := Vector3.ZERO
var leap_reach := 0.0
var push := Vector3.ZERO # savrulması (m/sn)
var body_radius := 0.5 # planet_crowd.gd
var body_weight := 1.2


## Birlikte gezen kurtlar ve yanlarındaki düşmanlar
class Pack extends RefCounted:
	var wolves: Array[PlanetWolf] = []
	var masters: Array = []
	var leap_at := -10.0

	func leaping() -> int:
		return wolves.reduce(func(sum: int, wolf: Variant) -> int: return sum + (1 if is_instance_valid(wolf) and wolf.alive and wolf.attack_time >= 0 else 0), 0)

	## Biri vuruldu ya da rakibini gördü: hepsi bilir
	func rouse(until: float) -> void:
		for wolf: Variant in wolves:
			if is_instance_valid(wolf):
				wolf.angry_until = maxf(wolf.angry_until, until)

	func masters_fighting() -> int:
		return masters.reduce(func(sum: int, master: Variant) -> int: return sum + (1 if is_instance_valid(master) and master.alive and master.chasing else 0), 0)


## center (yön) çevresine count kurt; masters: yanlarında gezdikleri düşmanlar
static func place_pack(world: Node3D, center: Vector3, count: int, masters: Array = []) -> Array[PlanetWolf]:
	var pack := Pack.new()
	pack.masters = masters
	var east := PlanetMove.tangent(center, Vector3.UP)
	var north := center.cross(east)
	for i in count:
		var angle := TAU * (i + 0.5) / count + randf_range(-0.3, 0.3)
		var at: Vector3 = (center * world.planet.radius + (east * cos(angle) + north * sin(angle)) * randf_range(4.0, 6.5)).normalized()
		pack.wolves.append(world.add_enemy(at, load(SCENE_FILE), func(wolf: PlanetWolf) -> void: wolf.pack = pack))
	return pack.wolves


func _init() -> void:
	own_animations = true
	leaves_body = false
	break_power = 0.55
	pick_height = 1.15
	custom_style = STYLE.duplicate()
	custom_style["size"] = randf_range(SIZES[0], SIZES[1])
	ring = randf_range(RING[0], RING[1])
	turn_way = 1.0 if randf() < 0.5 else -1.0


func _ready() -> void:
	if pack == null:
		pack = Pack.new()
		pack.wolves.append(self)
	if not golds.has(FILE):
		var mesh: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
		var look: StandardMaterial3D = mesh.get_active_material(0).duplicate()
		look.emission_energy_multiplier = GLOW
		look.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		golds[FILE] = look
	super()
	cooldown = randf_range(0.6, 2.0)


func model_file() -> String:
	return FILE


func hardens() -> bool:
	return false


func reacts() -> bool: # Mixamo tepkileri kurdun iskeletine uymaz: savrulması burada
	return false


func glint_bone() -> String:
	return "spine_27" # burnu


func chest_point() -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("chest")).origin


## Hareketleri kendi modelinin içinde
func prepare_shared_animations() -> void:
	shared_library = AnimationLibrary.new()
	var own := animation_player.get_animation_library("")
	for title in own.get_animation_list():
		var clip := own.get_animation(title)
		clip.loop_mode = Animation.LOOP_LINEAR if String(title) in LOOPS else Animation.LOOP_NONE
		shared_library.add_animation(title, clip)
	clip_speeds = PACE.duplicate()


func sight() -> float:
	return ANGRY_SMELL if now() < angry_until else SMELL


func loses_at() -> float:
	return LOSES


func _physics_process(delta: float) -> void:
	update_flash()
	glide(delta)
	if not alive:
		update_death(delta)
		return
	if player == null:
		player = get_tree().get_first_node_in_group("oyuncu")
		if player == null:
			return
	lie_on_slope(delta)
	cooldown -= delta
	mood_time += delta
	if attack_time >= 0:
		update_leap(delta)
		return
	if mood == "irkil":
		if mood_time < mood_for:
			return
		retreat()
	foe_timer -= delta
	if foe_timer <= 0 or not is_foe_valid(foe):
		foe_timer = FOE_SCAN
		if pack.masters_fighting() > 0:
			pack.rouse(now() + RAGE)
		foe = pick_foe()
	if foe == null:
		if chasing:
			chasing = false # izini kaybetti: evine dönsün, sonra yine dolaşsın
			goal = home_direction
			set_mood("", 0.0)
		var away := global_position.distance_to(player.global_position)
		animation_player.active = away < SEEN_RANGE
		if away > ACTIVE_RANGE:
			play(idle_animation)
			return
		wander(delta)
		return
	if not chasing:
		chasing = true
		pack.rouse(now() + RAGE)
		set_mood("hirla", randf_range(GROWL[0], GROWL[1]))
	match mood:
		"hirla":
			growl(delta)
		"cekil":
			if mood_time >= mood_for or goal == Vector3.ZERO:
				set_mood("sar", 0.0)
			move("run", RETREAT, delta)
		_:
			surround(delta)


func set_mood(title: String, lasts: float) -> void:
	mood = title
	mood_time = 0.0
	mood_for = lasts


func growl(delta: float) -> void:
	goal = Vector3.ZERO
	face(foe.global_position - global_position, delta)
	play("hareket/hirla")
	animation_player.speed_scale = 1.0
	if mood_time >= mood_for:
		set_mood("sar", 0.0)


## Rakibinin çevresinde halkada: uzaksa koşarak gelir, halkadaysa dolanır; sırası gelince atılır
func surround(delta: float) -> void:
	var distance := ground_distance(foe.global_position)
	if may_leap(distance):
		start_leap(distance)
		return
	var far := distance > ring + RING_SLACK
	repath_timer -= delta
	if repath_timer <= 0 or goal == Vector3.ZERO:
		repath_timer = 0.25
		if goal == Vector3.ZERO: # önü kapandı: öbür yana dön
			turn_way = -turn_way
		if not far and crowded():
			turn_way = -turn_way
		var up: Vector3 = foe.direction
		var bearing := PlanetMove.tangent(up, global_position - foe.global_position).rotated(up, turn_way * (0.75 if far else 0.6))
		goal = (up * planet.radius + bearing * ring).normalized()
	if far or distance < ring - RING_SLACK:
		move("run", style["chase_speed"], delta)
		return
	if randf() < delta * 0.22: # arada bir durup dişlerini gösterir
		set_mood("hirla", randf_range(GROWL[0], GROWL[1]))
		return
	move("walk", PROWL, delta)


## Gittiği yanda çok yakında başka bir kurt var mı
func crowded() -> bool:
	var ahead := PlanetMove.tangent(direction, goal) if goal != Vector3.ZERO else facing
	for mate: Variant in pack.wolves:
		if is_instance_valid(mate) and mate != self and mate.alive:
			var to_mate: Vector3 = mate.global_position - global_position
			if to_mate.length() < 1.7 and to_mate.dot(ahead) > 0.5 and mate.turn_way != turn_way:
				return true
	return false


func may_leap(distance: float) -> bool:
	if cooldown > 0.0 or distance > LEAP_FROM[1]:
		return false
	var busy := pack.masters_fighting() >= BUSY_MASTERS
	return clock() - pack.leap_at >= (BUSY_GAP if busy else LEAP_GAP) and pack.leaping() < (1 if busy else MOST_LEAPING) \
			and PlanetMove.clear_way(planet, objects, decor, direction, foe.direction)


func start_leap(distance: float) -> void:
	set_mood("atil" if distance >= LEAP_FROM[0] else "isir", 0.0)
	pack.leap_at = clock()
	attack_time = 0.0
	attack_has_hit = false
	goal = Vector3.ZERO
	current = "hareket/" + mood
	animation_player.play(current, 0.14)
	animation_player.seek(0.0, true)
	animation_player.speed_scale = 0.0 if LEAPS[mood]["hold"] > 0.0 else LEAPS[mood]["speed"]
	aim_leap()


## Oyun saati (sn): HitStop'ta yavaşlar
static func clock() -> float:
	return float(Engine.get_physics_frames()) / Engine.physics_ticks_per_second


func aim_leap() -> void:
	var spec: Dictionary = LEAPS[mood]
	leap_way = PlanetMove.tangent(direction, foe.global_position - global_position)
	leap_reach = clampf(ground_distance(foe.global_position) - float(spec["stop"]), 0.0, spec["most"])


func leap_clock() -> float:
	return maxf(attack_time - float(LEAPS[mood]["hold"]), 0.0) * float(LEAPS[mood]["speed"])


func update_leap(delta: float) -> void:
	var spec: Dictionary = LEAPS[mood]
	var before := leap_clock()
	attack_time += delta
	var time := leap_clock()
	if time < float(spec["off"]) and is_foe_valid(foe): # havalanana kadar rakibini gözler; sonra yönü değişmez, yana kaçan kurtulur
		face(foe.global_position - global_position, delta)
		aim_leap()
	if time > 0.0 and before <= 0.0:
		animation_player.speed_scale = spec["speed"]
	warn((float(spec["hit"]) - time) / float(spec["speed"]) + maxf(float(spec["hold"]) - attack_time, 0.0), delta)
	var step := flown(time) - flown(before)
	if step > 0.0:
		direction = PlanetMove.slide(planet, objects, decor, direction, PlanetMove.tangent(direction, leap_way) * leap_reach * step)
		apply_transform()
	if not attack_has_hit and time >= float(spec["hit"]):
		attack_has_hit = true
		if is_foe_valid(foe) and ground_distance(foe.global_position) <= BITE_REACH:
			land_blow(style["damage"])
			if attack_time < 0: # karşılandı
				return
	if time >= float(spec["to"]):
		attack_time = -1.0
		cooldown = float(style["cooldown"]) * randf_range(0.8, 1.6)
		retreat()


## Atılışın yolunun ne kadarı (0..1)
func flown(time: float) -> float:
	return smoothstep(float(LEAPS[mood]["off"]) - 0.1, float(LEAPS[mood]["hit"]) + 0.05, time)


## Rakibinden uzaklaş, biraz yana
func retreat() -> void:
	set_mood("cekil", randf_range(RETREAT_TIME[0], RETREAT_TIME[1]))
	animation_player.speed_scale = 1.0
	if not is_foe_valid(foe):
		set_mood("", 0.0)
		return
	var away := PlanetMove.tangent(direction, global_position - foe.global_position).rotated(direction, turn_way * randf_range(0.3, 0.9))
	goal = (direction * planet.radius + away * 4.5).normalized()


func hit(from: Vector3, damage: float) -> bool:
	if not alive:
		return false
	var power := force if force > 0 else (3 if damage >= THROWS else (1 if damage >= STUN_MIN_DAMAGE else 0))
	push = PlanetMove.tangent(direction, global_position - from) * float(KNOCK[power])
	var dead := super(from, damage)
	pack.rouse(now() + RAGE)
	if not dead and alive:
		chasing = true
		recoil(HURT_TIME if power > 0 else HURT_TIME * 0.5)
	return dead


## Savrulur, sendeler; süren atılışı yarıda kalır
func recoil(lasts: float) -> void:
	attack_time = -1.0
	goal = Vector3.ZERO
	cooldown = maxf(cooldown, 0.7)
	set_mood("irkil", lasts)
	current = "hareket/irkil"
	animation_player.play(current, 0.05)
	animation_player.seek(0.0, true)
	animation_player.speed_scale = 0.42 / lasts


func parried(by: Vector3) -> void:
	push = PlanetMove.tangent(direction, global_position - by) * float(KNOCK[3])
	cooldown = style["cooldown"]
	recoil(DAZED_TIME)


func glide(delta: float) -> void:
	if push.length() < 0.1:
		return
	direction = PlanetMove.slide(planet, objects, decor, direction, PlanetMove.tangent(direction, push) * push.length() * delta)
	push *= exp(-KNOCK_FADE * delta)
	facing = PlanetMove.tangent(direction, facing)
	apply_transform()


## Bedeni uzun: yokuşta zemine yatar, ön ya da arka ayakları gömülmez
func lie_on_slope(delta: float) -> void:
	model.quaternion = model.quaternion.slerp(PlanetMove.lie(planet, direction, facing, 0.55), 1.0 - exp(-9.0 * delta))


func fall_down() -> void:
	current = "hareket/olum"
	animation_player.play(current, 0.06)
	animation_player.seek(DEATH_FROM, true)
	animation_player.speed_scale = DEATH_SPEED


func landing_time() -> float:
	return (DEATH_LANDS - DEATH_FROM) / DEATH_SPEED


## Kıvılcım göğsünden (kurt alçak)
func spark(from: Vector3, damage: float) -> void:
	var effect: HitSpark = HitSpark.SCENE.instantiate()
	effect.strength = clampf(damage / 12.0, 0.3, 1.0)
	var away := PlanetMove.tangent(direction, global_position - from)
	PlanetMove.add_effect(get_parent(), effect, chest_point() - away * 0.3, direction, away)
