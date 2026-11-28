# Küre gezegende iskelet: eski iskeletin (minions/minion.gd) bütün davranışı aynen (topraktan mavi parıltıyla kalkış,
# efendisini takip, 6 m içindeki düşmana koşup vurma, can ve kırmızı parlama, fell sinyali); yalnızca hareket küreye uyarlı:
# yer bir yönle (direction), dönüş yerel yukarının etrafında (facing), yürüyüş PlanetMove.step (navmesh ajanı yok).
# Efendisinin çevresindeki yeri (slot_angle) efendisinin yerel "doğu"suna göre ölçülür.

class_name PlanetMinion
extends "res://minions/minion.gd"

const ARRIVE := 0.3

var planet: Planet
var objects: PlanetObjects
var decor: PlanetDecor
var direction := Vector3.UP
var facing := Vector3.FORWARD
var goal := Vector3.ZERO # koştuğu yerin yönü; ZERO ise durur


## Gezegene koy (sahneye eklemeden önce de çağrılabilir), toward'a dönük
func place(at: Vector3, toward := Vector3.ZERO) -> void:
	direction = at.normalized()
	facing = PlanetMove.tangent(direction, toward - direction * planet.radius if toward != Vector3.ZERO else Vector3.FORWARD)
	goal = Vector3.ZERO
	if is_inside_tree():
		apply_transform()


func _enter_tree() -> void:
	if planet:
		apply_transform()


func apply_transform() -> void:
	global_position = direction * (planet.radius + maxf(planet.height_at(direction), 0.0))
	global_basis = PlanetMove.surface_basis(direction, facing)


## Efendisinin çevresindeki yeri (yön)
func slot_direction() -> Vector3:
	var up := leader.global_position.normalized()
	var east := PlanetMove.tangent(up, Vector3.UP)
	var north := up.cross(east)
	return (leader.global_position + (east * sin(slot_angle) + north * cos(slot_angle)) * slot_distance).normalized()


func _physics_process(delta: float) -> void:
	# Topraktan çıkış: yavaş başlayıp hızlanır, mavi parıltı söner
	if rise_time < rise_duration:
		rise_time += delta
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
				play("hareket/idle")
				animation_player.speed_scale = 1.0
			return
		chase(target.global_position, delta, 1.0)
		return

	if ground_distance(global_position, leader.global_position) > FOLLOW_START or goal != Vector3.ZERO:
		chase(slot_direction() * planet.radius, delta, 0.0)
	else:
		play("hareket/idle")
		animation_player.speed_scale = 1.0


## Efendisinin yanındaki yerine anında geç (çok uzakta kaldıysa)
func catch_up() -> void:
	place(slot_direction(), leader.global_position)
	attack = {}
	target = null
	play("hareket/idle")
	animation_player.speed_scale = 1.0


## Bir noktaya koş; hedefi belli aralıklarla yenile. stop_short: hedefin ne kadar önünde durulacağı (m)
func chase(point: Vector3, delta: float, stop_short: float) -> void:
	repath_timer -= delta
	if repath_timer <= 0 or goal == Vector3.ZERO:
		repath_timer = REPATH
		var away := global_position - point
		var spot := point + (away.normalized() * stop_short if away.length() > 0.01 else Vector3.ZERO)
		goal = spot.normalized()
	if direction.distance_to(goal) * planet.radius < ARRIVE:
		goal = Vector3.ZERO
		play("hareket/idle")
		animation_player.speed_scale = 1.0
		return
	var result := PlanetMove.step(planet, objects, decor, direction, PlanetMove.tangent(direction, goal), move_speed * delta)
	var heading: Vector3 = result[1]
	if heading == Vector3.ZERO:
		play("hareket/idle")
		animation_player.speed_scale = 1.0
		return
	direction = result[0]
	var want := PlanetMove.tangent(direction, heading)
	facing = PlanetMove.tangent(direction, facing)
	facing = facing.rotated(direction, facing.signed_angle_to(want, direction) * (1.0 - exp(-TURN_SPEED * delta)))
	apply_transform()
	play("hareket/run")
	animation_player.speed_scale = move_speed / run_clip_speed if run_clip_speed > 0 else 1.0


func face_now(point: Vector3) -> void:
	if point.distance_to(global_position) > 0.01:
		facing = PlanetMove.tangent(direction, point - global_position)
		apply_transform()


func ground_distance(a: Vector3, b: Vector3) -> float:
	return a.distance_to(b)


## Düz dünyada model zemine göre kaldırılıyordu (Terrain); kürede yalnızca topraktan çıkış derinliği
func _process(_delta: float) -> void:
	model.position.y = rise_offset
