# Epilogun yıldızları (Hikaye.md: "gökyüzündeki yıldızların hepsinin kendisine gülümseyerek fısıldadığını biliyordu"): her biri
# özgür kalmış bir ruh. Hepsi tek MultiMesh; kameranın çevresinde bir küreye dağılır, bir kuşakta (Samanyolu gibi) sıklaşır.
# amount (0..1) arttıkça yeni yıldızlar yanar. add_star: tek başına, en parlak yıldız. İzometrikte gökyüzü yok: gizlenir.

class_name PlanetStars
extends MultiMeshInstance3D

const COUNT := 5000
const FAR := 3000.0 # m
const SIZE := Vector2(0.0055, 0.019) # küçük ve büyük yıldızın görünen boyu (radyan)
const BAND := 0.45 # kuşaktakilerin oranı

var amount := 0.0
var sky_shader := ShaderMaterial.new()
var single: MeshInstance3D
var single_way := Vector3.UP


## up: göğün tepesi; ufkun altına yıldız konmaz
func setup(up: Vector3) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 41
	sky_shader.shader = preload("res://planet/planet_stars.gdshader")
	var quad := QuadMesh.new()
	quad.material = sky_shader
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = COUNT
	custom_aabb = AABB(Vector3.ONE * -FAR * 1.1, Vector3.ONE * FAR * 2.2)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pole := up.cross(Vector3(0.3, 0.8, 0.5)).normalized().rotated(up, 0.9) * 0.8 + up * 0.45 # kuşağın ekseni
	pole = pole.normalized()
	var i := 0
	while i < COUNT:
		var way := Vector3(random.randfn(), random.randfn(), random.randfn()).normalized()
		var in_band := random.randf() < BAND
		if in_band:
			way = (way - pole * way.dot(pole) * 0.86).normalized()
		if way.dot(up) < -0.02:
			continue
		var bright := pow(random.randf(), 7.0 if in_band else 3.6)
		multimesh.set_instance_transform(i, facing(way, lerpf(SIZE.x, SIZE.y, bright)))
		multimesh.set_instance_custom_data(i, Color(random.randf() * 0.9, random.randf(), pow(random.randf(), 2.0), 0.4 + 0.6 * bright))
		i += 1


static func facing(way: Vector3, size: float) -> Transform3D:
	var side := way.cross(Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(side, side.cross(way), -way).scaled_local(Vector3.ONE * size * FAR), way * FAR)


## Tek yıldız: önce sönük, light_single ile yanar
func add_star(way: Vector3) -> void:
	single_way = way
	single = MeshInstance3D.new()
	var quad := QuadMesh.new()
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.albedo_texture = flare()
	look.albedo_color = Color.BLACK
	look.disable_fog = true
	quad.material = look
	single.mesh = quad
	single.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(single)
	single.transform = facing(way, 0.21)


func light_single(value: float) -> void:
	(single.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color = Color(0.72, 0.86, 1.0) * value


## Ortası parlak, dört ince ışınlı yıldız
static func flare() -> ImageTexture:
	var size := 256
	var image := Image.create(size, size, true, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var at := Vector2(x + 0.5, y + 0.5) / size * 2.0 - Vector2.ONE
			var r := at.length()
			var ray := exp(-absf(at.x) * 60.0) * exp(-absf(at.y) * 4.0) + exp(-absf(at.y) * 60.0) * exp(-absf(at.x) * 4.0)
			var light := (exp(-r * r * 420.0) * 1.6 + 0.22 * exp(-r * r * 22.0) + 0.55 * ray) * smoothstep(1.0, 0.6, r)
			image.set_pixel(x, y, Color(light, light, light))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	visible = camera != null and camera.projection == Camera3D.PROJECTION_PERSPECTIVE
	if visible:
		global_position = camera.global_position
		sky_shader.set_shader_parameter("amount", amount)
