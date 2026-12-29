# Gezegenin otları: odağın (oyuncu) çevresindeki 40 m'lik dairede üç boyutlu ot tutamları. Tutamları tek tek yerleştiren
# kod yok: planet_grass.gdshader her tutamın yerini ekran kartında arazi verisinden bulur. Burada yalnızca öbekler var:
# ~8 m'lik kareler halinde 11 x 11 MultiMeshInstance3D (öbek ekranda değilse hiç çizilmez); karakter bir öbek ilerleyince
# öbeklerin sırası kayar. Hepsi aynı MultiMesh'i paylaşır. Çizimler: tools/textures/make_grass.mjs (yoksa ot çizilmez).

class_name PlanetGrass
extends Node3D

const TUFTS := "res://textures/yaprak/ot.png"
const PER_CELL := 16 # arazi hücresinin (~5.1 m) bir kenarına düşen tutam: ~0.3 m'de bir
const SIDE := 24 # öbeğin bir kenarındaki tutam
const PATCHES := 11 # tek sayı: karakterinki ortada
const REACH := 40.0 # m
# Zemin türü başına yoğunluk (0-1) ve boy (m); sıra planet.gd GROUND:
#            çimen yaprak orman k.orman yol kald. taş batak. funda tarla kum  kaya
const DENSITY := [1.0, 0.12, 0.2, 0.14, 0.0, 0.0, 0.0, 0.8, 0.9, 0.0, 0.07, 0.08]
const TALL := [0.34, 0.3, 0.34, 0.32, 0.2, 0.2, 0.2, 0.6, 0.36, 0.2, 0.42, 0.24]

@export var planet: Planet
@export var focus: Node3D

var material: ShaderMaterial
var patches: Array[MultiMeshInstance3D] = []
var middles := PackedVector3Array() # öbeklerin ortası (dünya)
var face := -1
var center := Vector2i(1 << 20, 0) # karakterin öbeği


func _ready() -> void:
	if planet == null:
		planet = Planet.active
	if not ResourceLoader.exists(TUFTS):
		push_warning("Ot çizimi yok: node tools/textures/make_grass.mjs, sonra godot --headless --path godot --import")
		set_process(false)
		return
	material = ShaderMaterial.new()
	material.shader = load("res://planet/planet_grass.gdshader")
	var values := {"tufts": load(TUFTS), "kinds": planet.data_textures()[0], "heights": planet.data_textures()[1],
		"noise_cube": PlanetMaterials.noise_cube(), "radius": float(planet.radius), "grid": float(planet.grid),
		"per_cell": float(PER_CELL), "side": SIDE, "reach": REACH,
		"density": PackedFloat32Array(DENSITY), "tall": PackedFloat32Array(TALL)}
	var colors := PackedVector3Array()
	for i in Planet.GROUND.size():
		var toward := Color.html(Planet.GROUND_TONE.get(i, Planet.GROUND[i][2])).srgb_to_linear()
		var color := toward
		if planet.textured:
			color = PlanetMaterials.average(Planet.GROUND_TEXTURES[i], null).lerp(toward, Planet.GROUND_TINT[i])
		colors.append(Vector3(color.r, color.g, color.b))
	values["ground_color"] = colors
	for key in values:
		material.set_shader_parameter(key, values[key])
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = make_tuft()
	multimesh.instance_count = SIDE * SIDE # yerlerini gölgelendirici bulur
	for i in SIDE * SIDE:
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
	for i in PATCHES * PATCHES:
		var patch := MultiMeshInstance3D.new()
		patch.multimesh = multimesh
		patch.material_override = material
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(patch)
		patches.append(patch)
	middles.resize(patches.size())


## İki çapraz kart (1 m'lik; boyu gölgelendirici verir)
func make_tuft() -> ArrayMesh:
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for way in [Vector3(0.5, 0, 0), Vector3(0, 0, 0.5)]:
		var first := points.size()
		for corner in [[-1, 0], [1, 0], [1, 1], [-1, 1]]:
			points.append(way * corner[0] + Vector3.UP * corner[1])
			uvs.append(Vector2(0.5 + 0.49 * corner[0], 1 - corner[1]))
			normals.append(Vector3.UP)
		for k in [0, 1, 2, 0, 2, 3]:
			indices.append(first + k)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _process(_delta: float) -> void:
	if focus == null:
		return
	material.set_shader_parameter("focus", focus.global_position)
	var at := planet.grid_pos(focus.global_position.normalized())
	var here := Vector2i(int(at.y * PER_CELL / SIDE), int(at.z * PER_CELL / SIDE))
	if int(at.x) != face or here != center:
		face = int(at.x)
		center = here
		arrange()
	for i in patches.size(): # köşedeki öbekler dairenin dışında kalır
		patches[i].visible = middles[i].distance_to(focus.global_position) < REACH + 6.0


## Öbekleri karakterin çevresine diz; her birinin dünyadaki kutusu (ekranda olup olmadığı buna göre anlaşılır)
func arrange() -> void:
	material.set_shader_parameter("face", face)
	var cells := float(SIDE) / PER_CELL # öbek kaç arazi hücresi
	for i in patches.size():
		var at := center + Vector2i(i % PATCHES - PATCHES / 2, i / PATCHES - PATCHES / 2)
		patches[i].set_instance_shader_parameter("patch_at", Vector2(at))
		var middle := (Vector2(at) + Vector2(0.5, 0.5)) * cells / planet.grid * 2.0 - Vector2.ONE
		var point := planet.surface_point(Planet.cube_dir(face, middle.x, middle.y))
		middles[i] = point
		patches[i].custom_aabb = AABB(point - Vector3.ONE * 9.0, Vector3.ONE * 18.0)
