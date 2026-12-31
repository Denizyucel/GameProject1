# Küre gezegende iskelet: eski iskeletin (minions/minion.gd) bütün davranışı aynen (topraktan mavi parıltıyla kalkış,
# efendisini takip, 6 m içindeki düşmana koşup vurma, can ve kırmızı parlama, fell sinyali); yalnızca hareket küreye uyarlı:
# yer bir yönle (direction), dönüş yerel yukarının etrafında (facing), yürüyüş PlanetMove.step (navmesh ajanı yok).
# Düz yürür; bir engele takılırsa (WATCH sürede neredeyse hiç ilerlemediyse) oyuncunun yol bulmasıyla (PlanetPath) dolanır.
# Efendisinin çevresindeki yeri (slot_angle) efendisinin yerel "doğu"suna göre ölçülür. Peşinden giderken hızını ona uydurur: uzaktaysa koşar,
# yanına gelince onun hızında gider, durunca yavaşlayıp yürüyerek yerine geçer (pace). Eskiden hep aynı hızla koşup her yetişmesinde duruyordu.

class_name PlanetMinion
extends "res://minions/minion.gd"

const ARRIVE := 0.3
const LEAD := 0.5 # peşinden giderken efendisinin bu kadar sonra olacağı yere bakar; kalan yolu da bu sürede almak ister (sn)
const SPRINT := 1.65 # geride kalınca en çok move_speed'in bu katı (Beth'in Shift'li koşusuna, PlanetGait.SPRINT, yetişsin)
const GATHER := 9.0 # hızlanma ve yavaşlama (m/sn²)
const WALK_UNDER := 1.5 # bundan yavaşsa yürür (m/sn); koşuya WALK_UNDER + 0.5'te geçer
const CORNER := 0.5 # dolanma yolunun ara köşesine bu kadar yaklaşınca sıradakine geçer (m)
const WATCH := 0.4 # ilerlemesine bu aralıkla bakılır (sn)
const STUCK := 0.4 # bu sürede yürümesi gerekenin bu kadarından azını gittiyse takılmıştır
const REST_SPEED := 1.4 # toprağa çekilmesi kalkışından bu kadar hızlı
const PLAN_GAP := 1.0 # yol en sık bu aralıkla aranır (sn; bir arama ~10-18 ms)

var planet: Planet
var objects: PlanetObjects
var decor: PlanetDecor
var direction := Vector3.UP
var facing := Vector3.FORWARD
var goal := Vector3.ZERO # koştuğu yerin yönü; ZERO ise durur
var pather: PlanetPath
var detour := PackedVector3Array() # takılınca bulunan yolun kalan köşeleri; boşken düz yürür
var watch_time := 0.0
var watch_from := Vector3.ZERO
var watch_asked := 0.0 # son bakıştan beri gitmesi gereken yol (m)
var pace := 0.0 # şimdiki hızı (m/sn)
var leader_was := Vector3.ZERO
var leader_velocity := Vector3.ZERO # efendisinin yumuşatılmış hızı
var stride_style := randf_range(0.94, 1.06) # adımının sıklığı: hepsi aynı anda basmasın
var follow_start := FOLLOW_START + randf_range(-0.3, 0.5)
var plan_age := INF # son yol aramasından beri geçen süre (sn)
var plan_goal := Vector3.ZERO # o aramanın hedefi
var resting := false # efendisi ata bindi: toprağa çekildi (planet_ride.gd)
var plan_futile := false # hedef kapalıydı ve en yakın boş yerdeydik: hedef kıpırdayana kadar seyrek ara


func _ready() -> void:
	if kind == "iskelet":
		LightMesh.swap(model, "iskelet.res")
	super()


## Gezegene koy (sahneye eklemeden önce de çağrılabilir), toward'a dönük
func place(at: Vector3, toward := Vector3.ZERO) -> void:
	direction = at.normalized()
	facing = PlanetMove.tangent(direction, toward - direction * planet.radius if toward != Vector3.ZERO else Vector3.FORWARD)
	goal = Vector3.ZERO
	detour.clear()
	if is_inside_tree():
		apply_transform()


func _enter_tree() -> void:
	if planet:
		apply_transform()
	if leader:
		leader_was = leader.global_position


func apply_transform() -> void:
	global_position = direction * (planet.radius + maxf(planet.height_at(direction), 0.0))
	global_basis = PlanetMove.surface_basis(direction, facing)


## Efendisinin çevresindeki yeri (yön)
func slot_direction() -> Vector3:
	var up := leader.global_position.normalized()
	var east := PlanetMove.tangent(up, Vector3.UP)
	var north := up.cross(east)
	return (leader.global_position + (east * sin(slot_angle) + north * cos(slot_angle)) * slot_distance).normalized()


## Toprağa çekil (efendisi atla uzaklaşırken); wake: yanında yeniden kalk. Canı değişmez
func rest() -> void:
	resting = true
	alive = false
	rise_time = minf(rise_time, rise_duration)
	attack = {}
	target = null
	goal = Vector3.ZERO
	play("hareket/idle")
	animation_player.speed_scale = 1.0


func wake() -> void:
	resting = false
	visible = true
	rise_time = 0.0
	rise_offset = -rise_depth
	place(slot_direction(), leader.global_position)


func _physics_process(delta: float) -> void:
	if resting:
		rise_time = maxf(rise_time - delta * REST_SPEED, 0.0)
		rise_offset = -rise_depth * (1.0 - smoothstep(0.0, 1.0, rise_time / rise_duration))
		glow_material.albedo_color = Color(GLOW, 0.8 * (1.0 - rise_time / rise_duration))
		visible = rise_time > 0.0
		return
	# Topraktan çıkış: yavaş başlayıp hızlanır, mavi parıltı söner
	if rise_time < rise_duration:
		rise_time += delta
		glow_material.albedo_color = Color(GLOW, glow_material.albedo_color.a)
		var t := minf(rise_time / rise_duration, 1.0)
		rise_offset = -rise_depth * (1.0 - t * t * (3.0 - 2.0 * t))
		glow_material.albedo_color.a = 0.8 * (1.0 - t)
		if t >= 1.0:
			alive = true
			glow_material.albedo_color = Color(HURT_COLOR, 0.0)
		return
	if hurt > 0:
		hurt = maxf(0.0, hurt - delta / HURT_FLASH)
		glow_material.albedo_color.a = 0.6 * hurt
	if leader == null:
		return
	leader_velocity = leader_velocity.lerp(((leader.global_position - leader_was) / delta).limit_length(move_speed * SPRINT), 1.0 - exp(-8.0 * delta))
	leader_was = leader.global_position
	if ground_distance(global_position, leader.global_position) > CATCH_UP:
		catch_up()
		return
	if not attack.is_empty():
		update_attack(delta)
		return
	cooldown -= delta
	scan_timer -= delta
	if scan_timer <= 0:
		scan_timer = SCAN_INTERVAL
		target = find_target()
	if target and (not is_instance_valid(target) or not target.alive or ground_distance(leader.global_position, target.global_position) > LEASH_RANGE):
		target = null

	if target:
		if ground_distance(global_position, target.global_position) <= attack_range:
			goal = Vector3.ZERO
			face_now(target.global_position)
			if cooldown <= 0:
				start_attack()
			else:
				stand()
			return
		chase(target.global_position, delta, 1.0)
		return

	if ground_distance(global_position, leader.global_position) > follow_start or goal != Vector3.ZERO:
		chase(slot_direction() * planet.radius, delta, 0.0, true)
	else:
		stand()


func stand() -> void:
	pace = 0.0
	play("hareket/idle")
	animation_player.speed_scale = 1.0


## Hızına göre yürü ya da koş; hareketin temposu hıza uyar (ayak kaymasın)
func stride() -> void:
	var walking := walk_clip_speed > 0.0 and pace < WALK_UNDER + (0.5 if current != "hareket/run" else 0.0)
	play("hareket/walk" if walking else "hareket/run")
	var clip := walk_clip_speed if walking else run_clip_speed
	animation_player.speed_scale = clampf(pace / clip, 0.45, 1.6) * stride_style if clip > 0.0 else 1.0


## Efendisinin yanındaki yerine anında geç (çok uzakta kaldıysa)
func catch_up() -> void:
	place(slot_direction(), leader.global_position)
	attack = {}
	target = null
	stand()


## Bir noktaya koş; hedefi belli aralıklarla yenile. stop_short: hedefin ne kadar önünde durulacağı (m). beside: efendisinin yanındaki yerine
## gidiyor, hızını ona uydurur
func chase(point: Vector3, delta: float, stop_short: float, beside := false) -> void:
	repath_timer -= delta
	if goal == Vector3.ZERO: # yeni yola çıkıyor: ilerleme ölçüsü baştan
		watch_time = 0.0
		watch_from = direction
		watch_asked = 0.0
	var want := move_speed
	if beside: # hedef her karede yenilenir: efendisinin LEAD sonra olacağı yerin yanı
		goal = (point + leader_velocity * LEAD).normalized()
		want = minf(direction.distance_to(goal) * planet.radius / LEAD, move_speed * SPRINT)
	elif repath_timer <= 0 or goal == Vector3.ZERO:
		repath_timer = REPATH
		var away := global_position - point
		var spot := point + (away.normalized() * stop_short if away.length() > 0.01 else Vector3.ZERO)
		goal = spot.normalized()
	watch_progress(delta)
	while not detour.is_empty() and direction.distance_to(detour[0]) * planet.radius < CORNER:
		detour.remove_at(0)
	if direction.distance_to(goal) * planet.radius < ARRIVE:
		goal = Vector3.ZERO
		detour.clear()
		stand()
		return
	pace = move_toward(pace, want, GATHER * delta)
	watch_asked += pace * delta
	var result := PlanetMove.step(planet, objects, decor, direction, PlanetMove.tangent(direction, goal if detour.is_empty() else detour[0]), pace * delta)
	var heading: Vector3 = result[1]
	if heading == Vector3.ZERO:
		stand()
		watch_asked += move_speed * delta # önü kapalı: gitmek istiyordu
		return
	direction = result[0]
	var toward := PlanetMove.tangent(direction, heading)
	facing = PlanetMove.tangent(direction, facing)
	facing = facing.rotated(direction, facing.signed_angle_to(toward, direction) * (1.0 - exp(-TURN_SPEED * delta)))
	apply_transform()
	stride()


## Takıldı mı: koşarken WATCH sürede neredeyse hiç yer değiştirmediyse hedefe dolanan bir yol arar
func watch_progress(delta: float) -> void:
	plan_age += delta
	watch_time += delta
	if watch_time < WATCH:
		return
	var moved := direction.distance_to(watch_from) * planet.radius
	var stuck := moved < watch_asked * STUCK and watch_asked > move_speed * WATCH * 0.3
	watch_time = 0.0
	watch_asked = 0.0
	watch_from = direction
	var gap := PLAN_GAP * 3.0 if plan_futile and goal.distance_to(plan_goal) * planet.radius < 1.0 else PLAN_GAP
	if stuck and plan_age >= gap and way_closed():
		plan_age = 0.0
		plan_goal = goal
		if pather == null:
			pather = PlanetPath.new(planet)
		detour = pather.find(direction, goal, objects, decor)
		plan_futile = detour.is_empty() or direction.distance_to(detour[-1]) * planet.radius < CORNER


## Hedefe düz çizgide bir engel var mı. Yoksa takılmasının nedeni kalabalık (planet_crowd.gd): yol aramaya gerek yok
func way_closed() -> bool:
	var length := direction.distance_to(goal) * planet.radius
	var count := ceili(minf(length, 12.0) / 0.4)
	for i in range(1, count + 1):
		var at := direction.slerp(goal, i / float(count) * minf(1.0, 12.0 / maxf(length, 0.01)))
		if not PlanetMove.open_at(planet, objects, decor, at):
			return true
	return length > 12.0


func face_now(point: Vector3) -> void:
	if point.distance_to(global_position) > 0.01:
		facing = PlanetMove.tangent(direction, point - global_position)
		apply_transform()


func ground_distance(a: Vector3, b: Vector3) -> float:
	return a.distance_to(b)


## Düz dünyada model zemine göre kaldırılıyordu (Terrain); kürede yalnızca topraktan çıkış derinliği
func _process(_delta: float) -> void:
	model.position.y = rise_offset
