# Yanık Kütüphane'nin içi (gezegende, St. Aldric Manastırı): eşyalar, ateşler ve görüş penceresi. Yapının kendisini ve duvar
# engellerini PlanetObjects koyar; hangi eşya nerede, ateş nerede: buildings/library.json (tools/planet/library.mjs yazar).
# Görüş penceresi: izometrik kamerada karakterle kamera arasında kalan duvar, karakterin çevresinde noktalı silinir
# (planet_surface.gdshader'ın WINDOW hali; yalnızca bu yapıda). TPS'te gerekmez: kamera duvara gelince yaklaşır.
# planet_story.gd "Kutuphane" düğümü olarak ekler.

class_name PlanetLibrary
extends Node3D

const KIT_DIR := "res://assets/kit/"
const FIRE := preload("res://effects/fire.tscn")
const VISIBLE_RANGE := 220.0 # eşyalar bundan uzakta çizilmez (m)
const NEAR := 16.0 # karakter yapının ortasına bundan yakınken pencere açılır (m)
const OPEN_SPEED := 3.0
const CHEST := 1.0
const FIRE_LIGHT := 7.0 # ateş ışığının uzandığı yer (m); 9'ken yedisi üst üste binip kareyi 1-2 ms uzatıyordu
const ITEM_DETAIL := 0.35 # eşyalar 10 bin üçgenlik: uzaktayken Godot'nun sade sürümlerine daha erken geçsin (1 = normal)
const FLAT_ITEMS := ["kitap-yigini"] # yerde yatanlar gölge düşürmez

var world: Node3D # planet_world.gd
var place := Transform3D.IDENTITY # yapının yeri: +y yukarı, +z kapı (köy yolu)
var window: Array[ShaderMaterial] = []
var strength := 0.0
var tops := {} # eşyanın adı → üstünün zeminden yüksekliği (m)
var ruin: Array[Node3D] = [] # yangından kalanlar (kaide hariç eşyalar, ateşler)


func _ready() -> void:
	place = world.objects.library_at
	add_window()
	for item: Array in PlanetObjects.library_details()["furniture"]:
		var model := add_item(item[0], Vector3(item[1], 0, item[2]), deg_to_rad(item[3]), item[4])
		if item[0] != PlanetLetter.DAIS:
			ruin.append(model)
	for spot: Array in PlanetObjects.library_details()["fires"]:
		var fire := add_fire(on_floor(Vector3(spot[0], 0, spot[1])), spot[2])
		fire.ignite()
		ruin.append(fire)


## Açılış sahnesi (planet_opening.gd) yıkıntıyı gizler: o gece yapı henüz sağlamdı (planet_library_whole.gd). Kaide yerinde kalır
func show_ruin(on: bool) -> void:
	world.objects.library_body.visible = on
	for node in ruin:
		node.visible = on


## Yerel noktanın (m) zemindeki yeri, dünyada. at.y: zeminden yükseklik
func on_floor(at: Vector3) -> Vector3:
	var up := (place * Vector3(at.x, 0, at.z)).normalized()
	return up * (world.planet.radius + world.planet.height_at(up) + at.y)


func add_item(part: String, at: Vector3, turn: float, size: float) -> Node3D:
	var model := (load(KIT_DIR + part + ".glb") as PackedScene).instantiate() as Node3D
	add_child(model)
	var box := AABB()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var own: AABB = WallCutter.relative_transform(mesh, model) * mesh.get_aabb()
		box = own if box.size == Vector3.ZERO else box.merge(own)
		mesh.visibility_range_end = VISIBLE_RANGE
		mesh.lod_bias = ITEM_DETAIL
		if part in FLAT_ITEMS:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var grow := size / maxf(box.size.x, box.size.z)
	tops[part] = box.size.y * grow
	model.global_transform = Transform3D(place.basis * Basis(Vector3.UP, turn).scaled(Vector3.ONE * grow), on_floor(at) - place.basis.y * (box.position.y * grow + 0.03))
	return model


## Sönük bir ateş; ignite() ile tutuşur
func add_fire(at: Vector3, size: float) -> Node3D:
	var fire: Node3D = FIRE.instantiate()
	PlanetMove.add_effect(self, fire, at + place.basis.y * 0.3, at.normalized())
	fire.scale = Vector3.ONE * size
	fire.light.omni_range = FIRE_LIGHT
	return fire


## Yapının taş malzemelerini, pencereli gölgelendiriciyle kopyala (ötekiler aynı malzemeyi paylaşmaya devam eder)
func add_window() -> void:
	var mesh: Mesh = world.objects.library_mesh()
	for i in mesh.get_surface_count():
		var old := mesh.surface_get_material(i) as ShaderMaterial
		if not PlanetMaterials.is_surface(old):
			continue
		var copy := old.duplicate() as ShaderMaterial
		mesh.surface_set_material(i, copy)
		window.append(copy)


func _process(delta: float) -> void:
	var player: PlanetPlayer = world.player
	var near := player.global_position.distance_to(place.origin) < NEAR
	var before := strength
	strength = move_toward(strength, 1.0 if near and not world.camera.third_person else 0.0, OPEN_SPEED * delta)
	if (strength > 0.0) != (before > 0.0): # piksel silen gölgelendirici pahalı: yalnızca pencere açıkken
		for material in window:
			var mode: String = material.get_meta("mode")
			material.shader = PlanetMaterials.window_shader(mode) if strength > 0.0 else PlanetMaterials.surface_shader(false, mode)
	if strength == 0.0:
		return
	for material in window:
		material.set_shader_parameter("hole_strength", strength)
		material.set_shader_parameter("hole_center", player.global_position + player.direction * CHEST)
		material.set_shader_parameter("camera_back", world.camera.global_basis.z)
