# Gezegenin yerleşimlerini dener: karakteri başkente (Ravensgate), bir kasabaya ve bir köye ışınlar, yakından ve uzaktan
# görüntü alır; başkentte kare süresini ölçer; en yakın yapıya doğru yürütüp duvarında durduğunu denetler.
# Bölgeler planet/planet_regions.json'dan (build_planet.mjs).
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_settlement_test.gd -- <klasör>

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
	var t0 := Time.get_ticks_msec()
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.arena = true
	root.add_child(scene)
	await process_frame
	print("Açılış: %d ms" % (Time.get_ticks_msec() - t0))
	player = scene.get_node("Oyuncu")
	camera = scene.get_node("Kamera")
	planet = scene.get_node("Arazi")
	decor = scene.get_node("Dekor")
	objects = scene.get_node("Yapilar")
	var regions: Array = JSON.parse_string(FileAccess.get_file_as_string("res://planet/planet_regions.json"))
	var visited := {}
	for region: Dictionary in regions:
		if region["k"] in ["cap", "town", "village"] and not visited.has(region["k"]):
			visited[region["k"]] = true
			await visit(region)
	await walk_into_building()
	quit()


func visit(region: Dictionary) -> void:
	var d: Array = region["d"]
	await teleport(Vector3(d[0], d[1], d[2]).normalized())
	await teleport(free_spot(player.direction)) # yapılar ancak ışınlanınca kurulur: boş yeri sonra ara
	var name: String = region["k"]
	set_zoom(1.0)
	await frames(10)
	await shot(name + "-1-yakin")
	set_zoom(0.3)
	await frames(10)
	await shot(name + "-2-uzak")
	var start := Time.get_ticks_usec()
	for i in 60:
		await process_frame
	var count := 0
	for holder in objects.built.values():
		for child in (holder as Node).get_children():
			count += (child as MultiMeshInstance3D).multimesh.instance_count if child is MultiMeshInstance3D else 1
	print("%s (%s): %d yapı parçası, %d nesne, yakın engel %d, ortalama kare %.1f ms" % [
		region["n"], name, objects.built.size(), count, objects.nearby.size(), (Time.get_ticks_usec() - start) / 60000.0])


## En yakın yapının ortasına doğru 20 m öteden yürü: duvarın dışında durmalı
func walk_into_building() -> void:
	var best: Array = []
	for box: Array in objects.nearby:
		if (box[4] as float) > 3.0 and (best.is_empty() or (box[0] as Vector3).distance_to(player.global_position) < (best[0] as Vector3).distance_to(player.global_position)):
			best = box
	if best.is_empty():
		print("Yürüme denemesi: yakında yapı yok")
		return
	var center: Vector3 = (best[0] as Vector3).normalized()
	var x_axis: Vector3 = best[1]
	var start: Vector3 = (center * planet.radius + x_axis * (best[4] + 20.0)).normalized()
	start = free_spot(start)
	player.place(start)
	camera.snap()
	set_zoom(1.0)
	player.target = center
	objects.update_nearby()
	for i in 360:
		await physics_frame
	var inside := objects.blocked(player.direction)
	print("Yapıya doğru yürüyüş: yapının merkezine kalan %.1f m (yarı genişlik %.1f), karakter engel kutusunun içinde mi %s" % [
		player.direction.distance_to(center) * planet.radius, best[4], inside])
	await shot("yapi-onunde")


func free_spot(near: Vector3) -> Vector3:
	var east := Vector3.UP.cross(near).normalized()
	if east.length() < 0.5:
		east = Vector3.RIGHT
	var north := near.cross(east)
	for r in range(0, 40, 2):
		for a in 12:
			var angle := a / 12.0 * TAU
			var d := (near * planet.radius + (east * cos(angle) + north * sin(angle)) * r).normalized()
			if planet.height_at(d) > 0.5 and not objects.blocked(d):
				return d
	return near


func teleport(at: Vector3) -> void:
	player.place(at)
	camera.snap()
	planet.refine_now()
	decor.build_now()
	objects.build_now()
	await frames(5)


func set_zoom(value: float) -> void:
	camera.zoom = value
	camera.zoom_target = value


func frames(n: int) -> void:
	for i in n:
		await process_frame


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
