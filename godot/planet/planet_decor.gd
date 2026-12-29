# Gezegenin doğal dekoru: ağaçlar, çalılar, kayalar, yaprak yığınları (editördeki gibi zemin türüne göre).
# Veri ve modeller Node'da üretilir (tools/planet/build_decor.mjs): planet_decor.bin her nesnenin yerini/yönünü/boyunu,
# planet/decor/<tür>_<çeşit>.glb modelleri tutar. Hepsi birden çizilmez (gezegende ~78 bin nesne): gezegen ~80 m'lik
# parçalara bölünmüş; odağa (oyuncu) BUILD_RANGE'den yakın parçalar kurulur, REMOVE_RANGE'den uzaklaşanlar silinir.
# Her parçada aynı modelin bütün kopyaları tek MultiMeshInstance3D ile çizilir (MultiMesh: bir mesh'i tek çizim
# çağrısında birçok yere koyar; yüzlerce ağaç için yüzlerce düğüm gerekmez).
# Ağaçların, kayaların ve çalıların iki hali var (tools/planet/trees.mjs, rocks.mjs, bushes.mjs): parçalar sade halini (<ad>_lo.glb, ~350 üçgen) çizer; odağa FULL_RANGE'den yakın
# her ağacın yerine tam ayrıntılısı (~3 bin üçgen) tek düğüm olarak konur, sadesi o sırada sıfıra küçültülür (update_detail). Yakındaki
# ağacın gölgesini de sade hali düşürür (yalnızca gölge çizen ikinci bir düğüm): sık ormanda 1.5 ms.
# En yakın köşesi HORIZON_RANGE'den uzak parçalarda ağaçların ufuk hali (<ad>_uz.glb, ~110 üçgen).

class_name PlanetDecor
extends Node3D

const DATA_PATH := "res://planet/planet_decor.bin"
const MODEL_DIR := "res://planet/decor/"
const BUILD_RANGE := 190.0 # m; parçanın merkezi odağa bundan yakınsa kurulur (parça ~80 m)
const REMOVE_RANGE := 240.0 # bundan uzaklaşan parça silinir (arada pay: sınırda gidip gelmesin)
const CHECK_EVERY := 0.3 # saniye
const NO_SHADOW := ["leaves", "rock", "egrelti"] # gölgesi görünmez, çizim yükü olmasın (kayanın gölgesini yakındaki ayrıntılı hali düşürür)
# Ağaç gövdeleri yürümeyi engeller (editördeki gibi: gövdenin merkezine 0.55 m'den fazla yaklaşılmaz); devrik gövde, kütük ve kayalar da
# (LOGS). Çalı ve yaprak yığını engel değil.
const TREE_KINDS := ["oak", "maple", "birch", "bare", "yew"]
const TRUNK_REACH := 0.55 # m
const FULL_RANGE := 34.0 # m
const HORIZON_RANGE := 60.0 # m
const FULL_KEEP := 4.0 # sınırda gidip gelmesin
const CHUNK_REACH := 62.0 # parçanın ortasından köşesine (m)
const LOGS := {"devrik": [-1.9, -0.95, 0.0, 0.95, 1.9], "kutuk": [0.0], "rock": [-0.45, 0.45]} # devrik gövde, kütük, kaya: x ekseninde gövde sayılan yerler (m)
const NEAR_TRUNKS := 12.0 # odağın bu kadar çevresindeki gövdeler hızlı bakılsın diye ayrı listede

@export var planet: Planet
@export var focus: Node3D

var data := PackedByteArray()
var kinds: Array[String] = []
var meshes: Array = [] # meshes[tür][çeşit] = Mesh
var chunk_size := 16 # köşe
var chunks_per_side := 24
var offsets := PackedInt32Array() # parçanın verideki başlangıcı (nesne sayısının yeri)
var centers := PackedVector3Array() # parça merkezinin yönü
var built := {} # parça no -> Node3D
var far_meshes: Array = [] # far_meshes[tür][çeşit]: ağaçların sade hali ya da null
var horizon_meshes := {} # sade mesh -> ufuktaki hali
var at_horizon := {} # parça no -> ağaçları şu an ufuk halinde mi
var trees := {} # parça no -> Array ([sade kopyaların MultiMesh'i, sırası, yeri, tür, çeşit, yakın düğümü ya da null])
var full_range := FULL_RANGE # deneme betiği değiştirir
var trunks := {} # parça no -> PackedVector3Array (kurulu parçalardaki ağaçların yönü)
var nearby := PackedVector3Array() # odağın yakınındaki gövdeler (check'te yenilenir)
var check_left := 0.0
var wanted: Array[int] = []


func _ready() -> void:
	if planet == null:
		planet = Planet.active # sahnede Dekor'dan önce gelen Arazi
	if not load_data():
		push_error("Dekor verisi yok: node tools/planet/build_decor.mjs çalıştır")
		set_process(false)


func load_data() -> bool:
	data = FileAccess.get_file_as_bytes(DATA_PATH)
	if data.size() < 8 or data.slice(0, 4).get_string_from_ascii() != "NGD1":
		return false
	var at := 4
	var kind_count := data.decode_s32(at)
	at += 4
	for k in kind_count:
		var length := data[at]
		var kind := data.slice(at + 1, at + 1 + length).get_string_from_utf8()
		var variants := data[at + 1 + length]
		at += 2 + length
		kinds.append(kind)
		var list := []
		var far_list := []
		for v in variants:
			var path := MODEL_DIR + "%s_%d" % [kind, v]
			list.append(load_mesh(path + ".glb"))
			var far: Mesh = load_mesh(path + "_lo.glb") if ResourceLoader.exists(path + "_lo.glb") else null
			far_list.append(far)
			if far and ResourceLoader.exists(path + "_uz.glb"):
				horizon_meshes[far] = load_mesh(path + "_uz.glb")
		meshes.append(list)
		far_meshes.append(far_list)
	chunk_size = data.decode_s32(at)
	at += 4
	chunks_per_side = planet.grid / chunk_size
	for f in 6:
		for cj in chunks_per_side:
			for ci in chunks_per_side:
				offsets.append(at)
				var middle := chunk_size / 2
				centers.append(planet.vertex_dir(f, ci * chunk_size + middle, cj * chunk_size + middle))
				at += 4 + data.decode_s32(at) * 50
	return true


## .glb'nin içindeki tek mesh'i al (sahneyi yalnızca mesh'i bulmak için açar)
static func load_mesh(path: String) -> Mesh:
	var scene := load(path) as PackedScene
	if scene == null:
		return null
	var root := scene.instantiate()
	var found := root.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = (found[0] as MeshInstance3D).mesh if not found.is_empty() else null
	root.free()
	PlanetMaterials.apply(mesh, path.begins_with(MODEL_DIR) and not path.trim_suffix(".glb").right(1).is_valid_int()) # gotik sonbahar dokuları (godot/textures varsa)
	return mesh


func _process(delta: float) -> void:
	if focus == null:
		return
	check_left -= delta
	if check_left <= 0:
		check_left = CHECK_EVERY
		check()
	# Karede en fazla bir parça kur (takılma olmasın); en yakını önce
	if not wanted.is_empty():
		build_chunk(wanted.pop_front())


## Hangi parçalar kurulmalı / silinmeli
func check() -> void:
	var here := focus.global_position.normalized()
	var distances := {}
	for n in centers.size():
		var distance := acos(clampf(here.dot(centers[n]), -1, 1)) * planet.radius
		if distance < BUILD_RANGE and not built.has(n):
			distances[n] = distance
		elif distance > REMOVE_RANGE and built.has(n):
			(built[n] as Node3D).queue_free()
			built.erase(n)
			trunks.erase(n)
			trees.erase(n)
			at_horizon.erase(n)
	wanted.assign(distances.keys())
	wanted.sort_custom(func(a: int, b: int) -> bool: return distances[a] < distances[b])
	update_nearby()
	update_detail()


## Yakındaki ağaçlar tam ayrıntılı, uzaktakiler sade
func update_detail() -> void:
	var here := focus.global_position
	for n: int in trees:
		var closest := (centers[n] * here.length()).distance_to(here) - CHUNK_REACH
		var away := closest > full_range + FULL_KEEP
		var horizon := closest > HORIZON_RANGE - (FULL_KEEP if at_horizon.get(n, false) else 0.0)
		if horizon != at_horizon.get(n, false):
			at_horizon[n] = horizon
			for child in (built[n] as Node3D).get_children():
				if child.has_meta("far"):
					var far: Mesh = child.get_meta("far")
					(child as MultiMeshInstance3D).multimesh.mesh = horizon_meshes.get(far, far) if horizon else far
		for tree: Array in trees[n]:
			var near: bool = not away and (tree[2] as Transform3D).origin.distance_to(here) < full_range + (FULL_KEEP if tree[5] else 0.0)
			if near == (tree[5] != null):
				continue
			if near:
				var full := MeshInstance3D.new()
				full.mesh = meshes[tree[3]][tree[4]]
				full.transform = tree[2]
				full.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var shadow := MeshInstance3D.new()
				shadow.mesh = far_meshes[tree[3]][tree[4]]
				shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				full.add_child(shadow)
				(built[n] as Node3D).add_child(full)
				tree[5] = full
			else:
				(tree[5] as Node).queue_free()
				tree[5] = null
			(tree[0] as MultiMesh).set_instance_transform(tree[1], Transform3D(Basis.from_scale(Vector3.ZERO), tree[2].origin) if near else tree[2])


func update_nearby() -> void:
	nearby.clear()
	var here := focus.global_position.normalized()
	var limit := cos(NEAR_TRUNKS / planet.radius)
	for list: PackedVector3Array in trunks.values():
		for trunk in list:
			if trunk.dot(here) > limit:
				nearby.append(trunk)


## Bu yönde bir ağaç gövdesi var mı (yürüme engeli)
func blocked(direction: Vector3) -> bool:
	var reach := TRUNK_REACH / planet.radius
	for trunk in nearby:
		if trunk.distance_squared_to(direction) < reach * reach:
			return true
	return false


## Aynısı, kurulu bütün parçalarda (uzağa düşman koyarken)
func blocked_far(direction: Vector3) -> bool:
	var reach := TRUNK_REACH / planet.radius
	for list: PackedVector3Array in trunks.values():
		for trunk in list:
			if trunk.distance_squared_to(direction) < reach * reach:
				return true
	return false


## Bir parçanın bütün nesnelerini kur: aynı modelden olanlar tek MultiMesh
func build_chunk(n: int) -> void:
	if built.has(n):
		return
	var at := offsets[n]
	var count := data.decode_s32(at)
	at += 4
	var groups := {} # tür * 256 + çeşit -> Array[Transform3D]
	var chunk_trunks := PackedVector3Array()
	for q in count:
		var o := at + q * 50
		var key := data[o] * 256 + data[o + 1]
		var m := data.slice(o + 2, o + 50).to_float32_array()
		var xform := Transform3D(Basis(Vector3(m[0], m[1], m[2]), Vector3(m[3], m[4], m[5]), Vector3(m[6], m[7], m[8])), Vector3(m[9], m[10], m[11]))
		if not groups.has(key):
			groups[key] = []
		groups[key].append(xform)
		if kinds[data[o]] in TREE_KINDS:
			chunk_trunks.append(xform.origin.normalized())
		for x: float in LOGS.get(kinds[data[o]], []):
			chunk_trunks.append((xform * Vector3(x, 0, 0)).normalized())
	var chunk_trees := []
	var holder := Node3D.new()
	holder.name = "Parca_%d" % n
	for key in groups:
		var kind: int = key / 256
		var far: Mesh = far_meshes[kind][key % 256]
		var mesh: Mesh = far if far else meshes[kind][key % 256]
		if mesh == null:
			continue
		var list: Array = groups[key]
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = mesh
		multimesh.instance_count = list.size()
		for i in list.size():
			multimesh.set_instance_transform(i, list[i])
			if far:
				chunk_trees.append([multimesh, i, list[i], kind, key % 256, null])
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multimesh
		if far:
			instance.set_meta("far", far)
		if kinds[kind] in NO_SHADOW:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(instance)
	add_child(holder)
	built[n] = holder
	trunks[n] = chunk_trunks
	trees[n] = chunk_trees
	if focus:
		update_nearby()


## Hemen kur (açılışta: karakter boş arazide doğmasın)
func build_now() -> void:
	check()
	while not wanted.is_empty():
		build_chunk(wanted.pop_front())
	update_detail()
