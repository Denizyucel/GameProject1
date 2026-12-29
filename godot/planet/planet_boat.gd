# Tekne (Act II'ye deniz geçişi): gövdesi kodla kurulur (model dosyası yok): kesitleri baştan kıça birleştirilen ahşap bir
# sandal, iki oturak, burnunda köz rengi fener (köz = oyuncunun tarafı). Yeri bir yönle tutulur (direction), pruvası facing'e
# bakar, deniz yüzeyinde hafifçe sallanır. Yolculuğu planet_act2.gd yönetir (glide).

class_name PlanetBoat
extends Node3D

const LENGTH := 4.8
const WIDTH := 1.7
const SEA := -0.25 # deniz yüzeyi (Planet.make_sea)
const DECK := 0.12 # içindeki tabanın deniz yüzeyinden yüksekliği (m)
const RINGS := 14
const RIBS := 10
const THICKNESS := 0.07
const EMBER := Color(1.0, 0.42, 0.16)
const WOOD_DIR := "res://textures/tahta/"

var planet: Planet
var direction := Vector3.UP
var facing := Vector3.FORWARD
var hull := Node3D.new() # sallanan kısım
var last := Vector3.ZERO
var speed := 0.0 # m/sn (sudaki iz için)


func _ready() -> void:
	add_child(hull)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.5, 0.62, 0.66) # dokusu kırmızıya kaçıyor: eski, gri ahşap
	wood.cull_mode = BaseMaterial3D.CULL_DISABLED
	if ResourceLoader.exists(WOOD_DIR + "color.jpg"):
		wood.albedo_texture = load(WOOD_DIR + "color.jpg")
		wood.roughness_texture = load(WOOD_DIR + "roughness.jpg")
		wood.normal_enabled = true
		wood.normal_texture = load(WOOD_DIR + "normal.jpg")
	add_mesh(make_hull(), wood)
	for z: float in [-1.1, 0.95]: # oturaklar; ortası Ruh Kıran'ın ayakta durduğu yer
		var bench := BoxMesh.new()
		bench.size = Vector3(half_width(z) * 2.0 - 0.1, 0.06, 0.34)
		add_mesh(bench, wood, Vector3(0, 0.36, z))
	var floor_mesh := BoxMesh.new()
	floor_mesh.size = Vector3(0.95, 0.04, LENGTH * 0.62)
	add_mesh(floor_mesh, wood, Vector3(0, DECK - 0.03, 0))
	add_lantern()
	apply_transform()


## Baştan kıça yarı genişlik: ortası geniş, iki ucu sivri
func half_width(z: float) -> float:
	var t := clampf(absf(z) / (LENGTH * 0.5), 0.0, 1.0)
	return WIDTH * 0.5 * sqrt(1.0 - pow(t, 2.4))


## Küpeştenin yüksekliği: uçlara doğru kalkar
func rim_height(z: float) -> float:
	return 0.5 + 0.42 * pow(absf(z) / (LENGTH * 0.5), 2.5)


## Gövde noktası: k = 0 sol küpeşte .. 1 sağ küpeşte, altı karinadan geçer; inset: iç yüz için içeri kaçma
func hull_point(z: float, k: float, inset: float) -> Vector3:
	var angle := PI * k
	var w := maxf(half_width(z) - inset, 0.0)
	var top := rim_height(z)
	var bottom := -0.3 + 0.35 * pow(absf(z) / (LENGTH * 0.5), 3.0) + inset
	return Vector3(-cos(angle) * w, top - pow(sin(angle), 0.75) * (top - bottom), z)


func make_hull() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in 2: # dış ve iç yüz
		var inset := THICKNESS * side
		for i in RINGS:
			for j in RIBS:
				quad(tool, func(a: int, b: int) -> Array:
					var z := (float(i + a) / RINGS - 0.5) * LENGTH
					var k := float(j + b) / RIBS
					return [hull_point(z, k, inset), Vector2(z, k * 1.9) * 0.55], side == 0)
	for i in RINGS: # küpeşte: iç ile dış yüz arasını kapatan çıta
		for k: float in [0.0, 1.0]:
			quad(tool, func(a: int, b: int) -> Array:
				var z := (float(i + a) / RINGS - 0.5) * LENGTH
				var p := hull_point(z, k, 0.0)
				var out := (0.05 if b == 0 else -THICKNESS - 0.03) * (-1.0 if k == 0.0 else 1.0)
				return [p + Vector3(out, 0.03, 0), Vector2(z, b * 0.2) * 0.55], k == 0.0)
	tool.generate_normals()
	tool.generate_tangents()
	return tool.commit()


func quad(tool: SurfaceTool, corner: Callable, flip: bool) -> void:
	var order := [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]
	if flip:
		order.reverse()
	for c: Array in order:
		var data: Array = corner.call(c[0], c[1])
		tool.set_uv(data[1])
		tool.add_vertex(data[0])


func add_mesh(mesh: Mesh, material: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	hull.add_child(node)
	return node


func add_lantern() -> void:
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.07, 0.07, 0.08)
	iron.metallic = 0.6
	iron.roughness = 0.6
	var bow := LENGTH * 0.5 - 0.12
	var top := rim_height(bow)
	var post := CylinderMesh.new()
	post.top_radius = 0.03
	post.bottom_radius = 0.045
	post.height = 1.0
	add_mesh(post, iron, Vector3(0, top + 0.4, bow))
	var ember := StandardMaterial3D.new()
	ember.albedo_color = EMBER
	ember.emission_enabled = true
	ember.emission = EMBER
	ember.emission_energy_multiplier = 3.0
	var flame := BoxMesh.new()
	flame.size = Vector3(0.13, 0.2, 0.13)
	add_mesh(flame, ember, Vector3(0, top + 1.0, bow))
	for y: float in [0.88, 1.12]: # fenerin tabanı ve kapağı
		var plate := BoxMesh.new()
		plate.size = Vector3(0.21, 0.04, 0.21)
		add_mesh(plate, iron, Vector3(0, top + y, bow))
	var light := OmniLight3D.new()
	light.light_color = EMBER
	light.light_energy = 1.6
	light.omni_range = 6.0
	light.position = Vector3(0, top + 1.0, bow)
	hull.add_child(light)


func place(at: Vector3, toward: Vector3) -> void:
	direction = at.normalized()
	facing = PlanetMove.tangent(direction, toward)
	if is_inside_tree():
		apply_transform()


func apply_transform() -> void:
	global_position = direction * (planet.radius + SEA)
	global_basis = PlanetMove.surface_basis(direction, facing)


## İçinde ayakta durulan nokta (dünyada)
func deck() -> Vector3:
	return hull.to_global(Vector3(0, DECK, 0))


func _process(delta: float) -> void:
	var moved := global_position.distance_to(last) / maxf(delta, 0.001)
	speed = lerpf(speed, moved if moved < 30.0 else 0.0, 1.0 - exp(-3.0 * delta)) # 30'dan hızlıysa öteki kıyıya ışınlandı
	last = global_position
	var sea: ShaderMaterial = (planet.get_node("Deniz") as MeshInstance3D).material_override
	sea.set_shader_parameter("boat_at", global_position)
	sea.set_shader_parameter("boat_way", facing)
	sea.set_shader_parameter("boat_speed", speed)
	var t := Time.get_ticks_msec() / 1000.0
	hull.rotation = Vector3(sin(t * 0.9) * 0.02, 0, sin(t * 1.3 + 0.7) * 0.03)
	hull.position.y = sin(t * 1.1) * 0.03


## heading yönünde length metre kayar (yavaş başlar / yavaş durur: ease), bu sırada pruvası turn_to'ya döner
func glide(heading: Vector3, length: float, time: float, ease_type: Tween.EaseType, turn_to: Vector3) -> Signal:
	var from := direction
	var bow := facing
	var angle := PlanetMove.tangent(from, bow).signed_angle_to(PlanetMove.tangent(from, turn_to), from)
	var tween := create_tween().set_parallel()
	tween.tween_method(func(gone: float) -> void:
		direction = (from * planet.radius + heading * gone).normalized()
		apply_transform(), 0.0, length, time).set_trans(Tween.TRANS_QUAD).set_ease(ease_type)
	tween.tween_method(func(turned: float) -> void: facing = PlanetMove.tangent(direction, bow.rotated(from, turned)),
			0.0, angle, minf(time, 3.0)).set_trans(Tween.TRANS_SINE)
	return tween.finished
