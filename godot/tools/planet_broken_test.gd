# Kırılan Mühür denemesi (planet_broken_seal.gd, planet_broken.gd). "olaylar": ikinci evrenin başlaması, halka ve altın yaş (duran
# hasar alır, kaçan almaz), diz çökmesi, ölünce baştan, mührün açılması, son darbe. "veda": yalnızca son sahne, çekim çekim.
# "dovus": gerçek dövüş; oyuncu uyarıdan 0.4 sn sonra kaçar. Ek: izo (izometrik).
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_broken_test.gd -- <klasör> <olaylar|veda|dovus> [izo]

extends SceneTree

const R := 1250.0

var out_dir := ""
var scene: Node3D
var player: PlanetPlayer
var event: PlanetBrokenSeal
var boss: PlanetBroken
var left := [false]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	GameCamera.third_person = "izo" not in args
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.start_act = 12
	root.add_child(scene)
	current_scene = scene
	await create_timer(0.6).timeout
	player = scene.player
	event = scene.get_node("Perde4").seal
	event.farewell.connect(func() -> void: left[0] = true)
	boss = event.boss
	print("1. İkinci evre kuruldu mu %s, X diz çökmüş mü %.1f" % [boss != null, boss.kneel.current])
	if "veda" in args:
		while not event.running:
			await create_timer(0.1).timeout
		boss.stage = 2
		boss.hit(player.global_position, 9999.0)
		await create_timer(1.3).timeout
		near_boss(1.5)
		boss.hit(player.global_position, 10.0)
		await farewell()
		quit()
		return
	await create_timer(1.6).timeout
	await shot("1-diz")
	var waited := 0.0
	while not event.running:
		await create_timer(0.1).timeout
		waited += 0.1
	print("2. %.1f sn sonra başladı: dövüşüyor %s, can %.0f, görev %s" % [waited + 2.2, boss.fighting, boss.health, QuestLog.active.lines().back()])
	if "dovus" in args:
		await fight()
	else:
		await events()
	quit()


func events() -> void:
	if near_potion():
		near_potion().queue_free() # canı doldurup ölçümü bozmasın
	player.max_health = 1000.0
	player.health = 1000.0
	print("3. Halka, duran: %.0f gitti (12), kaçan: %.0f (0)" % [await cast("halka", false, "2-halka"), await cast("halka", true)])
	print("4. Altın yaş, duran: %.0f gitti (36), yürüyen: %.0f (0)" % [await cast("yas", false, "3-yas"), await cast("yas", true)])
	boss.end_ability()
	boss.hit(player.global_position, 100.0)
	print("5. 100 vurunca can %.0f (153'te durur), durumu «%s», «%s»" % [boss.health, boss.cast, scene.hud.get_node("Konusma").text])
	near_boss(2.6)
	await create_timer(1.6).timeout
	await shot("4-hatira")
	await create_timer(2.6).timeout
	print("   Sonra durumu «%s», halka %d" % [boss.cast, boss.rings.size() + boss.rings_left])
	player.take_damage(99999.0)
	await create_timer(4.6).timeout
	print("6. Oyuncu öldü ve kalktı: yaşıyor %s, boss canı %.0f (230), kademe %d (0), halka %d (0)" % [player.alive, boss.health, boss.stage, boss.rings.size()])
	boss.stage = 2
	near_boss(1.6)
	boss.hit(player.global_position, 9999.0)
	boss.hit(player.global_position, 10.0)
	print("7. Canı bitti: durumu «%s», hemen vurunca bitmiyor mu %s, görev %s" % [boss.cast, boss.alive, QuestLog.active.lines().back()])
	await create_timer(1.6).timeout
	await shot("5-acik")
	boss.hit((boss.direction * R + boss.facing * 6.0).normalized() * boss.global_position.length(), 15.0)
	print("   6 m'den mızrak bitirmiyor mu %s" % boss.alive)
	player.attack_target = boss
	var waited := 0.0
	while boss.alive and waited < 4.0:
		await create_timer(0.1).timeout
		waited += 0.1
	print("8. Tıklanınca son darbe %.1f sn'de: bitti mi %s, görev bitti mi %s" % [waited, not boss.alive, QuestLog.active.is_done(PlanetBrokenSeal.QUEST)])
	await farewell()


func farewell() -> void:
	var time := 0.0
	var next := 0.4
	var count := 0
	var talk_at := 0.0
	while not left[0] and time < 75.0:
		await process_frame
		time += root.get_process_delta_time()
		if time > next:
			next += 1.0
			count += 1
			await shot("veda-%02d" % count)
		if scene.hud.talk_open:
			talk_at += root.get_process_delta_time()
			if talk_at > 1.9:
				talk_at = 0.0
				scene.hud.advance_talk()
				if scene.hud.talk_open and scene.hud.talk_text.visible_ratio < 1.0:
					scene.hud.advance_talk()
	await create_timer(1.8).timeout
	await shot("veda-son")
	var next_part: PlanetEpilogue = scene.get_node("Perde4").epilogue
	var from := Time.get_ticks_msec()
	while not next_part.walking and Time.get_ticks_msec() - from < 40000:
		await process_frame
	print("10. Epiloga geçti mi %s (%.0f sn), kule yıkık %s, X'in zirvesi gizli %s" % [next_part.walking, (Time.get_ticks_msec() - from) / 1000.0, next_part.tower.collapsed, not event.summit.visible])
	print("9. Veda %.0f sn, bitti mi %s; kontrol %s, kamera oyunda mı %s, X duruyor mu %s, «%s»" % [time, left[0], player.is_physics_processing(), scene.camera.current, is_instance_valid(boss), scene.hud.get_node("Konusma").text])


func near_boss(gap: float) -> void:
	player.place((boss.direction * R + boss.facing * gap).normalized())
	player.path.clear()
	player.target = Vector3.ZERO
	player.attack_target = null
	player.facing = PlanetMove.tangent(player.direction, boss.global_position)
	player.apply_transform()
	scene.camera.ahead = player.facing
	scene.camera.snap()


## Boss'a bu taşmayı yaptır; oyuncu durur ya da kaçar
func cast(what: String, dodge: bool, picture := "") -> float:
	boss.end_ability()
	boss.attack_time = -1.0
	boss.ability_left = 99.0
	boss.place(event.summit.roof.way(Vector2(0, -3)))
	player.place(event.summit.roof.way(Vector2(0, 2.5)))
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
	while (boss.cast != "" or not boss.rings.is_empty() or not boss.drops.is_empty()) and time < 7.0:
		await physics_frame
		time += 1.0 / 60.0
		boss.attack_time = -1.0
		boss.ability_left = 99.0
		boss.goal = Vector3.ZERO
		boss.cooldown = 9.0
		if dodge and time > 0.35 and danger() != Vector3.ZERO and player.path.is_empty():
			player.go_to((player.direction * R + danger() * 1.6).normalized())
		if picture and pictured < 3 and time > [0.9, 1.6, 2.1][pictured]:
			pictured += 1
			await shot("%s-%d" % [picture, pictured])
	return before - player.health


## Oyuncu bir uyarının içindeyse çıkılacak yön; değilse sıfır
func danger() -> Vector3:
	var roof := event.summit.roof
	var at := roof.flat(player.direction)
	for drop: Dictionary in boss.drops:
		var to: Vector2 = at - roof.flat(drop["at"])
		if to.length() < PlanetBroken.DROP_RADIUS + 0.3:
			var out := to.normalized() if to.length() > 0.2 else at.orthogonal().normalized()
			if (at + out * 2.0).length() > roof.walk.y - 0.3:
				out = -at.normalized().rotated(0.6)
			return roof.x * out.x + roof.z * out.y
	for ring: Dictionary in boss.rings:
		var to: Vector2 = at - ring["from"]
		if to.length() < PlanetBroken.ring_radius(ring["age"]) or PlanetBroken.off_gap(ring, at) < PlanetBroken.RING_GAP - 0.12:
			continue
		var turn := fposmod(atan2(to.x, to.y) - float(ring["gap"]) + PI / 2.0, PI) - PI / 2.0 # artı: boşluk eksi yönde
		var tangent := Vector2(cos(atan2(to.x, to.y)), -sin(atan2(to.x, to.y))) # açının arttığı yan
		var out := tangent * (-1.0 if turn > 0.0 else 1.0)
		return roof.x * out.x + roof.z * out.y
	return Vector3.ZERO


func fight() -> void:
	var time := 0.0
	var lowest := player.health
	var deaths := [0]
	player.died.connect(func() -> void: deaths[0] += 1)
	var react := 0.0
	var next_line := 8.0
	var next_shot := 6.0
	var lost := {}
	var health := player.health
	while boss.alive and time < 150.0 and deaths[0] == 0:
		await physics_frame
		time += 1.0 / 60.0
		lowest = minf(lowest, player.health)
		if player.health < health - 1.0:
			var why := "taşma" if boss.attack_time < 0 else "kılıç"
			lost[why] = float(lost.get(why, 0.0)) + health - player.health
		health = player.health
		var out := danger()
		react = react + 1.0 / 60.0 if out != Vector3.ZERO else 0.0
		if react > 0.4 and not player.is_busy():
			player.attack_target = null
			player.go_to((player.direction * R + out * 1.8).normalized())
			react = 0.25
		elif react == 0.0 and not player.is_busy() and not player.is_target_valid():
			var potion := near_potion()
			if potion and player.health < 75.0:
				player.go_to(potion.global_position.normalized())
				await create_timer(0.25).timeout
				time += 0.25
			elif player.mana >= player.SPEAR_MANA + 5.0 and boss.cast != "son" and player.global_position.distance_to(boss.global_position) > 2.5 and player.start_spear(boss.global_position):
				pass
			else:
				player.attack_target = boss
		if time > next_line:
			next_line += 8.0
			print("   %3.0f sn: boss %.0f, kademe %d %s, can %.0f, mana %.0f" % [time, boss.health, boss.stage, boss.cast, player.health, player.mana])
		if time > next_shot:
			next_shot += 9.0
			await shot("dovus-%02d" % int(time))
	print("Dövüş %.0f sn: bitti mi %s, oyuncunun en düşük canı %.0f, ölüm %d, giden can %s" % [time, not boss.alive, lowest, deaths[0], lost])


func near_potion() -> Node3D:
	for node: Node in scene.get_children():
		if node.scene_file_path == scene.POTION.resource_path:
			return node
	return null


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
