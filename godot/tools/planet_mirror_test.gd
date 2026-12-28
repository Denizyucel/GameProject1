# Ayna Tayfı (planet_reflection.gd, planet_mirror.gd) ve Act IV'ün bağı (planet_tower.gd).
#   olaylar: yansımanın oyuncuyla birlikte yürümesi, konuşma, her büyü, ikinci evre, aynadan geçiş, ölünce dövüşün baştan
#            başlaması, dağılma, mahzenden çıkış, kulenin yükselmesi (~60 sn)
#   vurus:   yansımanın kılıcı: konuşmadan önce taklit, üçlü zincir, F ile karşılanması, sıçraması, senin vuruşunu karşılaması (~40 sn)
#   dovus:   basit bir oyuncu gibi dövüşür: vurur, mızrak çizgisi üstündeyken yana kaçar; süre ve en düşük can (~70 sn)
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_mirror_test.gd -- <klasör> <olaylar|vurus|dovus> [izo] [golemsiz] [resim]
# vurus ve dovus --headless --fixed-fps 60 ile de çalışır (resim eki olmadan); resim: vurus sırasında her 4 karede bir küçük resim yazar

extends SceneTree

var out_dir := ""
var scene: Node3D
var player: PlanetPlayer
var act: PlanetActThree
var flow: PlanetReflection
var boss: PlanetMirror


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	GameCamera.third_person = "izo" not in args
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.start_act = 7
	root.add_child(scene)
	current_scene = scene
	await create_timer(1.0).timeout
	player = scene.player
	act = scene.get_node("Perde3")
	flow = act.reflection
	boss = flow.boss
	if "golemsiz" in args:
		scene.has_golem = false
	else:
		scene.spawn_golem(scene.free_spot(player.direction))
	await wait_until(func() -> bool: return flow.running, 4.0)
	if "dovus" in args:
		await fight()
	elif "vurus" in args:
		await strikes("resim" in args)
	else:
		await events()
	quit()


func events() -> void:
	# 1. Yansıma: ortaya yürürken karşıdan aynı adımlarla
	print("1. İnişte görünüyor mu: saydamlık %.2f, görev %s" % [fade(), QuestLog.active.lines().back()])
	player.go_to(boss.hall)
	await wait_until(func() -> bool: return player.direction.distance_to(boss.hall) * 1250.0 < 6.0, 8.0)
	await shot("1-yansima")
	var apart := (player.direction + boss.direction).normalized().distance_to(boss.hall) * 1250.0
	print("   ortaya 6 m: saydamlık %.2f, aralarında %.1f m, orta nokta salonun ortasından %.2f m, animasyon %s" % [fade(), boss.global_position.distance_to(player.global_position), apart, boss.current])
	await wait_until(func() -> bool: return scene.hud.talk_open, 5.0)
	await create_timer(0.9).timeout
	await shot("2-konusma")
	var lines := await finish_talk()
	print("2. Konuşma %d söz; dövüş başladı mı %s, aralarında %.1f m, can %.0f" % [lines, boss.fighting, boss.global_position.distance_to(player.global_position), boss.health])
	player.max_health = 5000.0
	player.health = 5000.0
	var golem: Node3D = scene.golem
	if golem:
		golem.process_mode = Node.PROCESS_MODE_DISABLED
	# 2. Kılıç
	await wait_until(func() -> bool: return boss.attack_time > 0.25, 6.0)
	await shot("3-kilic")
	# 3. Mızrak: yerinde duran yer, yana kaçan kurtulur
	for dodge: bool in [false, true]:
		boss.spear_left = 0.0
		await wait_until(func() -> bool: return boss.cast == "mizrak" and boss.cast_time > boss.AIM_TRACK + 0.05, 6.0)
		var before := player.health
		if dodge:
			var side := boss.facing.cross(boss.direction)
			player.place((player.direction * 1250.0 + side * 1.6).normalized())
		else:
			await shot("4-nisan")
		await wait_until(func() -> bool: return boss.cast_done, 3.0)
		await create_timer(0.12).timeout
		if not dodge:
			await shot("5-mizrak")
		await create_timer(0.35).timeout
		print("3. Mızrak, %s: can %+.0f" % ["yana kaçtı" if dodge else "durdu", player.health - before])
	# 4. Oyuncu mızrak atınca karşılığı
	boss.spear_left = 9.0
	boss.since_answer = 9.0
	await wait_until(func() -> bool: return boss.cast == "" and boss.attack_time < 0, 4.0)
	player.mana = player.max_mana
	player.start_spear(boss.global_position)
	var asked := boss.spear_left
	await wait_until(func() -> bool: return boss.cast == "mizrak", 3.0)
	print("4. Oyuncunun mızrağına karşılık: nişan aldı mı %s (yoksa %.0f sn beklerdi)" % [boss.cast == "mizrak", asked])
	# 5. İkinci evre
	boss.hit(player.global_position, boss.health - float(boss.style["health"]) * 0.5 + 1.0)
	print("5. İkinci evre %d, büyü %s, «%s»" % [boss.phase, boss.cast, said()])
	await wait_until(func() -> bool: return not flow.minions.is_empty(), 3.0)
	await create_timer(0.8).timeout
	await shot("6-ordu")
	print("   yansıma %d, düşman %d" % [flow.minions.size(), get_nodes_in_group("dusman").size()])
	boss.thrown = 0
	boss.spear_left = 0.0
	await wait_until(func() -> bool: return boss.cast == "mizrak" and boss.cast_time > 0.5, 6.0)
	await shot("7-uclu")
	# 6. Aynadan geçiş
	await wait_until(func() -> bool: return boss.cast == "", 4.0)
	boss.thrown = 5
	boss.spear_left = 0.0
	await wait_until(func() -> bool: return boss.cast == "gecis", 5.0)
	var was := boss.global_position
	await wait_until(func() -> bool: return boss.cast != "gecis", 3.0)
	print("6. Aynadan geçti: %.1f m, oyuncuya %.1f m, salonun ortasına %.1f m, saydamlık %.2f" % [was.distance_to(boss.global_position), boss.global_position.distance_to(player.global_position), boss.direction.distance_to(boss.hall) * 1250.0, fade()])
	# 7. Ölüm: dövüş baştan
	player.take_damage(99999.0)
	await wait_until(func() -> bool: return player.alive, 6.0)
	await create_timer(0.3).timeout
	print("7. Ölüp kalktı: ortaya %.1f m, Ayna Tayfı'na %.1f m; canı %.0f, evre %d, yansıma %d, mahzende %s" % [player.direction.distance_to(boss.hall) * 1250.0, boss.global_position.distance_to(player.global_position), boss.health, boss.phase, get_nodes_in_group("dusman").size() - 1, act.inside])
	# 8. Çıkış kapalı
	player.max_health = 5000.0
	player.health = 5000.0
	player.place(act.vault.on_floor(Vector2(act.vault.details["exit"][0], act.vault.details["exit"][1])).normalized())
	await create_timer(0.4).timeout
	print("8. Dövüşte merdiven: çıktı mı %s" % act.moving)
	player.place(act.vault.spot_at(Vector2(0, 3)))
	# 9. Dağılma
	boss.hit(player.global_position, 99999.0)
	await create_timer(1.3).timeout
	await shot("8-dagilma")
	print("9. Yenildi: canlı %s, saydamlık %.2f, ceset %d" % [boss.alive, fade(), get_nodes_in_group("ceset").size()])
	await create_timer(4.0).timeout
	print("   «%s», tayf silindi mi %s" % [said(), not is_instance_valid(boss)])
	await shot("9-kitaplar")
	await wait_until(func() -> bool: return QuestLog.active.is_open(PlanetReflection.LEAVE_QUEST), 6.0)
	print("   görev %s" % [QuestLog.active.lines().back()])
	# 10. Çıkış ve kule
	if golem:
		golem.process_mode = Node.PROCESS_MODE_INHERIT
	player.place(act.vault.on_floor(Vector2(act.vault.details["exit"][0], act.vault.details["exit"][1])).normalized())
	await wait_until(func() -> bool: return act.tower != null, 4.0)
	await create_timer(1.6).timeout
	print("10. Dışarıda: içeride mi %s, sis %.2f, görev %s" % [act.inside, scene.light.mist, QuestLog.active.lines().back()])
	await create_timer(3.4).timeout
	await shot("10-kule-yukselir")
	await create_timer(6.2).timeout
	await shot("11-kule")
	await wait_until(func() -> bool: return scene.camera.current, 6.0)
	print("    oyuna döndü mü %s, yürüyebiliyor mu %s, «%s»" % [scene.camera.current, player.is_physics_processing(), said()])
	await create_timer(7.6).timeout
	await shot("12-sonra")
	print("    «%s»" % said())


## Yansımanın kılıcı
func strikes(pictures: bool) -> void:
	if pictures:
		film()
	player.go_to(boss.hall)
	await wait_until(func() -> bool: return player.direction.distance_to(boss.hall) * 1250.0 < 6.0, 8.0)
	player.walking = false
	player.path.clear()
	player.combat.strike(boss.global_position)
	var copied := []
	for i in 40:
		await physics_frame
		if boss.current not in copied:
			copied.append(boss.current)
	print("0. Taklit: oyuncu %s, yansıma %s" % [player.attack.get("name", "-"), copied])
	await wait_until(func() -> bool: return not player.combat.active(), 3.0)
	player.go_to(boss.hall)
	await wait_until(func() -> bool: return scene.hud.talk_open, 8.0)
	await finish_talk()
	player.max_health = 5000.0
	player.health = 5000.0
	boss.spear_left = 999.0
	boss.leap_left = 999.0
	boss.guard_left = 999.0
	# 1. Zincir, yerinde duran oyuncuya
	for part: String in ["duran", "yana kaçan"]:
		await wait_until(func() -> bool: return boss.attack_time < 0, 4.0)
		await wait_until(func() -> bool: return boss.attack_time >= 0, 8.0)
		var before := player.health
		var from := boss.global_position
		var glints := 0
		var seen := {}
		var names := []
		var time := 0.0
		var moved := false
		while boss.attack_time >= 0 and time < 5.0:
			await physics_frame
			time += 1.0 / 60.0
			if boss.attack_time >= 0 and (names.is_empty() or names[-1] != boss.move_now["name"]):
				names.append(boss.move_now["name"])
			for one in boss.get_parent().get_children():
				if one is PlanetGlint and one.enemy == boss and not seen.has(one.get_instance_id()):
					seen[one.get_instance_id()] = true
					glints += 1
			if part == "yana kaçan" and not moved and boss.link == 2:
				moved = true
				var side := boss.facing.cross(boss.direction)
				player.go_to((player.direction * 1250.0 + side * 3.0).normalized())
		print("1. Zincir, %s: %s, %.1f sn, parıltı %d, yürüdüğü %.1f m, can %+.0f" % [part, names, time, glints, from.distance_to(boss.global_position), player.health - before])
	# 2. F ile karşılama
	player.stop_here() if player.has_method("stop_here") else player.path.clear()
	await wait_until(func() -> bool: return boss.attack_time < 0, 4.0)
	await wait_until(func() -> bool: return boss.attack_time >= 0 and float(boss.move_now["hit"]) - boss.move_time < 0.22, 8.0)
	var was := player.health
	var pressed := player.combat.start_parry()
	await create_timer(0.5).timeout
	print("2. F: basıldı %s, can %+.0f, yansıma açık %.1f sn, vuruşu sürüyor mu %s, karşılık hakkı %s" % [pressed, player.health - was, boss.stun_time, boss.attack_time >= 0, player.combat.riposte_left > 0 or player.combat.active()])
	player.attack_target = null
	await wait_until(func() -> bool: return boss.stun_time <= 0, 3.0)
	# 3. Sıçrama
	for dodge: bool in [false, true]:
		await wait_until(func() -> bool: return boss.cast == "" and boss.attack_time < 0 and not player.is_busy(), 5.0)
		player.attack_target = null
		var away := PlanetMove.tangent(boss.direction, player.global_position - boss.global_position)
		var toward_hall := PlanetMove.tangent(boss.direction, boss.hall * 1250.0 - boss.global_position)
		player.place((boss.direction * 1250.0 + (toward_hall if boss.direction.distance_to(boss.hall) * 1250.0 > 3.0 else away) * 4.6).normalized())
		boss.cooldown = 3.0
		boss.leap_left = 0.0
		await wait_until(func() -> bool: return boss.cast == "sicrama", 3.0)
		was = player.health
		var start := boss.global_position
		var high := 0.0
		if dodge:
			await create_timer(0.3).timeout
			player.go_to((player.direction * 1250.0 + boss.facing.cross(boss.direction) * 5.0).normalized())
		while boss.cast == "sicrama":
			await physics_frame
			var hips := boss.skeleton.global_transform * boss.skeleton.get_bone_global_pose(boss.skeleton.find_bone("mixamorig_Hips")).origin
			high = maxf(high, hips.length() - boss.global_position.length())
		print("3. Sıçrama, %s: %.1f m, kalça en çok %.1f m, can %+.0f, daire silindi mi %s" % ["kaçtı" if dodge else "durdu", start.distance_to(boss.global_position), high, player.health - was, boss.circle == null])
		boss.leap_left = 999.0
	# 4. Oyuncunun vuruşunu karşılama
	for heavy: bool in [false, true]:
		await wait_until(func() -> bool: return boss.cast == "" and boss.attack_time < 0 and not player.is_busy(), 5.0)
		player.attack_target = null
		player.path.clear()
		player.place((boss.direction * 1250.0 + PlanetMove.tangent(boss.direction, player.global_position - boss.global_position) * 1.6).normalized())
		boss.cooldown = 5.0
		boss.guard_left = 0.0
		player.combat.link = 2 if heavy else 0
		player.combat.linked_until = player.combat.clock + 1.0
		var full := boss.health
		player.combat.strike(boss.global_position, boss)
		var title: String = player.attack["name"]
		await wait_until(func() -> bool: return player.combat.landed, 2.0)
		var guard := boss.cast
		await create_timer(0.35).timeout
		print("4. Oyuncunun «%s»: yansımanın kılıcı %s, canı %+.0f, ardından %s, zincir başa döndü mü %s, «%s»" % [title, guard if guard else "inik", boss.health - full, boss.move_now.get("name", "-"), player.combat.link == 0, said()])
		boss.guard_left = 999.0
	print("Bitti")


func film() -> void:
	var count := 0
	while true:
		await physics_frame
		count += 1
		if count % 4 == 0:
			await RenderingServer.frame_post_draw
			var picture := root.get_texture().get_image()
			picture.resize(480, 270, Image.INTERPOLATE_BILINEAR)
			picture.save_jpg("%s/f%04d-%s.jpg" % [out_dir, count / 4, boss.current.trim_prefix("hareket/") if is_instance_valid(boss) else "yok"], 0.85)


func fight() -> void:
	player.go_to(boss.hall)
	await wait_until(func() -> bool: return scene.hud.talk_open, 12.0)
	await finish_talk()
	var time := 0.0
	var lowest := player.health
	var golem_lowest := 1000.0
	var deaths := 0
	var second := 0.0
	var next_spear := 3.0
	var hurts := {} # hasar → kaç kez (kılıç, mızrak, yansıma ayrı sayılar)
	var was := player.health
	while boss_alive() and time < 65.0:
		await physics_frame
		time += 1.0 / 60.0
		lowest = minf(lowest, player.health)
		if player.health < was - 1.0:
			hurts[roundi(was - player.health)] = int(hurts.get(roundi(was - player.health), 0)) + 1
		was = player.health
		if is_instance_valid(scene.golem):
			golem_lowest = minf(golem_lowest, scene.golem.health)
		if boss.phase == 1 and second == 0.0:
			second = time
		if not player.alive:
			deaths += 1
			print("   öldü: %.0f sn, tayfın canı %.0f" % [time, boss.health])
			await wait_until(func() -> bool: return player.alive, 6.0)
			continue
		if player.is_busy():
			continue
		if boss.cast == "mizrak" and not boss.cast_done and boss.cast_time > boss.AIM_TRACK + 0.1: # insan gibi 0.1 sn geç
			var away := player.global_position - boss.global_position
			var side := boss.facing.cross(boss.direction)
			if absf(away.dot(side)) < 0.95:
				player.attack_target = null
				player.go_to((player.direction * 1250.0 + side * (2.2 if away.dot(side) >= 0.0 else -2.2)).normalized())
			continue
		var potion: Node3D = potion_near(9.0) if player.health < 65.0 else null
		if potion:
			player.attack_target = null
			player.go_to(potion.global_position.normalized())
			continue
		if time > next_spear and boss.global_position.distance_to(player.global_position) > 3.0:
			next_spear = time + 4.0
			player.start_spear(boss.global_position)
			continue
		if not player.is_target_valid():
			var best: Node3D = boss
			for one: Node3D in get_nodes_in_group("dusman"):
				if one.global_position.distance_to(player.global_position) < 2.5:
					best = one
			player.attack_target = best
	print("Dövüş: %.0f sn (ikinci evre %.0f), en düşük can %.0f, ölüm %d, golemin en düşüğü %s, yenildi mi %s, aldığı vuruşlar %s" % [time, second, lowest, deaths, "%.0f" % golem_lowest if scene.has_golem else "-", not boss_alive(), hurts])


func potion_near(reach: float) -> Node3D:
	for child in scene.get_children():
		if child.scene_file_path == "res://items/health_potion.tscn" and child.global_position.distance_to(player.global_position) < reach:
			return child
	return null


func boss_alive() -> bool:
	return is_instance_valid(boss) and boss.alive


func fade() -> float:
	return boss.meshes[0].get_instance_shader_parameter("fade")


func finish_talk() -> int:
	var lines := 0
	while scene.hud.talk_open:
		scene.hud.advance_talk()
		scene.hud.advance_talk()
		lines += 1
		await process_frame
	await wait_until(func() -> bool: return boss.fighting, 2.0)
	return lines


func wait_until(done: Callable, limit: float) -> void:
	var from := Engine.get_physics_frames()
	while not done.call() and Engine.get_physics_frames() - from < limit * 60.0:
		await physics_frame


func said() -> String:
	return scene.hud.get_node("Konusma").text


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
