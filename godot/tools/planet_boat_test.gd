# Kayıkçıyı, deniz geçişini ve altın ışığı dener (planet/planet_act2.gd, planet_boat.gd, planet_light.gd). Bölümler (verilmezse hepsi, ~90 sn):
#   gidis: kıyılar uygun mu, Yüzbaşı'dan önce çağrılmıyor mu, gerçek tıkla kıyıya gidiş, çağrı, kayığın denizden çıkışı, biniş, geçiş, iskelet
#          ve golem de geçti mi, kayıkçı gidip suya gömüldü mü, görevler (~40 sn)
#   yol:   inilen kıyıdan Nettlecombe'a yürüyüş (~20 sn)
#   donus: altın kıyıdan geri dönüş: kendiliğinden çağrılmaz, oyuncu çağırıp sürer (~35 sn)
#   tekrar: kayıkçı daha giderken yeniden çağırma (~15 sn)
#   hiz:   tam ekranda yanaşma, biniş ve yolculukta kare süresi (~30 sn; --disable-vsync ile)
# Bölümler birbirine bağlı değil: aynı anda çalıştırılabilir (pencereleri --position ile ayır; pencere 1280x720 olmalı, yoksa tık kayar).
#   godot --path godot --resolution 1280x720 -s tools/planet_boat_test.gd -- <klasör> [gidis | yol | donus | tekrar | hiz] [izo]

extends SceneTree

const PARTS := ["gidis", "yol", "donus", "tekrar"]

var scene: Node3D
var player: PlanetPlayer
var act: PlanetActTwo
var out_dir := ""
var shots := 0
var failed := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	GameCamera.third_person = not "izo" in args
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.start_act = 2
	root.add_child(scene)
	current_scene = scene
	await create_timer(1.0).timeout
	player = scene.player
	act = scene.get_node("Perde2")
	var chosen := PARTS.filter(func(part: String) -> bool: return part in args)
	if "hiz" in args:
		await speed()
	else:
		for part: String in chosen if not chosen.is_empty() else PARTS:
			await call(part)
		print("SONUÇ: %s" % ("hepsi doğru" if failed == 0 else "%d YANLIŞ" % failed))
	quit(failed)


func check(what: String, right: bool) -> void:
	print("  %s %s" % ["doğru " if right else "YANLIŞ", what])
	if not right:
		failed += 1


func gidis() -> void:
	for i in 2:
		var shore: Dictionary = act.shores[i]
		var bow: Vector3 = (shore["berth"] * 1250.0 + shore["along"] * 2.3).normalized()
		check("kıyı %d: karası %.2f m, kayığın ortası %.2f m, pruvası %.2f m, açığı %.2f m" % [i, player.planet.height_at(shore["land"]), player.planet.height_at(shore["berth"]), player.planet.height_at(bow),
			player.planet.height_at((shore["sea"] * 1250.0 + shore["out"] * 26.0).normalized())], PlanetMove.open_at(player.planet, scene.objects, scene.decor, shore["land"]) and player.planet.height_at(shore["berth"]) < -0.6 and player.planet.height_at(bow) < -0.6)
	check("çağrılmadan kayık görünmüyor", not act.boat.hull.visible)

	# Yüzbaşı yenilmeden çağrılmaz
	QuestLog.active.quests[PlanetStory.CAPTAIN_QUEST]["done"] = false
	var start := player.direction
	player.place(act.shores[0]["land"])
	await create_timer(0.5).timeout
	check("Yüzbaşı'dan önce çağırmıyor: «%s»" % scene.hud.say_label.text, not act.sailing and scene.hud.say_label.text == PlanetActTwo.LOCKED_LINE)
	QuestLog.active.quests[PlanetStory.CAPTAIN_QUEST]["done"] = true
	var story: PlanetStory = scene.get_node("Hikaye")
	if is_instance_valid(story.captain): # görev açık görününce Yüzbaşı kondu
		story.captain.free()
		story.captain = null
	player.place(start)
	player.facing = PlanetMove.tangent(start, act.shores[0]["out"])
	scene.camera.ahead = player.facing
	scene.camera.snap()
	# İki iskelet ve golem
	for i in 2:
		var minion: PlanetMinion = load("res://planet/planet_minion.tscn").instantiate()
		minion.planet = player.planet
		minion.objects = scene.objects
		minion.decor = scene.decor
		minion.leader = player
		minion.slot_angle = i * 2.4
		minion.place(scene.free_spot((start * 1250.0 + PlanetMove.tangent(start, Vector3.UP) * (2 + i)).normalized()))
		scene.get_node("Iskeletler").add_child(minion)
	scene.spawn_golem(scene.free_spot((start * 1250.0 + act.shores[0]["out"].cross(start) * 4.0).normalized()))
	await create_timer(1.8).timeout
	await shot("kiyi")
	if DisplayServer.get_name() == "headless": # penceresizken (looks.sh) tık bir yere denk gelmez
		player.go_to(act.shores[0]["land"])
	else:
		click(scene.camera.unproject_position(act.shore_height(act.shores[0]["sea"])))
	var time := await until(func() -> bool: return act.sailing, 12.0)
	check("kıyıya tık: %.1f sn'de çağırdı «%s», görev bitti" % [time, scene.hud.say_label.text], act.sailing and scene.hud.say_label.text == PlanetActTwo.CALL_LINE and QuestLog.active.is_done(PlanetActTwo.BOAT_QUEST))
	await create_timer(0.6).timeout
	await shot("cagri")
	await until(func() -> bool: return act.boat.lift > 0.45, 6.0)
	await shot("yukselis")
	await until(func() -> bool: return act.boat.lift >= 1.0, 6.0)
	await create_timer(0.6).timeout
	await shot("geliyor")
	await until(func() -> bool: return player.walking, 8.0)
	check("yanaştı: yerine %.2f m, kıçı oyuncuya %.1f m, kayıkçı ona bakıyor (%.1f), Beth ayakta" % [act.boat.direction.distance_to(act.shores[0]["berth"]) * 1250.0, act.boat.deck().distance_to(player.global_position), act.boat.look],
		act.boat.direction.distance_to(act.shores[0]["berth"]) * 1250.0 < 0.3 and absf(act.boat.look) > 0.5 and player.cast_time < 0)
	await shot("yanasti")
	await until(func() -> bool: return not player.walking, 3.0)
	await create_timer(1.2).timeout
	await shot("bindi")
	await create_timer(1.8).timeout
	check("yolcu kayıkla gidiyor (kıçından %.2f m)" % player.global_position.distance_to(act.boat.deck()), player.global_position.distance_to(act.boat.deck()) < 0.4)
	await shot("acilma")
	await until(func() -> bool: return act.side == PlanetActTwo.GOLD, 10.0)
	await create_timer(2.6).timeout
	await shot("yanasma")
	await until(func() -> bool: return not act.sailing, 12.0)
	await create_timer(0.8).timeout
	var far := 0.0
	for minion in get_nodes_in_group("iskelet"):
		far = maxf(far, minion.global_position.distance_to(player.global_position))
	check("indi: fenere %.0f m, altın oranı %.2f, iskelet ve golem %d, en uzağı %.1f m, kontrol geri geldi, «%s»" % [player.global_position.distance_to(player.planet.surface_point(scene.get_node("Hikaye").places["Sisli Koy Feneri"])),
		scene.light.golden, get_nodes_in_group("iskelet").size(), far, scene.hud.say_label.text], scene.light.golden > 0.99 and get_nodes_in_group("iskelet").size() == 3 and far < 8.0 and player.is_physics_processing() and QuestLog.active.is_open(PlanetActTwo.TOWN_QUEST))
	await create_timer(1.6).timeout
	await shot("kayikci-gidiyor")
	await create_timer(4.5).timeout
	check("kayıkçı suya gömüldü, yeniden çağrılmadı", not act.boat.hull.visible and not act.sailing and act.boat.direction.is_equal_approx(act.shores[1]["berth"]))


## Bölüm kendi başına çalışırken: oyuncu geçmiş, altın kıyıda
func ashore(back: float) -> void:
	act.restore(true, 2)
	player.place(scene.free_spot((act.shores[1]["land"] * 1250.0 - act.shores[1]["out"] * back).normalized()))
	scene.decor.build_now()
	scene.objects.build_now()
	await create_timer(0.5).timeout


func yol() -> void: # hızlı: 4 kat; yoldaki düşmanlar öldürmesin
	await ashore(0.0)
	var health := player.max_health
	player.max_health = 100000.0
	player.health = 100000.0
	var from := player.global_position
	Engine.time_scale = 4.0
	Engine.physics_ticks_per_second = 240
	var town: Vector3 = scene.get_node("Hikaye").places["Nettlecombe"]
	var steps := 0
	while not QuestLog.active.is_done(PlanetActTwo.TOWN_QUEST) and steps < 14:
		steps += 1
		var left := player.direction.distance_to(town) * 1250.0
		player.go_to(player.direction.slerp(town, minf(1.0, 60.0 / left)))
		await until(func() -> bool: return player.target == Vector3.ZERO or QuestLog.active.is_done(PlanetActTwo.TOWN_QUEST), 25.0)
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	check("Nettlecombe'a vardı: %d adım, %.0f m, «%s»" % [steps, from.distance_to(player.global_position), scene.hud.say_label.text], QuestLog.active.is_done(PlanetActTwo.TOWN_QUEST))
	await create_timer(1.0).timeout
	await shot("kasaba")
	player.max_health = health
	player.health = health


func donus() -> void: # ilk geçişten sonra kayığı oyuncu çağırır ve sürer (ayrıntısı: planet_sail_test.gd)
	await ashore(10.0)
	act.called = true
	player.go_to(act.shores[1]["land"])
	await until(func() -> bool: return player.target == Vector3.ZERO, 10.0)
	await create_timer(1.0).timeout
	check("altın kıyıda kendiliğinden çağrılmadı", not act.sailing)
	player.sail.call_boat()
	await until(func() -> bool: return act.boat.lift >= 1.0, 12.0)
	await create_timer(1.5).timeout
	await shot("altin-kiyi")
	await until(func() -> bool: return player.sail.driving(), 20.0)
	act.boat.direction = (act.shores[0]["berth"] * 1250.0 + act.shores[0]["out"] * 45.0).normalized() # yolun ortasını atla
	await create_timer(0.5).timeout
	player.sail.land_near(act.shores[0]["land"], 20.0)
	await until(func() -> bool: return not player.sail.aboard(), 30.0)
	await create_timer(0.5).timeout
	check("döndü: kıyı %d, Son Işık'a %.0f m, altın oranı %.2f, yeniden çağrılmadı" % [act.side, player.global_position.distance_to(player.planet.surface_point(scene.get_node("Hikaye").places["Son Işık Feneri"])), scene.light.golden],
		act.side == PlanetActTwo.HOME and scene.light.golden < 0.01 and not act.sailing and not player.sail.aboard())


func tekrar() -> void: # kayıkçı daha giderken dönüp yeniden çağırırsa
	player.place((act.shores[0]["land"] * 1250.0 - act.shores[0]["out"] * 1.3).normalized()) # kıyıya varan oyuncu bazen bu kadar geride durur
	act.armed = false
	act.send_off(act.shores[0]["out"], PlanetActTwo.LEAVE_OUT)
	act.boat.set_lift(1.0)
	await create_timer(2.0).timeout
	check("kayıkçı gidiyor: kıyıdan %.1f m" % (act.boat.direction.distance_to(act.shores[0]["berth"]) * 1250.0), act.boat.hull.visible and not act.sailing)
	act.armed = true
	var time := await until(func() -> bool: return act.sailing, 3.0)
	await until(func() -> bool: return player.walking, 12.0)
	check("%.1f sn'de yeniden çağırdı: kayık yerine %.2f m, yüzüyor (%.2f)" % [time, act.boat.direction.distance_to(act.shores[0]["berth"]) * 1250.0, act.boat.lift], act.sailing and act.boat.lift >= 1.0 and act.boat.direction.distance_to(act.shores[0]["berth"]) * 1250.0 < 0.3)


func speed() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	await create_timer(3.0).timeout
	player.go_to(act.shores[0]["land"])
	var times: Dictionary = {}
	var last := Time.get_ticks_usec()
	var start := last
	var landed := 0
	while Time.get_ticks_usec() - start < 55e6 and (landed == 0 or last - landed < 9e6): # indikten sonra 9 sn: kayık gider, son 3 sn kayıksız
		await process_frame
		var now := Time.get_ticks_usec()
		var part := "1 kıyı, kayık yok" if not act.boat.hull.visible and act.side == PlanetActTwo.HOME else "2 çağrı ve biniş" if act.side == PlanetActTwo.HOME and not act.is_processing() else "3 açılma" if act.side == PlanetActTwo.HOME else "4 öteki kıyı" if act.boat.hull.visible else "5 öteki kıyı, kayık yok"
		if landed == 0 and act.side == PlanetActTwo.GOLD and not act.sailing:
			landed = now
		times.get_or_add(part, []).append((now - last) / 1000.0)
		last = now
	for part: String in times:
		var list: Array = times[part]
		list.sort()
		print("%s: ortanca %.1f ms, %%95 %.1f ms, en uzun %.1f ms (%d kare)" % [part, list[list.size() / 2], list[int(list.size() * 0.95)], list[-1], list.size()])


func lines() -> Array:
	return QuestLog.active.lines()


func until(done: Callable, limit: float) -> float:
	var time := 0.0
	while not done.call() and time < limit:
		await physics_frame
		time += 1.0 / 60.0
	return time


func click(at: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		root.push_input(event)


func shot(name: String) -> void:
	shots += 1
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%d-%s.png" % [out_dir, shots, name])
