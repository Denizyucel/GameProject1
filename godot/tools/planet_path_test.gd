# Küre gezegende yol bulmayı dener (PlanetPath): bir kasabada evin bir yanından tam arkasına gönderir (eskiden duvara
# takılırdı), başkentte uzak hedeflere yol arama süresini ölçer, bir evin içine tıklanınca dibinde durmasını, gerçek fare
# tıkıyla yürümeyi denetler. Görüntü: yolun başı ve sonu.
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_path_test.gd -- <klasör>

extends SceneTree

var out_dir: String
var scene: Node3D
var player: PlanetPlayer
var camera: PlanetCamera
var planet: Planet
var decor: PlanetDecor
var objects: PlanetObjects


func _initialize() -> void:
	out_dir = OS.get_cmdline_user_args()[0]
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.arena = true
	root.add_child(scene)
	await process_frame
	player = scene.get_node("Oyuncu")
	camera = scene.get_node("Kamera")
	planet = scene.get_node("Arazi")
	decor = scene.get_node("Dekor")
	objects = scene.get_node("Yapilar")
	var regions: Array = JSON.parse_string(FileAccess.get_file_as_string("res://planet/planet_regions.json"))
	var town: Dictionary = regions.filter(func(r: Dictionary) -> bool: return r["k"] == "town")[0]
	var capital: Dictionary = regions.filter(func(r: Dictionary) -> bool: return r["k"] == "cap")[0]

	# 1) Kasabada, meydandan: arada bina olan (düz gidilemeyen) ama dolanarak varılan bir noktaya
	await teleport(region_dir(town))
	player.place(free_near(player.direction))
	var start := player.direction
	var probe := PlanetPath.new(planet)
	var east := Vector3.UP.cross(start).normalized()
	var north := start.cross(east)
	var goal := Vector3.ZERO
	for k in 48:
		var a := k / 48.0 * TAU
		var candidate := free_near((start * planet.radius + (east * cos(a) + north * sin(a)) * (22.0 + k % 3 * 6.0)).normalized())
		var found := probe.find(start, candidate, objects, decor)
		if found.size() >= 3 and found[found.size() - 1].distance_to(candidate) * planet.radius < 0.5 \
				and path_length(start, found) > start.distance_to(candidate) * planet.radius * 1.1:
			goal = candidate
			break
	if goal == Vector3.ZERO:
		print("1. Uygun hedef bulunamadı")
		quit()
		return
	camera.snap()
	set_zoom(0.6)
	await frames(5)
	player.go_to(goal)
	print("1. Binanın arkasına: yol %d köşe, %.0f ms, düz uzaklık %.1f m, yolun boyu %.1f m" % [
		player.path.size(), player.pather.last_ms, start.distance_to(goal) * planet.radius, path_length(start, player.path)])
	await shot("1-yol-basi")
	var result := await walk(25.0)
	print("   %s: %.1f sn, hedefe kalan %.2f m, hiç engelin içine girdi mi %s" % [
		"vardı" if result[0] else "VARAMADI", result[1], player.direction.distance_to(goal) * planet.radius, result[2]])
	await shot("2-yol-sonu")
	var house := nearest_box(6.0)
	var center: Vector3 = (house[0] as Vector3).normalized()
	var depth: float = minf(house[4], house[5])

	# 2) Evin içine tıklama: dibinde durmalı
	print("   [2 başlıyor: kutu %.1f x %.1f]" % [house[4], house[5]])
	player.go_to(center)
	print("   [yol %d köşe, %.0f ms]" % [player.path.size(), player.pather.last_ms])
	var res2 := await walk(15.0)
	print("2. Evin ortasına: %s, evin merkezine kalan %.1f m (yarı genişliği en az %.1f), engelin içinde mi %s" % [
		"durdu" if not player.walking else "hâlâ yürüyor", player.direction.distance_to(center) * planet.radius, depth, objects.blocked(player.direction)])

	# 3) Başkentte uzak hedefler: arama süresi
	await teleport(region_dir(capital))
	player.place(free_near(player.direction))
	var times: Array[float] = []
	var found := 0
	east = Vector3.UP.cross(player.direction).normalized()
	north = player.direction.cross(east)
	for k in 8:
		var a := k / 8.0 * TAU
		var far := free_near((player.direction * planet.radius + (east * cos(a) + north * sin(a)) * 45.0).normalized())
		var p := player.pather if player.pather else PlanetPath.new(planet)
		var result_path := p.find(player.direction, far, objects, decor)
		times.append(p.last_ms)
		if not result_path.is_empty():
			found += 1
	times.sort()
	print("3. Başkentte 45 m öteye 8 yol: %d bulundu, süre en az %.0f / ortanca %.0f / en çok %.0f ms" % [found, times[0], times[4], times[7]])

	# 4) Gerçek fare tıkı: ekranın sağ üstüne
	set_zoom(1.0)
	await frames(5)
	var before := player.global_position
	click(Vector2(900, 200))
	await frames(3)
	print("4. Fare tıkı: yol %d köşe, %.0f ms" % [player.path.size(), player.pather.last_ms])
	var res4 := await walk(15.0)
	print("   %s, %.1f m yürüdü, engelin içine girdi mi %s" % ["vardı" if res4[0] else "VARAMADI", before.distance_to(player.global_position), res4[2]])
	await shot("3-baskent")
	quit()


## Yürüyüş bitene kadar bekle: [vardı mı, süre, engel kutusuna girdi mi]
func walk(limit: float) -> Array:
	var t := 0.0
	var inside := false
	while t < limit:
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		if objects.blocked(player.direction) or decor.blocked(player.direction):
			inside = true
		if player.target == Vector3.ZERO and not player.walking:
			break
	return [player.path.is_empty() and player.target == Vector3.ZERO, t, inside]


func path_length(from: Vector3, points: PackedVector3Array) -> float:
	var total := 0.0
	var here := from
	for p in points:
		total += here.distance_to(p) * planet.radius
		here = p
	return total


func nearest_box(min_half: float) -> Array:
	var best: Array = []
	for box: Array in objects.nearby:
		if (box[4] as float) + (box[5] as float) > min_half and (best.is_empty() or (box[0] as Vector3).distance_to(player.global_position) < (best[0] as Vector3).distance_to(player.global_position)):
			best = box
	return best


func region_dir(region: Dictionary) -> Vector3:
	var d: Array = region["d"]
	return Vector3(d[0], d[1], d[2]).normalized()


func free_near(near: Vector3) -> Vector3:
	var east := Vector3.UP.cross(near).normalized()
	var north := near.cross(east)
	for r in range(0, 30):
		for a in 12:
			var angle := a / 12.0 * TAU
			var d := (near * planet.radius + (east * cos(angle) + north * sin(angle)) * r * 0.5).normalized()
			if planet.height_at(d) > 0.5 and not objects.blocked(d) and not decor.blocked(d):
				return d
	return near


func teleport(at: Vector3) -> void:
	player.place(at)
	camera.snap()
	planet.refine_now()
	decor.build_now()
	objects.build_now()
	await frames(3)


func set_zoom(value: float) -> void:
	camera.zoom = value
	camera.zoom_target = value


func frames(n: int) -> void:
	for i in n:
		await process_frame


func click(at: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		Input.parse_input_event(event)


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
