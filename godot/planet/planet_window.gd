# Görüş penceresi: izometrikte bir ev karakterin önüne girince, karakterin çevresinde noktalı silinir (kütüphanedekinin bütün
# yapılar için olanı; planet_hole.gdshaderinc). Karakterin önünü bir yamaç kapatınca aynı pencere zeminde açılır (ground_strength). TPS'te gerekmez: orada kamera duvara gelince yaklaşır.
# Pahalı olan silme kodu yalnızca pencere açıkken takılır: kaplamalar (planet_surface.gdshader) pencereli haline döner, düz
# malzemeler (cam, lamba...) sade bir kopyayla değişir; kapanınca hepsi eski haline. planet_world.gd "Pencere" diye ekler.
# Ağaçların penceresi ayrı ve hep açık (aim_trees): karakterin üstündeki dallar iki kamerada da silinir; TPS'te kameranın dibindekiler de.

class_name PlanetWindow
extends Node

const CHEST := 1.0
const RADIUS := 4.6 # ekranda (m): çevresindeki düşmanlar da görünsün
const OPEN_SPEED := 4.0
const CHECK_EVERY := 0.12 # sn
const LOOK := 20.0 # önünde ev var mı: kameraya doğru bu kadar bakılır (yatay, m)
const LOOK_STEP := 1.5
const SLOPE_LOOK := 104.0 # önünde yamaç var mı: kameraya kadar
const SLOPE_STEP := 2.0
const BACK_MOST := 240.0 # kamera en çok bu kadar geri çekilir (m)
const BACK_STEP := 15.0
const PLAIN := preload("res://planet/planet_hole_plain.gdshader")
const SKIP := ["library", "bridge", "gate", "lamp", "bench", "fence"] # kütüphanenin penceresi kendinde (planet_library.gd)
const TALL := {"fountain": 7.0, "angel": 4.0} # ince ama uzun: karakterin bu kadar önündeyken (m) onu bütünüyle örtebilir
const TREE_RADIUS := [5.4, 1.7] # [izometrik: çevredeki düşmanlar da görünsün, TPS]; ekranda, karakterin uzaklığında (m)
const TREE_FADED := [0.93, 0.8]

var world: Node3D # planet_world.gd
var surfaces := {} # kaplama malzemesi → asıl gölgelendiricisi (tek ya da çift yüzlü)
var plains: Array = [] # [mesh, yüzey, eski malzeme, pencereli kopya]
var own_holes: Array[ShaderMaterial] = [] # kapı fenerleri, güller, çeşmenin suyu: pencere kodu hep içlerinde, yalnızca ayarı verilir
var strength := 0.0
var covered := false
var check_left := 0.0
var ground: ShaderMaterial # zemin (planet.gd); dokusuz zeminde yok
var ground_shaders: Array[Shader] = [] # [asıl, pencereli]
var ground_strength := 0.0
var behind_slope := false
var warming := false


func _ready() -> void:
	var objects: PlanetObjects = world.objects
	var copies := {}
	for k in objects.kinds.size():
		if objects.kinds[k] in SKIP or not objects.blocking[k]:
			continue
		for mesh: Mesh in objects.meshes[k] + objects.far_meshes[k]:
			if mesh:
				collect(mesh, copies)
	if world.planet.textured:
		ground = world.planet.ground_material
		var open := Shader.new()
		open.code = ground.shader.code.replace("//WINDOW", "#define WINDOW")
		ground_shaders = [ground.shader, open]
	warm_up()


## Pencereli kaplamalar açılışta bir kez çizilir (kesik kapalı): ekran kartı onları o sırada derler. Yoksa oyuncu ilk kez bir
## evin arkasına geçince oyun bir saniye kadar takılıyordu.
func warm_up() -> void:
	warming = true
	swap(true)
	swap_ground(true)
	for i in 3:
		await get_tree().process_frame
	warming = false
	if strength == 0.0:
		swap(false)
	if ground_strength == 0.0:
		swap_ground(false)


func collect(mesh: Mesh, copies: Dictionary) -> void:
	for i in mesh.get_surface_count():
		var old := mesh.surface_get_material(i)
		if PlanetMaterials.is_surface(old):
			surfaces[old] = old.shader
		elif old is ShaderMaterial and old.resource_name in ["fenerDuvar", "gul", "cesmeSu", "cesmeAkar"] and old not in own_holes:
			own_holes.append(old)
		elif old is StandardMaterial3D:
			if not copies.has(old):
				copies[old] = plain_copy(old)
			plains.append([mesh, i, old, copies[old]])


func plain_copy(old: StandardMaterial3D) -> ShaderMaterial:
	var copy := ShaderMaterial.new()
	copy.shader = PLAIN
	copy.set_shader_parameter("color", old.albedo_color)
	copy.set_shader_parameter("albedo_map", old.albedo_texture)
	copy.set_shader_parameter("metallic", old.metallic)
	copy.set_shader_parameter("roughness", old.roughness)
	if old.emission_enabled:
		copy.set_shader_parameter("emission", old.emission)
		copy.set_shader_parameter("emission_map", old.emission_texture)
		copy.set_shader_parameter("emission_energy", old.emission_energy_multiplier)
	if old.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
		copy.set_shader_parameter("cutoff", old.alpha_scissor_threshold)
	return copy


## Karakterle kamera arasında ev var mı: kameraya doğru yatayda ilerleyip yapı kutularına bakılır; çeşme ve melek ayrıca
func is_covered() -> bool:
	var player: PlanetPlayer = world.player
	var way := PlanetMove.tangent(player.direction, world.camera.global_basis.z)
	var s := LOOK_STEP
	while s <= LOOK:
		if world.objects.wall_at((player.direction * world.planet.radius + way * s).normalized()):
			return true
		s += LOOK_STEP
	var aside := way.cross(player.direction)
	for box: Array in world.objects.nearby:
		if TALL.has(box[6]):
			var rel: Vector3 = box[0] - player.global_position
			if rel.dot(way) > 0.0 and rel.dot(way) < TALL[box[6]] and absf(rel.dot(aside)) < 0.9:
				return true
	return false


## Göğsünden kameraya giden çizgi bir yamacın içinden geçiyor mu
func is_behind_slope() -> bool:
	var planet: Planet = world.planet
	if planet.spiral: # kulenin içi, zirve: orada yamaç yok
		return false
	var way: Vector3 = world.camera.global_basis.z
	var from: Vector3 = world.player.global_position + world.player.direction * CHEST
	var s := SLOPE_STEP
	while s <= SLOPE_LOOK:
		var at := from + way * s
		var height := at.length() - planet.radius
		if height > planet.HIGHEST:
			return false
		if planet.height_at(at.normalized()) > height:
			return true
		s += SLOPE_STEP
	return false


## İzometrik kamera karakterden 104 m uzakta: daha yüksek bir dağ kameraya kadar uzanır, önden kesilmiş ve içi boş görünürdü. O zaman kamera
## dağın dışına kadar geri çekilir. Ortografik kamerada uzaklık görüntüyü değiştirmez; gölgenin uzaklığı burada, sis planet_light.gd'de ona uyar.
func step_back() -> void:
	var camera: PlanetCamera = world.camera
	var planet: Planet = world.planet
	var back := 0.0
	if not camera.third_person and camera.current and not planet.spiral:
		var z := camera.global_basis.z
		var near := camera.global_position - z * camera.farther * sqrt(3.0)
		var tall := camera.size * 0.5
		var wide := tall * camera.get_viewport().get_visible_rect().size.aspect()
		for x: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			for y: float in [-1.0, 0.0, 1.0]:
				var from := near + camera.global_basis.x * x * wide + camera.global_basis.y * y * tall
				while back < BACK_MOST:
					var at := from + z * back
					if planet.height_at(at.normalized()) + 3.0 < at.length() - planet.radius:
						break
					back += BACK_STEP
	var farther := back / sqrt(3.0)
	if camera.farther != farther:
		world.sun.directional_shadow_max_distance += back - camera.farther * sqrt(3.0)
		camera.farther = farther


func open_ground(delta: float) -> void:
	if ground == null:
		return
	var before := ground_strength
	ground_strength = move_toward(ground_strength, 1.0 if behind_slope else 0.0, OPEN_SPEED * delta)
	if (ground_strength > 0.0) != (before > 0.0) and not warming:
		swap_ground(ground_strength > 0.0)
	if ground_strength > 0.0:
		aim(ground, world.player.global_position + world.player.direction * CHEST, ground_strength)
		ground.set_shader_parameter("hole_faded", 0.95) # yamacın iki yüzü üst üste: noktalar daha seyrek


func swap_ground(open: bool) -> void:
	if ground:
		ground.shader = ground_shaders[1 if open else 0]


## Karakterle kamera arasındaki dallar (sürgünler ve gövdeler; planet_materials.gd tree_materials)
func aim_trees() -> void:
	var kind := 1 if world.camera.third_person else 0
	for material in PlanetMaterials.tree_materials:
		material.set_shader_parameter("hole_strength", 1.0)
		material.set_shader_parameter("hole_center", world.player.global_position + world.player.direction * CHEST)
		material.set_shader_parameter("hole_radius", TREE_RADIUS[kind])
		material.set_shader_parameter("hole_faded", TREE_FADED[kind])
		material.set_shader_parameter("hole_perspective", float(kind))
		material.set_shader_parameter("camera_back", world.camera.global_basis.z)


func _process(delta: float) -> void:
	aim_trees()
	check_left -= delta
	if check_left <= 0.0:
		check_left = CHECK_EVERY
		covered = not world.camera.third_person and is_covered()
		behind_slope = not world.camera.third_person and is_behind_slope()
		step_back()
	open_ground(delta)
	var before := strength
	strength = move_toward(strength, 1.0 if covered else 0.0, OPEN_SPEED * delta)
	if (strength > 0.0) != (before > 0.0):
		swap(strength > 0.0)
	if strength == 0.0:
		if before > 0.0:
			close_own_holes()
		return
	var center: Vector3 = world.player.global_position + world.player.direction * CHEST
	for material: ShaderMaterial in surfaces:
		aim(material, center)
	for material in own_holes:
		aim(material, center)
	var done := {}
	for entry: Array in plains:
		if not done.has(entry[3]):
			done[entry[3]] = true
			aim(entry[3], center)


func aim(material: ShaderMaterial, center: Vector3, open := strength) -> void:
	material.set_shader_parameter("hole_strength", open)
	material.set_shader_parameter("hole_center", center)
	material.set_shader_parameter("hole_radius", RADIUS)
	material.set_shader_parameter("camera_back", world.camera.global_basis.z)


func swap(open: bool) -> void:
	for material: ShaderMaterial in surfaces:
		material.shader = PlanetMaterials.window_shader(material.get_meta("mode")) if open else surfaces[material]
	for entry: Array in plains:
		(entry[0] as Mesh).surface_set_material(entry[1], entry[3] if open else entry[2])


func close_own_holes() -> void:
	for material in own_holes:
		material.set_shader_parameter("hole_strength", 0.0)


## Malzemeler paylaşılıyor: sahne kapanırken eski haline
func _exit_tree() -> void:
	close_own_holes()
	for material in PlanetMaterials.tree_materials:
		material.set_shader_parameter("hole_strength", 0.0)
	if strength > 0.0 or warming:
		swap(false)
