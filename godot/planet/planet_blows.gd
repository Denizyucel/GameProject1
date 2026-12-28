# Dövüşün savrulan parçaları: ağır darbede kıvılcım ve altın kıymık yağmuru, düşen bedenin ve sıçrayışın kaldırdığı toz.
# İki MultiMesh (kıvılcım, toz): her kopya bir parça, uçuşu ekran kartında hesaplanır (planet_blow_sparks / planet_blow_dust.gdshader).
# Burada yalnızca fırladığı an ve hızı yazılır (en eskilerin üstüne): dövüşün ortasında yeni düğüm kurulmaz, takılmaz.
# planet_world.gd "Darbeler" düğümü olarak ekler. Kullanımı: PlanetBlows.sparks(...), PlanetBlows.dust(...)

class_name PlanetBlows
extends Node3D

const SPARK_SURFACE := preload("res://planet/planet_blow_sparks.gdshader")
const DUST_SURFACE := preload("res://planet/planet_blow_dust.gdshader")
const SPARKS := 260 # aynı anda en çok
const DUST := 90
const GOLD_SHARE := 0.4 # parçaların bu kadarı ağır altın kıymık, ötekiler kıvılcım

static var active: PlanetBlows

var spark_mesh: MultiMeshInstance3D
var dust_mesh: MultiMeshInstance3D
var spark_look := ShaderMaterial.new()
var dust_look := ShaderMaterial.new()
var next_spark := 0
var next_dust := 0
var now := 1.0


func _init() -> void:
	name = "Darbeler"
	spark_look.shader = SPARK_SURFACE
	dust_look.shader = DUST_SURFACE
	spark_mesh = pool(SPARKS, spark_look)
	dust_mesh = pool(DUST, dust_look)
	var glint := PlanetGlint.new() # hep durur, görünmez (zamanı bitmiş): ilk pençe parlarken malzemesi hazır olsun
	glint.set_process(false)
	glint.set_instance_shader_parameter("time", 1.0)
	glint.custom_aabb = AABB(-Vector3.ONE * 3000.0, Vector3.ONE * 6000.0)
	add_child(glint)
	PlanetImpact.pool.clear()
	PlanetImpact.next = 0
	for i in PlanetImpact.COUNT:
		PlanetImpact.pool.append(PlanetImpact.new())
		add_child(PlanetImpact.pool[i])


func pool(count: int, look: ShaderMaterial) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	var shape := QuadMesh.new()
	shape.size = Vector2.ONE
	shape.material = look
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.use_custom_data = true
	node.multimesh.mesh = shape
	node.multimesh.instance_count = count
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(-Vector3.ONE * 3000.0, Vector3.ONE * 6000.0) # hep çizilir: ilk darbede takılmasın
	for i in count:
		node.multimesh.set_instance_transform(i, Transform3D(Vector3.RIGHT, Vector3.UP, Vector3.ZERO, Vector3.ZERO))
	add_child(node)
	return node


func _enter_tree() -> void:
	active = self


func _exit_tree() -> void:
	if active == self:
		active = null


func _process(delta: float) -> void:
	now += delta # oyun saati: ağır çekimde onlar da yavaşlar
	spark_look.set_shader_parameter("now", now)
	dust_look.set_shader_parameter("now", now)


## at noktasından way yönüne (dünya) saçılan kıvılcım ve altın kıymıklar. power 1: ağır kılıç darbesi. gold: kıymık olsun mu
static func sparks(at: Vector3, up: Vector3, way: Vector3, count: int, power := 1.0, gold := true) -> void:
	if active:
		active.throw_sparks(at, up, way, count, power, gold)


func throw_sparks(at: Vector3, up: Vector3, way: Vector3, count: int, power: float, gold: bool) -> void:
	var side := up.cross(way).normalized()
	for i in count:
		var shard := gold and randf() < GOLD_SHARE
		var speed := randf_range(1.5, 4.5) if shard else randf_range(2.5, 8.5)
		var wide := randfn(0.0, 0.55)
		var toss := (way * randf_range(0.35, 1.0) + side * wide + up * randf_range(-0.1, 0.9)).normalized() * speed * sqrt(power)
		spark_mesh.multimesh.set_instance_transform(next_spark, Transform3D(toss, up, Vector3(now, randf_range(0.55, 1.0) if shard else randf_range(0.18, 0.5), randf_range(0.6, 1.3)), at + side * randf_range(-0.08, 0.08)))
		spark_mesh.multimesh.set_instance_custom_data(next_spark, Color(1.0 if shard else 0.0, randf(), at.length(), 0.0))
		next_spark = (next_spark + 1) % SPARKS


## Yerden kalkan toz: at (zeminde) çevresine radius m açılır
static func dust(at: Vector3, count: int, radius: float, way := Vector3.ZERO) -> void:
	if active:
		active.throw_dust(at, count, radius, way)


func throw_dust(at: Vector3, count: int, radius: float, way: Vector3) -> void:
	var up := at.normalized()
	var east := PlanetMove.tangent(up, Vector3.UP)
	for i in count:
		var out := east.rotated(up, TAU * (i + randf_range(-0.3, 0.3)) / count)
		var toss := out * radius * randf_range(0.7, 1.2) + way * randf_range(0.2, 0.7) + up * randf_range(0.15, 0.5)
		dust_mesh.multimesh.set_instance_transform(next_dust, Transform3D(toss, up, Vector3(now, randf_range(0.7, 1.25), randf_range(0.5, 1.0) * lerpf(0.7, 1.2, clampf(radius / 2.0, 0.0, 1.0))), at + out * 0.2 + up * 0.12))
		dust_mesh.multimesh.set_instance_custom_data(next_dust, Color(randf(), randf(), 0.0, 0.0))
		next_dust = (next_dust + 1) % DUST
