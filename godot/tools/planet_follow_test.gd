# Golem ve iskelet, efendisiyle aralarında bir yapı varken onu bulabiliyor mu (planet/planet_minion.gd: takılınca dolanma).
# Başkentte ya da verilen yerleşimde 24 kez, bir engelin bir yanına golem ya da iskelet, öteki yanına sahte bir efendi konur; hepsi aynı anda koşar.
# Çalıştırma:  godot --headless --path godot -s tools/planet_follow_test.gd [-- duz | mezarlik]
# duz: dolanma kapalı (eski hali); mezarlik: başkent yerine Sessizlik Manastırı'nın mezarlığı

extends SceneTree

const COUNT := 24
const TIME := 14.0


func _initialize() -> void:
	var straight := "duz" in OS.get_cmdline_user_args()
	var scene: Node3D = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.arena = true
	root.add_child(scene)
	current_scene = scene
	for i in 5:
		await process_frame
	for old in scene.get_node("Dusmanlar").get_children():
		old.free()
	var planet: Planet = scene.planet
	var runs := []
	var up: Vector3 = PlanetStory.load_places()["Sessizlik Manastırı" if "mezarlik" in OS.get_cmdline_user_args() else "Ravensgate"]
	scene.player.place(up)
	scene.objects.build_now()
	scene.decor.build_now()
	await process_frame
	var east := PlanetMove.tangent(up, Vector3.UP)
	var open := func(at: Vector3) -> bool: return PlanetMove.open_at(planet, scene.objects, scene.decor, at)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for attempt in 4000:
		if runs.size() == COUNT:
			break
		# Rastgele iki nokta: ikisinin de çevresi boş, araları kapalı, 7-12 m
		var a := (up * planet.radius + east.rotated(up, rng.randf() * TAU) * rng.randf_range(4, 28)).normalized()
		var way := east.rotated(up, rng.randf() * TAU)
		var length := rng.randf_range(5, 12)
		var b := (a * planet.radius + PlanetMove.tangent(a, way) * length).normalized()
		var clear := true
		for i in 8:
			for spot: Vector3 in [a, b]:
				clear = clear and open.call((spot * planet.radius + PlanetMove.tangent(spot, east).rotated(spot, TAU * i / 8) * 1.2).normalized())
		if not clear or range(1, 20).filter(func(i): return not open.call(a.slerp(b, i / 20.0))).size() < 2:
			continue
		var route := PlanetPath.new(planet).find(a, b, scene.objects, scene.decor)
		if route.is_empty() or route[-1].distance_to(b) * planet.radius > 1.0:
			continue # gerçekten ulaşılamıyor
		var steps := 0.0
		var last := a
		for corner in route:
			steps += last.distance_to(corner) * planet.radius
			last = corner
		var leader := Node3D.new()
		scene.add_child(leader)
		leader.global_position = b * (planet.radius + planet.height_at(b))
		var minion: PlanetMinion = load("res://planet/planet_golem.tscn" if runs.size() % 2 == 0 else "res://planet/planet_minion.tscn").instantiate()
		minion.planet = planet
		minion.objects = scene.objects
		minion.decor = scene.decor
		minion.leader = leader
		minion.slot_angle = rng.randf() * TAU
		minion.place(a)
		scene.add_child(minion)
		minion.rise_time = minion.rise_duration - 0.02
		if straight:
			minion.plan_age = -INF
		runs.append({"minion": minion, "leader": leader, "road": steps, "straight": length, "time": -1.0})
	var passed := 0.0
	while passed < TIME and runs.any(func(r): return r["time"] < 0):
		await physics_frame
		passed += 1.0 / Engine.physics_ticks_per_second
		for r: Dictionary in runs:
			if r["time"] < 0 and r["minion"].global_position.distance_to(r["leader"].global_position) < r["minion"].slot_distance + 1.0:
				r["time"] = passed
	for r: Dictionary in runs.filter(func(r): return r["time"] < 0 or r["time"] > r["road"] / 3.3 + 3.0): # varamayan ve oyalananlar
		print("%s: düz %.0f m, yol %.0f m, %s" % [r["minion"].kind, r["straight"], r["road"], "vardı %.1f sn" % r["time"] if r["time"] >= 0 else "VARAMADI (%.1f m kaldı)" % r["minion"].global_position.distance_to(r["leader"].global_position)])
	print("%d / %d vardı" % [runs.filter(func(r): return r["time"] >= 0).size(), runs.size()])
	quit()
