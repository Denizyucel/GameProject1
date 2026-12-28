# Tırmanış (Act IV'ün 3. adımı): kapı açılınca Ruh Kıran kuleye yalnız girer; iskeletler ve golem avluda bekler. Dövüş yok:
# ortasında altın bir ışığın göğe aktığı, dönerek çıkan merdiven. Her yarım turda bir sahanlık, nişinde altına dönmüş insanlar;
# X onları anlatır, Ruh Kıran cevap verir (SPEECH). Son niş boştur: onun için. Tepede ışıktan kapı: at_the_top sinyali.
# Kulenin gerçek yerinde kurulur (dışı bu sırada gizli): pencerelerden avlu, Ravensgate ve deniz görünür, çıktıkça alçalır.
# Modeller ve ölçüler tools/planet/climb.mjs → buildings/tir_*.glb, climb.json; zemini planet_spiral.gd.
# planet_act4.gd "Tirmanis" diye ekler, begin() ile başlar.

class_name PlanetClimb
extends Node3D

signal at_the_top

const DIR := PlanetTower.DIR
const QUEST := "act4-gir"
const TITLE := "Kuleye gir"
const UP_QUEST := "act4-tirman"
const UP_TITLE := "Kulenin zirvesine çık"
const FADE := 0.6
const ENTER_RANGE := 5.6 # kulenin ön yüzüne (m)
const TOP_RANGE := 3.0 # tepedeki kapıya
const LEAVE_RANGE := 1.9 # girişteki kapıya: dışarı çıkılır
const FLOOR_UP := 1.0 # içerinin zemini meydandan bu kadar yüksek
const START_RADIUS := 11.6
const GOLD := Color(1.0, 0.84, 0.56)
const LAMP_REACH := 17.0
const LAMP_ENERGY := 2.4
const HIDE_FROM := -0.1 # izometrikte dışarı yönü kameraya bakan duvar gizlenir
const HIDE_ABOVE := 13.0 # izometrikte oyuncudan bu kadar yukarıdaki basamaklar gizlenir (m)
const FLOW_SHADER := preload("res://planet/planet_light_well.gdshader")
const GATE_SHADER := preload("res://planet/planet_gate.gdshader")
const CHAIN_SHADER := preload("res://planet/planet_chain.gdshader")
## Taşı dışarıdakinden soluk ve serin: altın, yalnızca işlemelerde ve ışıkta
const STONE := {"lift": 70.0, "block": Vector2(2.0, 1.2), "dark": Color(0.2, 0.19, 0.19), "gold": Color(0.56, 0.53, 0.5), "blessed": Color(0.8, 0.72, 0.58)}
const STEPS := {"lift": 70.0, "block": Vector2(1.4, 1.4), "dark": Color(0.1, 0.1, 0.115), "gold": Color(0.3, 0.3, 0.33), "blessed": Color(0.5, 0.48, 0.46)}
const ALONE_LINE := "Yalnız dedi. Bu sefer sözünü ben tutacağım."
## Nişlerdekiler: sahanlığın sırası → [tür, sağ, öne, dönüş (derece), duruş, anı (0..1)]
const FIGURES := {
	1: [["yasli", 0.0, 0.0, 0.0, "spell11", 0.5]],
	2: [["anne", -0.45, -0.2, 12.0, "", 0.0], ["cocuk-x", 0.55, 0.15, -30.0, "", 0.0]],
	3: [["kadin", -0.6, 0.0, 14.0, "spell11", 0.35], ["erkek", 0.6, 0.0, -14.0, "spell11", 0.5]],
	4: [],
}
## [dilim, [[bekleme (sn), söz], ...]]: oyuncu o dilime varınca. Yenisi başlayınca eskisi susar
const SPEECH := [
	[0.0, [[1.4, "Işık aşağı inmiyor… yukarı akıyor. Hepsinden ona."]]],
	[2.2, [[0.0, "X: «Acele etme, Beth. Burada zaman bizim. Konuşalım biraz, eskisi gibi.»"]]],
	[5.2, [[0.0, "X: «Şu ihtiyar yirmi yıl öksürdü. Bir gece elini tuttum. Sabaha susmuştu.»"], [5.2, "Susmuş, evet."]]],
	[11.2, [[0.0, "X: «Bu çocuğun ateşi vardı. Annemizinki gibi. Bu kez bir gün bile geç kalmadım.»"],
		[5.6, "Annesi yanında duruyor… ama ona bakmıyor."]]],
	[17.2, [[0.0, "X: «Bu ikisi birbirini toprağa vermekten korkuyordu. Korkuyu aldım. Nerede yanıldım, Beth? Söyle.»"], [6.2, "…"],
		[2.2, "Bir an, cevabım yoktu."]]],
	[23.2, [[0.0, "X: «Bu niş boş. İlk günden beri sana saklıyorum. Derindeki isimler silinir. Hiçbiri acımaz artık.»"],
		[6.2, "Acısınlar. Acımazsa unuturum."]]],
	[28.4, [[0.0, "X: «…O zaman gel. Kendi gözünle gör.»"]]],
]
const TOP_LINE := "Kapının ardında rüzgâr var. Zirve."

var world: Node3D # planet_world.gd
var story: PlanetStory
var tower: PlanetTower
var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "climb.json"))
var spiral: PlanetSpiral
var place := Transform3D.IDENTITY # kulenin dibinin ortası: +y yukarı, +z giriş
var target := Node3D.new()
var glows: Array[ShaderMaterial] = [] # ortadaki ışık sütununun iki katı
var lamp: OmniLight3D # ortadaki ışığın oyuncunun hizasındaki hali
var walls: Array = [] # [model, dışarı yönü, üstünün yüksekliği]
var stairs: Array = [] # [model, yüksekliği]
var ceiling: MeshInstance3D
var removed: Array = [] # içerideyken kaldırılan engeller (kulenin kendi kutuları)
var open := false # kapı açık, girilebilir
var inside := false
var moving := false
var armed := false # girişten uzaklaştı: kapıya dönerse çıkar
var said := 0
var token := 0
var over := false # tepeye varıldı


func _ready() -> void:
	target.name = "Hedef"
	add_child(target)


## Kapı açıldı: dışarıdan görev
func begin() -> void:
	open = true
	target.global_position = tower.on_floor(Vector2(0, float(tower.details["front"]) + 3.0))
	QuestLog.active.start(QUEST, TITLE)


func _physics_process(_delta: float) -> void:
	if not open or moving:
		return
	var player: PlanetPlayer = world.player
	if inside:
		climb()
		return
	var left: float = player.direction.distance_to(tower.spot(Vector2(0, tower.details["front"]))) * world.planet.radius
	story.set_target(target, not over)
	if player.alive and not player.is_busy() and left < ENTER_RANGE:
		enter()


func climb() -> void:
	var player: PlanetPlayer = world.player
	spiral.follow(player.direction)
	var here := spiral.slice(spiral.along)
	while said < SPEECH.size() and here >= float(SPEECH[said][0]):
		speak(SPEECH[said][1])
		said += 1
	var bottom := player.global_position.distance_to(spiral.point(spiral.walk.y, 0.0, 0.0))
	if bottom > LEAVE_RANGE + 2.0:
		armed = true
	story.set_target(target, not over)
	if not over and player.global_position.distance_to(target.global_position) < TOP_RANGE:
		reach_top()
	elif armed and bottom < LEAVE_RANGE and not player.is_busy():
		leave()


func speak(lines: Array) -> void:
	token += 1
	var mine := token
	for line: Array in lines:
		if line[0] > 0.0:
			await get_tree().create_timer(line[0]).timeout
		if mine != token or not inside:
			return
		world.hud.say(line[1])


func reach_top() -> void:
	over = true
	token += 1
	story.set_target(target, false)
	QuestLog.active.finish(UP_QUEST)
	world.player.spawn_direction = world.player.direction
	world.hud.say(TOP_LINE)
	at_the_top.emit()


func enter() -> void:
	QuestLog.active.finish(QUEST)
	await cross(func() -> void:
		if spiral == null:
			build()
		go_in())
	if not over and not QuestLog.active.is_open(UP_QUEST):
		QuestLog.active.start(UP_QUEST, UP_TITLE)


func go_in() -> void:
	inside = true
	armed = false
	visible = true
	spiral.along = 0.0
	world.planet.spiral = spiral
	world.alone = true
	tower.hollow = true
	take_blocks()
	world.get_node("Otlar").visible = false
	world.hud.get_node("Harita").cave = true
	target.global_position = spiral.point(spiral.walk.y, spiral.count * spiral.step, spiral.level(spiral.count * spiral.step))
	world.stand(spiral.spot(START_RADIUS, 0.0), spiral.point(START_RADIUS, 1.2, 0.0))
	spiral.follow(world.player.direction)


func leave() -> void:
	token += 1
	await cross(go_out)


func go_out() -> void:
	inside = false
	visible = false
	world.planet.spiral = null
	world.alone = false
	tower.hollow = false
	for box: Array in removed:
		world.objects.add_block(box)
	removed.clear()
	world.get_node("Otlar").visible = true
	world.hud.get_node("Harita").cave = false
	world.stand(tower.spot(Vector2(0, float(tower.details["front"]) + 9.0)), tower.on_floor(Vector2(0, 20)) - tower.on_floor(Vector2.ZERO))


## Ekran kararır, change oyuncuyu taşır, ekran açılır; iskeletler ve golem dışarıda bekler
func cross(change: Callable) -> void:
	moving = true
	var party: PlanetActTwo = world.get_node("Perde2")
	party.control(false)
	world.player.set_walking(false)
	await world.hud.fade(1.0, FADE)
	change.call()
	world.camera.face_now(world.player.facing)
	for i in 3:
		await get_tree().process_frame
	party.control(true)
	if inside:
		for minion: Node in get_tree().get_nodes_in_group("iskelet"):
			minion.set_physics_process(false)
	else:
		party.land_minions()
	moving = false
	world.hud.fade(0.0, FADE)


## Kulenin kendi engelleri (dışından yürünmesin diye) içeride yolu keserdi
func take_blocks() -> void:
	if not removed.is_empty():
		return
	var middle: Vector3 = tower.on_floor(Vector2(tower.details["tower"][0], tower.details["tower"][1]))
	for list: Array in world.objects.blocks.values():
		for box: Array in list.duplicate():
			if box[6] == PlanetTower.BLOCK and (box[0] as Vector3).distance_to(middle) < 23.0:
				removed.append(box)
				list.erase(box)
	world.objects.update_nearby()


func build() -> void:
	var at := tower.spot(Vector2(tower.details["tower"][0], tower.details["tower"][1]))
	var ahead := PlanetMove.tangent(at, tower.place.basis.z)
	place = Transform3D(Basis(at.cross(ahead), at, ahead).orthonormalized(), at * (world.planet.radius + world.planet.height_at(at) + FLOOR_UP))
	spiral = PlanetSpiral.new(place, data)
	add_piece("tir_taban", 0, 0.0)
	ceiling = add_piece("tir_tavan", 0, data["ceiling"])
	var turn := roundi(TAU / spiral.step) # bir turdaki dilim
	var last := spiral.count
	for k in last + 1:
		var high := spiral.slice_level(k)
		var flat := k % spiral.every == 0
		stairs.append([add_piece("tir_sahan" if flat else "tir_basamak", k, high), high])
		var wall := "tir_duvar"
		if k == 0:
			wall = "tir_giris"
		elif k == last:
			wall = "tir_kapi"
		elif flat:
			wall = "tir_nis"
		elif k % 3 == 2:
			wall = "tir_sade"
		add_wall(wall, k, high)
		if k > 0 and k < turn: # ilk turun altı ve son turun üstü boş kalmasın
			add_wall("tir_sade", k, high - float(data["panel"]))
		if k > last - turn and k < last:
			add_wall("tir_duvar", k, high + float(data["panel"]))
	light_gate(last)
	for i: int in FIGURES:
		add_figures(i * spiral.every, FIGURES[i])
	add_light()


func add_piece(file: String, k: int, high: float) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = "%s_%d" % [file, k]
	piece.mesh = PlanetDecor.load_mesh(DIR + file + ".glb")
	paint(piece.mesh)
	add_child(piece, true)
	piece.global_transform = slice_place(k, high)
	return piece


func slice_place(k: int, high: float) -> Transform3D:
	return place * Transform3D(Basis(Vector3.UP, k * spiral.step), Vector3(0, high, 0))


func add_wall(file: String, k: int, high: float) -> void:
	var piece := add_piece(file, k, high)
	walls.append([piece, piece.global_basis.z, high + float(data["panel"])])


static var skins := {}

static func paint(mesh: Mesh) -> void:
	var names := range(mesh.get_surface_count()).map(func(i: int) -> String: return mesh.surface_get_material(i).resource_name)
	PlanetTower.paint(mesh)
	if skins.is_empty():
		for entry: Array in [["tirTas", STONE], ["tirBasamak", STEPS]]:
			var skin: ShaderMaterial = PlanetTower.stone.duplicate()
			for key: String in entry[1]:
				skin.set_shader_parameter(key, entry[1][key])
			skins[entry[0]] = skin
		var trim: StandardMaterial3D = PlanetTower.gold.duplicate() # tek renk ışıkta düz turuncu bir levha gibi durmasın
		trim.albedo_color = Color(0.8, 0.6, 0.32)
		trim.metallic = 0.6
		trim.roughness = 0.4
		trim.emission_energy_multiplier = 0.06
		trim.normal_enabled = true
		trim.normal_texture = load("res://textures/heykel/normal.jpg")
		trim.normal_scale = 0.5
		trim.uv1_scale = Vector3.ONE * 0.5
		skins["kuleAltin"] = trim
	for i in mesh.get_surface_count():
		var title: String = names[i]
		if skins.has(title):
			mesh.surface_set_material(i, skins[title])


## Zirvenin kapısı: içi düz bir levha değil, göğe çekilen ışık
func light_gate(k: int) -> void:
	var gate: MeshInstance3D = walls.filter(func(wall: Array) -> bool: return String(wall[0].name).begins_with("tir_kapi"))[0][0]
	var veil := ShaderMaterial.new()
	veil.shader = GATE_SHADER
	for i in gate.mesh.get_surface_count():
		if gate.mesh.surface_get_material(i) == PlanetTower.glow:
			gate.set_surface_override_material(i, veil)
	var shine := OmniLight3D.new()
	shine.light_color = Color(1.0, 0.9, 0.68)
	shine.light_energy = 3.0
	shine.omni_range = 10.0
	add_child(shine)
	shine.global_transform = slice_place(k, spiral.slice_level(k)) * Transform3D(Basis.IDENTITY, Vector3(0, 3.2, float(data["wall"]) - 2.2))


func add_figures(k: int, list: Array) -> void:
	var high := spiral.slice_level(k)
	var middle := Vector3(0, float(data["plinth"]), float(data["wall"]) + 0.05)
	var shine := OmniLight3D.new() # niş yukarıdan aydınlanır: yüzler ve kıvrımlar seçilsin
	shine.light_color = Color(1.0, 0.93, 0.8)
	shine.light_energy = 2.2
	shine.omni_range = 5.5
	add_child(shine)
	shine.global_transform = slice_place(k, high) * Transform3D(Basis.IDENTITY, middle + Vector3(1.3, 3.6, -1.7))
	for entry: Array in list:
		var figure := PlanetGilded.new()
		figure.kind = entry[0]
		figure.planet = world.planet
		figure.player = world.player
		if entry[4] != "":
			figure.pose = "res://assets/animations/spell/%s.fbx" % entry[4]
		figure.pose_at = entry[5]
		add_child(figure)
		figure.global_transform = slice_place(k, high) * Transform3D(Basis(Vector3.UP, PI + deg_to_rad(entry[3])), middle + Vector3(entry[1], 0, -float(entry[2])))
		figure.direction = figure.global_basis.y
		figure.facing = figure.global_basis.z
		add_thread(figure.global_position + figure.global_basis.y * 1.35, spiral.point(1.0, k * spiral.step, high + 9.0))


## Göğüslerinden ortadaki ışığa akan ince zincir
func add_thread(from: Vector3, to: Vector3) -> void:
	var mesh := QuadMesh.new()
	mesh.subdivide_depth = 28
	var material := ShaderMaterial.new()
	material.shader = CHAIN_SHADER
	material.set_shader_parameter("width", 0.3)
	material.set_shader_parameter("link", 0.36)
	material.set_shader_parameter("sag", 1.1)
	mesh.material = material
	var strip := MeshInstance3D.new()
	strip.mesh = mesh
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	strip.extra_cull_margin = 4.0
	add_child(strip)
	var way := to - from
	var side := way.cross(place.basis.y).normalized()
	strip.global_transform = Transform3D(Basis(side, way, side.cross(way).normalized()), (from + to) / 2.0)


## Ortadaki ışık: göğe akan sütun, çevresinde yükselen altın toz; oyuncunun hizasında gerçek bir ışık
func add_light() -> void:
	var tall: float = data["ceiling"]
	for layer: Array in [[1.25, 0.9], [3.4, 0.32]]:
		var tube := CylinderMesh.new()
		tube.top_radius = layer[0]
		tube.bottom_radius = layer[0]
		tube.height = tall
		tube.radial_segments = 32
		tube.rings = 1
		tube.cap_top = false
		tube.cap_bottom = false
		var glow := ShaderMaterial.new()
		glow.shader = FLOW_SHADER
		glow.set_shader_parameter("strength", layer[1])
		glow.set_shader_parameter("height", tall)
		glows.append(glow)
		var column := MeshInstance3D.new()
		column.mesh = tube
		column.material_override = glow
		column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(column)
		column.global_transform = place * Transform3D(Basis.IDENTITY, Vector3(0, tall / 2.0, 0))
	var dust := GPUParticles3D.new()
	dust.amount = 420
	dust.lifetime = 9.0
	dust.preprocess = 9.0
	dust.local_coords = true
	dust.visibility_aabb = AABB(Vector3(-8, -2, -8), Vector3(16, tall + 20.0, 16))
	var rise := ParticleProcessMaterial.new()
	rise.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	rise.emission_ring_axis = Vector3.UP
	rise.emission_ring_radius = 7.0
	rise.emission_ring_inner_radius = 1.4
	rise.emission_ring_height = tall * 0.8
	rise.direction = Vector3.UP
	rise.spread = 4.0
	rise.initial_velocity_min = 1.2
	rise.initial_velocity_max = 3.4
	rise.gravity = Vector3.ZERO
	rise.scale_min = 0.5
	rise.scale_max = 1.6
	dust.process_material = rise
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.13
	var spark := StandardMaterial3D.new()
	spark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	spark.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	spark.albedo_texture = PlanetHome.soft_spot()
	spark.albedo_color = GOLD
	quad.material = spark
	dust.draw_pass_1 = quad
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)
	dust.global_transform = place * Transform3D(Basis.IDENTITY, Vector3(0, tall * 0.4, 0))
	lamp = OmniLight3D.new()
	lamp.light_color = GOLD
	lamp.light_energy = LAMP_ENERGY
	lamp.omni_range = LAMP_REACH
	lamp.omni_attenuation = 0.8
	add_child(lamp)


func _process(_delta: float) -> void:
	if not inside or spiral == null:
		return
	var high := spiral.level(spiral.along)
	lamp.global_position = place * Vector3(0, high + 3.0, 0)
	var wide: bool = world.camera.third_person
	for glow in glows:
		glow.set_shader_parameter("window", 0.0 if wide else 1.0)
		glow.set_shader_parameter("seen", world.player.global_position + place.basis.y * 1.1)
	var toward := PlanetMove.tangent(place.basis.y, world.camera.global_basis.z)
	for wall: Array in walls:
		(wall[0] as Node3D).visible = wide or float(wall[2]) < high + 1.5 or (wall[1] as Vector3).dot(toward) < HIDE_FROM
	for flight: Array in stairs:
		(flight[0] as Node3D).visible = wide or float(flight[1]) < high + HIDE_ABOVE
	ceiling.visible = wide


## Kapı açılmış, önünde (planet_world.gd start_act = 10)
func skip_to_door() -> void:
	for s: int in 2:
		tower.doors[s].rotation.y = PlanetBattle.DOOR_TURN * (s * 2 - 1)
	for seal in tower.seals:
		seal.visible = false
	world.stand(tower.spot(Vector2(0, -15)), -tower.place.basis.z)
	world.camera.face_now(-tower.place.basis.z)
	begin()
