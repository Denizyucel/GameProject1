# Nettlecombe dövüşünün denemesi (planet_act2.gd, planet_blesser.gd): düşmanlar yerinde mi; kutsanmış düşmanın mührü kırılıyor
# mu (kırılmamalı), canı doluyor mu; halkanın dışında kırılıyor mu; Kutsayan kaçıyor ve evinin çevresinde kalıyor mu; ölünce
# ötekiler serbest mi; görev bitiyor mu. "dovus" eki: oyuncu kendi başına (kılıç + golem; "yalniz": golemsiz) dövüşür, süresi ve canı yazılır.
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_blesser_test.gd -- <klasör> [dovus] [yalniz] [izo]

extends SceneTree

var out_dir := ""
var scene: Node3D
var act: PlanetActTwo
var player: PlanetPlayer


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	GameCamera.third_person = "izo" not in args
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.start_act = 2
	root.add_child(scene)
	current_scene = scene
	await create_timer(0.5).timeout
	act = scene.get_node("Perde2")
	player = scene.player
	act.side = PlanetActTwo.GOLD
	act.moor()
	QuestLog.active.start(PlanetActTwo.TOWN_QUEST, PlanetActTwo.TOWN_TITLE)
	await stand(Vector2(-6, -60))
	await create_timer(0.4).timeout
	var blesser := act.blesser
	print("1. Kutsayan meydandan %.1f m, kasabada %d düşman (%d olmalı), kutsadığı %d (%d)" % [
		meters(blesser.direction, act.town_spot(PlanetActTwo.SQUARE_AT)), enemies().size(), act.town_count(), blesser.flock.size(), PlanetActTwo.FLOCK])
	if "dovus" in args:
		await fight(blesser)
	else:
		await rules(blesser)
	quit()


func rules(blesser: PlanetBlesser) -> void:
	await stand(PlanetActTwo.SQUARE_AT + Vector2(0, -13))
	await create_timer(1.6).timeout
	print("   Görev: ", QuestLog.active.lines().back())
	await shot("1-meydan")
	player.max_health = 5000.0
	player.health = 5000.0
	# Kutsanmış düşmana art arda vur
	var victim: PlanetEnemy = blesser.flock[0]
	var full: float = victim.style["health"]
	for i in 12:
		victim.hit(player.global_position, 10.0)
	await physics_frame
	var low := victim.health
	print("2. 120 hasar aldı: yaşıyor %s, canı %.0f, uyarı söylendi %s" % [victim.alive, low, act.warned])
	await create_timer(0.15).timeout
	await shot("2-kurtuldu")
	await create_timer(1.3).timeout
	print("   1.5 sn sonra canı %.0f / %.0f" % [victim.health, full])
	# Halkanın dışına çek
	victim.place((blesser.direction * 1250.0 + PlanetMove.tangent(blesser.direction, player.direction) * (PlanetBlesser.RANGE + 2.0)).normalized())
	await create_timer(0.4).timeout
	print("3. Halkanın dışında: kutsanmış %s (false)" % victim.is_blessed())
	victim.hit(player.global_position, 200.0)
	print("   Mührü kırıldı mı %s, sayaç %s" % [not victim.alive, QuestLog.active.lines().back()])
	# Kutsayan'ın üstüne yürü
	var farthest := 0.0
	for i in 5:
		await stand_at((blesser.direction * 1250.0 + PlanetMove.tangent(blesser.direction, player.direction) * 2.5).normalized())
		await create_timer(0.7).timeout
		farthest = maxf(farthest, meters(blesser.direction, blesser.home_direction))
	print("4. Kaçarken evinden en çok %.1f m (en fazla %.0f), oyuncuya %.1f m" % [farthest, PlanetBlesser.LEASH, player.global_position.distance_to(blesser.global_position)])
	await shot("3-kacis")
	var flock := blesser.flock.duplicate()
	blesser.hit(player.global_position, 200.0)
	print("5. Kutsayan'ın mührü kırıldı mı %s, kutsanan %d (0), sersem %d / %d" % [not blesser.alive,
		flock.filter(func(e: PlanetEnemy) -> bool: return e.is_blessed()).size(), flock.filter(func(e: PlanetEnemy) -> bool: return e.stun_time > 0).size(), flock.size()])
	await create_timer(0.3).timeout
	await shot("4-zincirler-koptu")
	for enemy in enemies():
		enemy.hit(player.global_position, 200.0)
	await create_timer(PlanetActTwo.FREED_WAIT + 0.4).timeout
	print("6. Görev %s, alt yazı «%s»" % [QuestLog.active.lines().back(), scene.hud.get_node("Konusma").text])
	await shot("5-bitti")


## Oyuncu gibi: önce Kutsayan'ı kovalar, sonra en yakını; golem yanında
func fight(blesser: PlanetBlesser) -> void:
	await stand(PlanetActTwo.GATE_AT + Vector2(0, -9))
	if "yalniz" not in OS.get_cmdline_user_args():
		scene.spawn_golem(scene.free_spot((player.direction * 1250.0 + player.facing * 2.0).normalized()))
	await create_timer(1.6).timeout
	var time := 0.0
	var lowest := player.health
	var deaths := [0]
	player.died.connect(func() -> void: deaths[0] += 1)
	var shots := 0
	while time < 110.0 and not enemies().is_empty():
		await physics_frame
		time += 1.0 / 60.0
		lowest = minf(lowest, player.health)
		if player.alive and not player.is_busy() and not player.is_target_valid():
			var best: PlanetEnemy = null
			for enemy: PlanetEnemy in enemies():
				if best == null or enemy.global_position.distance_to(player.global_position) < best.global_position.distance_to(player.global_position):
					best = enemy
			if best and best.is_blessed():
				best = blesser
			player.attack_target = best
		if fmod(time, 6.0) < 1.0 / 60.0:
			var aim: Variant = player.attack_target
			print("   %3.0f sn: düşman %d, can %.0f, hedef %s" % [time, enemies().size(), player.health, "%s %.1f m, canı %.0f, kutsanmış %s, yol %d" % [
				aim.style["name"], aim.global_position.distance_to(player.global_position), aim.health, aim.is_blessed(), player.path.size()] if is_instance_valid(aim) else "yok"])
		if shots < 4 and time > 8.0 + shots * 7.0:
			shots += 1
			await shot("dovus-%d" % shots)
	print("Dövüş %.0f sn, kalan düşman %d, en düşük can %.0f, ölüm %d, golem ayakta %s, görev %s" % [time, enemies().size(), lowest, deaths[0], is_instance_valid(scene.golem), QuestLog.active.lines().back()])


func enemies() -> Array:
	return get_nodes_in_group("dusman").filter(func(e: Node3D) -> bool: return meters(e.direction, act.story.places[PlanetActTwo.TOWN]) < 70.0)


func meters(a: Vector3, b: Vector3) -> float:
	return a.distance_to(b) * 1250.0


func stand(offset: Vector2) -> void:
	await stand_at(act.town_spot(offset))


func stand_at(at: Vector3) -> void:
	player.place(scene.free_spot(at))
	player.facing = PlanetMove.tangent(player.direction, act.town_spot(PlanetActTwo.SQUARE_AT))
	player.apply_transform()
	scene.camera.ahead = player.facing
	scene.decor.build_now()
	scene.objects.build_now()
	scene.planet.refine_now()
	scene.camera.snap()
	await process_frame


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
