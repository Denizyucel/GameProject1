# Gezegenin yerleşimleri: kasaba, köy, malikâne, manastır, fener, kulübe ve türbelerin yapıları ve eşyaları (editörün
# genSettlements'ı; veri tools/planet/build_planet.mjs → planet_objects.bin, modeller build_buildings.mjs → planet/buildings/,
# ağaç / çalı / balkabağı gibi doğal olanlar build_decor.mjs → planet/decor/).
# PlanetDecor gibi ~80 m'lik parçalar halinde: odağa BUILD_RANGE'den yakın parçalar kurulur, aynı modelin kopyaları tek
# MultiMeshInstance3D. Yapılar yürümeyi engeller (editörün oyun kipindeki kural: taban dikdörtgeni + 0.35 m; mezarlık kapısı
# ve köprüden geçilir, süs eşyaları engel değil).

class_name PlanetObjects
extends Node3D

const DATA_PATH := "res://planet/planet_objects.bin"
const BUILDING_DIR := "res://planet/buildings/"
const DECOR_DIR := "res://planet/decor/"
const ITEM := 82 # bayt: tür, çeşit, 12 + 8 float32
const BUILD_RANGE := 260.0 # m; yapılar büyük, dekordan daha uzaktan görünsün
const REMOVE_RANGE := 310.0
const CHECK_EVERY := 0.3
const NEAR_BLOCKS := 45.0 # odağın bu kadar çevresindeki engel kutuları ayrı listede (en büyük yapı ~30 m)
const MARGIN := 0.35 # editörün oyun kipindeki pay
const NO_SHADOW := ["grave", "leaves", "rock", "pumpkin", "bench", "crates"]

@export var planet: Planet
@export var focus: Node3D

var data := PackedByteArray()
var kinds: Array[String] = []
var blocking: Array[bool] = []
var meshes: Array = [] # meshes[tür][çeşit]
var offsets := PackedInt32Array()
var centers := PackedVector3Array()
var built := {} # parça no -> Node3D
var blocks := {} # parça no -> Array (engel kutuları: [konum, x ekseni, z ekseni, yukarı, hx, hz])
var nearby: Array = []
var wanted: Array[int] = []
var check_left := 0.0


func _ready() -> void:
	if planet == null:
		planet = Planet.active
	if not load_data():
		push_error("Yerleşim verisi yok: node tools/planet/build_planet.mjs çalıştır")
		set_process(false)


func load_data() -> bool:
	data = FileAccess.get_file_as_bytes(DATA_PATH)
	if data.size() < 8 or data.slice(0, 4).get_string_from_ascii() != "NGO1":
		return false
	var at := 4
	var kind_count := data.decode_s32(at)
	at += 4
	for k in kind_count:
		var length := data[at]
		var kind := data.slice(at + 1, at + 1 + length).get_string_from_utf8()
		var variants := data[at + 1 + length]
		var flags := data[at + 2 + length]
		at += 3 + length
		kinds.append(kind)
		blocking.append(flags & 2 != 0)
		var list := []
		for v in variants:
			var dir := DECOR_DIR if flags & 1 else BUILDING_DIR
			list.append(PlanetDecor.load_mesh(dir + "%s_%d.glb" % [kind, v]))
		meshes.append(list)
	var chunk_size := data.decode_s32(at)
	at += 4
	var per_side := planet.grid / chunk_size
	for f in 6:
		for cj in per_side:
			for ci in per_side:
				offsets.append(at)
				var middle := chunk_size / 2
				centers.append(planet.vertex_dir(f, ci * chunk_size + middle, cj * chunk_size + middle))
				at += 4 + data.decode_s32(at) * ITEM
	return true


func _process(delta: float) -> void:
	if focus == null:
		return
	check_left -= delta
	if check_left <= 0:
		check_left = CHECK_EVERY
		check()
	if not wanted.is_empty():
		build_chunk(wanted.pop_front())


func check() -> void:
	var here := focus.global_position.normalized()
	var distances := {}
	for n in centers.size():
		if data.decode_s32(offsets[n]) == 0:
			continue
		var distance := here.distance_to(centers[n]) * planet.radius
		if distance < BUILD_RANGE and not built.has(n):
			distances[n] = distance
		elif distance > REMOVE_RANGE and built.has(n):
			(built[n] as Node3D).queue_free()
			built.erase(n)
			blocks.erase(n)
	wanted.assign(distances.keys())
	wanted.sort_custom(func(a: int, b: int) -> bool: return distances[a] < distances[b])
	update_nearby()


func update_nearby() -> void:
	nearby.clear()
	var here := focus.global_position
	for list: Array in blocks.values():
		for box: Array in list:
			if (box[0] as Vector3).distance_to(here) < NEAR_BLOCKS:
				nearby.append(box)


## Bu yönde bir yapı var mı (editörün heroBlocked'ı: karakterin 0.5 m yukarısı, kutunun ekseninde payla)
func blocked(direction: Vector3) -> bool:
	var p := direction * (planet.radius + planet.height_at(direction) + 0.5)
	for box: Array in nearby:
		var rel: Vector3 = p - box[0]
		if absf(rel.dot(box[1])) < box[4] + MARGIN and absf(rel.dot(box[2])) < box[5] + MARGIN and absf(rel.dot(box[3])) < 14.0:
			return true
	return false


func build_chunk(n: int) -> void:
	if built.has(n):
		return
	var at := offsets[n]
	var count := data.decode_s32(at)
	at += 4
	var groups := {}
	var chunk_blocks := []
	for q in count:
		var o := at + q * ITEM
		var kind := data[o]
		var key := kind * 256 + data[o + 1]
		var m := data.slice(o + 2, o + ITEM).to_float32_array()
		var origin := Vector3(m[9], m[10], m[11])
		var xform := Transform3D(Basis(Vector3(m[0], m[1], m[2]), Vector3(m[3], m[4], m[5]), Vector3(m[6], m[7], m[8])), origin)
		if not groups.has(key):
			groups[key] = []
		groups[key].append(xform)
		if blocking[kind]:
			chunk_blocks.append([origin, Vector3(m[12], m[13], m[14]), Vector3(m[15], m[16], m[17]), origin.normalized(), m[18], m[19]])
	var holder := Node3D.new()
	holder.name = "Parca_%d" % n
	for key in groups:
		var kind: int = key / 256
		var mesh: Mesh = meshes[kind][key % 256]
		if mesh == null:
			continue
		var list: Array = groups[key]
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = mesh
		multimesh.instance_count = list.size()
		for i in list.size():
			multimesh.set_instance_transform(i, list[i])
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multimesh
		if kinds[kind] in NO_SHADOW:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(instance)
	add_child(holder)
	built[n] = holder
	blocks[n] = chunk_blocks
	if focus:
		update_nearby()


func build_now() -> void:
	check()
	while not wanted.is_empty():
		build_chunk(wanted.pop_front())
