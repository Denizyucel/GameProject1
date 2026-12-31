# İskeletler ve golem oyuncunun peşinden düzgün koşuyor mu: oyuncu 8 sn düz gider, 1 sn durur, dönüp 4 sn daha gider. Yazılan: dur-kalk (hareketin
# kaç kez değiştiği), hızın bir karedeki en büyük sıçraması, geride kalma, düz koşarken ayak kayması (basan ayağın yerdeki hızı).
# Bir klasör verilirse (pencereli çalıştır) koşarken yandan kareler de kaydeder.
# Çalıştırma:  godot --headless --path godot --fixed-fps 60 -s tools/planet_minion_run_test.gd [-- <klasör> | hizli]     (~15 sn; hizli: oyuncu Shift'li koşuda)

extends SceneTree

var pace := PlanetGait.RUN


func _initialize() -> void:
	var scene: Node3D = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.arena = true
	root.add_child(scene)
	current_scene = scene
	for i in 5:
		await process_frame
	for old in scene.get_node("Dusmanlar").get_children():
		old.free()
	var planet: Planet = scene.planet
	var player: PlanetPlayer = scene.player
	# Kasabanın çevresinde uzun, boş bir düzlük
	var from: Vector3 = PlanetStory.load_places()["Ashford"]
	var way := Vector3.ZERO
	var start := from
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for attempt in 3000:
		var east := PlanetMove.tangent(from, Vector3.UP).rotated(from, rng.randf() * TAU)
		start = (from * planet.radius + east * rng.randf_range(60, 160)).normalized()
		way = PlanetMove.tangent(start, Vector3.UP).rotated(start, rng.randf() * TAU)
		var clear := true
		for i in range(-3, 40):
			for side in [-2.0, 0.0, 2.0]:
				var at: Vector3 = (start * planet.radius + way * i + start.cross(way) * side).normalized()
				if planet.height_at(at) < 1.0 or scene.objects.blocked_far(at) or scene.decor.blocked_far(at):
					clear = false
			if absf(planet.height_at((start * planet.radius + way * (i + 1)).normalized()) - planet.height_at((start * planet.radius + way * i).normalized())) > 0.25:
				clear = false
			if not clear:
				break
		if clear:
			break
	player.place(start)
	scene.objects.build_now()
	scene.decor.build_now()
	var team: Array[PlanetMinion] = []
	for i in 5:
		var minion: PlanetMinion = (load("res://planet/planet_minion.tscn") as PackedScene).instantiate()
		minion.planet = planet
		minion.objects = scene.objects
		minion.decor = scene.decor
		minion.leader = player
		minion.slot_angle = i * 2.4
		minion.place((start * planet.radius + way.rotated(start, i * 2.4) * 1.6).normalized())
		scene.add_child(minion)
		team.append(minion)
	var golem: PlanetMinion = (load("res://planet/planet_golem.tscn") as PackedScene).instantiate()
	golem.planet = planet
	golem.objects = scene.objects
	golem.decor = scene.decor
	golem.leader = player
	golem.slot_angle = 1.2
	golem.place((start * planet.radius - way * 3.0).normalized())
	scene.add_child(golem)
	team.append(golem)
	for i in 110:
		await physics_frame
	var stats := team.map(func(_m: PlanetMinion) -> Dictionary: return {"changes": 0, "was": "", "speed": 0.0, "jump": 0.0, "far": 0.0, "slide": 0.0, "n": 0, "feet": {}})
	player.set_physics_process(false)
	var was := team.map(func(m: PlanetMinion) -> Vector3: return m.global_position)
	var frame := 0
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	if out == "hizli":
		pace = PlanetGait.SPRINT
		out = ""
	var view := Camera3D.new()
	view.fov = 32.0
	if out != "":
		scene.add_child(view)
		scene.get_node("HUD").visible = false
	for part: Array in [[8.0, 1.0, 0.0], [1.0, 0.0, 0.0], [4.0, 1.0, PI * 0.6], [1.5, 0.0, 0.0]]:
		way = way.rotated(player.direction, part[2])
		for i in int(part[0] * 60):
			if part[1] > 0.0:
				player.direction = (player.direction * planet.radius + PlanetMove.tangent(player.direction, way) * pace / 60.0).normalized()
				player.facing = PlanetMove.tangent(player.direction, way)
				player.apply_transform()
			await physics_frame
			await process_frame
			frame += 1
			if out != "":
				var side := PlanetMove.tangent(player.direction, way).cross(player.direction)
				view.global_position = player.global_position + side * 9.0 + player.direction * 1.8
				view.look_at(player.global_position + player.direction * 0.9 - way * 0.8, player.direction)
				view.make_current()
				if frame % 5 == 0 and (frame in range(240, 300) or frame in range(470, 560)):
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_jpg("%s/k%04d.jpg" % [out, frame])
			for k in team.size():
				var m := team[k]
				var s: Dictionary = stats[k]
				if m.current != s["was"]:
					s["changes"] += 1
					s["was"] = m.current
				var speed: float = m.global_position.distance_to(was[k]) * 60.0
				was[k] = m.global_position
				s["jump"] = maxf(s["jump"], absf(speed - s["speed"]))
				s["speed"] = speed
				s["far"] = maxf(s["far"], m.global_position.distance_to(player.global_position))
				var slowest := INF # basan ayak: ikisinden yavaş olan
				for side: String in ["Left", "Right"]:
					var toe := m.skeleton.find_bone("mixamorig_" + side + "ToeBase")
					var spot := m.skeleton.global_transform * m.skeleton.get_bone_global_pose(toe).origin
					if s["feet"].has(side):
						slowest = minf(slowest, spot.distance_to(s["feet"][side]) * 60.0)
					s["feet"][side] = spot
				if m.current == "hareket/run" and absf(speed - pace) < 0.4: # düz koşarken
					s["slide"] += slowest
					s["n"] += 1
	for k in team.size():
		var s: Dictionary = stats[k]
		print("%s  hareket değişimi %d  hız sıçraması %.1f m/sn  en uzak %.1f m  ayak kayması %.2f m/sn" % ["golem  " if k == 5 else "iskelet", s["changes"], s["jump"], s["far"], s["slide"] / maxi(s["n"], 1)])
	quit()
