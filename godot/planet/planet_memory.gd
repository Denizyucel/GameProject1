# Tek bir donmuş anı (Act III, Hafıza Mahzeni'nin bir kanadında, rün halkasının içinde): buzdan figürler (assets/memories,
# Meshy, dokusuz; görünüşü planet_memory.gdshader). set_life 0 → 1: zaman akmaya başlayınca içleri aydınlanır.
# Kendi +z'si salona (gelen oyuncuya) bakar. Ne zaman ne olacağı planet_memories.gd'de.

class_name PlanetMemory
extends Node3D

const DIR := "res://assets/memories/"
const SHADER := preload("res://planet/planet_memory.gdshader")
const TALL := {"anne": 2.15, "cocuk-ruhkiran": 1.6, "cocuk-x": 1.15} # boyları (m); X diz çökmüş
const MODEL_TALL := 0.951
const BLUE := Color(0.5, 0.74, 1.0)
const GOLD := Color(1.0, 0.72, 0.28)

static var shapes := {} # model adı → normalleri hesaplanmış mesh

var materials: Array[ShaderMaterial] = []
var light := OmniLight3D.new()
var life := 0.0
var shine := 0.0 # sıradaki anıysa ışığı nabız gibi atar (0..1)
var hands: MeshInstance3D # X'in avucundaki ışık


func _ready() -> void:
	light.light_color = BLUE
	light.omni_range = 7.0
	light.position = Vector3(0, 2.6, 1.8)
	add_child(light)


## Figürü koy: at = (sağ, öne) m, turn = salona bakıştan sapma (derece). faint: neredeyse görünmez (artık burada değil)
func add_figure(file: String, at: Vector2, turn: float, faint := 0.0) -> void:
	var figure := MeshInstance3D.new()
	figure.name = file
	figure.mesh = shape(file)
	var size: float = TALL[file] / MODEL_TALL
	figure.scale = Vector3.ONE * size
	figure.position = Vector3(at.x, TALL[file] / 2.0, at.y)
	figure.rotation_degrees.y = turn
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("noise", PlanetMaterials.noise_cube())
	material.set_shader_parameter("faint", faint)
	figure.material_override = material
	materials.append(material)
	add_child(figure)


## X'in avucundaki küçük ışık (soluk mavi: ölü kuş; altın: ilk mühür)
func add_spark(at: Vector2, turn: float, color: Color, size: float) -> void:
	var spot := QuadMesh.new()
	spot.size = Vector2.ONE * size
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.albedo_texture = PlanetHome.soft_spot()
	material.albedo_color = color
	spot.material = material
	hands = MeshInstance3D.new()
	hands.mesh = spot
	hands.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var reach := Vector3(0, 0.62 * TALL["cocuk-x"], 0.29).rotated(Vector3.UP, deg_to_rad(turn))
	hands.position = Vector3(at.x, 0, at.y) + reach
	add_child(hands)
	var glow := OmniLight3D.new()
	glow.light_color = color
	glow.light_energy = 0.9
	glow.omni_range = 2.2
	hands.add_child(glow)


func set_life(amount: float) -> void:
	life = amount
	for material in materials:
		material.set_shader_parameter("life", amount)


func _process(delta: float) -> void:
	var want := maxf(shine * (1.0 + sin(Time.get_ticks_msec() / 1000.0 * 2.0) * 0.2), life * 1.3)
	light.light_energy = lerpf(light.light_energy, 0.5 + want * 1.6, 1.0 - exp(-3.0 * delta))


## Meshy'nin dokusuz modelinde yüzey yönleri (normal) yok: ışık düz beyaz görünür. Bir kez hesaplanır
static func shape(file: String) -> Mesh:
	if not shapes.has(file):
		var scene: Node = (load(DIR + file + ".glb") as PackedScene).instantiate()
		var source: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
		var tool := SurfaceTool.new()
		tool.create_from(source.mesh, 0)
		tool.deindex()
		tool.generate_normals()
		tool.index()
		shapes[file] = tool.commit()
		scene.free()
	return shapes[file]
