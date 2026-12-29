# Sis Kulübesi'nin çevresi (Act III; planet_act3.gd): ikizlerin çocukluk evi. Evin kendisi gezegenin yapılarından; burada
# konanlar: havada donmuş salıncak, boylarının çizildiği direk, annelerinin mezarı, evin yanındaki bodrum kapağı, havada
# asılı yapraklar ve yerde sürünen sis. Mezar taşı dışında hepsi kodla. Yerler evin ortasına göre (x, z) m: +z evin kapısı,
# -x Ravensgate'ten gelinen yan. Her iz (Clue) bulunana kadar mavi (özgür ruh) parlar.

class_name PlanetHome
extends Node3D

const SWING_AT := Vector2(-9.5, 6.5)
const SWING_ANGLE := 0.75 # salıncağın donduğu açı (radyan)
const POST_AT := Vector2(-1.7, 6.6)
const GRAVE_AT := Vector2(-6.0, -10.5)
const HATCH_AT := Vector2(-3.55, -1.0) # kapağın eve dayandığı kenar
const HATCH_SIZE := Vector3(1.9, 0.95, 2.1) # eni (duvar boyunca), duvardaki yüksekliği, duvardan uzunluğu (m)
const HATCH_OPEN := 2.0 # kanatların açılma açısı (radyan)
const GRAVE := "res://planet/buildings/grave_0.glb"
const BLUE := Color(0.45, 0.7, 1.0)
const LEAVES := 340
const LEAVES_REACH := 17.0
const LEAF_KINDS := ["lfOak", "lfMaple"]
const MIST := 26 # sis parçaları
const MIST_REACH := 26.0
const STEPS_SHADER := preload("res://planet/planet_hatch.gdshader")

static var wood: StandardMaterial3D
static var stone: StandardMaterial3D
static var iron: StandardMaterial3D


## Bulunacak bir iz: yeri, bulunduğu uzaklık, mavi ışığı
class Clue extends Node3D:
	var key := ""
	var reach := 2.6
	var found := false
	var light := OmniLight3D.new()
	var glow := MeshInstance3D.new()
	var age := 0.0

	func _ready() -> void:
		light.light_color = BLUE
		light.omni_range = 5.5
		add_child(light)
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * 1.5
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		material.disable_fog = true
		material.albedo_texture = PlanetHome.soft_spot()
		quad.material = material
		glow.mesh = quad
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(glow)

	func _process(delta: float) -> void:
		age += delta
		var want := 0.12 if found else 0.75 + sin(age * 2.2) * 0.25
		light.light_energy = lerpf(light.light_energy, want * 2.2, 1.0 - exp(-3.0 * delta))
		(glow.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color = BLUE * (light.light_energy * 0.3)


var world: Node3D # planet_world.gd
var house := Vector3.UP # evin yeri (yön)
var found_house := false
var place := Transform3D.IDENTITY # evin ortası: +y yukarı, +z kapısı
var clues: Array[Clue] = []
var hatch := Node3D.new()
var hatch_leaves: Array[Node3D] = []
var hatch_glow: ShaderMaterial
var hatch_light := OmniLight3D.new()


func _ready() -> void:
	if not find_house():
		return
	prepare_materials()
	add_swing()
	add_post()
	add_grave()
	add_hatch()
	add_frozen_leaves()
	add_mist()


func find_house() -> bool:
	for list: Array in world.objects.blocks.values():
		for box: Array in list:
			if box[6] == "lodge" and (box[0] as Vector3).normalized().distance_to(house) * world.planet.radius < 12.0:
				place = Transform3D(Basis(box[1], box[3], box[2]), box[0])
				found_house = true
	return found_house


static func prepare_materials() -> void:
	if wood:
		return
	wood = textured("tahta", Color(0.62, 0.52, 0.42), 0.8)
	stone = textured("tas_duvar", Color(0.8, 0.8, 0.82), 0.6)
	iron = textured("demir", Color(0.35, 0.35, 0.38), 1.0)


static func textured(key: String, tint: Color, scale: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 0.85
	var path := PlanetMaterials.TEXTURE_DIR + key + "/"
	if ResourceLoader.exists(path + "color.jpg"):
		material.albedo_texture = load(path + "color.jpg")
		material.normal_enabled = true
		material.normal_texture = load(path + "normal.jpg")
		material.uv1_triplanar = true
		material.uv1_scale = Vector3.ONE * scale
	return material


## Ortası parlak, kenarı siyah yumuşak benek (toplamalı)
static func soft_spot() -> GradientTexture2D:
	var texture := PlanetBoss.gradient_texture([0.0, 0.25, 1.0], [Color.WHITE, Color(0.32, 0.32, 0.32), Color.BLACK], 64)
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


## Evin ortasına göre (x, z) noktasının zemindeki yeri, dünyada
func on_floor(at: Vector2) -> Vector3:
	return world.planet.surface_point((place * Vector3(at.x, 0, at.y)).normalized())


## Yerde duran, yere göre dik düğüm; turn: evin kapı yönünden dönüşü (radyan)
func stand(node: Node3D, at: Vector2, turn := 0.0) -> Node3D:
	add_child(node)
	var spot := on_floor(at)
	node.global_transform = Transform3D(PlanetMove.surface_basis(spot.normalized(), place.basis.z.rotated(place.basis.y, turn)), spot)
	return node


func add_box(parent: Node3D, size: Vector3, at: Vector3, material: Material, turn := Vector3.ZERO) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	box.material = material
	var part := MeshInstance3D.new()
	part.mesh = box
	part.position = at
	part.rotation = turn
	parent.add_child(part)
	return part


func add_clue(parent: Node3D, key: String, at: Vector3, reach: float) -> void:
	var clue := Clue.new()
	clue.key = key
	clue.name = key.capitalize()
	clue.reach = reach
	clue.position = at
	parent.add_child(clue)
	clues.append(clue)


## Yürümeyi durduran kutu (yarı boylar, m)
func block(node: Node3D, half: Vector2, offset := Vector3.ZERO) -> void:
	var at := node.global_transform * offset
	world.objects.add_block([at, node.global_basis.x, node.global_basis.z, node.global_basis.y, half.x, half.y, "crates"])


## İki ayaklı salıncak: ipler ve tahtası en yüksek anında donmuş, yanındaki boş duruyor
func add_swing() -> void:
	var frame := stand(Node3D.new(), SWING_AT, -PI / 2 + 0.35)
	frame.name = "Salincak"
	const TOP := 2.7
	const HALF := 1.55
	for side: float in [-1.0, 1.0]:
		for lean: float in [-1.0, 1.0]: # ters V ayaklar
			add_box(frame, Vector3(0.13, TOP + 0.35, 0.13), Vector3(side * HALF, TOP / 2.0 - 0.1, lean * 0.42), wood, Vector3(-lean * 0.31, 0, 0))
	add_box(frame, Vector3(HALF * 2.0 + 0.5, 0.15, 0.15), Vector3(0, TOP, 0), wood)
	for entry: Array in [[-0.72, 0.0], [0.72, SWING_ANGLE]]:
		var seat := Node3D.new()
		seat.position = Vector3(entry[0], TOP, 0)
		seat.rotation.x = -float(entry[1])
		frame.add_child(seat)
		for rope: float in [-0.24, 0.24]:
			add_box(seat, Vector3(0.025, 2.1, 0.025), Vector3(rope, -1.05, 0), iron)
		add_box(seat, Vector3(0.58, 0.05, 0.24), Vector3(0, -2.1, 0), wood)
	block(frame, Vector2(HALF + 0.1, 0.5))
	add_clue(frame, "salincak", Vector3(0.72, 1.15, 1.45), 3.4)


## Annelerinin boylarını çizdiği direk: yan yana iki sıra çentik, hep aynı yükseklikte
func add_post() -> void:
	var post := stand(Node3D.new(), POST_AT, 0.0)
	post.name = "Cizgiler"
	add_box(post, Vector3(0.26, 2.0, 0.2), Vector3(0, 0.85, 0), wood)
	add_box(post, Vector3(0.36, 0.09, 0.3), Vector3(0, 1.88, 0), wood)
	var mark := StandardMaterial3D.new()
	mark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mark.albedo_color = Color(0.75, 0.87, 1.0)
	for i in 7: # üç yaşından dokuz yaşına
		for side: float in [-0.06, 0.06]:
			add_box(post, Vector3(0.09, 0.014, 0.01), Vector3(side, 0.78 + i * 0.075, 0.103), mark)
	block(post, Vector2(0.2, 0.2))
	add_clue(post, "cizgiler", Vector3(0, 1.1, 0.35), 2.6)


func add_grave() -> void:
	var grave := MeshInstance3D.new()
	grave.name = "Mezar"
	grave.mesh = PlanetDecor.load_mesh(GRAVE)
	stand(grave, GRAVE_AT, -PI / 2 - 0.25)
	block(grave, Vector2(0.5, 0.3))
	add_clue(grave, "mezar", Vector3(0, 0.8, 0.7), 2.8)


## Evin duvarına yaslı, eğik bodrum kapağı: taş çerçeve, iki tahta kanat, altında mavi ışıklı basamaklar
func add_hatch() -> void:
	hatch.name = "Kapak"
	stand(hatch, HATCH_AT, -PI / 2) # +z evden uzağa
	var size := HATCH_SIZE
	var slope := atan2(size.y - 0.2, size.z)
	var length := Vector2(size.y - 0.2, size.z).length()
	for side: float in [-1.0, 1.0]: # yan duvarlar: yamuk (üçgen kama + alt taş)
		var cheek := MeshInstance3D.new()
		var wedge := PrismMesh.new()
		wedge.left_to_right = 0.0
		wedge.size = Vector3(size.z + 0.15, size.y - 0.12, 0.24)
		wedge.material = stone
		cheek.mesh = wedge
		cheek.rotation.y = -PI / 2 # kamanın dik kenarı duvarda
		cheek.position = Vector3(side * (size.x / 2.0 + 0.12), 0.12 + (size.y - 0.12) / 2.0, size.z / 2.0)
		hatch.add_child(cheek)
		add_box(hatch, Vector3(0.24, 0.8, size.z + 0.15), Vector3(side * (size.x / 2.0 + 0.12), -0.28, size.z / 2.0), stone)
	add_box(hatch, Vector3(size.x + 0.48, 0.75, 0.24), Vector3(0, -0.2, size.z + 0.12), stone)
	# Kapakların altı: aşağı inen basamakların resmi
	var steps := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(size.x, length)
	hatch_glow = ShaderMaterial.new()
	hatch_glow.shader = STEPS_SHADER
	quad.material = hatch_glow
	steps.mesh = quad
	steps.position = Vector3(0, (size.y + 0.2) / 2.0 - 0.1, size.z / 2.0)
	steps.rotation.x = -PI / 2 + slope
	hatch.add_child(steps)
	var lid := Node3D.new() # kanatların düzlemi
	lid.position = Vector3(0, (size.y + 0.2) / 2.0, size.z / 2.0)
	lid.rotation.x = slope
	hatch.add_child(lid)
	for side: float in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.position.x = side * size.x / 2.0
		lid.add_child(hinge)
		add_box(hinge, Vector3(size.x / 2.0 - 0.015, 0.07, length), Vector3(-side * size.x / 4.0, 0, 0), wood)
		for band: float in [-0.65, 0.65]:
			add_box(hinge, Vector3(size.x / 2.0 - 0.1, 0.085, 0.09), Vector3(-side * size.x / 4.0, 0, band), iron)
		hatch_leaves.append(hinge)
	hatch_light.light_color = BLUE
	hatch_light.light_energy = 0.0
	hatch_light.omni_range = 9.0
	hatch_light.position = Vector3(0, 1.3, size.z * 0.6)
	hatch.add_child(hatch_light)
	block(hatch, Vector2(size.x / 2.0 + 0.25, size.z / 2.0 + 0.1), Vector3(0, 0, size.z / 2.0))


## Merdivenin başı: kapağın evden uzak kenarı
func hatch_mouth() -> Vector3:
	return hatch.global_transform * Vector3(0, 0, HATCH_SIZE.z)


## Açılmış kapak, beklemeden (planet_world.gd start_act = 6)
func open_at_once() -> void:
	for i in 2:
		hatch_leaves[i].rotation.z = HATCH_OPEN * [1.0, -1.0][i]
	hatch_light.light_energy = 3.5
	hatch_glow.set_shader_parameter("strength", 1.0)


## Yer sarsılır, kanatlar iki yana açılır, aşağıdan mavi ışık çıkar
func open_hatch() -> void:
	PlanetCamera.shake(1.0)
	var tween := create_tween().set_parallel()
	for i in 2:
		tween.tween_property(hatch_leaves[i], "rotation:z", HATCH_OPEN * [1.0, -1.0][i], 1.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(hatch_light, "light_energy", 3.5, 1.8)
	tween.tween_method(func(value: float) -> void: hatch_glow.set_shader_parameter("strength", value), 0.0, 1.0, 1.8)
	await get_tree().create_timer(1.0).timeout
	PlanetCamera.shake(0.7) # kanatlar çerçeveye çarptı


## Düşerken donmuş yapraklar: hiç kıpırdamazlar
func add_frozen_leaves() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 9
	for kind: String in LEAF_KINDS:
		var file := PlanetMaterials.LEAF_DIR + kind + ".png"
		if not ResourceLoader.exists(file):
			continue
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * 0.34
		var material := StandardMaterial3D.new()
		material.albedo_texture = load(file)
		material.albedo_color = Color(1.25, 1.0, 0.85)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		quad.material = material
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = quad
		many.instance_count = LEAVES / LEAF_KINDS.size()
		for i in many.instance_count:
			var angle := random.randf() * TAU
			var reach := sqrt(random.randf_range(0.12, 1.0)) * LEAVES_REACH
			var spot := on_floor(Vector2.from_angle(angle) * reach)
			var turn := Basis.from_euler(Vector3(random.randf(), random.randf(), random.randf()) * TAU)
			many.set_instance_transform(i, Transform3D(turn, spot + place.basis.y * random.randf_range(0.4, 5.5)))
		var leaves := MultiMeshInstance3D.new()
		leaves.name = "DonmusYapraklar_" + kind
		leaves.multimesh = many
		leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		leaves.top_level = true
		add_child(leaves)


## Yerde ağır ağır süzülen büyük, yumuşak sis parçaları
func add_mist() -> void:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(MIST_REACH, 0.4, MIST_REACH)
	process.gravity = Vector3.ZERO
	process.direction = Vector3(1, 0, 0.3)
	process.spread = 25.0
	process.initial_velocity_min = 0.15
	process.initial_velocity_max = 0.4
	process.scale_min = 0.7
	process.scale_max = 1.4
	process.color = Color(1, 1, 1, 0.3)
	var fade := PlanetBoss.gradient_texture([0.0, 0.25, 0.75, 1.0], [Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)], 64)
	process.color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2(11, 3.6)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.albedo_color = PlanetLight.MIST["color"]
	var spot := PlanetBoss.gradient_texture([0.0, 0.4, 1.0], [Color.WHITE, Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)], 128)
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(0.5, 0.5)
	spot.fill_to = Vector2(1.0, 0.5)
	material.albedo_texture = spot
	quad.material = material
	var mist := GPUParticles3D.new()
	mist.name = "Sis"
	mist.amount = MIST
	mist.lifetime = 16.0
	mist.preprocess = 16.0
	mist.local_coords = true
	mist.process_material = process
	mist.draw_pass_1 = quad
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist.visibility_aabb = AABB(-Vector3.ONE * 40, Vector3.ONE * 80)
	stand(mist, Vector2.ZERO)
	mist.position += mist.basis.y * 1.2
