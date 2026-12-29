# Büyük Savaş (planet_battle.gd, planet_army.gd): Altın Kule'nin avlusu.
#   olaylar: ordunun gelişi, kemiklerin kalkışı, kapıdaki mühürler, kalabalıktan gerçeğe dönüş, dış kapının perdesi, ölüp
#            kalkma, son mühürden sonra kapının açılması ve kalabalığın çözülmesi (~55 sn)
#   dovus:   basit bir oyuncu gibi dövüşür (kılıç, mızrak, 1 tuşu; önce Kutsayan): süre ve en düşük can (iki kat hızlı)
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_battle_test.gd -- <klasör> <olaylar|dovus> [izo] [golemsiz]

extends SceneTree

const LIMIT := 260.0 # oyun saatiyle (sn)

var out_dir := ""
var scene: Node3D
var player: PlanetPlayer
var battle: PlanetBattle


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	GameCamera.third_person = "izo" not in args
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.start_act = 9
	root.add_child(scene)
	current_scene = scene
	await process_frame
	player = scene.player
	battle = scene.get_node("Perde4").battle
	scene.has_golem = "golemsiz" not in args
	if args[1] == "olaylar":
		await events()
	else:
		await fight()
	quit()


func events() -> void:
	await create_timer(3.4).timeout
	print("1. Ordu: ayakta %d ölümsüz, «%s»" % [battle.army.standing(true), said()])
	await shot("1-ordu")
	while not battle.running:
		await process_frame
	print("2. Kemikler: %d kalabalıkta, %d yanında, «%s»" % [battle.army.standing(false), battle.allies.size(), said()])
	await shot("2-kemikler")
	while battle.keeper == null:
		await process_frame
	await create_timer(1.0).timeout
	print("3. Bekçi: %s, can %.0f, zincir %s, görev %s" % [battle.keeper.style["name"], battle.keeper.health, battle.chain != null, scene.quests.lines().back()])
	# Dış kapı kapalı mı; kalabalık yaklaşınca gerçek oluyor mu
	print("   Dış kapı: eşik kapalı mı %s" % scene.objects.blocked_far(battle.tower.gate()))
	await create_timer(5.0).timeout
	var before := battle.army.standing(true)
	player.health = 1e6
	var spot := battle.army.spots[0]
	for one in battle.army.golds:
		if one.state == "dovus":
			spot = one.at
			break
	player.place(scene.free_spot(battle.tower.spot(spot * 0.8)))
	player.spawn_direction = battle.tower.spot(Vector2(0, -18.5)) # place doğuş yerini de değiştirir
	player.facing = PlanetMove.tangent(player.direction, battle.tower.on_floor(spot) - player.global_position)
	scene.camera.face_now(player.facing)
	await shot("3-kalabalik")
	await create_timer(1.6).timeout
	print("4. Kalabalığa girince: %d gerçek düşman, kalabalık %d → %d" % [battle.recruits.size(), before, battle.army.standing(true)])
	await shot("4-gercek")
	# Ölüp kalkma
	player.health = 1.0
	player.take_damage(5.0)
	await create_timer(4.6).timeout
	print("5. Ölüp kalktı: %s, kapıya %.1f m, savaş sürüyor mu %s" % [player.alive, battle.local(player.direction).distance_to(Vector2(0, -26)), battle.running])
	for i in PlanetBattle.WAVES.size():
		while battle.wave < i or not is_instance_valid(battle.keeper) or not battle.keeper.alive:
			await process_frame
		await create_timer(0.8).timeout
		player.health = 1e6
		if i == 1:
			print("   Bekçi kutsanmış mı %s (Kutsayan 5 m arkasında)" % battle.keeper.is_blessed())
		for enemy in get_nodes_in_group("dusman"):
			if enemy is PlanetBlesser:
				enemy.hit(player.global_position, 999.0)
		await process_frame
		battle.keeper.hit(player.global_position, 9999.0)
		await create_timer(0.25).timeout
		print("6. Mühür %d: kapıda görünen %d, görev %s" % [i + 1, battle.tower.seals.filter(func(s: Node3D) -> bool: return s.visible).size(), scene.quests.lines().back()])
		if i == 0:
			await shot("5-muhur")
	await create_timer(1.6).timeout
	await shot("6-cozulme")
	await create_timer(4.4).timeout
	print("7. Kapı: kanatlar %.0f° / %.0f°, ayakta ölümsüz %d, gerçek %d, kemik %d, dış kapı açık mı %s" % [rad_to_deg(battle.tower.doors[0].rotation.y), rad_to_deg(battle.tower.doors[1].rotation.y),
		battle.army.standing(true), get_nodes_in_group("dusman").filter(func(e: Node) -> bool: return e.alive).size(), battle.army.standing(false), not scene.objects.blocked_far(battle.tower.gate())])
	await shot("7-kapi")
	await create_timer(4.0).timeout
	await shot("8-sonra")
	print("   «%s»; görev %s" % [said(), scene.quests.lines().back()])
	player.go_to(battle.tower.spot(Vector2(0, -23)))
	await create_timer(5.0).timeout
	print("8. Kapıdan kuleye girdi mi %s" % scene.get_node("Perde4").ascent.inside)


func fight() -> void:
	while not battle.running:
		await process_frame
	Engine.time_scale = 2.0
	Engine.max_physics_steps_per_frame = 16
	var from := Engine.get_physics_frames()
	var time := 0.0
	var next := 0.0
	var lowest := 100.0
	var deaths := [0]
	var seals := []
	var most := 0
	player.died.connect(func() -> void: deaths[0] += 1)
	if scene.has_golem:
		scene.spawn_golem(scene.free_spot(player.direction))
	while not battle.won and time < LIMIT:
		await physics_frame
		time = (Engine.get_physics_frames() - from) / 60.0
		lowest = minf(lowest, player.health)
		most = maxi(most, get_nodes_in_group("dusman").size())
		if seals.size() < battle.broken:
			seals.append(roundi(time))
		if time < next or not player.alive or player.is_busy():
			continue
		next = time + 0.3
		var goal := pick()
		if scene.nearest_corpse() and player.mana >= 60.0 and scene.minions.size() < 5:
			scene.raise_dead()
		elif goal and player.mana > 45.0 and player.global_position.distance_to(goal.global_position) < 9.0:
			player.start_spear(goal.global_position)
		elif goal:
			player.attack_target = goal
		elif is_instance_valid(battle.keeper):
			player.go_to(battle.keeper.direction)
	Engine.time_scale = 1.0
	print("Dövüş %.0f sn (mühürler %s), en düşük can %.0f, ölüm %d, golem ayakta %s, aynı anda en çok %d düşman, kazandı mı %s" % [time, seals, lowest, deaths[0], is_instance_valid(scene.golem), most, battle.won])


## Önce yakındaki, sonra bekçiyi kutsayan, sonra bekçi
func pick() -> PlanetEnemy:
	var best: PlanetEnemy = null
	var nearest := 3.0
	for enemy: PlanetEnemy in get_nodes_in_group("dusman"):
		var away := enemy.global_position.distance_to(player.global_position)
		if enemy.alive and not enemy.is_blessed() and away < nearest:
			nearest = away
			best = enemy
	if best:
		return best
	if is_instance_valid(battle.keeper) and battle.keeper.alive:
		return battle.keeper.blesser if battle.keeper.is_blessed() else battle.keeper
	return null


func said() -> String:
	return scene.hud.get_node("Konusma").text


func shot(title: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, title])
