# Dağların görüntüsü: her türden birkaçına eteğinin dışından, göz hizasının biraz üstünden bakar (oyunun zemini, ağaçları ve ışığıyla).
# Kuralları (çıkılır / çıkılmaz, yollar açık mı) tools/planet/check_mountains.mjs denetler; "yuru" eki aynı kuralı oyunun kendi koduyla dener.
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_mountains_test.gd -- <klasör> [tür ya da sıra numarası ...] [izo | zirve]   (~15 sn)
#              godot --headless --path godot -s tools/planet_mountains_test.gd -- - yuru   (~15 sn)
#              godot --path godot --disable-vsync -s tools/planet_mountains_test.gd -- <klasör> hiz   (tam ekranda, uçurumların dibinde kare süresi; ~25 sn)
#              godot --path godot --resolution 1280x720 -s tools/planet_mountains_test.gd -- <klasör> arka   (izometrikte dağın arkası: karakter görünüyor mu; ~15 sn)

extends SceneTree

const PER_STYLE := 1 # tür başına kaç dağ
const RUNNERS := 24 # bir dağa kaç yandan tırmanılmaya çalışılır

var planet: Planet
var focus: Node3D
var camera: Camera3D
var sun: DirectionalLight3D
var sky: ShaderMaterial


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var mountains: Array = JSON.parse_string(FileAccess.get_file_as_string("res://planet/planet_mountains.json"))
	if "arka" in args:
		await behind(mountains, args[0])
		quit()
		return
	if "hiz" in args:
		await speed(mountains, args[0])
		quit()
		return
	var walking := "yuru" in args
	build_world(not walking)
	if walking:
		walk(mountains)
		quit()
		return
	var wanted: Array = Array(args.slice(1)).filter(func(a: String) -> bool: return not a in ["izo", "zirve"])
	var seen := {}
	var order := range(mountains.size())
	order.sort_custom(func(a: int, b: int) -> bool: return mountains[a]["height"] > mountains[b]["height"])
	for i: int in order:
		var m: Dictionary = mountains[i]
		seen[m["style"]] = seen.get(m["style"], 0) + 1
		if (str(i) in wanted) or (m["style"] in wanted and seen[m["style"]] <= 3) or (wanted.is_empty() and seen[m["style"]] <= PER_STYLE):
			await shot(m, "%s/dag-%s-%d" % [args[0], m["style"], i], "izo" in args, "zirve" in args)
	quit()


func build_world(pictures: bool) -> void:
	focus = Node3D.new()
	root.add_child(focus)
	planet = Planet.new()
	planet.focus = focus
	planet.step = 2 if pictures else 48
	root.add_child(planet)
	if not pictures:
		return
	for script in ["res://planet/planet_decor.gd", "res://planet/planet_objects.gd", "res://planet/planet_grass.gd"]:
		var node: Node3D = (load(script) as GDScript).new()
		node.planet = planet
		node.focus = focus
		root.add_child(node)
	var env: Environment = load("res://planet/planet_env.tres")
	sky = env.sky.sky_material
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_color = Color(0.93, 0.9, 0.84) # planet_walk.tscn Gunes ile aynı tut
	sun.light_energy = 0.65
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120
	root.add_child(sun)
	camera = Camera3D.new()
	camera.fov = 60
	camera.far = 1500
	root.add_child(camera)
	camera.make_current()


func vec(list: Array) -> Vector3:
	return Vector3(list[0], list[1], list[2]).normalized()


## Eteğin dışında, zirveyi en açık gören yer
func viewpoint(m: Dictionary, away: float) -> Vector3:
	var top := vec(m["top"])
	var peak := planet.surface_point(top)
	var side := top.cross(Vector3.UP).normalized()
	var best := top
	var best_score := -INF
	for k in 24:
		var d := (top * planet.radius + side.rotated(top, k * TAU / 24) * away).normalized()
		var from := planet.surface_point(d)
		if planet.height_at(d) < 1.0:
			continue
		var score := (peak - from).normalized().dot(d) * 100.0 # zirve ne kadar yukarıda görünüyor
		for s in range(1, 20):
			var at := (from + d * 4.0).lerp(peak + top * 3.0, s / 20.0)
			score -= maxf(planet.radius + planet.height_at(at.normalized()) - at.length(), 0.0) * 3.0
		if score > best_score:
			best_score = score
			best = d
	return best


func shot(m: Dictionary, path: String, iso: bool, summit: bool) -> void: # summit: zirvede duranın gördüğü
	var top := vec(m["top"])
	var d := viewpoint(m, float(m["reach"]) * 1.15)
	var out := d
	if iso:
		d = d.slerp(top, 0.45)
	if summit:
		d = top
	var at := planet.surface_point(d)
	focus.global_position = at
	planet.refine_now()
	var toward := PlanetMove.tangent(d, planet.surface_point(out if summit else top) - at)
	if iso:
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 18
		camera.look_at_from_position(at + (toward.cross(d) + d - toward) * 60.0, at, d)
	elif summit:
		camera.look_at_from_position(at + d * 3.5 - toward * 5.0, at + toward * 60.0 - d * 12.0, d)
	else:
		camera.look_at_from_position(at + d * 9.0, planet.surface_point(top) - top * m["height"] * 0.45, d)
	sky.set_shader_parameter("up", d)
	sun.look_at_from_position(at + (d * 1.2 + toward.cross(d) * 0.8 - toward * 0.4).normalized() * 50, at, toward)
	for i in 70: # dekor karede bir parça kurar
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path + ".png")
	print("%s: %d m, %s" % [path.get_file(), m["height"], "çıkılır" if m["climb"] else "çıkılmaz"])


## Oyuncunun adımıyla (PlanetMove.step) her yandan zirveye doğru yürü: çıkılmaz dağa kimse çıkamamalı. Sonra patikalı / yatık olanlara
## yol bulmanın kendisiyle (PlanetRoute) çıkılıyor mu
func walk(mountains: Array) -> void:
	var route := PlanetRoute.new(planet, null, [])
	route.build()
	var wrong := 0
	for i in mountains.size():
		var m: Dictionary = mountains[i]
		var top := vec(m["top"])
		var high := planet.height_at(top)
		if m["climb"]:
			var outside := viewpoint(m, float(m["reach"]) * 1.1)
			var points: PackedVector3Array = route.leg(outside, top)[0]
			var last := points[points.size() - 2] if points.size() > 2 else outside
			var near := last.distance_to(top) * planet.radius
			if near > 14.0:
				wrong += 1
				print("%d %s: yol zirveye %d m kala bitti" % [i, m["style"], near])
			continue
		var side := top.cross(Vector3.UP).normalized()
		var best := 0.0
		for k in RUNNERS:
			var at := (top * planet.radius + side.rotated(top, k * TAU / RUNNERS) * float(m["reach"]) * 0.95).normalized()
			if planet.height_at(at) < 1.0 or planet.steepness(at) > PlanetMove.CLIFF:
				continue
			for s in 900:
				var next: Vector3 = PlanetMove.step(planet, null, null, at, PlanetMove.tangent(at, top - at), 0.4)[0]
				if next == at:
					break
				at = next
			if at.distance_to(top) * planet.radius < 25.0: # yandaki yamaca çıkan sayılmaz
				best = maxf(best, planet.height_at(at))
		if best > high * 0.88:
			wrong += 1
			print("%d %s: %d m'lik zirvenin %d m'sine çıkıldı" % [i, m["style"], high, best])
	print("%d dağ, %d yanlış" % [mountains.size(), wrong])


## Gerçek oyunda, her türün en yükseğinin uçurumuna yürünebilen en yakın yerden bakarken
func speed(mountains: Array, folder: String) -> void:
	var scene: Node3D = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	planet = scene.get_node("Arazi")
	var player: PlanetPlayer = scene.get_node("Oyuncu")
	root.mode = Window.MODE_FULLSCREEN
	await create_timer(1.8).timeout
	for style: String in ["sivri", "testere", "masa", "igneler"]:
		var list := mountains.filter(func(m: Dictionary) -> bool: return m["style"] == style)
		list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["height"] > b["height"])
		var top := vec(list[0]["top"])
		var d := viewpoint(list[0], float(list[0]["reach"]) * 1.15)
		for i in 200: # uçurumun dibine kadar
			var next := d.slerp(top, 0.02)
			if planet.steepness(next) > PlanetMove.CLIFF:
				break
			d = next
		player.place(d)
		player.facing = PlanetMove.tangent(d, top)
		player.apply_transform()
		var line := style
		for tps: bool in [false, true]:
			GameCamera.third_person = tps
			scene.camera.ahead = player.facing
			scene.camera.snap()
			await create_timer(1.5).timeout
			var times: Array[float] = []
			for i in 60:
				var t := Time.get_ticks_usec()
				await process_frame
				times.append((Time.get_ticks_usec() - t) / 1000.0)
			times.sort()
			line += "  %s %.1f (yavaşı %.1f) ms" % ["TPS" if tps else "izometrik", times[30], times[55]]
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/hiz-%s-%s.png" % [folder, style, "tps" if tps else "izo"])
		print(line)
	GameCamera.third_person = false


## İzometrikte dağın kameraya bakan yanı karakteri örtünce görüş penceresi açılıyor mu, kamera dağın dışına çekiliyor mu (planet_window.gd)
func behind(mountains: Array, folder: String) -> void:
	var scene: Node3D = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	planet = scene.get_node("Arazi")
	await create_timer(0.5).timeout
	var player: PlanetPlayer = scene.get_node("Oyuncu")
	var window: PlanetWindow = scene.get_node("Pencere")
	var count := 0
	for m: Dictionary in mountains.filter(func(m: Dictionary) -> bool: return m["height"] >= 105):
		var top := vec(m["top"])
		for i in 12:
			var way := PlanetMove.tangent(top, Vector3.UP).rotated(top, i * TAU / 12)
			var d := (top * planet.radius + way * float(m["reach"]) * 0.75).normalized()
			if planet.height_at(d) < 2.0 or planet.steepness(d) > 0.5:
				continue
			player.place(d)
			scene.camera.snap()
			await process_frame
			if not window.is_behind_slope():
				continue
			await create_timer(1.2).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/arka-%d.png" % [folder, count])
			print("%s: pencere %.1f (1 olmalı), kamera %.0f m geri çekildi" % [m["style"], window.ground_strength, scene.camera.farther * sqrt(3.0)])
			count += 1
			break
		if count == 4:
			break
	player.place(PlanetStory.load_places()["Coldharbour"])
	scene.camera.snap()
	await create_timer(1.2).timeout
	print("Köyde: pencere %.1f, kamera %.0f m, gölge %.0f m (0, 0, 120 olmalı)" % [window.ground_strength, scene.camera.farther, scene.sun.directional_shadow_max_distance])
