# Act II boss'unun denemesi (planet_inquisition.gd, planet_inquisitor.gd). "olaylar": kapıdan çıkış, konuşma, güneş sütunları
# ve yargı ışını (duran hasar alır, kaçan almaz), ikinci evre ve rahipler, ölünce baştan, mührün kırılması ve gün batımı.
# "dovus": golemle ve üç iskeletle gerçek dövüş; oyuncu uyarıdan 0.4 sn sonra kaçar. Ek: izo (izometrik), golemsiz.
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_inquisitor_test.gd -- <klasör> <olaylar|dovus> [izo] [golemsiz]

extends SceneTree

var out_dir := ""
var scene: Node3D
var player: PlanetPlayer
var event: PlanetInquisition
var boss: PlanetInquisitor


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	GameCamera.third_person = "izo" not in args
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.start_act = 4
	root.add_child(scene)
	current_scene = scene
	await create_timer(0.4).timeout
	player = scene.player
	event = scene.get_node("Perde2").capital.inquisition
	boss = event.boss
	print("1. Boss gizli mi %s, düşmanların arasında mı %s, kapı ve durakları kapalı mı %s" % [not boss.visible, boss.is_in_group("dusman"),
		([PlanetInquisition.DOOR] + PlanetInquisition.WAY_OUT).map(func(at: Vector2) -> bool: return scene.objects.blocked_far(event.spot.call(at)))])
	await create_timer(PlanetInquisition.DOOR_WAIT + 0.6).timeout
	print("   Görev %s" % [QuestLog.active.lines().back()])
	await shot("1-kapi")
	player.go_to(event.spot.call(Vector2(-2.5, 3.5)))
	await create_timer(3.0).timeout
	await shot("2-cikis")
	var waited := 0.0
	while not paused and waited < 15.0:
		await create_timer(0.1).timeout
		waited += 0.1
	print("2. Konuşma açıldı mı %s (%.1f sn sonra), boss evine %.1f m, oyuncuya %.1f m" % [paused, waited, meters(boss.direction, boss.home_direction), meters(boss.direction, player.direction)])
	await create_timer(1.6).timeout
	await shot("3-konusma")
	scene.hud.advance_talk(true)
	while scene.hud.talk_open:
		scene.hud.advance_talk(true)
		await create_timer(0.1).timeout
	await create_timer(0.3).timeout
	print("   Dövüş başladı mı %s, can %.0f" % [boss.fighting, boss.health])
	if "dovus" in args:
		await fight("golemsiz" not in args)
	else:
		await events()
	quit()


func events() -> void:
	scene.has_golem = false
	player.max_health = 1000.0
	player.health = 1000.0
	# Sütunlar: dur; sonra yürü
	var lost := await cast("sutun", false)
	print("3. Sütunların içinde duran: %.0f gitti (3 x 13)" % lost)
	lost = await cast("sutun", true)
	print("   Yürüyen: %.0f gitti (0)" % lost)
	lost = await cast("isin", false)
	print("4. Işının önünde duran: %.0f gitti (18)" % lost)
	lost = await cast("isin", true)
	print("   Yana kaçan: %.0f gitti (0)" % lost)
	# İkinci evre
	boss.hit(player.global_position, boss.health * 0.55)
	await create_timer(1.3).timeout
	await shot("6-ikinci-evre")
	await create_timer(1.2).timeout
	print("5. İkinci evre: evre %d, rahip %d, kutsanmış mı %s" % [boss.phase, event.priests.size(), boss.is_blessed()])
	boss.hit(player.global_position, 9999.0)
	print("   Kutsanmışken öldürücü vuruş: can %.0f (1), ayakta %s" % [boss.health, boss.alive])
	await create_timer(1.4).timeout
	print("   1.4 sn sonra can %.0f / %.0f" % [boss.health, boss.style["health"]])
	lost = await cast("isin", false, "7-uc-isin")
	print("   Üç ışın, ortada duran: %.0f gitti (18)" % lost)
	# Ölünce baştan
	player.take_damage(99999.0)
	await create_timer(4.6).timeout
	print("6. Oyuncu öldü ve kalktı: yaşıyor %s, boss canı %.0f, evre %d, rahip %d, boss'a %.1f m" % [player.alive, boss.health, boss.phase, event.priests.size(), meters(boss.direction, player.direction)])
	# Mühür: rahipler gelmeden
	boss.phase = 1
	boss.end_ability()
	boss.hit(player.global_position, 9999.0)
	await create_timer(1.5).timeout
	await shot("8-muhur")
	print("7. Mühür kırıldı mı %s, görev bitti mi %s" % [not is_instance_valid(boss) or not boss.alive, QuestLog.active.is_done(PlanetInquisition.QUEST)])
	await create_timer(4.6).timeout
	print("   «%s», altın %.2f" % [scene.hud.get_node("Konusma").text, scene.light.golden])
	await create_timer(6.0).timeout
	print("   «%s», altın %.2f (0)" % [scene.hud.get_node("Konusma").text, scene.light.golden])
	await shot("9-gun-batimi")
	await create_timer(PlanetActThree.START_WAIT + 0.5).timeout
	print("8. Act III başladı mı: %s" % [QuestLog.active.lines().back()])


## Boss'a bu büyüyü yaptır; oyuncu durur ya da 0.4 sn sonra kaçar. Giden canı döndürür
func cast(what: String, dodge: bool, picture := "") -> float:
	boss.end_ability()
	boss.attack_time = -1.0
	boss.ability_left = 99.0
	var side: Vector3 = PlanetMove.tangent(boss.direction, event.spot.call(Vector2(3, 3)))
	player.path.clear()
	player.target = Vector3.ZERO
	player.attack_target = null
	player.place(scene.free_spot((boss.direction * 1250.0 + side * 6.0).normalized()))
	player.facing = PlanetMove.tangent(player.direction, boss.global_position)
	player.apply_transform()
	scene.camera.ahead = player.facing
	scene.camera.snap()
	boss.foe = player
	boss.angry_until = boss.now() + 5.0
	await create_timer(0.3).timeout
	var before := player.health
	boss.start_cast(what)
	var warned := PlanetInquisitor.RAISE_TIME if what == "sutun" else 0.0
	await create_timer(warned + 0.4).timeout
	if dodge:
		player.go_to((player.direction * 1250.0 + side.rotated(player.direction, PI / 2) * 9.0).normalized())
	await create_timer(0.8).timeout
	if not dodge:
		await shot(picture if picture else "4-%s-uyari" % what)
	var rest := 0.0
	while rest < 3.0 and (boss.cast != "" or not boss.pillars.is_empty()):
		await physics_frame
		rest += 1.0 / 60.0
		if not dodge and picture == "" and before != player.health and not has_meta(what):
			set_meta(what, true)
			await create_timer(0.08).timeout
			await shot("5-%s-isik" % what)
	boss.attack_time = -1.0
	return before - player.health


func fight(golem: bool) -> void:
	scene.has_golem = golem
	var time := 0.0
	var lowest := player.health
	var deaths := [0]
	player.died.connect(func() -> void: deaths[0] += 1)
	if golem:
		scene.spawn_golem(scene.free_spot((player.direction * 1250.0 + player.facing * 2.0).normalized()))
	for i in 3:
		scene.on_buried(boss) # yalnızca ceset için
		await process_frame
		scene.raise_skeleton(get_nodes_in_group("ceset").back())
	await create_timer(1.6).timeout
	var react := 0.0
	var next_shot := 6.0
	while boss.alive and time < 110.0 and deaths[0] == 0:
		await physics_frame
		time += 1.0 / 60.0
		lowest = minf(lowest, player.health)
		var danger := in_danger()
		react = react + 1.0 / 60.0 if danger != Vector3.ZERO else 0.0
		if react > 0.4 and not player.is_busy():
			player.attack_target = null
			player.go_to((player.direction * 1250.0 + danger * 3.5).normalized())
			react = 0.15 # 0.25 sn'de bir yeniden karar verir
		elif react == 0.0 and not player.is_busy() and not player.is_target_valid():
			var target: PlanetEnemy = boss
			if boss.is_blessed():
				target = boss.blesser
			var potion := near_potion()
			if potion and player.health < 75.0: # oyuncu gibi: iksire gider, ölen golemi yeniden çağırır
				player.go_to(potion.global_position)
				await create_timer(0.25).timeout
				time += 0.25
			elif golem and not is_instance_valid(scene.golem) and scene.golem_cooldown <= 0.0 and player.mana >= scene.GOLEM_MANA:
				scene.summon_golem()
			elif scene.nearest_corpse() and player.mana >= player.RAISE_MANA and scene.minions.size() < 3:
				scene.raise_dead()
			elif player.mana >= player.SPEAR_MANA + 5.0 and player.global_position.distance_to(target.global_position) > 2.5 and player.start_spear(target.global_position):
				pass
			else:
				player.attack_target = target
		elif player.attack_target == boss and boss.is_blessed():
			player.attack_target = boss.blesser
		if fmod(time, 8.0) < 1.0 / 60.0:
			print("   %3.0f sn: boss %.0f%s, can %.0f, golem %s, iskelet %d, rahipler %s" % [time, boss.health, " (kutsanmış)" if boss.is_blessed() else "", player.health, "%.0f" % scene.golem.health if is_instance_valid(scene.golem) else "yok", scene.minions.size(), event.priests.filter(func(p: Variant) -> bool: return is_instance_valid(p)).map(func(p: PlanetEnemy) -> int: return int(p.health))])
		if time > next_shot:
			next_shot += 9.0
			await shot("dovus-%02d" % int(time))
	print("   İksir verildi mi %s" % event.potion_given)
	print("Dövüş %.0f sn: boss kırıldı mı %s, oyuncunun en düşük canı %.0f, ölüm %d, golem ayakta %s" % [time, not is_instance_valid(boss) or not boss.alive, lowest, deaths[0], is_instance_valid(scene.golem)])


func near_potion() -> Node3D:
	for node: Node in scene.get_children():
		if node.scene_file_path == scene.POTION.resource_path and (node as Node3D).global_position.distance_to(player.global_position) < 15.0:
			return node
	return null


## Oyuncu bir uyarının içindeyse çıkılacak yön; değilse sıfır
func in_danger() -> Vector3:
	for pillar: Dictionary in boss.pillars:
		if meters(player.direction, pillar["at"]) < PlanetInquisitor.PILLAR_RADIUS + 0.3:
			var out := PlanetMove.tangent(player.direction, player.global_position - boss.global_position)
			return out.rotated(player.direction, 1.2)
	for beam: Dictionary in boss.beams:
		var to := player.global_position - boss.global_position
		var side: Vector3 = beam["way"].cross(boss.direction)
		if to.dot(beam["way"]) > 0.0 and to.dot(beam["way"]) < PlanetInquisitor.BEAM_LENGTH and absf(to.dot(side)) < PlanetInquisitor.BEAM_WIDTH / 2.0 + 0.3:
			return side * (1.0 if to.dot(side) >= 0.0 else -1.0)
	return Vector3.ZERO


func meters(a: Vector3, b: Vector3) -> float:
	return a.distance_to(b) * 1250.0


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
