# Altın at (planet/planet_horse_quest.gd, planet_gilt_horse.gd): mührü kırılır, ruhu koşup gider, kararmış bedeninde köz yanar, yanına gelir, Ruh Kıran biner.
#   godot --path godot --resolution 1280x720 --fixed-fps 60 -s tools/planet_gilt_horse_test.gd -- <klasör> <sahne | yasak | fener | hiz> [izo]
# sahne: Coldharbour'dan yürür, gerçek tıkla vurur, resimler (--headless ile yalnızca kurallar; ~25 sn).
# yasak: atın giremediği yerler (Ravensgate, mahzen, kulenin avlusu). fener: Act I'in son yolu ve tekne (ikisi de --headless; ~25 sn).
# hiz: kırılma ve kalkış anlarındaki kare süreleri, tam ekranda (--fixed-fps yerine --disable-vsync ile, tek başına).

extends SceneTree

var out_dir := ""
var scene: Node3D
var player: PlanetPlayer
var quest: PlanetHorseQuest
var bad := 0
var drawn := DisplayServer.get_name() != "headless"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	GameCamera.third_person = not "izo" in args
	if "yasak" in args:
		await forbidden()
	elif "fener" in args:
		await lighthouse()
	elif "hiz" in args:
		await speed()
	else:
		await story()
	print("Sorun: %d" % bad)
	quit()


func frames(count: int) -> void:
	for i in count:
		await process_frame


func shot(title: String) -> void:
	if drawn:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, title, "" if GameCamera.third_person else "_izo"])


func check(good: bool, what: String) -> void:
	print(("  tamam  " if good else "  HATA   ") + what)
	bad += 0 if good else 1


func press(code: Key) -> void:
	for pressed: bool in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = code
		key.pressed = pressed
		Input.parse_input_event(key)
		await process_frame


func click(at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = root.get_final_transform() * at
		event.global_position = event.position
		Input.parse_input_event(event)
		await frames(3)


func open_scene(act := 1) -> void:
	if scene:
		scene.free()
		await frames(2)
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.start_act = act
	root.add_child(scene)
	current_scene = scene
	await frames(5)
	player = scene.player
	quest = scene.get_node("AltinAtGorevi")


func until(ready: Callable, most: int) -> int:
	for i in most:
		if ready.call():
			return i
		await process_frame
	return -1


func meters(a: Vector3, b: Vector3) -> float:
	return a.distance_to(b) * scene.planet.radius


func road(t: float) -> Vector3:
	return scene.get_node("Hikaye").route_spot("Coldharbour", "Sessizlik Manastırı", t, Vector2.ZERO)


func story() -> void:
	await open_scene()
	check(player.ride.horse == null, "başta at yok")
	await press(KEY_X)
	check(player.ride.state == PlanetRide.FOOT, "X bir şey yapmıyor")
	scene.get_node("Hikaye").waiting.clear()
	scene.stand(road(0.1), road(0.165) - road(0.1))
	await until(func() -> bool: return quest.statue != null, 120)
	for i in 2:
		scene.add_minion(scene.free_spot((player.global_position - player.facing * (2.0 + i)).normalized()))
	await frames(90)
	await shot("1_uzaktan")
	var statue := quest.statue
	check(statue != null and scene.planet.type_at(statue.direction) in PlanetRide.ROAD_TYPES, "altın at yolun üstünde")
	check(PlanetMove.open_at(scene.planet, scene.objects, scene.decor, statue.direction), "yeri boş")
	player.go_to((statue.global_position - statue.facing * 6.0 + statue.facing.cross(statue.direction) * 2.5).normalized())
	await until(func() -> bool: return player.target == Vector3.ZERO, 900)
	check(scene.quests.is_open(PlanetHorseQuest.QUEST), "yaklaşınca görev açıldı")
	await frames(150)
	check(statue.health == PlanetGiltHorse.HEALTH, "iskeletler ona vurmuyor")
	await shot("2_yakin")
	if drawn: # çevresinden de bak
		var side := (statue.global_position + statue.facing.cross(statue.direction) * 4.5 + statue.facing * 1.5).normalized()
		player.place(side)
		player.facing = PlanetMove.tangent(side, statue.global_position - player.global_position)
		player.apply_transform()
		scene.camera.ahead = player.facing
		scene.camera.snap()
		await frames(40)
		await shot("3_yandan")
	for i in 12:
		if player.attack_target:
			break
		if drawn:
			await click(scene.camera.unproject_position(statue.global_position + statue.direction * 1.2))
		else:
			player.attack_target = statue
		await frames(5)
	check(player.attack_target == statue, "tıkla kovalıyor")
	await until(func() -> bool: return statue.health <= 20.0, 900)
	await frames(12)
	await shot("4_catlak")
	await until(func() -> bool: return not statue.alive, 900)
	check(quest.done, "mührü kırıldı")
	var horse: PlanetHorse = scene.find_children("*", "PlanetHorse", true, false)[0] if scene.find_children("*", "PlanetHorse", true, false) else null
	if horse == null:
		for node in get_nodes_in_group("at"):
			horse = node
	var longest := 0
	var before := Time.get_ticks_usec()
	for i in 330:
		await process_frame
		var now := Time.get_ticks_usec()
		if not i in [7, 21, 46, 81, 131]:
			longest = maxi(longest, now - before)
		if i in [6, 20, 45, 80, 130]:
			await shot("5_kirilma_%03d" % i)
		before = Time.get_ticks_usec()
		if i == 30:
			check(horse != null and horse.visible and horse.posed and horse.heat == 0.0, "kararmış bedeni donduğu duruşta kaldı")
	print("  kırılmada en uzun kare %.1f ms" % (longest / 1000.0))
	check(player.ride.horse == horse or player.ride.horse == null, "at henüz ortada yok")
	await shot("5_koz_yaniyor")
	check(await until(func() -> bool: return player.ride.horse != null, 400) >= 0, "közü yandı, doğruldu (%.1f m ötede)" % meters(horse.direction, player.direction))
	check(await until(func() -> bool: return meters(horse.direction, player.direction) < PlanetHorseQuest.COME + 0.3, 480) >= 0, "kendiliğinden yanına geldi (%.1f m)" % meters(horse.direction, player.direction))
	check(scene.quests.is_done(PlanetHorseQuest.QUEST), "görev bitti")
	await frames(20)
	await shot("6_kalkti")
	await frames(130)
	await press(KEY_X)
	check(await until(func() -> bool: return player.ride.riding(), 600) >= 0, "ilk X göndermiyor, bindiriyor")
	player.go_to(road(0.26))
	await frames(110)
	await shot("7_surus")
	await press(KEY_X)
	await until(func() -> bool: return player.ride.state == PlanetRide.FOOT, 300)
	await frames(60)
	check(horse.buried, "sonraki X gönderiyor")
	await until(func() -> bool: return not is_instance_valid(statue), 300)
	check(not is_instance_valid(statue), "kabuk ve ruh silindi")


## Atla oraya git; bir yerde inince (ya da varınca) döner
func ride_to(at: Vector3, most: int) -> void:
	player.go_to(at)
	for i in most:
		await process_frame
		if player.ride.state == PlanetRide.FOOT or meters(player.direction, at) < 3.0:
			return
		if i % 60 == 59 and player.target == Vector3.ZERO:
			player.go_to(at)


func mount_at(at: Vector3, toward: Vector3) -> bool:
	scene.stand(at, toward - at)
	await frames(5)
	await press(KEY_X)
	return await until(func() -> bool: return player.ride.riding(), 700) >= 0


func quiet() -> void:
	for enemy in get_nodes_in_group("dusman"):
		enemy.queue_free()
	await frames(2)


func forbidden() -> void:
	print("Ravensgate (bölüm 3)")
	await open_scene(3)
	var places: Dictionary = scene.get_node("Hikaye").places
	var capital: PlanetCapital = scene.get_node("Perde2").capital
	capital.placed = true # düşmanlar karışmasın
	check(player.ride.horse != null, "Act II'de at onun")
	check(await mount_at(capital.spot(Vector2(12, -165)), capital.spot(Vector2(12, -120))), "yolda bindi")
	await ride_to(capital.spot(Vector2(10, -60)), 1500)
	await frames(60)
	var left := meters(player.direction, places["Ravensgate"])
	check(player.ride.state == PlanetRide.FOOT and player.ride.horse.buried and left > 95.0 and left < 125.0, "şehrin girişinde indi (ortasına %.0f m)" % left)
	player.place(scene.free_spot(capital.spot(Vector2(4.5, -12))))
	await press(KEY_X)
	await frames(5)
	check(player.ride.state == PlanetRide.FOOT and scene.no_ride_line(player.direction) != "", "şehirde gelmiyor: %s" % scene.no_ride_line(player.direction))
	scene.light.freed = 1.0
	check(scene.no_ride_line(player.direction) == "", "şehir kurtulunca serbest")
	print("Mahzen (bölüm 7) ve kule (bölüm 8)")
	await open_scene(7)
	await frames(30)
	check(scene.no_ride_line(player.direction) != "", "mahzende: %s" % scene.no_ride_line(player.direction))
	await press(KEY_X)
	await frames(5)
	check(player.ride.state == PlanetRide.FOOT, "gelmiyor")
	await open_scene(8)
	await frames(30)
	var four: PlanetActFour = scene.get_node("Perde4")
	await quiet()
	four.set_physics_process(false)
	var gate: Vector3 = four.tower.gate()
	var city: Vector3 = scene.get_node("Hikaye").places["Ravensgate"]
	var out: Vector3 = (gate * scene.planet.radius + PlanetMove.tangent(gate, (city - gate) * scene.planet.radius) * 45.0).normalized()
	check(await mount_at(out, gate), "kulenin yolunda bindi")
	await ride_to(four.tower.spot(Vector2(0, 5)), 1500)
	await frames(60)
	check(player.ride.state == PlanetRide.FOOT and player.ride.horse.buried, "avlunun önünde indi (ortasına %.0f m): %s" % [meters(player.direction, four.tower.spot(Vector2.ZERO)), scene.no_ride_line(player.direction)])


func lighthouse() -> void:
	await open_scene(2)
	var places: Dictionary = scene.get_node("Hikaye").places
	var two: PlanetActTwo = scene.get_node("Perde2")
	var path := func(t: float) -> Vector3: return scene.get_node("Hikaye").route_spot("Sessizlik Manastırı", "Son Işık Feneri", t, Vector2.ZERO)
	await quiet()
	check(await mount_at(path.call(0.2), path.call(0.5)), "manastırdan sonra çağrıldı ve bindi")
	var fast := 0
	var all := 0
	var ahead := 0.28
	for i in 2400:
		if ahead > 0.95:
			break
		if i % 20 == 0: # oyuncu gibi: hep yolun biraz ilerisine tıklar
			player.go_to(road_near(path, ahead))
		await process_frame
		all += 1
		fast += 1 if player.ride.on_road else 0
		if meters(player.direction, road_near(path, ahead)) < 9.0:
			ahead += 0.05
	check(fast > all * 0.8, "yolun %%%d'inde hızlı, %d sn" % [100 * fast / all, all / 60])
	two.armed = true
	await ride_to(two.shores[PlanetActTwo.HOME]["land"], 2400)
	print("  kıyıya %.1f m, tekneye %.1f m, durum %d, açık %s" % [meters(player.direction, two.shores[PlanetActTwo.HOME]["land"]), meters(player.direction, two.boat.direction), player.ride.state, two.armed])
	check(await until(func() -> bool: return two.sailing, 900) >= 0 and not player.ride.mounted(), "teknenin başında indi, tekne kalktı")
	await until(func() -> bool: return not two.sailing, 2400)
	check(two.side == PlanetActTwo.GOLD and player.ride.horse.buried, "öteki kıyıda, at toprakta")
	var coast := func(t: float) -> Vector3: return scene.get_node("Hikaye").route_spot("Sisli Koy Feneri", "Nettlecombe", t, Vector2.ZERO)
	player.place(scene.free_spot(coast.call(0.09)))
	await press(KEY_X)
	check(await until(func() -> bool: return player.ride.riding(), 700) >= 0, "Sisli Koy'da yeniden çağrıldı")


## Rotanın o yerinde boyalı yolun ortası
func road_near(path: Callable, t: float) -> Vector3:
	var sum := Vector3.ZERO
	for side in range(-14, 15):
		var at: Vector3 = scene.get_node("Hikaye").route_spot("Sessizlik Manastırı", "Son Işık Feneri", t, Vector2(side, 0))
		if scene.planet.type_at(at) in PlanetRide.ROAD_TYPES:
			sum += at
	return sum.normalized() if sum else path.call(t)


## Kare süreleri: durgunken, kırılırken (3 sn), kemikler kalkarken (2 sn)
func speed() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	await open_scene()
	scene.get_node("Hikaye").waiting.clear()
	scene.stand(road(0.15), road(0.165) - road(0.15))
	await create_timer(3.0).timeout
	await measure("atın yanında", 2.0)
	quest.statue.hit(player.global_position, 10.0)
	await measure("çatlak", 1.0)
	var start := Time.get_ticks_usec()
	quest.statue.hit(player.global_position, 100.0)
	print("  kırılmanın kodu %.1f ms" % ((Time.get_ticks_usec() - start) / 1000.0))
	await measure("kırılma", 3.0)
	await until(func() -> bool: return player.ride.horse != null, 2000)
	await measure("kalkış", 2.0)


func measure(what: String, seconds: float) -> void:
	var times: Array[float] = []
	var start := Time.get_ticks_usec()
	var last := start
	while last - start < seconds * 1e6:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	var worst := times.find(times.max())
	times.sort()
	print("  %-14s orta %.1f ms, en uzun %.1f (%d. kare), ikinci %.1f" % [what, times[times.size() / 2], times[-1], worst, times[-2]])
