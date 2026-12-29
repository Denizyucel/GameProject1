# Köz atı oyunun başında hazır (planet/planet_waiting_horse.gd) ve atın gidebildiği / gidemediği yerler.
#   godot --path godot --resolution 1280x720 --fixed-fps 60 -s tools/planet_waiting_horse_test.gd -- <klasör> <sahne | yol | yasak | fener> [izo]
# sahne: oyunun başında at kütüphanenin yanında mı, ipucu, X ile ve gerçek tıkla binme, uzaklaşınca, resimler (--headless ile yalnızca kurallar; ~15 sn).
# yol: Kül Yolu'nun dik yamacını atla iner, çıkar (--headless; ~10 sn). yasak: atın giremediği yerler (Ravensgate, mahzen, kulenin avlusu).
# fener: Act I'in son yolu ve tekne (ikisi de --headless; ~25 sn).

extends SceneTree

var out_dir := ""
var scene: Node3D
var player: PlanetPlayer
var waiting: PlanetWaitingHorse
var bad := 0
var drawn := DisplayServer.get_name() != "headless"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	GameCamera.third_person = not "izo" in args
	if "yasak" in args:
		await forbidden()
	elif "yol" in args:
		await ash_road()
	elif "fener" in args:
		await lighthouse()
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
	waiting = scene.get_node("BekleyenAt")


func until(ready: Callable, most: int) -> int:
	for i in most:
		if ready.call():
			return i
		await process_frame
	return -1


func meters(a: Vector3, b: Vector3) -> float:
	return a.distance_to(b) * scene.planet.radius


## Kül Yolu'nda, kütüphanenin ortasından m metre
func ash(m: float) -> Vector3:
	var places: Dictionary = scene.get_node("Hikaye").places
	return scene.get_node("Hikaye").route_spot("St. Aldric Manastırı", "Coldharbour", m / (places["St. Aldric Manastırı"].angle_to(places["Coldharbour"]) * scene.planet.radius), Vector2.ZERO)


## Kül Yolu'nda boyalı yol yok, köye inen yamaç 45-48°: at yine de çağrılır, takılmadan iner ve çıkar
func ash_road() -> void:
	for run: Array in [[325.0, 390.0], [385.0, 335.0]]:
		await open_scene()
		scene.get_node("Hikaye").waiting.clear()
		waiting.skip()
		check(await mount_at(ash(run[0]), ash(run[1])), "Kül Yolu'nda çağrıldı ve bindi")
		await quiet()
		var side: float = signf(run[1] - run[0])
		var here: float = run[0]
		var time := 0
		while time < 1800 and (run[1] - here) * side > 0.0:
			if time % 20 == 0: # oyuncu gibi: hep yolun biraz ilerisine tıklar
				player.go_to(ash(here + side * 16.0))
			await process_frame
			time += 1
			here = scene.get_node("Hikaye").places["St. Aldric Manastırı"].angle_to(player.direction) * scene.planet.radius
		check(time < 1800 and player.ride.riding(), "%.0f. metreden %.0f. metreye %.0f sn'de" % [run[0], here, time / 60.0])


func story() -> void:
	await open_scene()
	scene.get_node("Hikaye").waiting.clear()
	await frames(5)
	var horse := player.ride.horse
	check(horse != null and not horse.buried and horse.visible, "at baştan oyuncunun ve ortada")
	check(meters(horse.direction, player.direction) < 10.0, "doğuşun yanında (%.1f m)" % meters(horse.direction, player.direction))
	check(horse.fits(horse.direction, horse.facing), "yeri boş")
	await frames(30)
	await shot("1_ilk_goruntu")
	await until(func() -> bool: return waiting.told, 400)
	check(scene.hud.say_label.text == PlanetWaitingHorse.SEEN_LINE and scene.hud.whisper_label.text == PlanetWaitingHorse.MOUNT_HINT, "Ruh Kıran onu tanıdı, ipucu çıktı («%s» · «%s»)" % [scene.hud.say_label.text, scene.hud.whisper_label.text])
	await frames(60)
	await shot("2_ipucu")
	await press(KEY_X)
	check(await until(func() -> bool: return player.ride.riding(), 600) >= 0, "ilk X göndermiyor, bindiriyor")
	await frames(2)
	check(waiting.done and scene.hud.whisper_label.text == PlanetWaitingHorse.RIDE_HINT, "binince ikinci ipucu")
	player.go_to(ash(40.0))
	await frames(110)
	await shot("3_surus")
	await press(KEY_X)
	await until(func() -> bool: return player.ride.state == PlanetRide.FOOT, 300)
	await frames(60)
	check(horse.buried, "sonraki X gönderiyor")
	print("Tıkla")
	await open_scene()
	scene.get_node("Hikaye").waiting.clear()
	await frames(40)
	horse = player.ride.horse
	for i in 5:
		if player.ride.state != PlanetRide.FOOT:
			break
		await click(scene.camera.unproject_position(horse.global_position + horse.direction * 1.2))
		await frames(5)
	check(await until(func() -> bool: return player.ride.riding(), 600) >= 0, "ata tıklayınca biniyor")
	print("Binmeden uzaklaşınca")
	await open_scene()
	scene.get_node("Hikaye").waiting.clear()
	await frames(5)
	horse = player.ride.horse
	await quiet() # ilk düşmanlar tam orada
	scene.stand(ash(90.0), ash(100.0) - ash(90.0))
	await until(func() -> bool: return waiting.told, 400)
	check(horse.buried and scene.hud.whisper_label.text == scene.HORSE_HINT, "at toprağa döndü, X ipucu çıktı")
	await press(KEY_X)
	check(await until(func() -> bool: return player.ride.riding(), 700) >= 0, "X: Kül Yolu'nda yanına geldi, bindi")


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
