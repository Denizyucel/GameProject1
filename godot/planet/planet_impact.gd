# Kılıcın değdiği yer: bir an çakan ışık ve kılıcın gittiği yönde bir kesik izi. Çarpan bedeni izler, gerçek saatle söner (darbe donmasında da
# çakıp biter; HitStop). Dövüşün ortasında yeni düğüm kurulmaz: planet_blows.gd açılışta COUNT tane hazırlar, sırayla kullanılır.
# Kullanımı: PlanetImpact.strike(düşman, değdiği yer, kılıcın yönü, güç 0..1)

class_name PlanetImpact
extends MeshInstance3D

const SURFACE := preload("res://planet/planet_impact.gdshader")
const COUNT := 6
const LASTS := 0.36 # sn
const SIZE := [1.5, 2.5] # hafif ve ağır darbede karenin kenarı (m)

static var pool: Array[PlanetImpact] = []
static var next := 0

var body: Node3D
var offset := Vector3.ZERO # değdiği yer, bedene göre
var began := 0
var live := false


static func strike(target: Node3D, at: Vector3, way: Vector3, power: float) -> void:
	if pool.is_empty() or not is_instance_valid(pool[next]):
		return
	pool[next].start(target, at, way, power)
	next = (next + 1) % pool.size()


func _init() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = ShaderMaterial.new()
	quad.material.shader = SURFACE
	mesh = quad
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(-Vector3.ONE * 3000.0, Vector3.ONE * 6000.0) # görünmezken de çizilir: ilk darbede takılmasın
	set_instance_shader_parameter("time", 1.0)
	set_process(false)


func start(target: Node3D, at: Vector3, way: Vector3, power: float) -> void:
	body = target
	offset = target.global_transform.affine_inverse() * at
	began = Time.get_ticks_usec()
	global_position = at
	set_instance_shader_parameter("time", 0.0)
	set_instance_shader_parameter("way", way.normalized())
	set_instance_shader_parameter("power", power)
	set_instance_shader_parameter("width", lerpf(SIZE[0], SIZE[1], power))
	set_instance_shader_parameter("chance", randf())
	set_process(true)


func _process(_delta: float) -> void:
	var time := (Time.get_ticks_usec() - began) / 1_000_000.0 / LASTS
	set_instance_shader_parameter("time", minf(time, 1.0))
	if is_instance_valid(body) and body.is_inside_tree():
		global_position = body.global_transform * offset
	if time >= 1.0:
		set_process(false)
