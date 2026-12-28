# Act III'ün başı (planet_act3.gd, planet_home.gd): Ravensgate'ten Sis Kulübesi'ne yürüyüş, sis, üç iz, bodrum kapağı.
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_home_test.gd -- <klasör> [izo]   (~60 sn)

extends SceneTree

var out_dir := ""
var scene: Node3D
var player: PlanetPlayer
var act: PlanetActThree


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	GameCamera.third_person = "izo" not in args
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.start_act = 5
	root.add_child(scene)
	current_scene = scene
	await create_timer(PlanetActThree.START_WAIT + 0.5).timeout
	player = scene.player
	act = scene.get_node("Perde3")
	var enemies := get_nodes_in_group("dusman")
	print("1. Görev %s, alt yazı «%s», altın %.2f (0), devriye %d (3)" % [scene.quests.lines().back(), said(), scene.light.golden, enemies.size()])
	for enemy in enemies:
		enemy.free() # yürüyüş denemesi: dövüş başka denemelerde
	# Yürüyüş: 60 m'lik adımlarla (yol bulma ızgarası en çok 180 m), hızlandırılmış
	var house: Vector3 = act.story.places[PlanetActThree.HOUSE]
	Engine.time_scale = 4.0
	Engine.max_physics_steps_per_frame = 16
	var from := Engine.get_physics_frames()
	var time := 0.0
	var next := 0.0
	var mist_at := {}
	while QuestLog.active.is_open(PlanetActThree.QUEST) and time < 160.0:
		if time >= next:
			next = time + 6.0
			var left := meters(player.direction, house)
			player.go_to(scene.free_spot(player.direction.slerp(house, minf(1.0, 60.0 / left))))
		await physics_frame
		time = (Engine.get_physics_frames() - from) / 60.0
		var mark := int(meters(player.direction, house) / 40.0) * 40
		if not mist_at.has(mark):
			mist_at[mark] = snappedf(scene.light.mist, 0.01)
			if mark in [40, 0]:
				Engine.time_scale = 1.0
				await create_timer(2.2 if mark == 40 else 0.3).timeout
				await shot("1-yol-%d" % mark)
				Engine.time_scale = 4.0
	Engine.time_scale = 1.0
	print("2. Yürüyüş %.0f sn, vardı mı %s, eve %.0f m, sis (uzaklık: oran) %s" % [time, QuestLog.active.is_done(PlanetActThree.QUEST), meters(player.direction, house), mist_at])
	await create_timer(1.2).timeout
	print("   Alt yazı «%s», izler %s" % [said(), act.home.clues.map(func(clue: Node) -> String: return clue.name)])
	await shot("2-ev")
	for clue: PlanetHome.Clue in act.home.clues:
		var spot: Vector3 = scene.free_spot(clue.global_position.normalized())
		var walked := 0.0
		player.go_to(spot)
		Engine.time_scale = 3.0
		while not clue.found and walked < 40.0:
			await physics_frame
			walked += 1.0 / 60.0
		Engine.time_scale = 1.0
		await create_timer(0.7).timeout
		print("3. %s: %.1f sn yürüyünce bulundu mu %s, «%s», görev %s" % [clue.name, walked, clue.found, said(), scene.quests.lines().back()])
		await shot("3-" + clue.key)
		await create_timer(1.0).timeout
	var closed: float = act.home.hatch_leaves[0].rotation.z
	player.go_to(scene.free_spot(act.home.on_floor(PlanetHome.HATCH_AT + Vector2(-7, -0.5)).normalized()))
	await create_timer(PlanetActThree.HATCH_WAIT + 2.2).timeout
	print("4. Kapak %.1f → %.1f, «%s», görev %s" % [closed, act.home.hatch_leaves[0].rotation.z, said(), scene.quests.lines().back()])
	player.facing = PlanetMove.tangent(player.direction, act.home.hatch.global_position)
	player.apply_transform()
	scene.camera.ahead = player.facing
	await create_timer(0.8).timeout
	await shot("4-kapak")
	player.go_to(act.home.on_floor(PlanetHome.HATCH_AT + Vector2(-3.2, 0)).normalized())
	await create_timer(3.0).timeout
	print("5. Kapağa gelince görev bitti mi %s" % QuestLog.active.is_done(PlanetActThree.HATCH_QUEST))
	await shot("5-ses")
	await create_timer(PlanetActThree.VOICE_TIME).timeout
	print("   «%s»" % said())
	quit()


func said() -> String:
	return scene.hud.get_node("Konusma").text


func meters(a: Vector3, b: Vector3) -> float:
	return a.distance_to(b) * 1250.0


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
