# Act I'in boss'unu (planet_captain.gd) baştan sona dener: fenere yaklaşınca konuşma, dövüşün başlaması, yer sarsması
# (içinde kalan hasar alır, kaçan almaz), ikinci evre ve muhafızlar, oyuncu ölünce baştan, mührün kırılması ve görev;
# sonra iskeletli gerçek bir dövüş ne kadar sürüyor.
# İki kısım (yan yana çalıştırılabilir, ~20 ve ~50 sn): olaylar = 1-5, dovus = 1 ve 6-7.
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_captain_test.gd -- <klasör> <olaylar|dovus> [golem]

extends SceneTree

var out_dir: String
var scene: Node3D
var player: PlanetPlayer
var captain: PlanetCaptain


func _initialize() -> void:
	out_dir = OS.get_cmdline_user_args()[0]
	GameCamera.third_person = OS.get_cmdline_user_args()[1] == "olaylar" # dövüş izometrikte
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await frames(5)
	player = scene.get_node("Oyuncu")
	var story: PlanetStory = scene.get_node("Hikaye")
	var hud: CanvasLayer = scene.get_node("HUD")
	var radius: float = player.planet.radius
	story.waiting.clear() # yoldaki gruplar karışmasın
	for enemy in get_nodes_in_group("dusman"):
		enemy.free()
	story.stop = 2
	for i in 2:
		QuestLog.active.start("act1-%d" % i, PlanetStory.STOPS[i][1])
		QuestLog.active.finish("act1-%d" % i)

	# 1) Fenere yaklaş: Yüzbaşı konur, 9 m kala konuşurlar
	go(story.places["Son Işık Feneri"], 36.0)
	await create_timer(0.8).timeout
	captain = story.captain
	print("1. Yüzbaşı kondu mu %s, fenerin ortasına %.1f m, boş yerde mi %s" % [captain != null, captain.direction.distance_to(story.places["Son Işık Feneri"]) * radius, PlanetMove.open_at(player.planet, scene.objects, scene.decor, captain.direction)])
	captain.hit(player.global_position, 50.0)
	print("   konuşmadan önce vuruldu: can %.0f (300 kalmalı)" % captain.health)
	go(captain.direction, 7.0)
	await create_timer(1.3).timeout
	if OS.get_cmdline_user_args()[1] == "olaylar": # yakından bir portre
		var chest: Vector3 = captain.global_position + captain.direction * 2.0
		var eye := Camera3D.new()
		root.add_child(eye)
		eye.fov = 40.0
		eye.look_at_from_position(chest + captain.facing * 2.6 + captain.direction * 0.1, chest, captain.direction)
		eye.make_current()
		hud.visible = false
		await frames(4)
		await shot("0-portre")
		hud.visible = true
		eye.queue_free()
		scene.camera.make_current()
	print("   konuşma açık mı %s, oyun durdu mu %s" % [hud.talk_open, paused])
	await create_timer(1.6).timeout
	await shot("1-konusma")
	hud.advance_talk(true)
	await create_timer(0.5).timeout
	print("   kapandı: dövüş başladı mı %s, oyun durdu mu %s" % [captain.fighting, paused])

	if OS.get_cmdline_user_args()[1] == "olaylar":
		await events()
	else:
		await fight()
	quit()


func events() -> void:
	var radius: float = player.planet.radius
	# 2) Yer sarsması: içinde dur
	captain.slam_left = 0.0
	await wait_slam()
	var before := player.health
	await create_timer(1.0).timeout
	await shot("2-daire")
	await create_timer(0.75).timeout
	print("2. Dairenin içinde duran: can %.0f → %.0f (22 gitmeli)" % [before, player.health])

	# 3) Yer sarsması: tepki süresi 0.4 sn, sonra yana koş (gerçek yürüme)
	player.heal(100.0)
	await wait_slam(true)
	before = player.health
	await create_timer(0.4).timeout
	var away := PlanetMove.tangent(player.direction, player.global_position - captain.global_position)
	player.go_to((player.direction * radius + away * 7.0).normalized() * radius)
	await create_timer(1.4).timeout
	print("3. Kaçan: can %.0f → %.0f (yer sarsması değmemeli), daire ortasına %.1f m" % [before, player.health, player.direction.distance_to(captain.slam_at) * radius])

	# 4) İkinci evre
	player.heal(100.0)
	var count := get_nodes_in_group("dusman").size()
	captain.hit(player.global_position, captain.health * 0.55)
	await create_timer(0.9).timeout
	print("4. İkinci evre: evre %d, muhafız %d (2 olmalı), kovalama %s" % [captain.phase, get_nodes_in_group("dusman").size() - count, captain.style["chase"]])
	await shot("3-ikinci-evre")

	# 5) Oyuncu ölür: 4 sn sonra kalkar, Yüzbaşı'nın canı dolar
	player.take_damage(999.0)
	await create_timer(4.6).timeout
	print("5. Oyuncu öldü ve kalktı: yaşıyor %s, Yüzbaşı canı %.0f (300), evre %d (0), hâlâ dövüşte %s, muhafız %d (0)" % [player.alive, captain.health, captain.phase, captain.fighting, get_nodes_in_group("dusman").size() - 1])
	if OS.get_cmdline_user_args()[1] == "olaylar":
		# 5b) Golem dövüşün ortasında kazanıldı: canının oranı korunur; oyuncu ölünce 450'den baştan; hedefi golem, sarsma oyuncuda
		captain.health = 150.0
		scene.has_golem = true
		await create_timer(0.5).timeout
		print("5b. Yarı canken golem kazanıldı: can %.0f / %.0f (225 / 450)" % [captain.health, captain.style["health"]])
		captain.on_player_respawned()
		print("   Dövüş baştan: can %.0f / %.0f (450 / 450)" % [captain.health, captain.style["health"]])
		go(captain.direction, 4.0)
		scene.spawn_golem(scene.free_spot((captain.global_position + captain.facing * 3.0).normalized()))
		captain.slam_left = 99.0
		while not scene.golem.alive:
			await physics_frame
		var risen := Time.get_ticks_msec()
		while captain.foe != scene.golem and Time.get_ticks_msec() - risen < 5000:
			await physics_frame
		print("   Golem kalktıktan %.1f sn sonra hedefi oldu mu %s" % [(Time.get_ticks_msec() - risen) / 1000.0, captain.foe == scene.golem])
		captain.slam_left = 0.0
		while captain.slam_time < 0:
			await physics_frame
		print("   Hedefi golem mi %s, sarsma dairesi oyuncuya %.1f m, goleme %.1f m" % [captain.foe == scene.golem, player.direction.distance_to(captain.slam_at) * radius, scene.golem.direction.distance_to(captain.slam_at) * radius])


func fight() -> void:
	var radius: float = player.planet.radius
	# 6) Gerçek dövüş: 3 iskelet + oyuncunun kılıcı; daire belirince 0.4 sn sonra kaçar, sonra geri döner; yakında
	# ceset varsa iskelet kaldırır. uzaktayken mızrak atar. İksir yok.
	go(captain.direction, 6.0)
	await frames(3)
	for i in 3:
		scene.on_buried(captain) # yalnızca ceset için: adı olandan iksir düşmez
		await frames(2)
		scene.raise_skeleton(get_nodes_in_group("ceset").back())
	if OS.get_cmdline_user_args().has("golem"):
		scene.has_golem = true
		scene.spawn_golem(scene.free_spot((player.global_position + player.facing.rotated(player.direction, 1.5) * 2.5).normalized()))
	await create_timer(1.7).timeout
	var started := Time.get_ticks_msec()
	var lowest := player.health
	var slams := 0
	var next_note := started + 5000
	var notes := ""
	while captain.alive and player.alive and Time.get_ticks_msec() - started < 60000:
		if captain.slam_time >= 0 and captain.circle:
			slams += 1
			await create_timer(0.4).timeout
			if player.direction.distance_to(captain.slam_at) * radius < 3.4:
				var away := PlanetMove.tangent(player.direction, player.global_position - captain.global_position)
				player.attack_target = null
				player.go_to((player.direction * radius + away * 5.0).normalized() * radius)
			while captain.alive and captain.circle:
				await physics_frame
		elif player.mana >= player.SPEAR_MANA + 5.0 and not player.is_busy() and player.global_position.distance_to(captain.global_position) > 2.5 \
				and player.start_spear(captain.global_position):
			pass # uzaktayken (kaçtıktan sonra) kemik mızrağı
		elif scene.nearest_corpse() and player.mana >= player.RAISE_MANA and not player.is_busy():
			scene.raise_dead()
		elif not player.is_target_valid() and not player.is_busy():
			var target: Node3D = captain
			for enemy in get_nodes_in_group("dusman"):
				if enemy != captain and enemy.global_position.distance_to(player.global_position) < 3.0:
					target = enemy
			player.attack_target = target
		lowest = minf(lowest, player.health)
		await physics_frame
		if Time.get_ticks_msec() > next_note:
			next_note += 5000
			notes += " %d/%d/%d" % [captain.health, player.health, scene.minions.size()]
	print("   5 sn'de bir Yüzbaşı / oyuncu / iskelet:" + notes)
	print("   Golem: %s" % ("yok" if scene.golem == null else "canı %.0f" % scene.golem.health))
	print("6. Gerçek dövüş: %.0f sn, Yüzbaşı öldü mü %s (can %.0f), oyuncu yaşıyor %s, en düşük can %.0f, yer sarsması %d, kalan iskelet %d" % [
		(Time.get_ticks_msec() - started) / 1000.0, not captain.alive, captain.health, player.alive, lowest, slams, scene.minions.size()])
	if captain.alive:
		captain.hit(player.global_position, 999.0)
	await create_timer(1.2).timeout
	await shot("4-muhur")
	await create_timer(3.4).timeout
	await shot("5-son-soz")
	print("7. Mühür kırıldı: görev bitti mi %s, ceset %d" % [QuestLog.active.is_done("yuzbasi"), get_nodes_in_group("ceset").size()])


## Oyuncuyu at noktasının kameradan yana, distance m uzağına koy
func go(at: Vector3, distance: float) -> void:
	var toward := PlanetMove.tangent(at, player.direction - at)
	player.place(scene.free_spot((at * player.planet.radius + toward * distance).normalized()))
	player.facing = PlanetMove.tangent(player.direction, at - player.direction)
	player.apply_transform()
	scene.camera.snap()


func wait_slam(force := false) -> void:
	for i in 600:
		if captain.slam_time >= 0 and captain.circle and captain.slam_time < 0.1:
			return
		if force and captain.slam_time < 0:
			captain.slam_left = 0.0
		await physics_frame
	print("   YER SARSMASI BAŞLAMADI")


func frames(count: int) -> void:
	for i in count:
		await process_frame


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
