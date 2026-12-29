# Işık Tiranı denemesi (planet_summit.gd, planet_tyrant.gd). "olaylar": zirveye varış, konuşma, atılım ve ışık kafesi (duran
# hasar alır, kaçan almaz), kalkan ve kandiller, bitkin düşmesi, ölünce baştan, mührün çatlaması. "dovus": gerçek dövüş; oyuncu
# uyarıdan 0.4 sn sonra kaçar. "varis": tırmanışın sonundan zirveye geçiş, iskeletler aşağıda. Ek: izo (izometrik).
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_tyrant_test.gd -- <klasör> <olaylar|dovus|varis> [izo]

extends SceneTree

const R := 1250.0

var out_dir := ""
var scene: Node3D
var player: PlanetPlayer
var event: PlanetSummit
var boss: PlanetTyrant


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	GameCamera.third_person = "izo" not in args
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.start_act = 10 if "varis" in args else 11
	root.add_child(scene)
	current_scene = scene
	await create_timer(0.5).timeout
	player = scene.player
	event = scene.get_node("Perde4").summit
	if "varis" in args:
		await arrive()
		quit()
		return
	boss = event.boss
	print("1. Zirvede mi %s, ortaya %.1f m (13.2), görev %s, golem hakkı %s ama yalnız %s" % [event.here, event.roof.distance(player.direction), QuestLog.active.lines().back(), scene.has_golem, scene.alone])
	await shot("1-varis")
	# Kenar tutuyor mu: dışarı doğru 3 m
	for i in 30:
		var step := PlanetMove.step(scene.planet, scene.objects, scene.decor, player.direction, PlanetMove.tangent(player.direction, event.roof.z), 0.1)
		player.direction = step[0]
	print("   Kenara 3 m: yarıçap %.1f (en çok %.1f)" % [event.roof.distance(player.direction), event.roof.walk.y])
	player.go_to(boss.direction)
	var waited := 0.0
	while not paused and waited < 12.0:
		await create_timer(0.1).timeout
		waited += 0.1
	await create_timer(1.0).timeout
	print("2. Konuşma açıldı mı %s (%.1f sn sonra), aralarında %.1f m" % [paused, waited, player.global_position.distance_to(boss.global_position)])
	await shot("2-konusma")
	scene.hud.advance_talk(true)
	while scene.hud.talk_open:
		await create_timer(0.1).timeout
	await create_timer(0.3).timeout
	print("   Dövüş başladı mı %s, can %.0f" % [boss.fighting, boss.health])
	if "dovus" in args:
		await fight()
	else:
		await events()
	quit()


func arrive() -> void:
	var climb: PlanetClimb = event.ascent
	player.go_to(climb.tower.spot(Vector2(0, -23)))
	var waited := 0.0
	while not climb.inside and waited < 10.0:
		await create_timer(0.1).timeout
		waited += 0.1
	await create_timer(1.5).timeout
	var spiral := climb.spiral
	print("1. Kulenin içinde mi %s; tepeye konuyor" % climb.inside)
	spiral.along = 29.0 * spiral.step
	player.place(spiral.spot(11.6, spiral.along))
	player.go_to(climb.target.global_position.normalized())
	waited = 0.0
	while not event.here and waited < 14.0:
		await create_timer(0.1).timeout
		waited += 0.1
	await create_timer(1.6).timeout
	print("2. %.1f sn sonra zirvede mi %s, ortaya %.1f m, zeminden %.1f m yukarıda, kontrol açık mı %s, tırmanışın içinde mi %s, görünür mü %s" % [waited, event.here, event.roof.distance(player.direction), event.place.origin.length() - event.tower.on_floor(Vector2.ZERO).length(), player.is_physics_processing(), climb.inside, climb.visible])
	await shot("varis")
	player.go_to(event.boss.direction)
	waited = 0.0
	while not paused and waited < 12.0:
		await create_timer(0.1).timeout
		waited += 0.1
	print("3. Konuşma %s, görevler %s, iskelet %d" % [paused, QuestLog.active.lines(), get_nodes_in_group("iskelet").size()])


func events() -> void:
	player.max_health = 1000.0
	player.health = 1000.0
	print("3. Atılım, duran: %.0f gitti (15), kaçan: %.0f (0)" % [await cast("atilim", false, "3-atilim"), await cast("atilim", true)])
	print("4. Işık kafesi, duran: %.0f gitti (13), adım atan: %.0f (0)" % [await cast("kafes", false, "4-kafes"), await cast("kafes", true)])
	# Kalkan
	boss.end_ability()
	boss.hit(player.global_position, 200.0)
	print("5. 200 vurunca can %.0f (%.0f'de durur), kalkan %s, kademe %d" % [boss.health, 300 * 0.667, boss.shield_up, boss.stage])
	player.place(event.roof.way(Vector2(0, 8)))
	player.go_to(event.roof.way(Vector2(0.5, 8)))
	await create_timer(1.6).timeout
	var before := boss.health
	boss.hit(player.global_position, 50.0)
	await create_timer(0.1).timeout
	print("   Kalkandayken 50 vurunca giden: %.0f (0), kandil %d, ışın %d, yükseklik %.1f m" % [before - boss.health, boss.lanterns.size(), boss.rays.size(), boss.model.position.y])
	await shot("5-kalkan")
	await create_timer(2.6).timeout
	await shot("6-isinlar")
	# Işının içinde dur
	var angle := boss.ray_angle + 0.05
	player.place(event.roof.way(Vector2(sin(angle), cos(angle)) * 8.0))
	before = player.health
	await create_timer(0.5).timeout
	print("   Işının içinde duran: %.0f gitti (6)" % [before - player.health])
	for lantern: PlanetLantern in boss.lanterns.duplicate():
		player.place((lantern.direction * R + PlanetMove.tangent(lantern.direction, boss.global_position) * 1.3).normalized())
		player.facing = PlanetMove.tangent(player.direction, lantern.global_position)
		scene.camera.ahead = player.facing
		scene.camera.snap()
		await create_timer(0.15).timeout
		lantern.hit(player.global_position, 5.0)
		if lantern == boss.lanterns[1]:
			await shot("7-kandil")
		lantern.hit(player.global_position, 15.0)
		await create_timer(0.35).timeout
	print("6. Kandiller kırıldı: kalkan %s, durumu «%s», ışın %d, «%s»" % [boss.shield_up, boss.cast, boss.rays.size(), scene.hud.get_node("Konusma").text])
	near_boss(3.4)
	await create_timer(1.2).timeout
	await shot("8-bitkin")
	before = boss.health
	boss.hit(player.global_position, 10.0)
	print("   Bitkinken 10 vurunca giden: %.0f (10)" % [before - boss.health])
	# Ölünce baştan
	player.take_damage(99999.0)
	await create_timer(4.6).timeout
	print("7. Oyuncu öldü ve kalktı: yaşıyor %s, boss canı %.0f (300), kademe %d (0), kandil %d (0), ortaya %.1f m" % [player.alive, boss.health, boss.stage, get_nodes_in_group("dusman").filter(func(n: Node) -> bool: return n is PlanetLantern).size(), event.roof.distance(player.direction)])
	# Mühür
	boss.stage = 2
	boss.end_ability()
	near_boss(3.6)
	boss.hit(player.global_position, 9999.0)
	await create_timer(2.6).timeout
	await shot("9-muhur")
	print("8. Mühür çatladı mı %s, görev bitti mi %s, hâlâ orada mı %s, düşman sayılıyor mu %s" % [not boss.alive, QuestLog.active.is_done(PlanetSummit.QUEST), is_instance_valid(boss), boss.is_in_group("dusman")])
	await create_timer(5.4).timeout
	print("   «%s», ışığın gücü %.2f" % [scene.hud.get_node("Konusma").text, event.power])
	await shot("10-son")


func near_boss(gap: float) -> void:
	player.place((boss.direction * R + boss.facing * gap).normalized())
	player.path.clear()
	player.target = Vector3.ZERO
	player.facing = PlanetMove.tangent(player.direction, boss.global_position)
	player.apply_transform()
	scene.camera.ahead = player.facing
	scene.camera.snap()


## Boss'a bu büyüyü yaptır; oyuncu durur ya da 0.3 sn sonra kaçar
func cast(what: String, dodge: bool, picture := "") -> float:
	boss.end_ability()
	boss.attack_time = -1.0
	boss.ability_left = 99.0
	boss.place(event.roof.way(Vector2(0, -3)))
	player.place(event.roof.way(Vector2(0, 3.5)))
	player.path.clear()
	player.target = Vector3.ZERO
	player.attack_target = null
	player.facing = PlanetMove.tangent(player.direction, boss.global_position)
	player.apply_transform()
	scene.camera.ahead = player.facing
	scene.camera.snap()
	boss.foe = player
	boss.angry_until = boss.now() + 5.0
	await create_timer(0.2).timeout
	var before := player.health
	boss.start(what)
	var time := 0.0
	var pictured := 0
	while boss.cast != "" and time < 6.0:
		await physics_frame
		time += 1.0 / 60.0
		if dodge and time > 0.3 and danger() != Vector3.ZERO and player.path.is_empty():
			player.go_to((player.direction * R + danger() * 2.6).normalized())
		if picture and ((pictured == 0 and time > 0.8) or (pictured == 1 and player.health < before)):
			pictured += 1
			if pictured == 2:
				await create_timer(0.06).timeout
			await shot("%s-%d" % [picture, pictured])
	boss.attack_time = -1.0
	boss.ability_left = 99.0
	return before - player.health


## Oyuncu bir uyarının içindeyse çıkılacak yön; değilse sıfır
func danger() -> Vector3:
	var roof := event.roof
	var at := roof.flat(player.direction)
	if boss.cast == "atilim" and not boss.dash_strip.is_empty():
		var to := player.global_position - boss.global_position
		var side := boss.facing.cross(boss.direction)
		if to.dot(boss.facing) > -0.5 and absf(to.dot(side)) < PlanetTyrant.DASH_WIDTH / 2.0 + 0.4:
			return side * (1.0 if to.dot(side) >= 0.0 else -1.0)
	for cage: Dictionary in boss.cages:
		var across: Vector2 = cage["way"].orthogonal()
		var off := fposmod(at.dot(across) - float(cage["shift"]) + PlanetTyrant.LANE, PlanetTyrant.LANE * 2.0) - PlanetTyrant.LANE
		if absf(off) < PlanetTyrant.LANE / 2.0 + 0.25:
			var out := across * (1.0 if off >= 0.0 else -1.0)
			if (at + out * 2.0).length() > roof.walk.y - 0.3:
				out = -out
			return roof.x * out.x + roof.z * out.y
	if not boss.rays.is_empty():
		for i in boss.rays.size():
			var angle := boss.ray_angle + TAU * i / boss.rays.size()
			var ray := Vector2(sin(angle), cos(angle))
			var turned := Vector2(cos(angle), -sin(angle)) # açının arttığı yan
			var ahead := at.dot(turned) # ışının önündeyse artı
			if at.dot(ray) > 0.0 and ahead > -0.9 and ahead < 1.7:
				var out := -turned if ahead < 1.0 else turned # yakınsa içinden arkasına geç: önünde kaçmak bitmiyor
				return roof.x * out.x + roof.z * out.y
	return Vector3.ZERO


func fight() -> void:
	var time := 0.0
	var lowest := player.health
	var deaths := [0]
	player.died.connect(func() -> void: deaths[0] += 1)
	var react := 0.0
	var next_shot := 5.0
	var next_line := 8.0
	var shield_time := 0.0
	var lost := {}
	var health := player.health
	while boss.alive and time < 150.0 and deaths[0] == 0:
		await physics_frame
		time += 1.0 / 60.0
		shield_time += 1.0 / 60.0 if boss.shield_up else 0.0
		lowest = minf(lowest, player.health)
		if player.health < health - 1.0:
			var why := boss.cast if boss.cast else "kılıç"
			lost[why] = float(lost.get(why, 0.0)) + health - player.health
		health = player.health
		var out := danger()
		react = react + 1.0 / 60.0 if out != Vector3.ZERO else 0.0
		if react > 0.4 and not player.is_busy():
			player.attack_target = null
			player.go_to((player.direction * R + out * 2.6).normalized())
			react = 0.2
		elif react == 0.0 and not player.is_busy() and not player.is_target_valid():
			var target: Node3D = boss
			if boss.shield_up:
				target = nearest_lantern()
			var potion := near_potion()
			if potion and player.health < 75.0:
				player.go_to(potion.global_position.normalized())
				await create_timer(0.25).timeout
				time += 0.25
			elif target and player.mana >= player.SPEAR_MANA + 5.0 and player.global_position.distance_to(target.global_position) > 2.5 and player.start_spear(target.global_position):
				pass
			elif target:
				player.attack_target = target
		elif player.attack_target == boss and boss.shield_up:
			player.attack_target = null
		if time > next_line:
			next_line += 8.0
			print("   %3.0f sn: boss %.0f, kademe %d %s, can %.0f, mana %.0f" % [time, boss.health, boss.stage, boss.cast, player.health, player.mana])
		if time > next_shot:
			next_shot += 9.0
			await shot("dovus-%02d" % int(time))
	print("Dövüş %.0f sn (kalkanda %.0f): mühür çatladı mı %s, oyuncunun en düşük canı %.0f, ölüm %d, giden can %s" % [time, shield_time, not boss.alive, lowest, deaths[0], lost])


func nearest_lantern() -> PlanetLantern:
	var best: PlanetLantern = null
	for lantern: Variant in boss.lanterns:
		if is_instance_valid(lantern) and lantern.alive and (best == null or lantern.global_position.distance_to(player.global_position) < best.global_position.distance_to(player.global_position)):
			best = lantern
	return best


func near_potion() -> Node3D:
	for node: Node in scene.get_children():
		if node.scene_file_path == scene.POTION.resource_path:
			return node
	return null


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
