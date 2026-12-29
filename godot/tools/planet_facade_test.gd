# Yapıların yakından görünüşü (kaplama, tekrar eden doku, ayrıntı): hep aynı yerlerden, aynı ışıkta görüntü alır; önce / sonra
# karşılaştırması için. İki bölüm:
#   vitrin: her türden örnek, tek başına (bütünü + göz hizasından duvarı)
#   sokak: gerçek yerleşimlerde, bir evin kapısının önünden iki yöne göz hizası + izometrik
# Dünya planet_ground_test.gd'ninki (oyuncusuz).
# Çalıştırma:  godot --path godot --resolution 1280x720 --disable-vsync -s tools/planet_facade_test.gd -- <klasör> [vitrin | sokak] [yan] [tür_çeşit ...]

extends "res://tools/planet_ground_test.gd"

const SHOW := ["row_0", "row_5", "lodge_1", "lodge_6", "manor_0", "manor_3", "church_0", "chapel_1", "cathedral_0", "ruin_0",
	"clock_0", "lighthouse_0", "maus_0", "library_0"]
# [yerleşim, yapı türü]: o yerleşimin ortasına en yakın bu türden yapının önü
const STREETS := [["Ravensgate", "row"], ["Ravensgate", "cathedral"], ["Coldharbour", "lodge"], ["Nettlecombe", "row"],
	["Ashford", "church"], ["Thornfield Malikânesi", "manor"]]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	build_world()
	await process_frame
	var names := []
	for a in args.slice(1):
		if "_" in a:
			names.append(a)
	if not "sokak" in args:
		await showcase(SHOW if names.is_empty() else names)
	if not "vitrin" in args:
		await streets()
	quit()


func save(name: String) -> void:
	for i in 8:
		await process_frame
	var start := Time.get_ticks_usec()
	for i in 30:
		await process_frame
	var spent := (Time.get_ticks_usec() - start) / 30000.0
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out_dir, name], 0.92)
	print("%s: %.1f ms" % [name, spent])


func eye(from: Vector3, to: Vector3, up: Vector3, fov := 60.0) -> void:
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = fov
	camera.look_at_from_position(from, to, up)


func light(at: Vector3, up: Vector3, front: Vector3) -> void:
	var side := up.cross(front)
	var from := (up * 1.0 + side * 0.7 + front * 0.8).normalized()
	sun.look_at_from_position(at + from * 50, at, front)
	((load("res://planet/planet_env.tres") as Environment).sky.sky_material as ShaderMaterial).set_shader_parameter("up", up)


## Çimenlikte 25 m çevresi en düz yer
func flat_place() -> Vector3:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var best := find_type(0).normalized()
	var least := INF
	for i in 6000:
		var up := Vector3(random.randfn(), random.randfn(), random.randfn()).normalized()
		if planet.type_at(up) != 0 or planet.height_at(up) < 3.0:
			continue
		var side := up.cross(Vector3.UP).normalized()
		var rough := 0.0
		for k in 8:
			var way := side.rotated(up, k * TAU / 8.0)
			rough = maxf(rough, absf(planet.height_at((up + way * 25.0 / planet.radius).normalized()) - planet.height_at(up)))
		if rough < least:
			least = rough
			best = up
	return best


## Çimenlikte, boş bir yerde yapılar tek tek
func showcase(names: Array) -> void:
	var up := flat_place()
	var at := planet.surface_point(up)
	focus.global_position = at
	planet.refine_now()
	for node in world.get_children():
		if node is PlanetDecor or node is PlanetObjects:
			node.process_mode = Node.PROCESS_MODE_DISABLED
			node.visible = false
	var front := (Vector3.UP - up * up.dot(Vector3.UP)).normalized()
	var side := up.cross(front)
	light(at, up, front)
	for name: String in names:
		var model := MeshInstance3D.new()
		model.mesh = PlanetDecor.load_mesh("res://planet/buildings/%s.glb" % name)
		world.add_child(model)
		model.global_transform = Transform3D(Basis(side, up, front), at)
		var box := model.mesh.get_aabb()
		var top := box.end.y
		var reach := maxf(maxf(top, box.size.x), 7.0)
		var face := at + front * box.end.z
		eye(face + front * reach * 0.95 + side * reach * 0.55 + up * reach * 0.35, at + up * top * 0.42, up, 55)
		await save("v-%s-1" % name)
		eye(face + front * 4.5 + side * box.size.x * 0.34 + up * 1.8, face + up * 3.0 - side * box.size.x * 0.1, up)
		await save("v-%s-2" % name)
		if "yan" in OS.get_cmdline_user_args(): # yandan ve arkadan
			eye(at + side * reach * 0.95 + up * reach * 0.5 + front * reach * 0.1, at + up * top * 0.3, up, 55)
			await save("v-%s-3" % name)
			eye(at - front * reach * 0.8 + side * reach * 0.5 + up * reach * 0.45, at + up * top * 0.3, up, 55)
			await save("v-%s-4" % name)
		model.queue_free()


func streets() -> void:
	var objects: PlanetObjects
	for node in world.get_children():
		if node is PlanetObjects:
			objects = node
	for node in world.get_children():
		if node is PlanetDecor or node is PlanetObjects:
			node.process_mode = Node.PROCESS_MODE_INHERIT
			node.visible = true
	var regions: Array = JSON.parse_string(FileAccess.get_file_as_string("res://planet/planet_regions.json"))
	for street: Array in STREETS:
		for region: Dictionary in regions:
			if region["n"] != street[0]:
				continue
			var d: Array = region["d"]
			var middle := planet.surface_point(Vector3(d[0], d[1], d[2]).normalized())
			focus.global_position = middle
			planet.refine_now()
			await process_frame
			objects.build_now()
			var best := []
			for list: Array in objects.blocks.values():
				for box: Array in list:
					if box[6] == street[1] and (best.is_empty() or (box[0] as Vector3).distance_to(middle) < (best[0] as Vector3).distance_to(middle)):
						best = box
			if best.is_empty():
				print("%s: %s yok" % street)
				continue
			var up: Vector3 = best[3]
			var front: Vector3 = (best[2] as Vector3).normalized()
			var side := up.cross(front)
			var spot := planet.surface_point(((best[0] as Vector3) + front * (float(best[5]) + 5.0)).normalized())
			focus.global_position = spot
			planet.refine_now()
			light(spot, up, front)
			for i in 40:
				await process_frame
			var name := "s-%s-%s" % [String(street[0]).to_lower().replace(" ", "_").replace("â", "a"), street[1]]
			eye(spot + up * 2.4 + side * 9.0 + front * 2.0, spot + up * 3.4 - side * 6.0 - front * 2.0, up)
			await save(name + "-1")
			eye(spot + up * 2.4 - side * 9.0 + front * 2.0, spot + up * 3.4 + side * 6.0 - front * 2.0, up)
			await save(name + "-2")
			var north := (Vector3.UP - up * up.dot(Vector3.UP)).normalized()
			camera.projection = Camera3D.PROJECTION_ORTHOGONAL
			camera.size = 20.0
			camera.look_at_from_position(spot + (side + up + front).normalized() * 100.0, spot, up)
			await save(name + "-izo")
