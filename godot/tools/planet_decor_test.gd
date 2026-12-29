# Gezegen dekorunu dener: doğuşta ve bir sonbahar ormanının (zemin türü "o") içinde görüntü alır, uzak zoom'da da;
# kurulan parça / nesne sayısını ve ortalama kare süresini yazar. Karakteri ışınlayınca uzaktaki parçalar silinmeli.
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_decor_test.gd -- <klasör>

extends SceneTree

var out_dir: String


func _initialize() -> void:
	out_dir = OS.get_cmdline_user_args()[0]
	var t0 := Time.get_ticks_msec()
	var scene: Node3D = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.arena = true
	root.add_child(scene)
	await process_frame
	print("Açılış: %d ms" % (Time.get_ticks_msec() - t0))
	var player: PlanetPlayer = scene.get_node("Oyuncu")
	var camera: PlanetCamera = scene.get_node("Kamera")
	var planet: Planet = scene.get_node("Arazi")
	var decor: PlanetDecor = scene.get_node("Dekor")
	await settle(decor)
	await shot("1-dogus")
	report("1. Doğuş", decor)

	camera.zoom = 0.6
	await settle(decor)
	await shot("2-dogus-uzak")

	# Ormana ışınla: doğuşa en yakın, düz, sonbahar ormanı köşesi
	var forest := find_type(planet, 2, player.direction)
	player.place(forest)
	camera.snap()
	planet.refine_now()
	camera.zoom = 1.0
	await settle(decor)
	await shot("3-orman")
	report("3. Orman (%.0f m öteye ışınlandı)" % (acos(forest.dot(planet.find_spawn())) * planet.radius), decor)
	camera.zoom = 0.6
	await settle(decor)
	await shot("4-orman-uzak")

	# Ağaç gövdesi engeli: en yakın gövdenin 4 m gerisinden onun tam arkasındaki noktaya yürü
	var trunk := Vector3.ZERO
	for t in decor.nearby:
		if trunk == Vector3.ZERO or t.dot(player.direction) > trunk.dot(player.direction):
			trunk = t
	var across := (trunk - player.direction).normalized()
	player.place((trunk - across * 4.0 / planet.radius).normalized())
	player.target = (trunk + across * 4.0 / planet.radius).normalized()
	decor.update_nearby()
	var closest := 99.0
	var start_pos := player.global_position
	for i in 240:
		await physics_frame
		closest = minf(closest, player.direction.distance_to(trunk) * planet.radius)
	print("5. Gövdeye doğru yürüyüş: gövdeye en yakın %.2f m (0.55'ten az olmamalı), yürüdüğü %.1f m, hedefe vardı mı %s" % [
		closest, start_pos.distance_to(player.global_position), player.target == Vector3.ZERO])
	await shot("5-govde")

	# Kare süresi: 120 karenin ortalaması
	var start := Time.get_ticks_usec()
	for i in 120:
		await process_frame
	print("Ortalama kare: %.1f ms" % ((Time.get_ticks_usec() - start) / 120000.0))
	quit()


func settle(decor: PlanetDecor) -> void:
	for i in 10:
		await process_frame
	while not decor.wanted.is_empty():
		await process_frame
	for i in 5:
		await process_frame


func report(title: String, decor: PlanetDecor) -> void:
	var count := 0
	var full := 0 # yakındaki, tam ayrıntılı ağaçlar (tek tek düğüm)
	var wrong := 0 # sınırın yanlış yanında kalan
	for holder in decor.built.values():
		for child in (holder as Node).get_children():
			if child is MultiMeshInstance3D:
				count += (child as MultiMeshInstance3D).multimesh.instance_count
	for list: Array in decor.trees.values():
		for tree: Array in list:
			var away: float = (tree[2] as Transform3D).origin.distance_to(decor.focus.global_position)
			full += 1 if tree[5] else 0
			if (tree[5] and away > PlanetDecor.FULL_RANGE + PlanetDecor.FULL_KEEP + 2.0) or (not tree[5] and away < PlanetDecor.FULL_RANGE - 2.0):
				wrong += 1
	print("%s: %d parça kurulu, %d nesne; ayrıntılı ağaç %d, hali yanlış %d (0 olmalı)" % [title, decor.built.size(), count, full, wrong])


## near'a en yakın, verilen türde ve düz (yükseklik 3-30 m) köşe
func find_type(planet: Planet, type: int, near: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var best_dot := -2.0
	for f in 6:
		for j in range(0, planet.grid + 1, 3):
			for i in range(0, planet.grid + 1, 3):
				var ix := j * (planet.grid + 1) + i
				if planet.types[f][ix] != type:
					continue
				var h := planet.heights[f][ix]
				if h < 3 or h > 30:
					continue
				var d := planet.vertex_dir(f, i, j)
				if d.dot(near) > best_dot and d.dot(near) < 0.99995: # en az ~12 m öte
					best_dot = d.dot(near)
					best = d
	return best


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
