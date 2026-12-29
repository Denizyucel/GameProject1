# Act IV'ün başı (planet_tower.gd, planet_act4.gd): Sis Kulübesi'nin kumsalından Altın Kule'ye yürüyüş, altın hava, yoldaki
# kol ve nöbetçiler (golemle dövüş), dış kapı, avlu, kulenin mühürlü kapısı.
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_citadel_test.gd -- <klasör> [izo]   (~70 sn)

extends SceneTree

const LIMIT := 240.0 # oyun saatiyle en çok yürüyüş (sn)

var out_dir := ""
var scene: Node3D
var player: PlanetPlayer
var act: PlanetActFour
var tower: PlanetTower
var lowest := 100.0
var deaths := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	GameCamera.third_person = "izo" not in args
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.start_act = 8
	root.add_child(scene)
	current_scene = scene
	await create_timer(1.5).timeout
	player = scene.player
	act = scene.get_node("Perde4")
	tower = act.tower
	player.health_changed.connect(func(now: float, _most: float) -> void: lowest = minf(lowest, now))
	player.died.connect(func() -> void: deaths += 1)
	scene.has_golem = true
	scene.spawn_golem(scene.free_spot(player.direction))
	await shot("1-kumsal")
	await create_timer(PlanetActFour.START_WAIT - 1.0).timeout
	print("1. Görev %s, kapıya %.0f m, altın %.2f (0)" % [scene.quests.lines().back(), act.far_from(tower.gate()), scene.light.golden])
	# Yürüyüş: 60 m'lik adımlarla (yol bulma ızgarası en çok 180 m); düşman yakınsa ona saldırır
	Engine.time_scale = 4.0
	Engine.max_physics_steps_per_frame = 16
	var from := Engine.get_physics_frames()
	var time := 0.0
	var next := 0.0
	var golden_at := {}
	var shots := {}
	var worst := 0.0 # en uzun süre ilerlemeden durma
	var still := 0.0
	var last := player.direction
	while QuestLog.active.is_open(PlanetActFour.QUEST) and time < LIMIT:
		var left := act.far_from(tower.gate())
		if time >= next and player.alive:
			next = time + 0.5
			var foe := nearest(13.0)
			if foe:
				player.attack_target = foe
			elif not player.walking or int(time * 2.0) % 10 == 0:
				player.attack_target = null
				player.go_to(scene.free_spot(player.direction.slerp(tower.gate(), minf(1.0, 60.0 / left))))
		await physics_frame
		time = (Engine.get_physics_frames() - from) / 60.0
		still = 0.0 if player.direction.distance_to(last) * 1250.0 > 1.0 or nearest(16.0) else still + 1.0 / 60.0
		if still == 0.0:
			last = player.direction
		worst = maxf(worst, still)
		var mark := int(left / 40.0) * 40
		if not golden_at.has(mark):
			golden_at[mark] = snappedf(scene.light.golden, 0.01)
			if mark in [240, 120, 80, 40]:
				Engine.time_scale = 1.0
				await create_timer(0.3).timeout
				await shot("2-yol-%d" % mark)
				Engine.time_scale = 4.0
		if nearest(5.0) and not shots.has("dovus"):
			shots["dovus"] = true
			await shot("3-dovus")
	Engine.time_scale = 1.0
	print("2. Yürüyüş %.0f sn (en uzun duraklama %.1f sn), vardı mı %s, altın (uzaklık: oran) %s" % [time, worst, QuestLog.active.is_done(PlanetActFour.QUEST), golden_at])
	print("   Düşman %d kondu, %d mühür kırıldı, en düşük can %.0f, ölüm %d; «%s»" % [act.enemies.size(), act.enemies.filter(func(e: Variant) -> bool: return not is_instance_valid(e) or not e.alive).size(), lowest, deaths, said()])
	for enemy in get_nodes_in_group("dusman"):
		enemy.queue_free()
	await create_timer(1.2).timeout
	await shot("4-kapi")
	# Avlu: duvarların arasından, kule kapısına
	var hidden := 0
	player.go_to(tower.spot(Vector2(0, -21)))
	var walked := 0.0
	while QuestLog.active.is_open(PlanetActFour.DOOR_QUEST) and walked < 40.0:
		await physics_frame
		walked += 1.0 / 60.0
		hidden = maxi(hidden, tower.parts.filter(func(part: PlanetTower.Part) -> bool: return part.hidden).size())
		if walked > 9.0 and not shots.has("avlu"):
			shots["avlu"] = true
			await shot("5-avlu")
	print("3. Avluyu geçme %.0f sn, görev bitti mi %s, gizlenen parça en çok %d (TPS'te 0), altın %.2f (1)" % [walked, QuestLog.active.is_done(PlanetActFour.DOOR_QUEST), hidden, scene.light.golden])
	await create_timer(1.0).timeout
	print("   «%s»" % said())
	await shot("6-muhurler")
	# Duvarlar geçirmiyor mu: avludan her yöne yürü
	var out := []
	for i in 16:
		var way := Vector2.from_angle(TAU * i / 16)
		var at := 0.0
		while at < 60.0 and not scene.objects.blocked_far(tower.spot(way * at)):
			at += 0.5
		out.append(int(at))
	print("4. Avlunun ortasından 16 yönde duvara kadar (m; 60: açık, yalnızca dış kapı): %s" % [out])
	await create_timer(4.4).timeout
	print("   «%s»" % said())
	await create_timer(5.6).timeout
	print("   «%s»" % said())
	quit()


func nearest(reach: float) -> PlanetEnemy:
	var best: PlanetEnemy = null
	for enemy: PlanetEnemy in get_nodes_in_group("dusman"):
		var away := enemy.direction.distance_to(player.direction) * 1250.0
		if enemy.alive and away < reach:
			reach = away
			best = enemy
	return best


func said() -> String:
	return scene.hud.get_node("Konusma").text


func shot(title: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, title])
