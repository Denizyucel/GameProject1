# Gezegenin otlarını oyunun içinde dener: görüntüler (izometrik, en uzak zoom, TPS'te yürürken, küp yüzlerinin
# birleştiği yer), otlar yürüyünce yerinde kalıyor mu, ve otların kareye bedeli (aynı çalıştırmada açık / kapalı).
# Çalıştırma:  godot --path godot --resolution 1280x720 --disable-vsync -s tools/planet_grass_test.gd -- <klasör>

extends SceneTree

var out_dir: String
var scene: Node3D
var player: PlanetPlayer
var grass: PlanetGrass


func _initialize() -> void:
	out_dir = OS.get_cmdline_user_args()[0]
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Oyuncu")
	grass = scene.get_node("Otlar")
	await frames(30)
	var story: PlanetStory = scene.get_node("Hikaye")
	print("Pencere: ", root.size)
	print("Ot düğümü çalışıyor mu %s, öbek %d, tutam yeri %d" % [grass.is_processing(), grass.patches.size(), grass.patches.size() * PlanetGrass.SIDE ** 2])
	await look("1-izometrik")
	await cost("Doğuş, izometrik")
	await steady()
	# Çimende okunuyor mu: ceset ve düşman
	var side := PlanetMove.tangent(player.direction, scene.camera.global_basis.x)
	var beside := func(metres: float) -> Vector3: return (player.direction * player.planet.radius + side * metres).normalized()
	var enemy: PlanetEnemy = scene.add_enemy(beside.call(5.0))
	enemy.process_mode = Node.PROCESS_MODE_DISABLED
	var fallen: PlanetEnemy = scene.add_enemy(beside.call(-4.0))
	fallen.process_mode = Node.PROCESS_MODE_DISABLED
	scene.on_buried(fallen)
	fallen.visible = false
	await look("8-ceset-dusman", 1.0)
	enemy.queue_free()
	fallen.queue_free()
	scene.camera.zoom_target = PlanetCamera.MIN_ZOOM
	scene.camera.zoom = PlanetCamera.MIN_ZOOM
	scene.camera.snap()
	await look("2-en-uzak")
	await cost("Doğuş, en uzak zoom")
	scene.camera.zoom_target = 1.0
	scene.camera.zoom = 1.0
	GameCamera.third_person = true
	go(story.places["Coldharbour"], 34.0)
	await look("3-tps")
	await cost("Köy, TPS")
	var target := (player.direction * player.planet.radius + player.facing * 14.0).normalized()
	player.go_to(target)
	await create_timer(1.6).timeout
	await look("4-tps-yururken", 0.0)
	GameCamera.third_person = false
	# Küp yüzlerinin birleştiği yerde, çimenlik bir nokta
	for k in range(-90, 91):
		var at := Planet.cube_dir(4, 0.9995, k / 100.0)
		if player.planet.type_at(at) in [0, 8] and player.planet.height_at(at) > 2.0:
			go(at, 0.0)
			print("Yüz sınırı: karakter yüzü %d, 3 m ötesi %d" % [Planet.face_of(player.direction),
				Planet.face_of((Planet.cube_dir(4, 1.01, k / 100.0)))])
			await look("5-yuz-siniri")
			break
	# Funda bozkırı ve bataklık: çevresi de aynı türden, düzce bir nokta
	GameCamera.third_person = true
	for kind: Array in [[8, "6-funda"], [7, "7-bataklik"]]:
		var at := place_of(kind[0])
		if at == Vector3.ZERO:
			print("Bulunamadı: ", kind[1])
			continue
		go(at, 0.0)
		await look(kind[1])
	GameCamera.third_person = false
	quit()


func place_of(kind: int) -> Vector3:
	var planet := player.planet
	for f in 6:
		for j in range(12, planet.grid - 12, 6):
			for i in range(12, planet.grid - 12, 6):
				var good := true
				var level := planet.height_at(planet.vertex_dir(f, i, j))
				for way: Vector2i in [Vector2i.ZERO, Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(0, -3)]:
					var d := planet.vertex_dir(f, i + way.x, j + way.y)
					if planet.type_at(d) != kind or absf(planet.height_at(d) - level) > 3.0 or level < 1.0:
						good = false
						break
				if good:
					return planet.vertex_dir(f, i, j)
	return Vector3.ZERO


## Otlar yerinde mi: kamera ve saat (rüzgâr) dururken karakter 9 m yürütülür (öbekler kayar), ekranın ortası değişmemeli
func steady() -> void:
	var start := player.direction
	Engine.time_scale = 0.0
	scene.camera.set_process(false)
	player.visible = false
	scene.get_node("HUD").visible = false
	var side: Vector3 = scene.camera.global_basis.x
	var shots: Array[Image] = []
	var centers: Array[Vector2i] = []
	for step in [-4.5, 4.5, 0.0]:
		grass.visible = step != 0.0
		player.global_position = start * (player.planet.radius + player.planet.height_at(start)) + side * step
		player.set_process(false)
		player.set_physics_process(false)
		await frames(4)
		await RenderingServer.frame_post_draw
		var size := root.get_texture().get_size()
		shots.append(root.get_texture().get_image().get_region(Rect2i(size.x * 0.46, size.y * 0.5, size.x * 0.08, size.y * 0.25)))
		centers.append(grass.center)
	print("Yerinde duruyor mu: öbek %s -> %s; ekran farkı yürüyünce %.4f, otlar gizlenince %.4f" % [centers[0], centers[1],
		difference(shots[0], shots[1]), difference(shots[0], shots[2])])
	grass.visible = true
	player.visible = true
	scene.get_node("HUD").visible = true
	player.set_process(true)
	player.set_physics_process(true)
	player.place(start)
	scene.camera.set_process(true)
	scene.camera.snap()
	Engine.time_scale = 1.0


func difference(a: Image, b: Image) -> float:
	var sum := 0.0
	for y in a.get_height():
		for x in a.get_width():
			sum += absf(a.get_pixel(x, y).get_luminance() - b.get_pixel(x, y).get_luminance())
	return sum / (a.get_width() * a.get_height())


## Otlu / otsuz kare süresi (dönüşümlü, ortanca)
func cost(name: String) -> void:
	var times := {true: [], false: []}
	for round in 6:
		var on := round % 2 == 0
		grass.visible = on
		await frames(10)
		for i in 20:
			var t := Time.get_ticks_usec()
			await process_frame
			times[on].append((Time.get_ticks_usec() - t) / 1000.0)
	grass.visible = true
	times[true].sort()
	times[false].sort()
	print("%s: otlu %.1f ms, otsuz %.1f ms" % [name, times[true][30], times[false][30]])


func go(at: Vector3, distance: float) -> void:
	var toward := PlanetMove.tangent(at, player.direction - at)
	player.place((at * player.planet.radius + toward * distance).normalized())
	scene.objects.build_now()
	scene.decor.build_now()
	player.place(scene.free_spot(player.direction))
	scene.planet.refine_now()
	scene.camera.snap()


func look(name: String, wait := 0.6) -> void:
	if wait > 0:
		await create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])


func frames(count: int) -> void:
	for i in count:
		await process_frame
