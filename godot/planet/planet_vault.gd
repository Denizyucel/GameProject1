# Hafıza Mahzeni (Act III): zamanın durduğu kütüphane. Duvarlar, raflar, merdiven ve dışarıdaki karanlık model
# (tools/planet/vault.mjs → buildings/vault_*.glb; yerleri ve engelleri vault.json). Burada konanlar kodla: şamdanların mavi
# ışığı, havada donmuş kitaplar, sayfalar ve toz, yerdeki durmuş saat, üç kanattaki rün halkaları. Hiçbiri kıpırdamaz.
# Ortamın karanlığı planet_light.gd'de (vault). planet_act3.gd ilk inişte, ekran kararmışken ekler; sonra hep durur.
# Duvarlar baktıkları yöne göre 8 model: izometrikte kameraya yakın yanın duvarları gizlenir (dipleri kalır), TPS'te hepsi durur.

class_name PlanetVault
extends Node3D

const DIR := "res://planet/buildings/"
const HIDE_FROM := -0.1 # duvarın dışarı yönü ile kameranın yönü bu kadar örtüşünce gizlenir (1: tam karşıda, 0: yandan)
const NEAR_FADE := [1.5, 4.5] # havadaki kâğıt ve kitaplar TPS kamerasının dibinde silinir (m)
const BLUE := Color(0.45, 0.68, 1.0)
const LAMP_HEIGHT := 1.9
const CLOCK_RADIUS := 6.2 # m
const CLOCK_PIXELS := 1024
const CLOCK_HANDS := [[95.0, 0.42, 26], [60.0, 0.72, 16]] # üçü on geçe: [açı (derece, 12'den), boy (0..1), kalınlık (piksel)]
const CLOSED := ["vault_kitap_0", "vault_kitap_1", "vault_kitap_2", "vault_kitap_3"] # tools/planet/books.mjs
const OPEN := ["vault_acik_0", "vault_acik_1"]
const PAPER_BRIGHT := 1.25
const PAPER_GLOW := Color(0.1, 0.13, 0.18) # havadaki sayfalar karanlıkta da seçilsin
const HALL_BOOKS := 150
const WING_BOOKS := 26 # kanat başına
const FALL_TIME := 1.5 # anı uyanınca kanadındaki kitapların düşmesi (sn)
const PAGES := 130
const MOTES := 420
const RING_RADIUS := 2.4

var world: Node3D # planet_world.gd
var details: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "vault.json"))
var place := Transform3D.IDENTITY # salonun ortası: +y yukarı, +z giriş merdiveni
var walls: Array[MeshInstance3D] = [] # sıra: dışarı yönü k * 45°
var arches := {} # k → salonun o yandaki kemeri
var center := Node3D.new() # görev hedefi
var piles: Array[MultiMesh] = [] # havadaki kitaplar, model başına bir küme
static var floating: ORMMaterial3D


func _ready() -> void:
	place = placement(world.planet, details)
	for k in 8:
		walls.append(add_model("vault_%d" % k))
		walls[k].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # binlerce cildi gölge için yeniden çizmek kareyi yavaşlatıyordu
	for k: int in [0, 2, 4, 6]:
		arches[k] = add_model("vault_kemer_%d" % k)
	paint_void(add_model("vault_low"))
	for box: Array in details["walls"]:
		var turn := Basis(Vector3.UP, box[4])
		add_wall(Vector3(box[0], 0, box[1]), turn, Vector2(box[2], box[3]), PlanetObjects.LIBRARY)
	var stairs: Array = details["stairs"]
	add_wall(Vector3(stairs[0], 0, stairs[1]), Basis.IDENTITY, Vector2(stairs[2], stairs[3]), PlanetObjects.LIBRARY_LOW)
	for lamp: Array in details["lamps"]:
		add_lamp(Vector2(lamp[0], lamp[1]))
	center.name = "Ortasi"
	add_child(center)
	center.global_position = on_floor(Vector2.ZERO)
	add_clock()
	for wing: Array in details["wings"]:
		add_ring(Vector2(wing[0], wing[1]))
	add_books()
	add_motes()


## Mahzenin yeri (kurulmadan önce de bilinsin)
static func placement(planet: Planet, data: Dictionary) -> Transform3D:
	var at := vector(data["at"])
	return Transform3D(Basis(vector(data["x"]), at, vector(data["z"])), planet.surface_point(at))


static func vector(list: Array) -> Vector3:
	return Vector3(list[0], list[1], list[2]).normalized()


## Yerel (x, z) noktasının zemindeki yeri, dünyada
func on_floor(at: Vector2) -> Vector3:
	return world.planet.surface_point((place * Vector3(at.x, 0, at.y)).normalized())


func spot(key: String) -> Vector3:
	return on_floor(Vector2(details[key][0], details[key][1])).normalized()


func spot_at(at: Vector2) -> Vector3:
	return on_floor(at).normalized()


func add_model(file: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = file
	part.mesh = PlanetDecor.load_mesh(DIR + file + ".glb")
	add_child(part)
	part.global_transform = place
	return part


## Dışarısı sisin rengiyle aynı, ışık almayan bir karanlık
func paint_void(low: MeshInstance3D) -> void:
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = PlanetLight.VAULT_FOG
	for i in low.mesh.get_surface_count():
		if low.mesh.surface_get_material(i).resource_name == "bosluk":
			low.set_surface_override_material(i, dark)


func add_wall(at: Vector3, turn: Basis, half: Vector2, kind: String) -> void:
	world.objects.add_block([place * at, place.basis * turn.x, place.basis * turn.z, place.basis.y, half.x, half.y, kind])


func add_lamp(at: Vector2) -> void:
	var light := OmniLight3D.new()
	light.light_color = BLUE
	light.light_energy = 2.6
	light.omni_range = 9.0
	light.omni_attenuation = 1.3
	add_child(light)
	light.global_position = place * Vector3(at.x, LAMP_HEIGHT, at.y)
	world.objects.add_block([on_floor(at), place.basis.x, place.basis.z, place.basis.y, 0.2, 0.2, PlanetObjects.LIBRARY_LOW])


func _process(_delta: float) -> void:
	var toward := PlanetMove.tangent(place.basis.y, world.camera.global_basis.z)
	for k in 8:
		var out := place.basis * Vector3(sin(k * PI / 4), 0, cos(k * PI / 4))
		var shown: bool = world.camera.third_person or out.dot(toward) < HIDE_FROM
		walls[k].visible = shown
		if arches.has(k): # oyuncu kemerin ardındaysa ve kamera bu yandaysa araya girer
			var beyond: bool = (world.player.global_position - place.origin).dot(out) > float(details["hall"]) - 1.0
			arches[k].visible = world.camera.third_person or (shown and not beyond)


## Yere yansıtılan çizim
func add_decal(at: Vector2, radius: float, albedo: Texture2D, emission: Texture2D, energy: float) -> void:
	var decal := Decal.new()
	decal.texture_albedo = albedo
	decal.texture_emission = emission
	decal.modulate = BLUE
	decal.emission_energy = energy
	decal.normal_fade = 0.3
	decal.size = Vector3(radius * 2.0, 1.2, radius * 2.0)
	add_child(decal)
	var ground := on_floor(at)
	decal.global_transform = Transform3D(PlanetMove.surface_basis(ground.normalized(), place.basis.z), ground) # çizimin üstü kuzeye (-z)


func add_ring(at: Vector2) -> void:
	if PlanetRuneCircle.drawing == null:
		PlanetRuneCircle.draw_runes()
	add_decal(at, RING_RADIUS, PlanetRuneCircle.mask, PlanetRuneCircle.drawing, 1.5)
	var light := OmniLight3D.new()
	light.light_color = BLUE
	light.light_energy = 2.2
	light.omni_range = 7.0
	add_child(light)
	light.global_position = on_floor(at) + place.basis.y * 1.6


## Salonun zeminindeki durmuş saat: iki halka, dakika ve saat çizgileri, akrep ve yelkovan
func add_clock() -> void:
	var image := Image.create(CLOCK_PIXELS, CLOCK_PIXELS, true, Image.FORMAT_RGBA8)
	image.fill(Color(1, 1, 1, 0))
	for ring: Array in [[0.97, 9], [0.8, 5], [0.1, 12]]:
		for i in 3000:
			stroke_dot(image, Vector2.from_angle(TAU * i / 3000) * ring[0], ring[1])
	for i in 60:
		var out := Vector2.from_angle(TAU * i / 60)
		stroke(image, out * (0.84 if i % 5 == 0 else 0.92), out * 0.95, 14 if i % 5 == 0 else 5)
	for hand: Array in CLOCK_HANDS:
		var way := Vector2.from_angle(deg_to_rad(float(hand[0]) - 90.0))
		stroke(image, way * -0.12, way * hand[1], hand[2])
		stroke(image, way * hand[1], way * (hand[1] + 0.05), int(hand[2]) / 2)
	var black := Image.create(CLOCK_PIXELS, CLOCK_PIXELS, true, Image.FORMAT_RGBA8)
	black.fill(Color.BLACK) # ışıma saydamlığa bakmaz
	black.blend_rect(image, Rect2i(0, 0, CLOCK_PIXELS, CLOCK_PIXELS), Vector2i.ZERO)
	add_decal(Vector2.ZERO, CLOCK_RADIUS, PlanetRuneCircle.with_mipmaps(image), PlanetRuneCircle.with_mipmaps(black), 0.9)


static func stroke_dot(image: Image, at: Vector2, width: int) -> void:
	var p := Vector2i(((at * 0.98 + Vector2.ONE) * 0.5 * CLOCK_PIXELS).round())
	image.fill_rect(Rect2i(p - Vector2i.ONE * (width / 2), Vector2i.ONE * width), Color.WHITE)


static func stroke(image: Image, from: Vector2, to: Vector2, width: int) -> void:
	var steps := ceili(from.distance_to(to) * CLOCK_PIXELS * 0.5)
	for i in steps + 1:
		stroke_dot(image, from.lerp(to, float(i) / steps), width)


## Havada donmuş kitaplar: salonda yukarı dönen bir sarmal, kanatlarda dağınık. Yarısı açık, sayfaları çevrilirken kalmış
func add_books() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 12
	var spots: Array[Transform3D] = []
	for i in HALL_BOOKS:
		var t := float(i) / HALL_BOOKS
		var angle := t * TAU * 3.5 + random.randf_range(-0.25, 0.25)
		var reach := lerpf(9.2, 5.0, t) + random.randf_range(-0.9, 0.9)
		spots.append(tumbled(random, Vector3(cos(angle) * reach, lerpf(1.9, 8.5, t) + random.randf_range(-0.5, 0.5), sin(angle) * reach)))
	for wing: Array in details["wings"]:
		for i in WING_BOOKS:
			var away := Vector2(random.randf_range(-3.6, 3.6), random.randf_range(-6.0, 5.5))
			var at := Vector2(wing[0], wing[1])
			var out := at.normalized()
			at += out * away.y + out.orthogonal() * away.x
			spots.append(tumbled(random, Vector3(at.x, random.randf_range(2.2, 5.8), at.y)))
	var half := spots.size() / 2
	spots.shuffle()
	for group: Array in [[CLOSED, spots.slice(0, half)], [OPEN, spots.slice(half)]]:
		var files: Array = group[0]
		for q in files.size():
			var mine: Array[Transform3D] = []
			for i in range(q, group[1].size(), files.size()):
				mine.append(group[1][i])
			piles.append(scatter(files[q], loose(files[q]), mine))
	var leaves: Array[Transform3D] = []
	for i in PAGES:
		var angle := random.randf() * TAU
		var reach := sqrt(random.randf()) * 10.0
		leaves.append(tumbled(random, Vector3(cos(angle) * reach, random.randf_range(0.6, 7.0), sin(angle) * reach)))
	piles.append(scatter("Sayfalar", loose("vault_yaprak"), leaves))


## i. kanadın havadaki kitapları yere düşer (anı uyandı: zaman akıyor)
func drop_books(i: int) -> void:
	var middle := Vector2(details["wings"][i][0], details["wings"][i][1])
	drop(func(at: Vector2) -> bool: return at.distance_to(middle) <= 7.5 and at.length() >= float(details["hall"]))


## Salonunkiler (Ayna Tayfı dağılınca)
func drop_hall_books() -> void:
	drop(func(at: Vector2) -> bool: return at.length() < float(details["hall"]))


func drop(chosen: Callable) -> void:
	var falling := [] # [küme, sıra, ilk duruş, son duruş]
	for pile in piles:
		for k in pile.instance_count:
			var from := pile.get_instance_transform(k)
			var at := Vector2(from.origin.x, from.origin.z)
			if not chosen.call(at):
				continue
			var down: float = -at.length_squared() / (2.0 * world.planet.radius) + 0.04 # zemin kürenin üstünde: ortadan uzaklaştıkça alçalır
			falling.append([pile, k, from, Transform3D(Basis(Vector3.UP, from.basis.get_euler().y), Vector3(at.x, down, at.y))])
	create_tween().tween_method(func(t: float) -> void:
		for book: Array in falling:
			var from: Transform3D = book[2]
			var to: Transform3D = book[3]
			var high := maxf(to.origin.y, from.origin.y - 4.9 * t * t)
			var turned := clampf((from.origin.y - high) / (from.origin.y - to.origin.y), 0.0, 1.0)
			var basis := Basis(from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), turned))
			(book[0] as MultiMesh).set_instance_transform(book[1], Transform3D(basis, Vector3(to.origin.x, high, to.origin.z))), 0.0, FALL_TIME, FALL_TIME)


static func tumbled(random: RandomNumberGenerator, at: Vector3) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(random.randf_range(-0.9, 0.9), random.randf() * TAU, random.randf_range(-0.9, 0.9))), at)


func scatter(title: String, mesh: Mesh, spots: Array[Transform3D]) -> MultiMesh:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = spots.size()
	for i in spots.size():
		many.set_instance_transform(i, spots[i])
	var instance := MultiMeshInstance3D.new()
	instance.name = title
	instance.multimesh = many
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	instance.global_transform = place
	return many


## Havadaki kitap ve yaprak modelleri: raftakilerin malzemesi, ama hafif ışıyan ve kameranın dibinde silinen hali
static func loose(file: String) -> Mesh:
	var mesh := PlanetDecor.load_mesh(DIR + file + ".glb")
	if floating == null and mesh.surface_get_material(0) is ORMMaterial3D:
		floating = mesh.surface_get_material(0).duplicate()
		floating.albedo_color = Color.WHITE * PAPER_BRIGHT # sayfaları açık renk: raftakiler kadar parlatmak gerekmiyor
		floating.emission = PAPER_GLOW
		floating.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
		floating.distance_fade_min_distance = NEAR_FADE[0]
		floating.distance_fade_max_distance = NEAR_FADE[1]
	if floating:
		mesh.surface_set_material(0, floating)
	return mesh


## Havada asılı kalmış toz: salonda seyrek, rün halkalarının üstünde sütun gibi sık
func add_motes() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var spots: Array[Transform3D] = []
	for i in MOTES:
		var angle := random.randf() * TAU
		var at := Vector2.from_angle(angle) * sqrt(random.randf()) * (10.5 if i % 4 == 0 else RING_RADIUS)
		if i % 4:
			var wing: Array = details["wings"][i % 4 - 1]
			at += Vector2(wing[0], wing[1])
		spots.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * random.randf_range(0.5, 1.5)), Vector3(at.x, random.randf_range(0.2, 6.0), at.y)))
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.11
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.albedo_texture = PlanetHome.soft_spot()
	material.albedo_color = BLUE
	quad.material = material
	scatter("Toz", quad, spots)
