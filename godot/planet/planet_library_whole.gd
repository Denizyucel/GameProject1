# Yanık Kütüphane'nin yangından önceki hali (açılış sahnesi, planet_opening.gd): çatısı, vitrayı, kitaplıkları, mumları yerinde.
# Modeller ve yerler: tools/planet/library_whole.mjs → buildings/saglam_*.glb, saglam.json. Yıkıntıyla aynı yere kurulur, sahne
# bitince silinir. Hareketli olanlar: kapı kanatları (doors), üç gümüş mühür (seals: planet_seals.gd), yangın (sparks → burn).
# Ölçüler library.mjs'deki gibi: +z kapı, -z arka duvar, metre.

class_name PlanetLibraryWhole
extends Node3D

const DIR := "res://planet/buildings/"
const CANDLE := Color(1.0, 0.6, 0.27)
const GOLD := Color(1.0, 0.72, 0.28)
const DOOR_TURN := 1.75 # kapı kanatları içeri bu kadar açılır (radyan)
## Yanacak yerler: [x, yükseklik, z, boy, ışığı var mı]; ilk yarısı içeride (kitaplıklar), sonrası çatı ve pencereler (dışarıdan görünür)
const FIRES := [[-5.6, 0.0, 3.9, 2.8, true], [5.6, 0.0, -1.3, 2.8, true], [-5.6, 0.0, -1.3, 2.8, false], [5.6, 0.0, 3.9, 2.8, true], [-5.6, 0.0, -6.5, 2.8, true],
	[5.6, 0.0, -9.1, 2.8, false], [-4.4, 0.0, 9.3, 2.2, true], [4.6, 0.0, 9.2, 2.2, false], [-5.6, 1.5, 3.7, 2.8, false], [5.6, 1.5, -1.1, 2.8, false], [5.6, 1.5, 3.7, 2.8, false], [-5.6, 1.5, -1.1, 2.8, false]]
const ROOF_FIRES := [[-3.0, 12.3, 8.0, 4.6, true], [2.8, 12.6, 6.5, 5.0, true], [-1.0, 14.4, 3.0, 5.0, false], [4.9, 10.6, 9.0, 4.0, false], [0.6, 15.0, 9.4, 3.6, false], [-5.4, 9.8, 6.0, 4.0, false],
	[-4.5, 3.8, 10.5, 2.6, false], [4.5, 3.8, 10.5, 2.6, false], [0.0, 8.4, 10.5, 2.6, true]]
const SPARK_GAP := 0.12
const SPARK_TIME := 0.7

var library: PlanetLibrary
var details: Dictionary
var place := Transform3D.IDENTITY
var leaves: Array[Node3D] = []
var candles: Array[OmniLight3D] = []
var candle_power := 1.0
var flames: Array[Array] = [] # her şamdanın mum alevleri
var lit: Array[float] = [] # her şamdan: 1 yanıyor, 0 sönük
var seals := PlanetSeals.new()
var time := 0.0


func _ready() -> void:
	place = library.place
	details = JSON.parse_string(FileAccess.get_file_as_string(DIR + "saglam.json"))
	add_part("saglam_salon", place)
	for shelf: Array in details["shelves"]:
		add_part(shelf[0], place * Transform3D(Basis(Vector3.UP, deg_to_rad(shelf[3])), Vector3(shelf[1], 0, shelf[2])))
	for i in 2:
		var side := 1.0 if i == 0 else -1.0 # kanat 0, menteşesinden +x'e uzanır: soldaki
		var hinge := Node3D.new()
		add_child(hinge)
		hinge.global_transform = place * Transform3D(Basis.IDENTITY, Vector3(-side * details["door"][0], 0, details["door"][1]))
		var leaf := add_part("saglam_kanat_%d" % i, hinge.global_transform)
		leaf.reparent(hinge)
		leaves.append(hinge)
	for lamp: Array in details["lamps"]:
		add_candles(Vector2(lamp[0], lamp[1]))
	add_carpet()
	seals.library = library
	add_child(seals)
	for side: float in [-1.0, 1.0]:
		add_lantern(Vector2(side * 3.5, 13.0))


func add_part(part: String, at: Transform3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = PlanetDecor.load_mesh(DIR + part + ".glb")
	add_child(node)
	node.global_transform = at
	return node


## Ayaklı şamdan: beş mum, bir ışık
func add_candles(at: Vector2) -> void:
	var foot := library.on_floor(Vector3(at.x, 0, at.y))
	add_part("saglam_samdan", Transform3D(place.basis, foot))
	var flame := QuadMesh.new()
	flame.size = Vector2(0.05, 0.13)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	glow.albedo_texture = PlanetHome.soft_spot()
	glow.albedo_color = Color(1.0, 0.72, 0.38) * 2.6
	flame.material = glow
	var tips: Array[MeshInstance3D] = []
	for tip: Array in details["candles"]:
		var light := MeshInstance3D.new()
		light.mesh = flame
		light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(light)
		light.global_transform = Transform3D(place.basis, foot + place.basis * Vector3(tip[0], tip[1] + 0.05, tip[2]))
		tips.append(light)
	var lamp := OmniLight3D.new()
	lamp.light_color = CANDLE
	lamp.omni_range = 7.5
	lamp.omni_attenuation = 1.4
	if at.y < 0.0:
		lamp.light_volumetric_fog_energy = 0.0 # arkadakiler havayı aydınlatmasın: her ışık sise ayrı bedel
	add_child(lamp)
	lamp.global_position = foot + place.basis.y * 2.15
	candles.append(lamp)
	flames.append(tips)
	lit.append(1.0)


## Kapının iki yanında sokak feneri: gelen karaltı seçilsin
func add_lantern(at: Vector2) -> void:
	var foot := library.on_floor(Vector3(at.x, 0, at.y))
	var kind: int = library.world.objects.kinds.find("lamp")
	if kind == -1:
		return
	var lamp := MeshInstance3D.new()
	lamp.mesh = library.world.objects.meshes[kind][0]
	add_child(lamp)
	lamp.global_transform = Transform3D(place.basis, foot)
	var light := OmniLight3D.new()
	light.light_color = CANDLE
	light.light_energy = 2.2
	light.omni_range = 8.0
	light.light_volumetric_fog_energy = 0.4
	add_child(light)
	light.global_position = foot + place.basis.y * 3.4


## Kapıdan kaideye koyu kırmızı halı (yere yansıtılan çizim)
func add_carpet() -> void:
	var size := Vector2i(96, 336) # 2 cm'lik ilmekler
	var picture := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			var off := absf(x - size.x / 2.0 + 0.5) / (size.x / 2.0) # 0 ortası, 1 kenarı
			var end := minf(y, size.y - 1 - y) / (size.x / 2.0)
			var edge := minf(1.0 - off, end)
			var color := Color(0.2, 0.022, 0.03)
			if absi((x - size.x / 2) % 24 - 12) + absi(y % 42 - 21) in [9, 10]: # baklava deseni
				color = Color(0.3, 0.05, 0.045)
			if edge > 0.12 and edge < 0.2 or edge > 0.26 and edge < 0.3:
				color = Color(0.4, 0.27, 0.11)
			picture.set_pixel(x, y, color * randf_range(0.82, 1.0) * Color(1, 1, 1, 0) + Color(0, 0, 0, 1))
	picture.generate_mipmaps()
	var carpet := Decal.new()
	carpet.texture_albedo = ImageTexture.create_from_image(picture)
	carpet.size = Vector3(1.9, 0.6, 6.7)
	carpet.cull_mask = 1 # X'in ve şamdanların üstüne düşmesin
	add_child(carpet)
	carpet.global_transform = Transform3D(place.basis, library.on_floor(Vector3(0, 0, 7.35)))


func _process(delta: float) -> void:
	time += delta
	for i in candles.size():
		candles[i].light_energy = candle_power * lit[i] * (1.15 + 0.1 * sin(time * 9.0 + i * 2.1) + 0.06 * sin(time * 23.0 + i))


func open_doors(seconds: float) -> void:
	for i in 2:
		var turn := DOOR_TURN * (1.0 if i == 0 else -1.0)
		var from := leaves[i].basis
		create_tween().tween_method(func(t: float) -> void: leaves[i].basis = from * Basis(Vector3.UP, turn * t), 0.0, 1.0, seconds) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Altın dalga geçtikçe mumlar söner
func candles_out() -> void:
	for i in candles.size():
		var local := place.affine_inverse() * candles[i].global_position
		get_tree().create_timer(seals.arrival(Vector2(local.x, local.z))).timeout.connect(func() -> void:
			for flame in flames[i]:
				flame.visible = false
			create_tween().tween_method(func(value: float) -> void: lit[i] = value, lit[i], 0.0, 0.18))


## Altın kıvılcımlar from'dan kitaplıklara uçar, değdikleri yer tutuşur
func sparks(from: Vector3) -> void:
	for i in FIRES.size():
		get_tree().create_timer(i * SPARK_GAP).timeout.connect(throw_spark.bind(from, FIRES[i]))


func throw_spark(from: Vector3, spot: Array) -> void:
	var to := fire_place(spot) + place.basis.y * 0.8
	var spark := OmniLight3D.new() # uçarken geçtiği yeri aydınlatan küçük altın ışık
	spark.light_color = GOLD
	spark.light_energy = 1.6
	spark.omni_range = 3.0
	for look: Array in [[0.1, Color(1.0, 0.86, 0.55) * 4.0], [0.62, GOLD * 0.9]]: # çekirdeği ve halesi
		var dot := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * look[0]
		var shine := StandardMaterial3D.new()
		shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		shine.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		shine.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		shine.albedo_texture = PlanetHome.soft_spot()
		shine.albedo_color = look[1]
		quad.material = shine
		dot.mesh = quad
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spark.add_child(dot)
	add_child(spark)
	spark.global_position = from
	var middle := (from + to) / 2.0 + place.basis.y * 1.6
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void: spark.global_position = from.lerp(middle, t).lerp(middle.lerp(to, t), t), 0.0, 1.0, SPARK_TIME)
	tween.tween_callback(func() -> void:
		spark.queue_free()
		burn(spot))


func fire_place(spot: Array) -> Vector3:
	return library.on_floor(Vector3(spot[0], spot[1], spot[2]))


func burn(spot: Array) -> void:
	var fire := library.add_fire(fire_place(spot), spot[3])
	fire.reparent(self)
	fire.light.visible = spot[4]
	fire.light.omni_range = 9.0
	fire.power = 1.8
	fire.ignite()


## Deneme ateşi (ısınma) söner
func put_out() -> void:
	for node in get_children():
		if node.scene_file_path == PlanetLibrary.FIRE.resource_path:
			node.queue_free()


## Yangın çatıya ve cepheye vurdu (dışarıdaki çekimler)
func burn_through() -> void:
	for spot: Array in ROOF_FIRES:
		burn(spot)
