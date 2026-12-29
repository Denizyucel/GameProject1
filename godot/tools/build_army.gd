# Büyük savaşın hafif modelleri (bir kez çalıştırılır; asıl modeller değişince yeniden):
#   godot --headless --path godot -s tools/build_army.gd     (~5 sn) → godot/planet/army/ (Git dışında)
#   iskelet.res        : skeleton.fbx'in ~70 bin üçgenlik hali, kemikleriyle (asılı 278 bin). LightMesh.swap takar.
#   ceset.res          : ceset (flesh.glb, 296 bin üçgen) ~23 bin üçgen; beşi birden kareyi 2 ms uzatıyordu.
#   ordu_iskelet.res, ordu_olumsuz.res : kalabalık için ~1500 üçgenlik, kemiksiz model.
#   ordu_*_yer.res, ordu_*_yon.res     : o modelin hareketleri dokuya kaydedilmiş hali ("köşe animasyon dokusu"): her
#                        satır bir kare, her sütun bir köşe; piksel köşenin yeri (ikincisinde yüzünün yönü).
#                        planet_army.gdshader okur: iskelet hesabı yok, yüzlercesi tek seferde çizilir.
#   ordu.json          : hareket → [ilk satır, kare sayısı, saniye, döngü mü]

extends SceneTree

const OUT := "res://planet/army/"
const FPS := 15.0
const REAL := 70000 # üçgen
const CORPSE := 23000
const REAL_FAR := 9000
const CORPSE_FAR := 5000
const SWITCH := 3.0 # yakındaki model bu kadar uzakta (m) hafif haline geçer
const FAR := 1500
const GEAR := 260 # kalabalıkta kılıç ve kalkanın her biri
## kalabalık → [sahne, hareketler: ad → [animasyon, döngü mü]]
const CROWDS := {
	"iskelet": ["res://planet/planet_minion.tscn", {"bekle": ["hareket/idle", true], "kos": ["hareket/run", true], "vur": ["hareket/vurus2", false], "vur2": ["hareket/vurus4", false]}],
	"olumsuz": ["res://planet/planet_enemy.tscn", {"bekle": ["hareket/idle2", true], "kos": ["hareket/run", true], "vur": ["hareket/pence", false], "ol": ["hareket/olum", false]}],
}


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	lighten("res://assets/minion/skeleton.fbx", "iskelet.res", REAL, REAL_FAR)
	lighten("res://assets/minion/flesh.glb", "ceset.res", CORPSE, CORPSE_FAR)
	var clips := {}
	for key: String in CROWDS:
		clips[key] = await bake(key, CROWDS[key][0], CROWDS[key][1])
	var file := FileAccess.open(OUT + "ordu.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(clips, "\t"))
	file.close()
	quit()


func lighten(from: String, to: String, count: int, far: int) -> void:
	var source := (load(from) as PackedScene).instantiate()
	var heavy: MeshInstance3D = source.find_children("*", "MeshInstance3D", true, false)[0]
	var light := trim(heavy.mesh, count, far)
	print("%s: %d → %d üçgen" % [to, triangles(heavy.mesh), triangles(light)])
	ResourceSaver.save(light, OUT + to, ResourceSaver.FLAG_COMPRESS)
	source.free()


## Yakından görülen modeller: Godot'nun kendi sadeleştirmesi doku sınırlarına dokunmaz (kafatasında doku parçalanıyordu), bu
## yüzden belli bir sayının altına inemez. count'a en yakın basamak yeni model olur; SWITCH'ten uzakta simplify'ın far
## üçgenlik hali çizilir (aynı köşeler, ayrı üçgen listesi: Godot uzaklığa göre kendisi seçer)
static func trim(mesh: Mesh, count: int, far: int) -> ArrayMesh:
	var flags: int = mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	var from := mesh.surface_get_arrays(0)
	var helper := ImporterMesh.new()
	helper.add_surface(Mesh.PRIMITIVE_TRIANGLES, from, [], {}, null, "", flags)
	helper.generate_lods(60.0, 25.0, [])
	var best: PackedInt32Array = from[Mesh.ARRAY_INDEX]
	var levels := []
	for l in helper.get_surface_lod_count(0):
		var level := helper.get_surface_lod_indices(0, l)
		levels.append(level.size() / 3)
		if absi(level.size() / 3 - count) < absi(best.size() / 3 - count):
			best = level
	print("  basamaklar: ", levels)
	var kept := {}
	var order := PackedInt32Array()
	var lists: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
	for l in 2:
		for i in [best, coarse(mesh, far)[0]][l]:
			if not kept.has(i):
				kept[i] = order.size()
				order.append(i)
			lists[l].append(kept[i])
	var out := pick(from, order)
	out[Mesh.ARRAY_INDEX] = lists[0]
	var box := mesh.get_aabb().size
	var pixel := SWITCH * 2.0 * tan(deg_to_rad(30.0)) / 700.0 # o uzaklıkta bir piksel (m)
	var tall := 1.8 if mesh.surface_get_arrays(0)[Mesh.ARRAY_BONES] else 1.1 # modelin oyundaki en uzun kenarı (m)
	var edge := pixel * maxf(box.x, maxf(box.y, box.z)) / tall
	var done := ImporterMesh.new()
	done.add_surface(Mesh.PRIMITIVE_TRIANGLES, out, [], {edge: lists[1]}, mesh.surface_get_material(0), "", flags)
	print("  uzak hali %d üçgen, eşik %f" % [lists[1].size() / 3, edge])
	return done.get_mesh()


## Yalnızca order'daki köşeler
static func pick(from: Array, order: PackedInt32Array) -> Array:
	var count: int = (from[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
		var values: Variant = from[slot]
		if values == null or values.size() == 0:
			continue
		var each: int = values.size() / count
		var packed: Variant = values.slice(0, 0)
		for i in order:
			for e in each:
				packed.append(values[i * each + e])
		out[slot] = packed
	return out


static func triangles(mesh: Mesh) -> int:
	return mesh.surface_get_array_index_len(0) / 3


## İlk yüzeyi count üçgene indir. Köşeler önce yalnızca yerlerine göre birleştirilir (doku sınırlarında ikiye ayrılmış köşeler
## sadeleştirmeyi durduruyordu), sonra her üçgenin köşelerine asıl modelden dokuda birbirine en yakın olanları seçilir.
static func simplify(mesh: Mesh, count: int) -> ArrayMesh:
	var found := coarse(mesh, count)
	var picked: PackedInt32Array = found[0]
	# Kullanılan köşeleri sıkıştır
	var kept := {}
	var order := PackedInt32Array()
	var out_index := PackedInt32Array()
	for i in picked:
		if not kept.has(i):
			kept[i] = order.size()
			order.append(i)
		out_index.append(kept[i])
	var out := pick(mesh.surface_get_arrays(0), order)
	for i in order.size(): # yumuşak yüzey yönü: köşe başına farklı yönler az üçgende kırık kırık görünüyor
		(out[Mesh.ARRAY_NORMAL] as PackedVector3Array)[i] = found[1][found[2][order[i]]]
	out[Mesh.ARRAY_INDEX] = out_index
	var done := ImporterMesh.new()
	var flags: int = mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	done.add_surface(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, mesh.surface_get_material(0), "", flags)
	return done.get_mesh()


## simplify'ın hesabı: [asıl köşelerin sırasıyla üçgenler, birleşik köşelerin yönleri, asıl köşe → birleşik köşe]
static func coarse(mesh: Mesh, count: int) -> Array:
	var from := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = from[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = from[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = from[Mesh.ARRAY_TEX_UV]
	var index: PackedInt32Array = from[Mesh.ARRAY_INDEX]
	var cell := mesh.get_aabb().size.length() / 60000.0
	var seen := {}
	var twins: Array[PackedInt32Array] = []
	var welded := PackedVector3Array()
	var smooth := PackedVector3Array()
	var to := PackedInt32Array()
	to.resize(points.size())
	for i in points.size():
		var key := Vector3i((points[i] / cell).round())
		if not seen.has(key):
			seen[key] = welded.size()
			welded.append(points[i])
			smooth.append(Vector3.ZERO)
			twins.append(PackedInt32Array())
		var w: int = seen[key]
		to[i] = w
		smooth[w] += normals[i]
		twins[w].append(i)
	var tight := PackedInt32Array()
	for t in range(0, index.size(), 3):
		var a := to[index[t]]
		var b := to[index[t + 1]]
		var c := to[index[t + 2]]
		if a != b and b != c and a != c:
			tight.append_array([a, b, c])
	for i in smooth.size():
		smooth[i] = smooth[i].normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = welded
	arrays[Mesh.ARRAY_NORMAL] = smooth
	arrays[Mesh.ARRAY_INDEX] = tight
	var helper := ImporterMesh.new()
	helper.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	helper.generate_lods(180.0, 180.0, [])
	var best := tight
	for l in helper.get_surface_lod_count(0):
		var level := helper.get_surface_lod_indices(0, l)
		if absi(level.size() / 3 - count) < absi(best.size() / 3 - count):
			best = level
	# Doku yerleri: her köşenin ikizlerinden, üçgenin öteki köşelerine dokuda en yakın olanlar
	var picked := PackedInt32Array()
	for t in range(0, best.size(), 3):
		var spread := INF
		var choice := [0, 0, 0]
		for a in twins[best[t]]:
			var b := nearest_uv(uvs, twins[best[t + 1]], uvs[a])
			var c := nearest_uv(uvs, twins[best[t + 2]], uvs[a])
			var size := uvs[a].distance_to(uvs[b]) + uvs[a].distance_to(uvs[c]) + uvs[b].distance_to(uvs[c])
			if size < spread:
				spread = size
				choice = [a, b, c]
		picked.append_array(choice)
	return [picked, smooth, to]


static func nearest_uv(uvs: PackedVector2Array, among: PackedInt32Array, to: Vector2) -> int:
	var best := among[0]
	for i in among:
		if uvs[i].distance_squared_to(to) < uvs[best].distance_squared_to(to):
			best = i
	return best


## Bir karakterin bütün parçalarını (gövde + elindekiler) tek modele topla, hareketlerini kare kare dokuya yaz
func bake(key: String, scene: String, moves: Dictionary) -> Dictionary:
	var who: Node3D = (load(scene) as PackedScene).instantiate()
	root.add_child(who)
	who.process_mode = Node.PROCESS_MODE_DISABLED
	await process_frame
	var model: Node3D = who.get_node("Model")
	model.position = Vector3.ZERO
	model.scale = model.scale / (float(who.style["size"]) if "style" in who else 1.0)
	var skeleton: Skeleton3D = who.skeleton
	var player: AnimationPlayer = who.animation_player
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.speed_scale = 1.0
	var parts: Array[Dictionary] = []
	for piece: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var light := simplify(piece.mesh, FAR if piece.skin else GEAR)
		var arrays := light.surface_get_arrays(0)
		var one := {"arrays": arrays, "piece": piece, "material": piece.get_active_material(0)}
		if piece.skin:
			var binds: Array[int] = []
			for b in piece.skin.get_bind_count():
				var bone := piece.skin.get_bind_bone(b)
				binds.append(bone if bone >= 0 else skeleton.find_bone(piece.skin.get_bind_name(b)))
			one["binds"] = binds
		parts.append(one)
		print("%s / %s: %d üçgen, %d köşe" % [key, piece.name, triangles(light), light.surface_get_array_len(0)])
	var width := 0
	for part in parts:
		part["first"] = width
		width += (part["arrays"][Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var rows := 0
	var clips := {}
	for move: String in moves:
		var length: float = player.get_animation(moves[move][0]).length
		var count := maxi(2, roundi(length * FPS))
		clips[move] = [rows, count, length, moves[move][1]]
		rows += count
	var places := PackedFloat32Array()
	places.resize(width * rows * 4)
	var ways := PackedByteArray()
	ways.resize(width * rows * 4)
	var low := Vector3.INF
	var high := -Vector3.INF
	for move: String in moves:
		player.play(moves[move][0], 0.0)
		for f: int in clips[move][1]:
			var span: int = clips[move][1] if clips[move][3] else clips[move][1] - 1
			player.seek(clips[move][2] * f / span, true)
			skeleton.force_update_all_bone_transforms()
			var row: int = clips[move][0] + f
			for part in parts:
				var piece: MeshInstance3D = part["piece"]
				var points: PackedVector3Array = part["arrays"][Mesh.ARRAY_VERTEX]
				var normals: PackedVector3Array = part["arrays"][Mesh.ARRAY_NORMAL]
				var poses: Array[Transform3D] = []
				var each := 0
				if part.has("binds"):
					var base := who.global_transform.affine_inverse() * skeleton.global_transform
					for b in part["binds"].size():
						poses.append(base * skeleton.get_bone_global_pose(part["binds"][b]) * piece.skin.get_bind_pose(b))
					each = (part["arrays"][Mesh.ARRAY_WEIGHTS] as PackedFloat32Array).size() / points.size()
				else: # eldeki eşya: elinin kemiğiyle birlikte
					var holder := piece.get_parent()
					var chain := piece.transform
					while not holder is BoneAttachment3D:
						chain = (holder as Node3D).transform * chain
						holder = holder.get_parent()
					var hand := skeleton.find_bone((holder as BoneAttachment3D).bone_name)
					poses.append(who.global_transform.affine_inverse() * skeleton.global_transform * skeleton.get_bone_global_pose(hand) * chain)
				for i in points.size():
					var at := Vector3.ZERO
					var way := Vector3.ZERO
					if each == 0:
						at = poses[0] * points[i]
						way = poses[0].basis * normals[i]
					for e in each:
						var weight: float = part["arrays"][Mesh.ARRAY_WEIGHTS][i * each + e]
						if weight > 0.0:
							var pose := poses[part["arrays"][Mesh.ARRAY_BONES][i * each + e]]
							at += pose * points[i] * weight
							way += pose.basis * normals[i] * weight
					way = way.normalized()
					low = low.min(at)
					high = high.max(at)
					var p: int = (row * width + part["first"] + i) * 4
					places[p] = at.x
					places[p + 1] = at.y
					places[p + 2] = at.z
					places[p + 3] = 1.0
					ways[p] = roundi((way.x * 0.5 + 0.5) * 255)
					ways[p + 1] = roundi((way.y * 0.5 + 0.5) * 255)
					ways[p + 2] = roundi((way.z * 0.5 + 0.5) * 255)
					ways[p + 3] = 255
	var where := Image.create_from_data(width, rows, false, Image.FORMAT_RGBAF, places.to_byte_array())
	where.convert(Image.FORMAT_RGBAH)
	ResourceSaver.save(ImageTexture.create_from_image(where), OUT + "ordu_%s_yer.res" % key, ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(ImageTexture.create_from_image(Image.create_from_data(width, rows, false, Image.FORMAT_RGBA8, ways)), OUT + "ordu_%s_yon.res" % key, ResourceSaver.FLAG_COMPRESS)
	# Model: köşenin sütunu UV2'de; her parça kendi malzemesiyle bir yüzey
	var mesh := ArrayMesh.new()
	for part in parts:
		var from: Array = part["arrays"]
		var size: int = (from[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var columns := PackedVector2Array()
		for i in size:
			columns.append(Vector2((part["first"] + i + 0.5) / width, 0.0))
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = from[Mesh.ARRAY_VERTEX]
		out[Mesh.ARRAY_NORMAL] = from[Mesh.ARRAY_NORMAL]
		out[Mesh.ARRAY_TEX_UV] = from[Mesh.ARRAY_TEX_UV]
		out[Mesh.ARRAY_TEX_UV2] = columns
		out[Mesh.ARRAY_INDEX] = from[Mesh.ARRAY_INDEX]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
		mesh.surface_set_material(mesh.get_surface_count() - 1, part["material"])
	mesh.custom_aabb = AABB(low, high - low).grow(0.2)
	ResourceSaver.save(mesh, OUT + "ordu_%s.res" % key, ResourceSaver.FLAG_COMPRESS)
	print("%s: doku %d x %d, kutu %s .. %s, hareketler %s" % [key, width, rows, low, high, clips])
	who.queue_free()
	# Koşu, kalabalığın ilerleme hızında oynasın (ayaklar kaymasın): süresi ona göre uzar ya da kısalır
	var pace: float = who.speeds["run"] if "speeds" in who else who.run_clip_speed
	clips["kos"][2] *= pace / PlanetArmy.RUN[key == "olumsuz"]
	return clips
