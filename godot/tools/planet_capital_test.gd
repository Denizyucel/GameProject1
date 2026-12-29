# Başkent Ravensgate'in denemesi (planet_capital.gd, planet_statue.gd). "yol": taşlanmanın bittiği yerden yürünür: ilk heykel
# başını çeviriyor mu, görevler, devriyeler geziyor mu (yolları açık mı), heykellerin içinden geçilemiyor mu, görüntüler.
# "dovus": oyuncu golemle bütün şehri kendi başına temizler; süre, en düşük can, ölüm.
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_capital_test.gd -- <klasör> <yol|dovus> [izo]

extends SceneTree

var out_dir := ""
var scene: Node3D
var capital: PlanetCapital
var player: PlanetPlayer


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	GameCamera.third_person = "izo" not in args
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.start_act = 3
	root.add_child(scene)
	current_scene = scene
	await create_timer(0.4).timeout
	capital = scene.get_node("Perde2").capital
	player = scene.player
	if "dovus" in args:
		await fight()
	else:
		await walk()
	quit()


func walk() -> void:
	print("0. Başlangıç: şehre %.0f m, heykel %d" % [meters(player.direction, capital.story.places[PlanetCapital.CITY]), capital.statues.size()])
	await create_timer(PlanetCapital.START_WAIT).timeout
	print("1. Görev %s, alt yazı «%s»" % [QuestLog.active.lines().back(), said()])
	player.move_speed *= 2.0 # deneme uzamasın
	var herald := capital.herald
	await go(capital.spot(PlanetCapital.HERALD + Vector2(-5, -9)), 40.0)
	await create_timer(1.8).timeout
	print("2. İlk heykel: %.1f m, başı %.0f° döndü, alt yazı «%s»" % [herald.global_position.distance_to(player.global_position), rad_to_deg(herald.turned), said()])
	await shot("1-ilk-heykel")
	await go(capital.spot(Vector2(17, -123)), 40.0)
	print("3. Şehrin başı: heykel %d, düşman %d (%d mühür), görev %s" % [capital.statues.size(), capital.enemies.size(), capital.seal_count(), QuestLog.active.lines().back()])
	player.max_health = 5000.0
	player.health = 5000.0
	# Yollar açık mı
	for enemy in capital.enemies:
		var bad := 0
		for corner in enemy.patrol: # aradaki sıra, lamba dolanılır; dönüş yeri kapalı olmasın
			bad += int(scene.objects.blocked_far(corner))
		if bad > 0:
			print("   Yolu kapalı: %s, %d köşe" % [enemy.style["name"], bad])
	stand(Vector2(13.5, -112))
	await create_timer(0.8).timeout
	await shot("2-cadde")
	print("4. Varış: görev %s, alt yazı «%s»" % [QuestLog.active.lines().back(), said()])
	# Alayı izle: dövüşmesinler diye uzaktan
	stand(Vector2(1, -40))
	var before := capital.enemies.map(func(e: PlanetEnemy) -> Vector3: return e.direction)
	player.remove_from_group("oyuncu") # düşmanlar görmesin
	for i in 3:
		await create_timer(3.0).timeout
		await shot("3-meydan-%d" % i)
	for i in capital.enemies.size():
		var enemy := capital.enemies[i]
		if enemy.global_position.distance_to(player.global_position) < 70.0:
			print("   %s: 9 sn'de %.1f m yürüdü, kutsanmış %s" % [enemy.style["name"], meters(before[i], enemy.direction), enemy.is_blessed()])
	stand(Vector2(2, -9))
	await create_timer(2.0).timeout
	await shot("4-buyuk-heykel")
	print("5. Büyük heykel: başı %.0f°, X konuştu mu %s" % [rad_to_deg(capital.statues.back().turned), capital.greeted])
	var giant: PlanetStatue = capital.statues.back()
	player.go_to(giant.direction)
	await create_timer(4.0).timeout
	print("   Üstüne yürüdü: merkezine %.1f m kala durdu" % meters(player.direction, giant.direction))
	var priest: PlanetEnemy = capital.enemies.filter(func(e: PlanetEnemy) -> bool: return e is PlanetBlesser)[0]
	priest.hit(player.global_position, 999.0)
	for enemy: PlanetEnemy in capital.enemies:
		if enemy != priest:
			enemy.hit(player.global_position, 999.0)
	await create_timer(PlanetCapital.DONE_WAIT + 0.3).timeout
	print("6. Görev %s, alt yazı «%s»" % [QuestLog.active.lines().back(), said()])
	await shot("5-bitti")


func fight() -> void:
	stand(Vector2(15, -119))
	scene.spawn_golem(scene.free_spot((player.direction * 1250.0 + player.facing * 2.0).normalized()))
	await create_timer(1.6).timeout
	var time := 0.0
	var lowest := player.health
	var deaths := [0]
	player.died.connect(func() -> void: deaths[0] += 1)
	var shots := 0
	while time < 170.0 and capital.broken < capital.seal_count():
		await physics_frame
		time += 1.0 / 60.0
		lowest = minf(lowest, player.health)
		if player.alive and not player.is_busy() and not player.is_target_valid():
			var best: PlanetEnemy = null
			for enemy: PlanetEnemy in get_nodes_in_group("dusman"):
				if enemy.alive and (best == null or enemy.global_position.distance_to(player.global_position) < best.global_position.distance_to(player.global_position)):
					best = enemy
			if best and best.is_blessed():
				best = best.blesser
			player.attack_target = best
		if fmod(time, 10.0) < 1.0 / 60.0:
			print("   %3.0f sn: mühür %d / %d, can %.0f, golem %s" % [time, capital.broken, capital.seal_count(), player.health, is_instance_valid(scene.golem)])
		if shots < 5 and time > 5.0 + shots * 6.0:
			shots += 1
			await shot("dovus-%d" % shots)
	print("Dövüş %.0f sn, mühür %d / %d, en düşük can %.0f, ölüm %d, golem ayakta %s, görev %s" % [time, capital.broken, capital.seal_count(), lowest, deaths[0], is_instance_valid(scene.golem), QuestLog.active.lines().back()])


## Parça parça yürü (yol bulma en çok 180 m); varınca ya da süre bitince döner
func go(at: Vector3, limit: float) -> void:
	var left := limit
	player.go_to(at)
	while left > 0.0 and meters(player.direction, at) > 2.0:
		await create_timer(0.5).timeout
		left -= 0.5
		if player.path.is_empty() and player.target == Vector3.ZERO:
			player.go_to(at)
	print("   yürüdü: %.0f sn, kalan %.1f m" % [limit - left, meters(player.direction, at)])


func said() -> String:
	return scene.hud.get_node("Konusma").text


func meters(a: Vector3, b: Vector3) -> float:
	return a.distance_to(b) * 1250.0


func stand(offset: Vector2) -> void:
	scene.stand(capital.spot(offset), capital.spot(offset + Vector2(-6, 40)) - capital.spot(offset))


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
