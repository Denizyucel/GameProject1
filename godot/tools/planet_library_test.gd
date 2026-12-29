# Yanık Kütüphane'nin içini dener (planet_library.gd): salonun ne kadarı yürünebilir ve hepsi birbirine bağlı mı, doğuştan
# içeri ve kapıdan köy yoluna yürünüyor mu, duvarlardan geçilmiyor mu, iki kamera içeride nasıl.
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_library_test.gd -- <klasör>

extends SceneTree

const CELL := 0.5

var out_dir: String
var scene: Node3D
var player: PlanetPlayer
var camera: PlanetCamera
var library: PlanetLibrary


func _initialize() -> void:
	out_dir = OS.get_cmdline_user_args()[0]
	GameCamera.third_person = false
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Oyuncu")
	camera = scene.get_node("Kamera")
	await create_timer(2.5).timeout
	library = scene.get_node("Hikaye/Kutuphane")
	print("1. Doğuş: salona göre %s, eşya %d" % [here(), library.get_child_count()])
	await shot("1-dogus")
	reach()
	await walk(Vector3(0, 0, 0), "2. Doğuştan salonun ortasına")
	await shot("2-orta")
	await walk(Vector3(-4.7, 0, 1.2), "   Sütunların arasından raflara")
	await shot("3-kose")
	await walk(Vector3(0, 0, 17), "3. Kapıdan köy yoluna")
	await shot("4-yol")
	walls()
	put(Vector3(0, 0, -1), Vector3(0, 0, 1))
	for i in 3:
		camera.north = camera.north.rotated(player.direction, TAU / 4)
		camera.snap()
		await create_timer(0.4).timeout
		await shot("5-izo-%d" % (i + 1))
	GameCamera.third_person = true
	var inside := 0
	for spot: Array in [[Vector3(0, 0, -17), 0.0, "6-tps-dogus"], [Vector3(0, 0, -6), 0.0, "6-tps-iceri"], [Vector3(0, 0, 7.5), PI, "6-tps-kapidan"], [Vector3(-4.8, 0, 1), PI / 2, "6-tps-raf"], [Vector3(4.8, 0, -6), 0.4, "6-tps-kose"]]:
		put(spot[0], Vector3(sin(spot[1]), 0, cos(spot[1])))
		camera.ahead = player.facing
		camera.snap()
		await create_timer(0.4).timeout
		if scene.objects.wall_at(camera.global_position.normalized()):
			inside += 1
		await shot(spot[2])
	print("5. TPS: 5 yerin %d tanesinde kamera duvarın içinde (0 olmalı)" % inside)
	quit()


## Oyuncunun yeri, salonun kendi koordinatında (x sağ/sol, z kapıya doğru)
func here() -> Vector3:
	return (library.place.affine_inverse() * player.global_position).snappedf(0.1)


func direction_of(at: Vector3) -> Vector3:
	return library.on_floor(at).normalized()


func put(at: Vector3, facing: Vector3) -> void:
	player.place(direction_of(at))
	player.facing = PlanetMove.tangent(player.direction, library.place.basis * facing)
	player.apply_transform()
	camera.snap()


## Oyundaki gibi (tıklanan yere yol bulma, adım denetimi) yürü
func walk(to: Vector3, label: String) -> void:
	var goal := library.on_floor(to)
	player.go_to(goal)
	var time := 0.0
	while player.global_position.distance_to(goal) > 0.6 and time < 14.0:
		await physics_frame
		time += 1.0 / Engine.physics_ticks_per_second
	print("%s: %s, %.1f sn, %s" % [label, "vardı" if time < 14.0 else "VARAMADI", time, here()])
	await create_timer(0.3).timeout


## Salonun kareleri: kaçı boş, boşların kaçına doğuştan yürünür
func reach() -> void:
	var open := {}
	for i in range(-16, 17):
		for j in range(-36, 37):
			if PlanetMove.open_at(player.planet, scene.objects, scene.decor, direction_of(Vector3(i * CELL, 0, j * CELL))):
				open[Vector2i(i, j)] = true
	var seen := {Vector2i(0, -32): true}
	var queue := [Vector2i(0, -32)]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if open.has(c + side) and not seen.has(c + side):
				seen[c + side] = true
				queue.append(c + side)
	var total := 0
	var free := 0
	var reached := 0
	for i in range(-12, 13):
		for j in range(-19, 20):
			total += 1
			free += int(open.has(Vector2i(i, j)))
			reached += int(seen.has(Vector2i(i, j)))
	print("   Salon: %%%d boş, boşların %%%d kadarına ulaşılıyor" % [100 * free / total, 100 * reached / maxi(free, 1)])
	for j in range(24, -34, -1):
		var line := "   %5.1f " % (j * CELL)
		for i in range(-20, 21):
			var c := Vector2i(i, j)
			line += "." if seen.has(c) else ("?" if open.has(c) else "#")
		print(line)


## Duvarın içine doğru düz yürü: öbür yana geçmemeli
func walls() -> void:
	var through := 0
	for spot: Array in [[Vector3(-5, 0, 1.2), Vector3(-1, 0, 0)], [Vector3(5, 0, 6), Vector3(1, 0, 0)], [Vector3(4, 0, 8.4), Vector3(0, 0, 1)], [Vector3(-4, 0, -8), Vector3(0, 0, -1)]]:
		put(spot[0], spot[1])
		for i in 60:
			var next := PlanetMove.step(player.planet, scene.objects, scene.decor, player.direction, PlanetMove.tangent(player.direction, library.place.basis * spot[1]), 0.1)
			if next.is_empty():
				break
			player.place(next[0])
		if absf(here().x) > 6.5 or absf(here().z) > 10.0:
			through += 1
			print("   geçti: %s → %s" % [spot[0], here()])
	print("4. Duvarlar: 4 yönün %d tanesinde dışarı çıktı (0 olmalı)" % through)


func shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir + "/" + file + ".png")
