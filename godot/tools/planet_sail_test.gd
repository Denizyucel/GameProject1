# Kayığı her kıyıdan çağırıp sürmek (planet/planet_sail.gd, planet_sea_path.gd; rota planet_route.gd). Bölümler:
#   kurallar: gerçek B, WASD, Shift, Boşluk: çağırma, sürme, sığ suya girmeme, inme; denizde öteki tuşlar, kayıt, ölüm; altın kıyıya varınca hikâye
#   heryer:   gezegenin rastgele 40 kıyısında çağırır, biner, en çok 250 m ötedeki başka bir kıyıya tıklanmış gibi gider, iner (sonuna sayı: başka yerler)
#   rota:     haritadaki işaretin denizli rotası: ada, uzak kıyı, karadan yakın yer; noktalar gerçekten denizde / karada mı; süreleri
#   gecis:    Son Işık'tan Sisli Koy'a hiç ışınlanmadan sürer, iner; Act II başlıyor mu
#   resim:    gerçek tıkla biniş, sürüş, iniş görüntüleri (izo: izometrik)
#   hiz:      tam ekranda sürerken kare süresi (--disable-vsync ile, tek başına)
#   godot [--headless] --path godot --resolution 1280x720 --fixed-fps 60 -s tools/planet_sail_test.gd -- <klasör> <bölüm> [izo]
# İlk dördü --headless ile de çalışır.

extends SceneTree

const R := 1250.0

var scene: Node3D
var player: PlanetPlayer
var act: PlanetActTwo
var sail: PlanetSail
var boat: PlanetBoat
var out_dir := ""
var bad := 0
var held := {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	GameCamera.third_person = not "izo" in args
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.start_act = 2
	root.add_child(scene)
	current_scene = scene
	await frames(30)
	player = scene.player
	act = scene.get_node("Perde2")
	sail = scene.get_node("Kayik")
	boat = act.boat
	for part: String in ["heryer", "gecis", "rota", "resim", "hiz", "kurallar"]:
		if part in args:
			await call(part)
	print("Sorun: %d" % bad)
	quit()


func check(good: bool, what: String) -> void:
	print(("  tamam  " if good else "  HATA   ") + what)
	bad += 0 if good else 1


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func real(seconds: float) -> void: # harita açıkken oyunun saati durur
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame


func until(done: Callable, limit: float) -> float:
	var time := 0.0
	while not done.call() and time < limit:
		await physics_frame
		time += 1.0 / 60.0
	return time


func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func press(code: Key) -> void:
	key(code, true)
	await frames(2)
	key(code, false)
	await frames(2)


func click(at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = root.get_final_transform() * at
		event.global_position = event.position
		Input.parse_input_event(event)
		await frames(3)


func shot(title: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, title])


func metres(a: Vector3, b: Vector3) -> float:
	return a.distance_to(b) * R


func stand(at: Vector3, toward: Vector3) -> void:
	player.place(at)
	player.facing = PlanetMove.tangent(at, toward)
	player.apply_transform()
	scene.decor.build_now()
	scene.objects.build_now()
	scene.planet.refine_now()
	scene.camera.ahead = player.facing
	scene.camera.snap()
	await frames(4)


## from'dan way yönünde ilk kıyının karası, back m içerisi; yoksa ZERO
func coast(from: Vector3, way: Vector3, back: float, reach := 400.0) -> Vector3:
	var land: bool = sail.height(from) >= 0.15
	var s := 0.0
	while s < reach:
		s += 1.0
		if (sail.height(sail.moved(from, way * s)) >= 0.15) != land:
			return sail.moved(from, way * (s - back if land else s + back))
	return Vector3.ZERO


func add_minion() -> PlanetMinion:
	var minion: PlanetMinion = load("res://planet/planet_minion.tscn").instantiate()
	minion.planet = player.planet
	minion.objects = scene.objects
	minion.decor = scene.decor
	minion.leader = player
	minion.place(scene.free_spot(sail.moved(player.direction, player.facing * -2.0)))
	scene.get_node("Iskeletler").add_child(minion)
	scene.minions.append(minion)
	return minion


func board() -> bool:
	await press(PlanetSail.KEY)
	await until(func() -> bool: return sail.state == PlanetSail.DRIVE or sail.state == PlanetSail.FOOT, 40.0)
	return sail.state == PlanetSail.DRIVE


## Kayığın her karede yüzdüğünü izler: en sığ yer (m, 0: hep derin)
func watch(time: float, report: Dictionary) -> void:
	var left := time
	while left > 0.0 and sail.aboard():
		await physics_frame
		left -= 1.0 / 60.0
		if sail.driving():
			report["shallow"] = maxf(report.get("shallow", 0.0), sail.shallow(boat.direction, boat.facing))
			report["fast"] = maxf(report.get("fast", 0.0), sail.speed)
			report["off"] = maxf(report.get("off", 0.0), player.global_position.distance_to(boat.deck()))


func kurallar() -> void:
	var story: PlanetStory = scene.get_node("Hikaye")
	var fener: Vector3 = act.shores[0]["land"]
	print("1. Kıyıda")
	await stand(sail.moved(fener, act.shores[0]["out"] * -60.0), act.shores[0]["out"])
	if sail.shores_near(player.direction, PlanetSail.CALL_REACH).is_empty():
		await press(PlanetSail.KEY)
		check(sail.state == PlanetSail.FOOT and scene.hud.say_label.text == PlanetSail.NO_SEA_LINE, "denizden uzakta çağrılmaz: «%s»" % scene.hud.say_label.text)
	# Hikâyenin kıyısından 40 m yanda bir kıyı
	var aside := coast(sail.moved(fener, act.shores[0]["out"].cross(fener) * 40.0 - act.shores[0]["out"] * 30.0), act.shores[0]["out"], 9.0)
	await stand(scene.free_spot(aside), act.shores[0]["out"])
	QuestLog.active.quests[PlanetStory.CAPTAIN_QUEST]["done"] = false
	await press(PlanetSail.KEY)
	check(sail.state == PlanetSail.FOOT and scene.hud.say_label.text == PlanetSail.LOCKED_LINE, "Yüzbaşı'dan önce: «%s»" % scene.hud.say_label.text)
	QuestLog.active.quests[PlanetStory.CAPTAIN_QUEST]["done"] = true
	if is_instance_valid(story.captain):
		story.captain.free()
		story.captain = null
	var minion := add_minion()
	await frames(70)
	await press(PlanetSail.KEY)
	check(sail.state == PlanetSail.WALK, "B: kıyıya yürüyor (%.1f m; «%s», kıyı %d)" % [metres(player.direction, sail.shore.get("land", player.direction)), scene.hud.say_label.text, sail.shores_near(player.direction, PlanetSail.CALL_REACH).size()])
	await frames(5)
	player.go_to(sail.moved(player.direction, act.shores[0]["out"] * -15.0))
	await frames(5)
	check(sail.state == PlanetSail.FOOT, "başka yere gidince vazgeçer")
	var time := await until(func() -> bool: return player.target == Vector3.ZERO, 15.0)
	check(await board(), "çağırdı ve bindi; hikâyenin görevi bitmedi, oyuncu kıçta (%.2f m)" % player.global_position.distance_to(boat.deck()))
	check(not QuestLog.active.is_done(PlanetActTwo.BOAT_QUEST) and minion.resting, "iskelet toprağa çekildi, geçiş sahnesi oynamadı")

	print("2. Denizde")
	var report := {}
	key(KEY_W, true)
	await watch(5.0, report)
	check(report["fast"] > 9.0 and report["fast"] < 10.1, "W: %.1f m/sn" % report["fast"])
	key(KEY_SHIFT, true)
	await watch(3.0, report)
	check(report["fast"] > 13.0, "Shift: %.1f m/sn" % report["fast"])
	key(KEY_SHIFT, false)
	var mana := player.mana
	for code: Key in [KEY_1, KEY_2, KEY_X, KEY_F, KEY_R]:
		await press(code)
	check(not player.ride.mounted() and player.cast_time < 0 and sail.driving() and player.mana >= mana, "1, 2, X, F, R denizde bir şey yapmaz")
	var save: PlanetSave = scene.get_node("Kayit")
	check(not save.is_free(), "denizdeyken yer kaydedilmez")
	key(KEY_W, false)
	await watch(3.0, report)
	check(sail.speed < 0.1, "bırakınca durur (%.2f m/sn)" % sail.speed)
	# Kıyıya dümdüz sür: sığlığa girmez
	key(KEY_S, true)
	await watch(14.0, report)
	key(KEY_S, false)
	check(report["shallow"] <= 0.02 and report["off"] < 0.35, "hiç sığlığa girmedi (%.2f m), oyuncu kıçında kaldı (%.2f m)" % [report["shallow"], report["off"]])
	await until(func() -> bool: return sail.speed < 0.1, 3.0)
	await press(KEY_SPACE)
	print("   Boşluk: durum %d, kıyıya %.0f m, «%s»" % [sail.state, metres(boat.direction, sail.shore["berth"]), scene.hud.say_label.text])
	time = await until(func() -> bool: return sail.state == PlanetSail.FOOT, 30.0)
	check(sail.state == PlanetSail.FOOT and player.is_physics_processing() and sail.height(player.direction) >= 0.15, "%.0f sn'de indi, yer %.2f m" % [time, sail.height(player.direction)])
	await frames(100)
	check(not minion.resting and minion.global_position.distance_to(player.global_position) < 8.0, "iskelet yanında kalktı (%.1f m)" % minion.global_position.distance_to(player.global_position))

	print("3. Altın kıyı")
	await frames(400)
	check(not boat.hull.visible, "kayık suya gömüldü")
	check(await board(), "yeniden çağırdı")
	var gold: Dictionary = act.shores[1]
	sail.target = sail.moved(gold["berth"], gold["out"].cross(gold["land"]) * 40.0 + gold["out"] * 15.0)
	boat.direction = sail.moved(gold["berth"], gold["out"] * 70.0) # yolun ortasını atla
	boat.facing = PlanetMove.tangent(boat.direction, -gold["out"])
	await frames(30)
	scene.objects.build_now()
	scene.decor.build_now()
	sail.land_near(sail.moved(gold["land"], gold["out"].cross(gold["land"]) * 40.0), 60.0)
	time = await until(func() -> bool: return sail.state == PlanetSail.FOOT, 40.0)
	await frames(10)
	check(act.side == PlanetActTwo.GOLD and QuestLog.active.is_done(PlanetActTwo.BOAT_QUEST) and QuestLog.active.is_open(PlanetActTwo.TOWN_QUEST) and act.titled, "altın kıyıya kendi inince Act II başladı: «%s»" % scene.hud.say_label.text)
	check(save.is_free() and save.state()["gold"], "kayıt yeniden açık, altın kıyıda")
	await stand(act.shores[1]["land"], gold["out"])
	await frames(120)
	check(not act.sailing, "eski kıyıda artık kendiliğinden çağrılmıyor")

	print("4. Denizde ölüm ve ışınlanma")
	check(await board(), "bindi")
	player.take_damage(10000.0)
	await frames(5)
	check(sail.state == PlanetSail.FOOT and not player.alive, "ölünce kayık bırakır")
	await until(func() -> bool: return player.alive, 8.0)
	await frames(5)
	check(player.alive and player.is_physics_processing() and sail.height(player.direction) > 0.15, "karada kalktı, tuşlar çalışıyor")


func heryer() -> void:
	var args := OS.get_cmdline_user_args()
	var random := RandomNumberGenerator.new()
	random.seed = int(args[-1]) if args[-1].is_valid_int() else 7
	QuestLog.active.start(PlanetActTwo.BOAT_QUEST, PlanetActTwo.BOAT_TITLE)
	QuestLog.active.finish(PlanetActTwo.BOAT_QUEST)
	act.titled = true
	player.max_health = 1e6
	player.health = 1e6
	var tried := 0
	var no_shore := 0
	var landed := 0
	var asked := 0
	var slowest := 0.0
	var worst := {}
	while tried < 40:
		var at := Vector3(random.randfn(), random.randfn(), random.randfn()).normalized()
		var way := PlanetMove.tangent(at, Vector3.UP).rotated(at, random.randf() * TAU)
		var land := coast(at, way, random.randf_range(3.0, 15.0))
		if land == Vector3.ZERO or sail.height(land) < 0.3 or scene.no_ride_line(land):
			continue
		tried += 1
		await stand(scene.free_spot(land), way)
		for enemy in get_nodes_in_group("dusman"):
			enemy.queue_free()
		var began := Time.get_ticks_usec()
		sail.reachable(sail.shores_near(player.direction, PlanetSail.CALL_REACH))
		slowest = maxf(slowest, (Time.get_ticks_usec() - began) / 1000.0)
		if not await board():
			no_shore += 1
			print("   %2d. çağrılamadı: yer %.1f m, kıyı %d, «%s»" % [tried, sail.height(player.direction), sail.shores_near(player.direction, PlanetSail.CALL_REACH).size(), scene.hud.say_label.text])
			sail.leave_now()
			continue
		# Uzakta bir kıyı seç (denizden görünen)
		var goal := Vector3.ZERO
		for k in 40:
			var line := coast(boat.direction, boat.facing.rotated(boat.direction, random.randf_range(-1.6, 1.6)), 2.0, 250.0)
			if line != Vector3.ZERO and metres(line, boat.direction) > 40.0:
				goal = line
				break
		if goal == Vector3.ZERO: # açık deniz: biraz sür, geri dön
			goal = sail.shore["land"]
			sail.steer_to(sail.moved(boat.direction, boat.facing * 60.0))
			await watch(6.0, worst)
		scene.objects.build_now()
		asked += 1
		began = Time.get_ticks_usec()
		sail.land_near(goal, PlanetSail.CLICK_REACH)
		worst["search"] = maxf(worst.get("search", 0.0), (Time.get_ticks_usec() - began) / 1000.0)
		if sail.state != PlanetSail.LAND: # oraya yanaşılmıyor: yakınındaki denize git, B ile in
			print("   %2d. tıklanan kıyıya yanaşılmıyor («%s»), B ile" % [tried, scene.hud.say_label.text])
			await press(PlanetSail.KEY)
			if sail.state != PlanetSail.LAND:
				sail.land_near(sail.shore["land"], PlanetSail.CLICK_REACH)
		var far := metres(boat.direction, sail.shore["land"])
		await watch(60.0, worst)
		await until(func() -> bool: return not sail.aboard(), 12.0)
		if sail.state == PlanetSail.FOOT and sail.height(player.direction) >= 0.15:
			landed += 1
		else:
			print("   %2d. İNEMEDİ: durum %d, kıyıya %.0f m (baştan %.0f m), hız %.1f, yol %d köşe" % [tried, sail.state, metres(boat.direction, sail.shore["land"]), far, sail.speed, sail.path.size()])
			sail.leave_now()
	check(no_shore <= 4, "%d kıyının %d'inden çağrıldı" % [tried, tried - no_shore])
	check(landed == asked, "%d yolculuğun %d'i karada bitti" % [asked, landed])
	check(worst.get("shallow", 0.0) <= 0.05, "en sığ %.2f m; kıyı aramak en çok %.0f ms, yanaşma yolu %.0f ms" % [worst.get("shallow", 0.0), slowest, worst.get("search", 0.0)])


## Son Işık'tan Sisli Koy'a hiç ışınlanmadan: haritadaki rotanın deniz noktalarını tek tek tıklar gibi
func gecis() -> void:
	var navigator := PlanetNavigator.active
	navigator.set_pin(act.shores[1]["land"])
	while navigator.route == null or navigator.route.graph == null:
		await create_timer(0.05).timeout
	var route := navigator.route
	var ids := route.graph.get_id_path(route.closest(act.shores[0]["berth"], true), route.closest(act.shores[1]["berth"], true))
	for id in route.berths:
		route.graph.set_point_disabled(id, true)
	ids = route.graph.get_id_path(route.closest(act.shores[0]["berth"], true), route.closest(act.shores[1]["berth"], true))
	for id in route.berths:
		route.graph.set_point_disabled(id, false)
	check(not ids.is_empty(), "iki fener arasında denizden kesintisiz yol: %d nokta (~%d m)" % [ids.size(), ids.size() * 22])
	var out: Vector3 = act.shores[0]["out"]
	var fener: Vector3 = act.shores[0]["land"]
	await stand(scene.free_spot(coast(sail.moved(fener, out.cross(fener) * 40.0 - out * 30.0), out, 8.0)), out)
	check(await board(), "bindi")
	# Yalnızca hedefe tıklayarak (yolu kayığın kendi araması bulur)
	var report := {}
	sail.steer_to(sail.moved(act.shores[1]["berth"], act.shores[1]["out"] * 10.0))
	key(KEY_SHIFT, true)
	var time := 0.0
	while sail.target != Vector3.ZERO and time < 240.0:
		await watch(0.5, report)
		time += 0.5
	print("   tek tıkla: %.0f sn, hedefe %.0f m kala durdu" % [time, metres(boat.direction, act.shores[1]["berth"])])
	for i in range(0, ids.size(), 3): # tıkandıysa rotanın noktalarıyla
		if metres(boat.direction, act.shores[1]["berth"]) < 40.0:
			break
		var at := route.graph.get_point_position(ids[i]).normalized()
		sail.steer_to(at)
		var left := 60.0
		while sail.target != Vector3.ZERO and left > 0.0:
			await watch(0.5, report)
			left -= 0.5
			time += 0.5
	key(KEY_SHIFT, false)
	check(metres(boat.direction, act.shores[1]["berth"]) < 60.0, "öteki kıyının önünde (%.0f m), %.0f sn; en sığ %.2f m" % [metres(boat.direction, act.shores[1]["berth"]), time, report["shallow"]])
	sail.land_near(boat.direction, 60.0)
	await until(func() -> bool: return not sail.aboard(), 60.0)
	check(act.side == PlanetActTwo.GOLD and QuestLog.active.is_open(PlanetActTwo.TOWN_QUEST), "indi, Act II başladı")


func rota() -> void:
	var places: Dictionary = {}
	for region: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://planet/planet_regions.json")):
		places[region["n"]] = Vector3(region["d"][0], region["d"][1], region["d"][2]).normalized()
	var navigator := PlanetNavigator.active
	navigator.set_pin(places["Ashford"]) # ağ ilk aramada kurulur; --fixed-fps ile oyunun saati gerçek saatten hızlı
	while navigator.route == null or navigator.route.graph == null:
		await create_timer(0.05).timeout
	for goal: String in places:
		navigator.set_pin(places[goal])
		await until(func() -> bool: return navigator.state == PlanetNavigator.READY or navigator.state == PlanetNavigator.NO_WAY, 60.0)
		var wrong := 0
		var at_sea := 0.0
		var hops := 0
		for i in navigator.points.size() - 1:
			if navigator.wet[i]:
				at_sea += metres(navigator.points[i], navigator.points[i + 1])
				hops += 0 if i and navigator.wet[i - 1] else 1
				if i and navigator.wet[i - 1] and sail.height(navigator.points[i]) > PlanetSail.NAV:
					wrong += 1
			elif i and sail.height(navigator.points[i]) < 0.0:
				wrong += 1
		print("   %-24s %s  %5.0f m, denizde %5.0f m (%d biniş), %.0f ms" % [goal, "yol var" if navigator.state == PlanetNavigator.READY else "YOL YOK", navigator.left, at_sea, hops, navigator.route.search_ms])
		if wrong or navigator.state != PlanetNavigator.READY:
			check(false, "%s: yanlış yerde %d nokta" % [goal, wrong])
	print("   ağ %.0f ms, %d kıyı" % [navigator.route.build_ms, navigator.route.berths.size()])
	check(not navigator.route.berths.is_empty(), "kıyılar bağlandı")


func resim() -> void:
	var fener: Vector3 = act.shores[0]["land"]
	var out: Vector3 = act.shores[0]["out"]
	await stand(scene.free_spot(coast(sail.moved(fener, out.cross(fener) * 40.0 - out * 30.0), out, 8.0)), out)
	await create_timer(1.0).timeout
	press(PlanetSail.KEY)
	await until(func() -> bool: return boat.lift > 0.95, 15.0)
	await create_timer(1.0).timeout
	await shot("1-cagri")
	await until(func() -> bool: return sail.state == PlanetSail.ASHORE, 15.0)
	await shot("2-bindi")
	await until(func() -> bool: return sail.driving(), 10.0)
	await frames(60)
	await shot("3-ipucu")
	key(KEY_W, true)
	key(KEY_SHIFT, true)
	await frames(240)
	await shot("4-hizli")
	key(KEY_D, true)
	await frames(50)
	await shot("5-donus")
	key(KEY_D, false)
	key(KEY_W, false)
	key(KEY_SHIFT, false)
	# Gerçek tık: denize, sonra kıyıya
	await until(func() -> bool: return sail.speed < 0.1, 6.0) # hızla giderken yakına tık hemen varılmış sayılır
	var before := boat.direction
	# Denizdeyken haritada rota: ada, işaret
	var regions: Array = JSON.parse_string(FileAccess.get_file_as_string("res://planet/planet_regions.json"))
	for region: Dictionary in regions:
		if region["n"] == "Whitby Cross":
			PlanetNavigator.active.set_pin(Vector3(region["d"][0], region["d"][1], region["d"][2]))
	await until(func() -> bool: return PlanetNavigator.active.state == PlanetNavigator.READY, 20.0)
	check(PlanetNavigator.active.wet[0] == 1, "denizden rota: %.0f m" % PlanetNavigator.active.left)
	await frames(10)
	await shot("5b-rota")
	var map: PlanetMap = scene.get_node("DunyaHaritasi")
	await press(KEY_M)
	await real(2.5)
	map.zoom_target = 1.6
	await real(1.5)
	await shot("5c-harita")
	await press(KEY_M)
	await real(0.5)
	await click(Vector2(500, 230) if GameCamera.third_person else Vector2(500, 120))
	check(sail.target != Vector3.ZERO, "denize tık: %.0f m öteye" % metres(sail.target, before))
	await frames(120)
	sail.land_near(boat.direction, 200.0)
	check(sail.state == PlanetSail.LAND, "kıyıya dönüyor (%.0f m)" % metres(boat.direction, sail.shore["land"]))
	await until(func() -> bool: return metres(boat.direction, sail.shore["berth"]) < 22.0, 40.0)
	await shot("6-yanasma")
	sail.give_up()
	await frames(20)
	var spot: Vector3 = sail.shore["land"] * (R + sail.height(sail.shore["land"]))
	if not scene.camera.is_position_behind(spot) and Rect2(100, 100, 1080, 420).has_point(scene.camera.unproject_position(spot)):
		await click(scene.camera.unproject_position(spot))
		check(sail.state == PlanetSail.LAND, "kıyıya gerçek tık: yanaşıyor")
	else:
		sail.land_near(boat.direction, 60.0)
	await until(func() -> bool: return sail.state == PlanetSail.ASHORE, 30.0)
	await frames(200)
	await shot("7-yanasti")
	await until(func() -> bool: return sail.state == PlanetSail.FOOT, 20.0)
	await frames(60)
	await shot("8-indi")
	check(sail.state == PlanetSail.FOOT, "indi")


func hiz() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	await create_timer(3.0).timeout
	var fener: Vector3 = act.shores[0]["land"]
	var out: Vector3 = act.shores[0]["out"]
	await stand(scene.free_spot(coast(sail.moved(fener, out.cross(fener) * 40.0 - out * 30.0), out, 8.0)), out)
	press(PlanetSail.KEY)
	await until(func() -> bool: return sail.driving(), 40.0)
	key(KEY_SHIFT, true)
	sail.steer_to(sail.moved(act.shores[1]["berth"], act.shores[1]["out"] * 20.0))
	var times: Array[float] = []
	var last := Time.get_ticks_usec()
	var start := last
	while last - start < 25e6:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
		if sail.target == Vector3.ZERO:
			sail.steer_to(sail.moved(act.shores[1]["berth"], act.shores[1]["out"] * 20.0))
	key(KEY_SHIFT, false)
	times.sort()
	print("Sürerken: ortanca %.1f ms, %%95 %.1f ms, en uzun %.1f ms (%d kare)" % [times[times.size() / 2], times[int(times.size() * 0.95)], times[-1], times.size()])
