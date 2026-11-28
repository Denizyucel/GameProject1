# Küre gezegende düşman: eski düşmanın (enemies/enemy.gd) bütün davranışı aynen (dövüş tarzları, rakip seçme, kızma,
# kas gösterisi, pençe ve darbe anı, şaşırma, kırmızı parlama, ölüm ve mühür kırılması); yalnızca hareket küreye uyarlı.
# Navmesh ajanı yerine: yer bir yönle tutulur (direction), yürüyüş PlanetMove.step ile yüzeye teğet adımlar (deniz,
# dik yamaç, gövde, yapı engel; önü kapalıysa yanlara sapar). Yol bulma yok: düşman kısa mesafelerde kovalar.
# Dönüş yalnızca y ekseni etrafında değil, yerel "yukarı"nın etrafında (facing).
# Oyuncudan ACTIVE_RANGE'den uzaksa bekler: engeller (ağaç gövdeleri, yapılar) yalnızca oyuncunun çevresinde biliniyor.

class_name PlanetEnemy
extends "res://enemies/enemy.gd"

const ACTIVE_RANGE := 30.0 # m
const ARRIVE := 0.3

var planet: Planet
var objects: PlanetObjects
var decor: PlanetDecor
var direction := Vector3.UP
var facing := Vector3.FORWARD
var home_direction := Vector3.UP
var goal := Vector3.ZERO # yürüdüğü yerin yönü; ZERO ise durur


## Gezegene koy (sahneye eklemeden önce de çağrılabilir: dünyadaki yeri add_child'dan sonra uygulanır)
func place(at: Vector3) -> void:
	direction = at.normalized()
	home_direction = direction
	facing = PlanetMove.tangent(direction, Vector3.FORWARD.rotated(direction, randf() * TAU))
	if is_inside_tree():
		apply_transform()


func _enter_tree() -> void:
	if planet:
		apply_transform()


func apply_transform() -> void:
	global_position = direction * (planet.radius + maxf(planet.height_at(direction), 0.0))
	global_basis = PlanetMove.surface_basis(direction, facing)


func _physics_process(delta: float) -> void:
	update_flash()
	if not alive:
		update_death(delta)
		return
	if player == null:
		player = get_tree().get_first_node_in_group("oyuncu")
		if player == null:
			return
	if attack_time >= 0:
		update_attack(delta)
		return
	if global_position.distance_to(player.global_position) > ACTIVE_RANGE and not chasing:
		play(idle_animation)
		return
	cooldown -= delta
	foe_timer -= delta
	if foe_timer <= 0 or not is_foe_valid(foe):
		foe_timer = FOE_SCAN
		foe = pick_foe()
	if taunt_time > 0:
		taunt_time -= delta
		if is_foe_valid(foe):
			face_now(foe.global_position)
		return
	if stun_time > 0:
		stun_time -= delta
		play(idle_animation)
		return

	if foe == null:
		if chasing:
			chasing = false # kaçtı ya da öldü: evine dön, sonra yine dolaşsın
			goal = home_direction
		wander(delta)
		return
	var distance := ground_distance(foe.global_position)

	if not chasing:
		chasing = true
		if style["taunts"] and now() >= angry_until and shared_library.has_animation("gosteri"):
			goal = Vector3.ZERO
			face_now(foe.global_position)
			animation_player.speed_scale = 1.0
			play("hareket/gosteri")
			taunt_time = animation_player.current_animation_length
			return

	if distance <= ATTACK_RANGE:
		goal = Vector3.ZERO
		face_now(foe.global_position)
		if cooldown <= 0:
			start_attack()
		else:
			play(idle_animation)
			animation_player.speed_scale = 1.0
		return

	# Kovala: rakibin bana bakan tarafına, ondan 1 m öteye
	repath_timer -= delta
	if repath_timer <= 0:
		repath_timer = CHASE_REPATH
		var away := (global_position - foe.global_position).normalized()
		goal = (foe.global_position + away).normalized()
	move(style["chase"], style["chase_speed"], delta)


## Bekle, sonra evinin çevresinde rastgele bir yere yürü
func wander(delta: float) -> void:
	if goal == Vector3.ZERO:
		play(idle_animation)
		animation_player.speed_scale = 1.0
		wait_time -= delta
		if wait_time > 0:
			return
		wait_time = randf_range(WAIT_MIN, WAIT_MAX)
		var east := PlanetMove.tangent(home_direction, Vector3.UP)
		var north := home_direction.cross(east)
		var angle := randf() * TAU
		var radius := sqrt(randf()) * WANDER_RADIUS
		goal = (home_direction * planet.radius + (east * cos(angle) + north * sin(angle)) * radius).normalized()
		return
	move("walk", WALK_SPEED, delta)


## goal'a doğru bir adım; animasyonu gerçek hıza uydur. Vardıysa ya da önü tamamen kapalıysa durur.
func move(animation: String, speed: float, delta: float) -> void:
	if goal == Vector3.ZERO:
		return
	if direction.distance_to(goal) * planet.radius < ARRIVE:
		goal = Vector3.ZERO
		return
	var result := PlanetMove.step(planet, objects, decor, direction, PlanetMove.tangent(direction, goal), speed * delta)
	var heading: Vector3 = result[1]
	if heading == Vector3.ZERO:
		if not chasing:
			goal = Vector3.ZERO # dolaşırken takıldı: bekle, sonra başka yere
		play(idle_animation)
		return
	direction = result[0]
	face(heading, delta)
	play("hareket/" + animation)
	var clip_speed: float = clip_speeds.get(animation, 0.0) * style["size"]
	animation_player.speed_scale = speed / clip_speed if clip_speed > 0 else 1.0


func die() -> void:
	goal = Vector3.ZERO
	super.die()


## Yumuşak dönüş: bakış yönünü verilen (dünya) yöne, yerel yukarının etrafında
func face(toward: Vector3, delta: float) -> void:
	var want := PlanetMove.tangent(direction, toward)
	facing = PlanetMove.tangent(direction, facing)
	facing = facing.rotated(direction, facing.signed_angle_to(want, direction) * (1.0 - exp(-TURN_SPEED * delta)))
	apply_transform()


func face_now(point: Vector3) -> void:
	if point.distance_to(global_position) > 0.01:
		facing = PlanetMove.tangent(direction, point - global_position)
		apply_transform()


func ground_distance(point: Vector3) -> float:
	return global_position.distance_to(point)


## Kıvılcım göğüs hizasında, vurandan uzağa; yukarısı yerel yukarı
func spark(from: Vector3, damage: float) -> void:
	var effect: HitSpark = HitSpark.SCENE.instantiate()
	effect.strength = clampf(damage / 12.0, 0.3, 1.0)
	var away := PlanetMove.tangent(direction, global_position - from)
	# Efektin +z'si darbenin gittiği yön (HitSpark.burst'teki gibi), yukarısı yerel yukarı
	PlanetMove.add_effect(get_parent(), effect, global_position + direction * HitSpark.CHEST - away * 0.3, direction, away)


## Düz dünyada model zemine göre kaldırılıyordu (Terrain); kürede konum zaten yerde
func _process(_delta: float) -> void:
	pass
