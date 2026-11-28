# Gezegenin dokulu zeminini dener (oyuncusuz: oyuncu modeli olmadan da çalışır).
# 1) Teğet işareti: Godot'nun kendi teğet hesabıyla (SurfaceTool.generate_tangents, MikkTSpace) planet.gd'nin kuralını
#    karşılaştırır; uyuşmazsa Planet.TANGENT_SIGN ters çevrilmeli.
# 2) Oyundaki gibi ortografik izometrik kamerayla (PlanetCamera: 18 m görüş, (sağ + yukarı - kuzey) x 60 m) Ashford'un
#    meydanından ve her zemin türünün ortasından görüntü alır; açılış süresini ve kare süresini yazar.
# 3) "yapilar" ekiyle zemin türleri yerine her yerleşim türünden birinin (başkent, kasaba, köy, malikâne, manastır,
#    fener, kulübe, türbe) ortasından görüntü alır (yapı dokuları: PlanetMaterials).
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_ground_test.gd -- <klasör> [zoom] [renkli | kisa | yapilar]
# (renkli: dokusuz eski zemin ve yapılar, karşılaştırma için; kisa: yalnızca Ashford ve üç tür)

extends SceneTree

var out_dir: String
var zoom := 1.0
var plain := false
var short := false
var buildings := false
var world: Node3D
var planet: Planet
var focus: Node3D
var camera: Camera3D
var sun: DirectionalLight3D


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	if args.size() > 1:
		zoom = float(args[1])
	plain = "renkli" in args
	short = "kisa" in args
	buildings = "yapilar" in args
	PlanetMaterials.enabled = not plain
	check_tangent_sign()
	var t0 := Time.get_ticks_msec()
	build_world()
	await process_frame
	print("Açılış: %d ms, dokulu: %s" % [Time.get_ticks_msec() - t0, planet.textured])
	var regions: Array = JSON.parse_string(FileAccess.get_file_as_string("res://planet/planet_regions.json"))
	if buildings:
		var seen := {}
		for region: Dictionary in regions:
			if not seen.has(region["k"]):
				seen[region["k"]] = true
				var d: Array = region["d"]
				await shot(Vector3(d[0], d[1], d[2]).normalized(), "yapi-%s-%s" % [region["k"], String(region["n"]).to_lower().replace(" ", "_")])
		quit()
		return
	for region: Dictionary in regions:
		if region["n"] in (["Ashford"] if short else ["Ashford", "Ravensgate"]):
			var d: Array = region["d"]
			await shot(Vector3(d[0], d[1], d[2]).normalized(), "yerlesim-" + String(region["n"]).to_lower())
	for type in ([0, 1, 2] if short else range(Planet.GROUND.size())):
		var dir := find_type(type)
		if dir != Vector3.ZERO:
			await shot(dir, "%02d-%s" % [type, Planet.GROUND_TEXTURES[type]])
	quit()


func check_tangent_sign() -> void:
	# Yere yatık kare: u = +x, v = +z, normal +y (planet.gd'nin kuralıyla teğet +x, işaret normal x teğet ile v'ye bakar)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners := [Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(1, 0, 1)]
	for k in [0, 2, 1, 1, 2, 3]:
		var p: Vector3 = corners[k]
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(p.x, p.z))
		st.add_vertex(p)
	st.generate_tangents()
	var arrays := st.commit_to_arrays()
	var mikk: float = (arrays[Mesh.ARRAY_TANGENT] as PackedFloat32Array)[3]
	var mine := Planet.TANGENT_SIGN if Vector3.UP.cross(Vector3.RIGHT).dot(Vector3.BACK) > 0 else -Planet.TANGENT_SIGN
	print("Teğet işareti: Godot %+.0f, planet.gd %+.0f → %s" % [mikk, mine, "UYUYOR" if is_equal_approx(mikk, mine) else "TERS (TANGENT_SIGN'ı çevir)"])


func build_world() -> void:
	world = Node3D.new()
	root.add_child(world)
	focus = Node3D.new()
	world.add_child(focus)
	planet = (load("res://planet/planet.gd") as GDScript).new()
	planet.name = "Arazi"
	planet.focus = focus
	planet.use_textures = not plain
	world.add_child(planet)
	for script in ["res://planet/planet_decor.gd", "res://planet/planet_objects.gd"]:
		var node: Node3D = (load(script) as GDScript).new()
		node.planet = planet
		node.focus = focus
		world.add_child(node)
	var env := Environment.new() # planet_walk.tscn'deki Environment_day
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.81, 0.74, 0.63)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 0.94, 0.85)
	env.ambient_light_energy = 0.3
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_light_color = Color(0.78, 0.68, 0.56)
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 150
	env.fog_depth_end = 700
	env.fog_depth_curve = 1.5
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_color = Color(1, 0.9, 0.76)
	sun.light_energy = 0.9
	sun.shadow_enabled = not ("golgesiz" in OS.get_cmdline_user_args())
	sun.directional_shadow_max_distance = 120
	world.add_child(sun)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 18.0 / zoom
	camera.far = 400
	world.add_child(camera)
	camera.make_current()


func shot(dir: Vector3, name: String) -> void:
	var up := dir.normalized()
	var at := planet.surface_point(up)
	focus.global_position = at
	planet.refine_now()
	var north := (Vector3.UP - up * up.dot(Vector3.UP)).normalized()
	if north.length() < 0.1:
		north = (Vector3.RIGHT - up * up.dot(Vector3.RIGHT)).normalized()
	var east := north.cross(up)
	camera.look_at_from_position(at + (east + up - north) * 60.0, at, up)
	var from := (up * 1.2 + east * 0.8 - north * 0.4).normalized()
	sun.look_at_from_position(at + from * 50, at, north)
	for i in 40: # dekor ve yapılar karede bir parça kurar
		await process_frame
	var start := Time.get_ticks_usec()
	for i in 30:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/zemin-%s.png" % [out_dir, name])
	print("%s: kare %.1f ms" % [name, (Time.get_ticks_usec() - start) / 30000.0])


## Bu türün ortasında (7 x 7 köşe hep bu tür), karada bir köşenin yönü
func find_type(type: int) -> Vector3:
	var gw := planet.grid + 1
	for f in 6:
		for j in range(20, planet.grid - 20, 3):
			for i in range(20, planet.grid - 20, 3):
				if planet.types[f][j * gw + i] != type or planet.heights[f][j * gw + i] < 1.0:
					continue
				var all := true
				for b in range(-3, 4):
					for a in range(-3, 4):
						if planet.types[f][(j + b) * gw + i + a] != type:
							all = false
				if all:
					return planet.vertex_dir(f, i, j)
	return Vector3.ZERO
