# Ebediyet Kulesi (Act IV; Hikaye.md: "gökyüzünü delen, baskıcı kule"): Ravensgate'in 230 m ötesinde sekizgen bir avlu,
# çevresinde sur, arka kenarında 262 m'lik altın kule. Modelleri, yerleri ve engelleri tools/planet/citadel.mjs yazar
# (buildings/kule_*.glb, citadel.json); meydanın taşı ve şehirden gelen yol arazide, hep orada.
# Ayna Tayfı yenilip mahzenden çıkılınca planet_act3.gd ekler: reveal() kısa ara sahnesinde yerden yükselir ve kalır
# (kendi kamerası var: izometrik ufku görmez), bitince revealed → planet_act4.gd. stand_up(): ara sahnesiz, hemen.
# İzometrikte oyuncuyla kameranın arasına giren duvar, burç ya da kule gizlenir, yerde izi kalır (yalnızca bakan gözden:
# engelleri durur).

class_name PlanetTower
extends Node3D

signal revealed

const DIR := "res://planet/buildings/"
const FROM := "Sis Kulübesi"
const RISE_TIME := 6.5 # sn
const SUNK := 300.0 # yükselmeden önce bu kadar aşağıda (m)
const STAND := 44.0 # bakarken evden bu kadar uzakta durur (m)
const STAND_TURN := deg_to_rad(100.0) # kuleye giden yönden bu kadar yanda: ölçüldü, kuleye doğru ağaç ve ev yok
const BLOCK := "kule" # engellerin türü
const HIDE_PAD := 2.5 # parça oyuncunun çevresini de örtüyorsa gizlenir (m)
const HIDE_TIME := 0.22
const GOLD := Color(0.85, 0.63, 0.31)
const LAMP_COLOR := Color(1.0, 0.87, 0.64)
const STATUES := [Vector2(-12.5, -18.5), Vector2(12.5, -18.5)] # X'in heykelleri, kapının iki yanında
const STATUE_HEIGHT := 5.0
const INLAY := 15.0 # avlunun ortasındaki altın işlemenin yarıçapı (m)
const LOOK_NEAR := [26.0, 48.0] # TPS kamerası kuleye doğru bakarken başını kaldırır: avlunun ortasına bu uzaklıklar arasında (m) başlar,
const LOOK_FAR := [420.0, 520.0] # bunlar arasında biter
const GLOW := Color(1.0, 0.8, 0.42)
const BEAM_SHADER := preload("res://planet/planet_tower_beam.gdshader")
const STONE_SHADER := preload("res://planet/planet_tower_stone.gdshader")
const HIDDEN := ["Harita", "KameraSecimi", "Gorevler", "Beceriler", "CanKuresi", "ManaKuresi"] # bakarken gizlenen arayüz
const LINE := "O kule… Bir nefeste göğe değdi. Bütün altınını oraya toplamış."
const X_LINE := "X: «Geliyorsun demek, Beth. Kapıyı açık bırakacağım.»"
const LAST_LINE := "Bekle beni, kardeşim. Bu kez geç kalmayacağım."
const ACT_TITLE := ["Act IV", "Altın Kule"]
const ACT_COLOR := Color(1.0, 0.84, 0.5)
## Avludaki ve kapılardaki altın ışıklar: [x, yükseklik, z, menzil]
const LAMPS := [[-6.6, 5.0, -24.0, 15.0], [6.6, 5.0, -24.0, 15.0], [0.0, 7.5, 31.0, 15.0], [0.0, 7.5, 43.0, 14.0]]

class Part:
	var model: MeshInstance3D
	var low: MeshInstance3D # gizlenince yerde kalan izi (ya da null)
	var at: Transform2D # avlunun düzleminde yeri ve dönüşü
	var half: Vector2
	var floor_y := 0.0
	var high := 0.0
	var hidden := false
	var tween: Tween

var world: Node3D # planet_world.gd
var details: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "citadel.json"))
var place := Transform3D.IDENTITY # avlunun ortası: +y yukarı, +z dış kapı, -z kule
var body := Node3D.new() # yükselen kısım: hepsi
var parts: Array[Part] = []
var doors: Array[Node3D] = [] # iki kanat; dönme ekseni kendi x = 0'ında
var seals: Array[Node3D] = [] # kapıyı tutan üç mühür, alttan üste
var beam: MeshInstance3D
var base: Part # kulenin dibi: kapı onun önünde
var doorway: MeshInstance3D # kapının içi (planet_doorway.gdshader)
var shown := false # ara çekim: izometrikte de hiçbir parça gizlenmesin (planet_battle.gd)
var hollow := false # Ruh Kıran içeride (planet_climb.gd): kulenin dışı çizilmez
var standing := false
var collapsed := false # epilog: yerinde yıkıntısı var
var lamps: Array[OmniLight3D] = []
var statues: Array[PlanetStatue] = []
var inlay: Decal


func _ready() -> void:
	place = placement(world.planet, details)
	add_child(body)
	body.global_transform = place
	for entry: Dictionary in details["parts"]:
		add_part(entry)
	var door: Dictionary = details["door"]
	for s: int in 2:
		var leaf := add_model("kule_kapi_%d" % s, Vector3((s * 2 - 1) * float(door["half"]), ground_y(door["z"]), door["z"]))
		doors.append(leaf)
	doorway = add_model("kule_isik", Vector3(0, ground_y(door["z"]), door["z"]))
	var inside := ShaderMaterial.new()
	inside.shader = preload("res://planet/planet_doorway.gdshader")
	doorway.material_override = inside
	for y: float in details["seals"]:
		seals.append(add_model("kule_muhur", Vector3(0, y + ground_y(door["z"]), float(door["z"]) + 0.75)))
	for lamp: Array in LAMPS:
		var light := OmniLight3D.new()
		light.light_color = LAMP_COLOR
		light.light_energy = 2.2
		light.omni_range = lamp[3]
		light.position = Vector3(lamp[0], lamp[1], lamp[2])
		body.add_child(light)
		lamps.append(light)
	add_beam()
	add_inlay()
	shine(true)
	body.visible = false


static func placement(planet: Planet, data: Dictionary) -> Transform3D:
	var at := PlanetVault.vector(data["at"])
	return Transform3D(Basis(PlanetVault.vector(data["x"]), at, PlanetVault.vector(data["z"])), planet.surface_point(at))


static func ground_y(from_middle: float) -> float: # zemin kürenin üstünde: ortadan uzaklaştıkça alçalır
	return -from_middle * from_middle / (2.0 * 1250.0)


## Avluda bir nokta (x, z) → gezegende yön
func spot(at: Vector2) -> Vector3:
	return (place * Vector3(at.x, 0, at.y)).normalized()


func on_floor(at: Vector2) -> Vector3:
	return world.planet.surface_point(spot(at))


func add_part(entry: Dictionary) -> void:
	var part := Part.new()
	var turn: float = entry["turn"]
	part.floor_y = entry["y"]
	var at := Vector3(entry["x"], part.floor_y, entry["z"])
	part.model = add_model(entry["file"], at, turn)
	part.model.rotation.x = entry.get("tilt", 0.0)
	if entry["low"]:
		part.low = add_model(entry["low"], at, turn)
		part.low.visible = false
	part.half = Vector2(entry["half"][0], entry["half"][1])
	var off: float = entry["off"]
	part.at = Transform2D(-turn, Vector2(at.x, at.z) + Vector2(sin(turn), cos(turn)) * off)
	part.high = entry["high"]
	if part.high > 100.0: # gövde ve yan kuleler: gölgesi bütün ovayı kaplıyordu
		part.model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parts.append(part)
	if entry["file"] == "kule_dip":
		base = part


func add_model(file: String, at: Vector3, turn := 0.0) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	model.name = file
	model.mesh = PlanetDecor.load_mesh(DIR + file + ".glb")
	paint(model.mesh)
	model.position = at
	model.rotation.y = turn
	body.add_child(model, true)
	return model


static var stone: ShaderMaterial
static var gold: StandardMaterial3D
static var glow: StandardMaterial3D

## Yaldızlı taş, altın ve ışık: modeldeki adlarına göre (ötekiler PlanetMaterials'tan)
static func paint(mesh: Mesh) -> void:
	if stone == null:
		stone = ShaderMaterial.new()
		stone.shader = STONE_SHADER
		stone.set_shader_parameter("stone_map", load("res://textures/heykel/color.jpg"))
		stone.set_shader_parameter("stone_normal", load("res://textures/heykel/normal.jpg"))
		gold = StandardMaterial3D.new()
		gold.albedo_color = GOLD
		gold.metallic = 0.85
		gold.roughness = 0.34
		gold.emission_enabled = true
		gold.emission = Color(0.5, 0.36, 0.16)
		gold.emission_energy_multiplier = 0.25
		glow = StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = GLOW
		glow.disable_fog = true
	for i in mesh.get_surface_count():
		match mesh.surface_get_material(i).resource_name:
			"kuleTas": mesh.surface_set_material(i, stone)
			"kuleAltin": mesh.surface_set_material(i, gold)
			"kuleIsik": mesh.surface_set_material(i, glow)


func add_beam() -> void:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = 2.0
	mesh.top_radius = 8.5
	mesh.height = 620.0
	mesh.radial_segments = 24
	mesh.rings = 1
	var light := ShaderMaterial.new()
	light.shader = BEAM_SHADER
	beam = MeshInstance3D.new()
	beam.mesh = mesh
	beam.material_override = light
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position = Vector3(0, float(details["height"]) - 8.0 + mesh.height / 2.0, details["tower"][1])
	body.add_child(beam)


## Avlunun zemininde altın bir işleme: ortada X'in mührü, çevresinde ışınlar, kapıya uzanan çizgi
func add_inlay() -> void:
	var size := PlanetVault.CLOCK_PIXELS
	var image := Image.create(size, size, true, Image.FORMAT_RGBA8)
	image.fill(Color(1, 1, 1, 0))
	for ring: Array in [[0.97, 12], [0.9, 5], [0.42, 10], [0.37, 4], [0.1, 14]]:
		for i in 3000:
			PlanetVault.stroke_dot(image, Vector2.from_angle(TAU * i / 3000) * ring[0], ring[1])
	for i in 24:
		var out := Vector2.from_angle(TAU * i / 24)
		if i % 2 == 0: # uzun ışınlar: iki kenarı ortada başlar, dışta birleşir
			for q: float in [-0.055, 0.055]:
				PlanetVault.stroke(image, out.rotated(q * 2.2) * 0.42, out * 0.9, 6)
		else:
			PlanetVault.stroke(image, out * 0.55, out * 0.78, 4)
	for i in 6:
		PlanetVault.stroke(image, Vector2.from_angle(TAU * i / 6) * 0.1, Vector2.from_angle(TAU * i / 6) * 0.37, 9)
	var black := Image.create(size, size, true, Image.FORMAT_RGBA8)
	black.fill(Color.BLACK) # ışıma saydamlığa bakmaz
	black.blend_rect(image, Rect2i(0, 0, size, size), Vector2i.ZERO)
	var decal := Decal.new()
	decal.texture_albedo = PlanetRuneCircle.with_mipmaps(image)
	decal.texture_emission = PlanetRuneCircle.with_mipmaps(black)
	decal.modulate = GOLD
	decal.emission_energy = 0.35
	decal.size = Vector3(INLAY * 2.0, 2.0, INLAY * 2.0)
	body.add_child(decal)
	inlay = decal


func add_statues() -> void:
	for at in STATUES:
		var statue := PlanetStatue.new()
		statue.planet = world.planet
		statue.player = world.player
		statue.figure_height = STATUE_HEIGHT
		statue.place(spot(at), on_floor(Vector2(at.x * 0.3, 20.0)) - on_floor(at))
		add_child(statue)
		world.objects.add_block(statue.block())
		statues.append(statue)


## Ayakta: engelleri konur, havası altına döner
func stand_up() -> void:
	standing = true
	body.global_transform = place
	body.visible = true
	beam.visible = true
	beam.scale = Vector3.ONE
	world.light.tower_at = place.origin.normalized()
	world.light.tower = 1.0
	add_statues()
	add_blocks(details["blocks"])


## Engeller: [x, z, yarı en, yarı derinlik, dönüş]
func add_blocks(list: Array) -> void:
	for box: Array in list:
		var turn := Basis(Vector3.UP, box[4])
		world.objects.add_block([place * Vector3(box[0], ground_y(Vector2(box[0], box[1]).length()), box[1]), place.basis * turn.x, place.basis * turn.z, place.basis.y, box[2], box[3], BLOCK])


## Epilog: kule yıkılmış. Kulenin parçaları ve bitişik iki duvar kalkar, yerlerine tools/planet/ruins.mjs'nin yıkıntısı gelir;
## altının ışığı söner, X'in heykellerinden biri devrik, öteki yok
func collapse() -> void:
	collapsed = true
	hollow = false
	beam.visible = false
	for piece: Node3D in doors + seals + [doorway]:
		piece.queue_free()
	doors.clear()
	seals.clear()
	for part: Part in parts.duplicate():
		var gone: bool = part.model.name.begins_with("kule_dip") or part.high > 100.0
		var broken_wall: bool = part.model.name.begins_with("kule_duvar") and part.model.position.z < -20.0
		if not gone and not broken_wall:
			continue
		parts.erase(part)
		part.model.queue_free()
		if part.low:
			part.low.visible = broken_wall
	var ruins: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "ruins.json"))
	for entry: Dictionary in ruins["parts"]:
		add_part(entry)
		if entry["file"] == "yikik_dip":
			base = parts.back()
	add_blocks(ruins["blocks"])
	for lamp in lamps:
		lamp.visible = false
	inlay.emission_energy = 0.0
	inlay.modulate = GOLD * 0.35
	shine(false)
	for statue in statues: # artık kimse onun gözlerinden bakmıyor
		statue.set_process(false)
		statue.set_physics_process(false)
	if not statues.is_empty():
		statues[1].visible = false
		statues[0].global_transform = place * Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, PI / 2.0), Vector3(STATUES[0].x - 1.0, 0.75, STATUES[0].y + 1.0))


## Altının ve pencerelerin ışığı; malzemeler ortak (static), oyun baştan başlayınca yeniden açılır
static func shine(on: bool) -> void:
	gold.emission_energy_multiplier = 0.25 if on else 0.0
	gold.albedo_color = GOLD if on else GOLD.darkened(0.45)
	gold.roughness = 0.34 if on else 0.6
	gold.metallic = 0.85 if on else 0.3 # gece göğü karanlık: yansıtacak bir şey yok, kapkara kalıyordu
	glow.albedo_color = GLOW if on else Color(0.025, 0.03, 0.045)
	stone.set_shader_parameter("light", 1.0 if on else 0.0)
	stone.set_shader_parameter("dark", Color(0.19, 0.14, 0.09) if on else Color(0.3, 0.28, 0.25))
	stone.set_shader_parameter("gold", Color(0.6, 0.45, 0.24) if on else Color(0.42, 0.37, 0.28))


## Dibinin yeri: küçük harita ve ok buraya bakar
func gate() -> Vector3:
	return spot(Vector2(details["gate"][0], details["gate"][1]))


func _process(delta: float) -> void:
	if not standing:
		return
	var player: PlanetPlayer = world.player
	var away: float = player.direction.distance_to(place.basis.y) * world.planet.radius
	var close := away < 160.0
	var facing := PlanetMove.tangent(player.direction, place * Vector3(0, 0, details["tower"][1]) - player.global_position).dot(world.camera.ahead)
	var want := smoothstep(LOOK_NEAR[0], LOOK_NEAR[1], away) * (1.0 - smoothstep(LOOK_FAR[0], LOOK_FAR[1], away)) * smoothstep(0.55, 0.9, facing)
	if hollow or collapsed:
		want = 0.0
	world.camera.look_up = lerpf(world.camera.look_up, want, 1.0 - exp(-1.6 * delta))
	var chest: Vector3 = place.affine_inverse() * (player.global_position + player.direction)
	var way: Vector3 = place.basis.inverse() * world.camera.global_basis.z
	for part in parts:
		if part == base or part.high > 100.0: # gövde ve yan kuleler: içeriden pencereleri kapatırdı
			part.model.visible = not hollow and not part.hidden
			if hollow:
				if part.low:
					part.low.visible = false
				continue
		show_part(part, shown or world.camera.third_person or not close or not covers(part, chest, way))
	if collapsed:
		return
	# Kapı kulenin dibinin önünde: dip gizlenince kanatlar da
	for piece: Node3D in doors + [doorway]:
		piece.visible = not base.hidden and not hollow
	for seal: MeshInstance3D in seals: # visible'ı savaş kullanıyor (kırılan mühür)
		seal.transparency = 1.0 if base.hidden or hollow else 0.0


## Oyuncunun göğsünden kameraya giden çizgi bu parçanın kutusundan geçiyor mu
static func covers(part: Part, chest: Vector3, way: Vector3) -> bool:
	var from := part.at.affine_inverse() * Vector2(chest.x, chest.z)
	var step := part.at.affine_inverse().basis_xform(Vector2(way.x, way.z))
	var enter := 0.0
	var leave := 200.0
	for i in 2:
		var half := part.half[i] + HIDE_PAD
		if absf(step[i]) < 0.0001:
			if absf(from[i]) > half:
				return false
			continue
		var a := (-half - from[i]) / step[i]
		var b := (half - from[i]) / step[i]
		enter = maxf(enter, minf(a, b))
		leave = minf(leave, maxf(a, b))
	return enter < leave and leave > HIDE_PAD * 2.0 and chest.y + way.y * enter - part.floor_y < part.high


func show_part(part: Part, on: bool) -> void:
	if part.hidden != on:
		return
	part.hidden = not on
	if part.tween:
		part.tween.kill()
	if part.low:
		part.low.visible = not on
	part.model.visible = true
	part.tween = create_tween()
	part.tween.tween_property(part.model, "transparency", 0.0 if on else 1.0, HIDE_TIME)
	if not on:
		part.tween.tween_callback(func() -> void: part.model.visible = false)


## Yerden yükselir; kamera Ruh Kıran'ın omzunun arkasından ona bakar, sonra oyuna döner
func reveal() -> void:
	var player: PlanetPlayer = world.player
	var party: PlanetActTwo = world.get_node("Perde2")
	party.control(false)
	player.set_walking(false)
	var house: Vector3 = PlanetStory.load_places()[FROM]
	var way := PlanetMove.tangent(house, place.origin.normalized() - house).rotated(house, STAND_TURN)
	player.place(world.free_spot((house * world.planet.radius + way * STAND).normalized()))
	player.facing = PlanetMove.tangent(player.direction, place * Vector3(0, 0, details["tower"][1]))
	player.apply_transform()
	var camera := Camera3D.new()
	camera.fov = 40.0
	camera.near = 0.1
	camera.far = 4000.0
	add_child(camera)
	var up := player.direction
	var ahead := player.facing
	var side := ahead.cross(up)
	var eye := player.global_position - ahead * 3.4 + side * 1.2 + up * 1.35
	camera.global_position = eye
	camera.look_at(eye + ahead + up * 0.24, up)
	camera.current = true
	show_others(false)
	body.global_position = place.origin - place.basis.y * SUNK
	body.visible = true
	beam.visible = false
	beam.scale = Vector3(0.01, 1, 0.01)
	var rise := create_tween().set_parallel()
	rise.tween_property(body, "global_position", place.origin, RISE_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).set_delay(1.0)
	rise.tween_property(camera, "global_position", eye - ahead * 0.9 + up * 0.25, RISE_TIME + 6.0)
	await get_tree().create_timer(RISE_TIME + 0.6).timeout
	beam.visible = true
	var burst := beam.create_tween()
	burst.tween_property(beam, "scale", Vector3.ONE, 1.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	world.hud.say(LINE)
	await get_tree().create_timer(5.5).timeout
	stand_up()
	camera.queue_free()
	world.camera.current = true
	world.camera.face_now(ahead)
	party.land_minions()
	show_others(true)
	party.control(true)
	world.hud.say(X_LINE)
	await get_tree().create_timer(5.5).timeout
	world.hud.say(LAST_LINE)
	PlanetActTwo.show_title(world.hud, ACT_TITLE, ACT_COLOR)
	revealed.emit()


## Bakarken arayüz ve ordu görünmesin (golem kameranın önünde kalıyordu)
func show_others(on: bool) -> void:
	for title: String in HIDDEN:
		(world.hud.get_node(title) as Control).visible = on
	for minion: Node3D in get_tree().get_nodes_in_group("iskelet"):
		minion.visible = on
