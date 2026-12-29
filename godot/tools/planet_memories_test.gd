# Üç donmuş anı (planet_memories.gd): sırasız dokunma, her anıda donmuş hali, uyanışı, konuşması, gölgelerle dövüş, huzur.
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_memories_test.gd -- <klasör> [izo] [golemsiz]   (~70 sn)

extends SceneTree

var out_dir := ""
var scene: Node3D
var player: PlanetPlayer
var act: PlanetActThree
var memories: PlanetMemories


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	GameCamera.third_person = "izo" not in args
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.start_act = 6
	root.add_child(scene)
	current_scene = scene
	await create_timer(1.5).timeout
	player = scene.player
	act = scene.get_node("Perde3")
	if "golemsiz" in args:
		scene.has_golem = false
	else:
		scene.spawn_golem(scene.free_spot(player.direction))
	act.go_down()
	await wait_until(func() -> bool: return act.inside and not act.moving, 5.0)
	memories = act.memories
	QuestLog.active.finish(PlanetActThree.VAULT_QUEST)
	memories.begin()
	var finished := [false]
	memories.remembered.connect(func() -> void: finished[0] = true)
	# Sırası gelmemiş anıya dokun
	stand_at(2, 2.9)
	await create_timer(0.4).timeout
	print("0. Sırasız: uyandı mı %s, «%s»" % [memories.busy, said()])
	for i in 3:
		stand_at(i, 5.0)
		await create_timer(1.0).timeout
		await shot("%d-donmus" % (i + 1))
		player.go_to(act.vault.on_floor(memories.ring(i) * 0.86).normalized())
		await wait_until(func() -> bool: return memories.busy, 5.0)
		await wait_until(func() -> bool: return scene.hud.talk_open, 4.0)
		await create_timer(1.0).timeout
		await shot("%d-uyandi" % (i + 1))
		var said_lines := 0
		while scene.hud.talk_open:
			scene.hud.advance_talk()
			scene.hud.advance_talk()
			said_lines += 1
			await process_frame
		await wait_until(func() -> bool: return memories.fighting, 2.0)
		var count := memories.shades.size()
		var away := memories.shades.map(func(shade: PlanetEnemy) -> float: return snappedf(shade.global_position.distance_to(player.global_position), 0.1))
		var time := 0.0
		var lowest := player.health
		var shot_at := 1.6
		while memories.fighting and time < 45.0:
			await physics_frame
			time += 1.0 / 60.0
			lowest = minf(lowest, player.health)
			if player.alive and not player.is_busy() and not player.is_target_valid():
				var best: Node3D = null
				for shade in memories.shades:
					if is_instance_valid(shade) and shade.alive and (best == null or player.ground_distance(shade.global_position) < player.ground_distance(best.global_position)):
						best = shade
				player.attack_target = best
			if time > shot_at:
				shot_at += 3.0
				if shot_at < 8.0:
					await shot("%d-dovus%d" % [i + 1, int(shot_at)])
		print("%d. %d söz, %d gölge (uzaklıkları %s), dövüş %.0f sn, en düşük can %.0f, canlı %s, ceset %d, görev %s" % [i + 1, said_lines, count, away, time, lowest, player.alive, get_nodes_in_group("ceset").size(), QuestLog.active.lines().back()])
		await create_timer(0.8).timeout
		print("   «%s»" % said())
	stand_at(2, 5.0)
	await create_timer(1.0).timeout
	await shot("4-huzur")
	await wait_until(func() -> bool: return finished[0], 12.0)
	print("4. Bitti mi %s, «%s»" % [finished[0], said()])
	await create_timer(2.0).timeout
	print("5. Ayna Tayfı başladı mı %s, görev %s" % [act.reflection.running, QuestLog.active.lines().back()])
	quit()


## i. halkanın önünde, salona doğru away metre
func stand_at(i: int, away: float) -> void:
	var ring := memories.ring(i)
	player.place(act.vault.on_floor(ring - ring.normalized() * away).normalized())
	player.facing = PlanetMove.tangent(player.direction, memories.memories[i].global_position - player.global_position)
	player.apply_transform()
	if GameCamera.third_person:
		scene.camera.ahead = player.facing.rotated(player.direction, 0.25)
	scene.get_node("Perde2").land_minions()


func wait_until(done: Callable, limit: float) -> void:
	var from := Engine.get_physics_frames()
	while not done.call() and Engine.get_physics_frames() - from < limit * 60.0:
		await physics_frame


func said() -> String:
	return scene.hud.get_node("Konusma").text


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
