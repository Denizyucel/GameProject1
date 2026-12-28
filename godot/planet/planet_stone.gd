# Atılan taş (taşlanma sahnesi): elden çıkar, yayla uçar; hedef o sırada yakınındaysa değer (struck) ve sekip yere düşer,
# değilse düştüğü yerde kalır. Bir süre sonra kaybolur.

class_name PlanetStone
extends MeshInstance3D

signal struck(from: Vector3)

const MODEL := "res://planet/decor/rock_1.glb"
const SIZE := 0.13 # m
const SPEED := 11.0 # yatay hız (m / sn)
const ARC := 0.09 # yayın yüksekliği, uzaklığa göre
const HIT_RADIUS := 0.6 # hedefin gövdesine bu kadar yakından geçerse değer (m)
const LIE_TIME := 14.0 # yerde kalma (sn)

static var shape: Mesh

var planet: Planet
var from := Vector3.ZERO
var to := Vector3.ZERO
var victim: Node3D
var time := 0.0
var duration := 1.0
var spin := Vector3.RIGHT
var landed := false


## Dünyada from'dan to'ya bir taş at; victim'in gövdesine değebilir
static func throw(world: Node3D, at: Vector3, toward: Vector3, target: Node3D) -> PlanetStone:
	var stone := PlanetStone.new()
	stone.planet = world.planet
	stone.from = at
	stone.to = toward
	stone.victim = target
	world.add_child(stone)
	return stone


func _ready() -> void:
	if shape == null:
		shape = PlanetDecor.load_mesh(MODEL)
	mesh = shape
	var box := shape.get_aabb().size
	scale = Vector3.ONE * SIZE / maxf(box.x, maxf(box.y, box.z))
	spin = Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5).normalized()
	launch(from, to)


func launch(a: Vector3, b: Vector3) -> void:
	from = a
	to = b
	time = 0.0
	duration = maxf(a.distance_to(b) / SPEED, 0.15)
	global_position = a


func _physics_process(delta: float) -> void:
	if landed:
		return
	time += delta
	var t := time / duration
	var up := from.normalized()
	global_position = from.lerp(to, t) + up * 4.0 * t * (1.0 - t) * from.distance_to(to) * ARC
	rotate(spin, 9.0 * delta)
	if victim and global_position.distance_to(victim.global_position + victim.direction * 1.3) < HIT_RADIUS:
		victim = null
		struck.emit(from)
		# Sekip ayağının dibine düşer
		var side := PlanetMove.tangent(up, from - to).rotated(up, randf_range(-1.0, 1.0))
		launch(global_position, ground(global_position + side * randf_range(0.5, 1.1)))
		return
	if t >= 1.0:
		land()


func ground(at: Vector3) -> Vector3:
	return planet.surface_point(at.normalized())


func land() -> void:
	landed = true
	global_position = ground(global_position) + global_position.normalized() * SIZE * 0.3
	var tween := create_tween()
	tween.tween_interval(LIE_TIME)
	tween.tween_property(self, "scale", Vector3.ONE * 0.001, 0.4)
	tween.tween_callback(queue_free)
