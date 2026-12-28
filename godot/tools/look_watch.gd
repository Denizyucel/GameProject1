# İzleyici: oynayan bir denemede (cold.sh "izle") uzun kareleri ve o an ilk kez görünen görünüşleri yazar; görülen bütün görünüşlerin tek
# üçgenlik örneklerini kataloga kaydeder (planet/isinma.scn; planet/planet_warm.gd açılışta onları çizdirir). Görünüş = gölgelendirici ya da
# malzemenin türü + çizildiği şeklin türü: ekran kartı her birini ilk çizişinde derler, oyun o sırada durur.
# Katalogu yeniden çıkarmak: tools/looks.sh

extends RefCounted

const LONG := 60.0 # ms
const EVERY := 60 # kare: bütün sahneye arada bir bakılır; yeni eklenenlere her karede (kısa süren efektler kaçmasın)
const TEXTURES := BaseMaterial3D.TEXTURE_MAX

var last_frame := 0
var left := EVERY
var fresh_nodes: Array[Node] = []
var seen := {} # görünüş → örneği (katalog istenmediyse null)
var frozen := 0
var lost := 0.0
var catalogue := OS.get_environment("KATALOG") # kaydedilecek dosya; boşsa yalnızca izlenir


func frame(tree: SceneTree) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - last_frame) / 1000.0 if last_frame > 0 else 0.0
	if last_frame == 0:
		tree.node_added.connect(func(node: Node) -> void:
			if node is GeometryInstance3D:
				fresh_nodes.append(node))
	left -= 1
	if ms > LONG:
		frozen += 1
		lost += ms
		print("DONMA %5.0f ms  (%.1f. sn)  %s" % [ms, now / 1e6, "; ".join(scan(tree.root).slice(0, 25))])
	elif left <= 0:
		scan(tree.root)
	elif not fresh_nodes.is_empty():
		look_at(fresh_nodes)
	fresh_nodes = fresh_nodes.filter(func(node: Variant) -> bool: return is_instance_valid(node) and not node.is_visible_in_tree())
	last_frame = Time.get_ticks_usec()
	if now / 1e6 > 85.0 and not catalogue.is_empty(): # takılan ya da uzun süren deneme: gördükleri kaydedilsin
		tree.quit()


func finish() -> void:
	print("DONMA toplam: %d kare, %.1f sn; %d görünüş" % [frozen, lost / 1000.0, seen.size()])
	if catalogue.is_empty():
		return
	var book := Node3D.new()
	book.name = "Gorunusler"
	for key: String in seen:
		var sample: Node = seen[key]
		if sample == null:
			continue
		sample.name = "g%d" % book.get_child_count()
		sample.set_meta("look", key)
		book.add_child(sample)
		for one: Node in [sample] + sample.find_children("*", "", true, false):
			one.owner = book
	var scene := PackedScene.new()
	scene.pack(book)
	print("KATALOG %d görünüş: %s" % [book.get_child_count(), error_string(ResourceSaver.save(scene, catalogue, ResourceSaver.FLAG_COMPRESS))])
	book.free()


## Sahnede ilk kez görünür olan görünüşler
func scan(root: Node) -> Array[String]:
	left = EVERY
	return look_at(root.find_children("*", "GeometryInstance3D", true, false))


func look_at(nodes: Array) -> Array[String]:
	var fresh: Array[String] = []
	for node: Variant in nodes:
		if is_instance_valid(node) and node.is_visible_in_tree() and not node.has_meta("look") and not node.get_parent().has_meta("look"):
			for look: Array in looks(node):
				if not seen.has(look[0]):
					seen[look[0]] = look[1].call() if not catalogue.is_empty() else null
					fresh.append("%s [%s/%s]" % [look[0], node.get_parent().name, node.name])
	return fresh


## Bir düğümün görünüşleri: [anahtar, örneğini yapan]
func looks(node: GeometryInstance3D) -> Array:
	var list := []
	var clear := node.transparency > 0.0
	if node is GPUParticles3D:
		for i in node.draw_passes:
			var mesh: Mesh = node.get_draw_pass_mesh(i)
			for s in mesh.get_surface_count() if mesh else 0:
				var look: Material = node.material_override if node.material_override else mesh.surface_get_material(s)
				var way: Material = node.process_material
				list.append(["%s parçacık %s" % [about(look), about(way)], func() -> Node: return particles(look, way)])
		return list
	var mesh: Mesh = null
	var kind := "şekil"
	if node is MultiMeshInstance3D and node.multimesh:
		mesh = node.multimesh.mesh
		kind = "çok r%d v%d" % [int(node.multimesh.use_colors), int(node.multimesh.use_custom_data)]
	elif node is MeshInstance3D:
		mesh = node.mesh
		if node.skin and node.get_node_or_null(node.skeleton) is Skeleton3D:
			kind = "iskeletli"
	for s in mesh.get_surface_count() if mesh else 0:
		var look: Material = node.material_override
		if look == null and node is MeshInstance3D:
			look = node.get_active_material(s)
		if look == null:
			look = mesh.surface_get_material(s)
		var shape: int = mesh.surface_get_format(s) if mesh is ArrayMesh else 0
		if look:
			for coat: Material in [look, node.material_overlay]:
				if coat:
					list.append(["%s %s %x%s" % [about(coat), kind, shape, " saydam" if clear else ""], func() -> Node: return shaped(coat, node, kind, shape, clear)])
	return list


func about(look: Material) -> String:
	if look == null:
		return "malzemesiz"
	if look is ShaderMaterial:
		if look.shader == null:
			return "gölgelendiricisiz"
		var file: String = look.shader.resource_path.get_file()
		return file.trim_suffix(".gdshader") if file.ends_with(".gdshader") else "kod %x" % look.shader.code.hash()
	# Türünü belirleyen her ayar (dokular ve sayılar değil)
	var parts := PackedStringArray()
	for entry: Dictionary in look.get_property_list():
		if entry["usage"] & PROPERTY_USAGE_STORAGE and entry["type"] in [TYPE_BOOL, TYPE_INT] and entry["name"] not in ["render_priority", "resource_local_to_scene", "stencil_reference"]:
			var value: int = int(look.get(entry["name"]))
			if value != 0:
				parts.append("%s=%d" % [entry["name"], value])
	return "%s %x (%s)" % [look.get_class().left(8), " ".join(parts).hash(), brief(look)]


func brief(look: Material) -> String:
	if look is BaseMaterial3D:
		return "s%d t%d b%d c%d" % [look.shading_mode, look.transparency, look.blend_mode, look.cull_mode]
	return "parçacık"


## Dokusu olmayan bir eşi: derlenen hali aynı
func bare(look: Material) -> Material:
	if look == null:
		return null
	if look is ShaderMaterial:
		var twin := ShaderMaterial.new()
		twin.shader = look.shader
		return twin
	var copy: Material = look.duplicate()
	copy.resource_path = ""
	copy.next_pass = null
	if copy is BaseMaterial3D:
		for i in TEXTURES:
			copy.set_texture(i, null)
	return copy


func particles(look: Material, way: Material) -> Node:
	var node := GPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.material = bare(look)
	node.draw_pass_1 = quad
	node.process_material = way.duplicate() if way else null
	node.amount = 1
	return node


func shaped(look: Material, from: GeometryInstance3D, kind: String, shape: int, clear: bool) -> Node:
	var node: GeometryInstance3D
	var mesh: Mesh = triangle(shape) if shape != 0 else QuadMesh.new()
	var top: Node = null
	if kind.begins_with("çok"):
		node = MultiMeshInstance3D.new()
		node.multimesh = MultiMesh.new()
		node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		node.multimesh.use_colors = from.multimesh.use_colors
		node.multimesh.use_custom_data = from.multimesh.use_custom_data
		node.multimesh.mesh = mesh
		node.multimesh.instance_count = 1
		node.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
	else:
		node = MeshInstance3D.new()
		node.mesh = mesh
	if kind == "iskeletli":
		top = Skeleton3D.new()
		top.add_bone("kemik")
		top.add_child(node)
		node.skin = Skin.new()
		node.skin.add_bind(0, Transform3D.IDENTITY)
		node.skeleton = NodePath("..")
	node.material_override = bare(look)
	node.cast_shadow = from.cast_shadow
	if clear:
		node.transparency = 0.5
	return top if top else node


## Bu biçimde tek üçgen (köşe verisinin türleri aynı: derleme ona bağlı)
func triangle(shape: int) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	if shape & Mesh.ARRAY_FORMAT_NORMAL:
		arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
	if shape & Mesh.ARRAY_FORMAT_TANGENT:
		arrays[Mesh.ARRAY_TANGENT] = PackedFloat32Array([1, 0, 0, 1, 1, 0, 0, 1, 1, 0, 0, 1])
	if shape & Mesh.ARRAY_FORMAT_COLOR:
		arrays[Mesh.ARRAY_COLOR] = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE])
	if shape & Mesh.ARRAY_FORMAT_TEX_UV:
		arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN])
	if shape & Mesh.ARRAY_FORMAT_TEX_UV2:
		arrays[Mesh.ARRAY_TEX_UV2] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN])
	for i in 4:
		if shape & (Mesh.ARRAY_FORMAT_CUSTOM0 << i):
			var custom := (shape >> (Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT + i * Mesh.ARRAY_FORMAT_CUSTOM_BITS)) & Mesh.ARRAY_FORMAT_CUSTOM_MASK
			arrays[Mesh.ARRAY_CUSTOM0 + i] = custom_values(custom)
	if shape & Mesh.ARRAY_FORMAT_BONES:
		arrays[Mesh.ARRAY_BONES] = PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
		arrays[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array([1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0])
	if shape & Mesh.ARRAY_FORMAT_INDEX:
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, shape & ~(Mesh.ARRAY_FORMAT_INDEX * 2 - 1))
	return mesh


func custom_values(type: int) -> Variant:
	match type:
		Mesh.ARRAY_CUSTOM_RGBA8_UNORM, Mesh.ARRAY_CUSTOM_RGBA8_SNORM, Mesh.ARRAY_CUSTOM_RG_HALF:
			var small := PackedByteArray()
			small.resize(12)
			return small
		Mesh.ARRAY_CUSTOM_RGBA_HALF:
			var half := PackedByteArray()
			half.resize(24)
			return half
	var values := PackedFloat32Array()
	values.resize(3 * (type - Mesh.ARRAY_CUSTOM_R_FLOAT + 1))
	return values
