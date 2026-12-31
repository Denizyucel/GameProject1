# Ata binme (planet/planet_ride.gd): binme, sürme, inme ve kuralları.
#   godot --path godot --resolution 1280x720 --fixed-fps 60 -s tools/planet_ride_test.gd -- <klasör> <kurallar | depar | heryer | yol | parkur | hiz> [izo]
# kurallar: gerçek X tuşuyla binip yolda sürer, yoldan çıkar, düşmana yaklaşınca iner; sayıları yazar (başına --headless eklenebilir, ~25 sn).
# depar: gerçek Shift tuşuyla yolda ve yolun dışında depar, bırakınca dörtnal, düşmanın yanından geçerken Shift + tık, deparda inmek (--headless; ~20 sn).
# heryer: gezegenin rastgele 60 yerinde (orman, yamaç, sokak arası, kıyı) X ile çağırır, biner, iner; bir de atın sığmadığı dar geçit (--headless; ~35 sn;
# sonuna bir sayı yazılırsa başka yerler). yol: aynı yolda resimler (TPS; izo: izometrik; ~25 sn). parkur: deneme parkurunda binme, WASD ile sürme, duvarda durma.
# hiz: dörtnalda kare süreleri, tam ekranda (--fixed-fps yerine --disable-vsync ile, tek başına; ~30 sn; yaya: karşılaştırma için at olmadan).

extends SceneTree

var out_dir := ""
var scene: Node3D
var player: PlanetPlayer
var horse: PlanetHorse
var bad := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	GameCamera.third_person = not "izo" in args
	if "hiz" in args:
		await speed()
	elif "depar" in args:
		await dash()
	elif "heryer" in args:
		await everywhere()
	elif "yol" in args:
		await pictures()
	elif "parkur" in args:
		await course()
	else:
		await rules()
	print("Sorun: %d" % bad)
	quit()


func frames(count: int) -> void:
	for i in count:
		await process_frame


func shot(title: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, title])


func check(good: bool, what: String) -> void:
	print(("  tamam  " if good else "  HATA   ") + what)
	bad += 0 if good else 1


func press(code: Key, down := true, up := true) -> void:
	for pressed: bool in [true, false]:
		if (pressed and down) or (not pressed and up):
			var key := InputEventKey.new()
			key.physical_keycode = code
			key.pressed = pressed
			Input.parse_input_event(key)
			await process_frame


## Gerçek sol tık (ekrandaki nokta)
func click(at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = root.get_final_transform() * at
		event.global_position = event.position
		Input.parse_input_event(event)
		await frames(3)


func open_scene(path: String) -> void:
	scene = (load(path) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await frames(5)
	player = scene.player
	horse = player.ride.horse


## ready olana kadar bekle (en çok most kare); kaç kare sürdü, olmadıysa -1
func until(ready: Callable, most: int) -> int:
	for i in most:
		if ready.call():
			return i
		await process_frame
	return -1


func meters(a: Vector3, b: Vector3) -> float:
	return a.distance_to(b) * scene.planet.radius


func road(t: float, side := 0.0) -> Vector3:
	return scene.get_node("Hikaye").route_spot("Coldharbour", "Sessizlik Manastırı", t, Vector2(side, 0))


func rules() -> void:
	await open_scene("res://planet/planet_ride.tscn")
	var story: PlanetStory = scene.get_node("Hikaye")
	story.waiting.clear() # yoldaki düşmanlar karışmasın; kendimiz koyacağız
	for enemy in get_nodes_in_group("dusman"):
		enemy.queue_free()
	scene.has_golem = true
	for i in 2:
		scene.add_minion(scene.free_spot((player.global_position + player.facing * (2.0 + i)).normalized()))
	scene.spawn_golem(scene.free_spot((player.global_position - player.facing * 4.0).normalized()))
	await frames(120)
	print("Binme")
	await press(KEY_X)
	check(await until(func() -> bool: return player.ride.riding(), 600) >= 0, "X: at geldi, bindi")
	await frames(50)
	check(scene.minions.all(func(m: Node3D) -> bool: return m.resting and not m.visible), "iskeletler toprağa çekildi")
	check(scene.golem.resting, "golem toprağa çekildi")
	await player.skeleton.skeleton_updated # kemiklerin çizilen hâli yalnızca burada okunur
	var hips := player.skeleton.global_transform * player.skeleton.get_bone_global_pose(player.skeleton.find_bone("mixamorig_Hips")).origin
	check(hips.distance_to(horse.saddle().origin) < 0.4, "kalçası eyerde (%.2f m)" % hips.distance_to(horse.saddle().origin))
	print("Yolda")
	var from := player.direction
	player.go_to(road(0.3))
	var top := 0.0
	var worst := 0.0 # oyuncunun yeri atınkinden ne kadar ayrılıyor
	for i in 900:
		await process_frame
		top = maxf(top, horse.speed)
		worst = maxf(worst, meters(player.direction, horse.direction))
		if "ayrinti" in OS.get_cmdline_user_args() and i % 20 == 0:
			print("   %d hız %.1f istenen %.1f köşe %d kalan %.1f yol %s eğim %.2f" % [i, horse.speed, horse.want_speed, player.path.size(), meters(horse.direction, player.path[0]) if player.path.size() else 0.0, player.ride.on_road, horse.tilt])
		if player.target == Vector3.ZERO:
			break
	check(top > 7.5, "yolda en yüksek hızı %.1f m/sn, %.0f m gitti" % [top, meters(from, player.direction)])
	check(worst < 0.3, "oyuncu atla birlikte (en çok %.2f m)" % worst)
	await frames(60)
	check(horse.speed < 0.1 and meters(horse.direction, road(0.3)) < 3.0, "hedefte durdu (%.1f m yakınında)" % meters(horse.direction, road(0.3)))
	print("Yolun dışında")
	var far := Vector3.ZERO
	for side: float in [26.0, -26.0, 34.0, -34.0]:
		var at := road(0.3, side)
		if not player.ride.road_at(at, 9.0) and horse.fits(at, horse.facing):
			far = at
			break
	player.go_to(far)
	await until(func() -> bool: return not player.ride.on_road, 400)
	await frames(20) # yoldaki hızından yavaşlasın; daha geç bakılırsa hedefe varmış olur
	top = 0.0
	for i in 40:
		await process_frame
		top = maxf(top, horse.speed)
	check(not player.ride.on_road and top > 4.5 and top < 6.3, "yolun dışında hızı %.1f m/sn (yolda 8, yaya 3)" % top)
	await press(KEY_X)
	check(await until(func() -> bool: return player.ride.state == PlanetRide.FOOT, 300) >= 0, "X: indi")
	check(PlanetMove.open_at(scene.planet, scene.objects, scene.decor, player.direction), "indiği yer boş")
	await frames(60)
	check(horse.buried and not horse.visible, "at gitti")
	await frames(130)
	check(scene.minions.all(func(m: Node3D) -> bool: return m.alive and m.visible) and scene.golem.alive, "iskeletler ve golem yanında kalktı")
	player.place(scene.free_spot(road(0.3, 60.0)))
	await press(KEY_X)
	check(await until(func() -> bool: return player.ride.riding(), 600) >= 0 and not player.ride.road_at(player.direction, 9.0), "yoldan uzakta da geldi, bindi")
	await press(KEY_X)
	await until(func() -> bool: return player.ride.state == PlanetRide.FOOT, 300)
	await frames(60)
	print("Dövüş")
	player.place(scene.free_spot(road(0.12)))
	await frames(10)
	var enemy: PlanetEnemy = scene.add_enemy(road(0.2))
	enemy.wait_time = INF # dolaşmasın: uzağa yürümüşse at görüşünün (5 m) dışından geçiyor, deneme arada bir tutmuyordu
	await press(KEY_X)
	check(await until(func() -> bool: return player.ride.riding(), 600) >= 0, "yeniden bindi")
	var health := player.health
	player.go_to(road(0.24))
	var stopped := await until(func() -> bool: return player.ride.state == PlanetRide.FOOT, 900)
	check(stopped >= 0 and enemy.chasing, "düşman fark edince indi (düşmana %.1f m, can %.0f → %.0f)" % [meters(player.direction, enemy.direction), health, player.health])
	await frames(60)
	check(horse.buried, "at dövüşten çekildi")
	await press(KEY_X)
	check(player.ride.state == PlanetRide.FOOT, "dövüşte binilmiyor")
	await until(func() -> bool: return not enemy.alive, 900)
	print("Düşman %s, oyuncunun canı %.0f" % ["kırıldı" if not enemy.alive else "ayakta", player.health])
	await frames(60)
	for other in get_nodes_in_group("dusman"):
		other.queue_free()
	await frames(3)
	print("Binerken konuşma")
	await press(KEY_X)
	await until(func() -> bool: return player.ride.state == PlanetRide.MOUNT, 600)
	player.ride.get_off() # planet_story.gd converse'ün yaptığı
	check(await until(func() -> bool: return not player.ride.mounted(), 400) >= 0, "binerken istenince oturup hemen indi")
	await frames(60)
	print("Boşlukla inmek, atı göndermek")
	if not horse.buried: # dövüş LEFT_BEHIND'dan yakında bittiyse hâlâ bekliyordur: X onu gönderirdi
		horse.sink(true)
	player.place(road(0.3))
	await frames(5)
	await press(KEY_X)
	await until(func() -> bool: return player.ride.riding(), 600)
	await press(KEY_SPACE)
	check(await until(func() -> bool: return player.ride.state == PlanetRide.FOOT, 300) >= 0 and player.roll_time < 0, "Boşluk: indi, takla atmadı")
	await frames(60)
	check(not horse.buried and horse.visible, "at bekliyor")
	player.go_to(road(0.316))
	await until(func() -> bool: return player.target == Vector3.ZERO, 300)
	await frames(30)
	check(not horse.buried and player.ride.state == PlanetRide.FOOT, "yanından ayrılınca (%.1f m) hâlâ bekliyor" % meters(player.direction, horse.direction))
	await press(KEY_X)
	await frames(60)
	check(horse.buried and not horse.visible and player.ride.state == PlanetRide.FOOT, "beklerken X: at gitti")
	await press(KEY_X)
	await frames(20)
	await press(KEY_X)
	await frames(90)
	check(horse.buried and not horse.visible and not player.ride.mounted() and not player.walking, "gelirken X: vazgeçti, at gitti")
	print("Işınlanma ve ölüm")
	await frames(10)
	await press(KEY_X)
	await until(func() -> bool: return player.ride.riding(), 600)
	player.place(road(0.3))
	check(not player.ride.mounted() and player.feet.active and horse.buried, "ışınlanınca indi")
	await frames(10)
	await press(KEY_X)
	await until(func() -> bool: return player.ride.riding(), 600)
	player.take_damage(1000.0)
	check(not player.alive and not player.ride.mounted(), "at üstünde ölünce yerde")
	await frames(280)
	check(player.alive and player.ride.state == PlanetRide.FOOT, "yeniden kalktı")


func shift(down: bool) -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_SHIFT
	key.physical_keycode = KEY_SHIFT
	key.pressed = down
	Input.parse_input_event(key)
	await process_frame


## count kare sür; [en düşük hız, en yüksek hız, oynayan hareketler]
func ride_on(count: int) -> Array:
	var slow := INF
	var fast := 0.0
	var gaits := {}
	for i in count:
		await process_frame
		slow = minf(slow, horse.speed)
		fast = maxf(fast, horse.speed)
		gaits[String(horse.player.current_animation)] = true
	return [slow, fast, gaits.keys()]


func dash() -> void:
	await open_scene("res://planet/planet_ride.tscn")
	var story: PlanetStory = scene.get_node("Hikaye")
	story.waiting.clear()
	for enemy in get_nodes_in_group("dusman"):
		enemy.queue_free()
	await frames(60)
	await press(KEY_X)
	check(await until(func() -> bool: return player.ride.riding(), 600) >= 0, "X: at geldi, bindi")
	print("Yolda")
	player.go_to(road(0.3))
	await frames(150)
	var seen := await ride_on(30)
	check(seen[1] < 8.1 and seen[2] == ["dortnal"], "Shift'siz %.1f m/sn, %s" % [seen[1], seen[2]])
	await shift(true)
	await frames(60)
	seen = await ride_on(60)
	check(seen[1] > 10.9 and seen[1] < 11.1 and seen[2] == ["depar"] and horse.dash == 1.0, "Shift: %.1f m/sn, %s" % [seen[1], seen[2]])
	await shift(false)
	await frames(50)
	seen = await ride_on(30)
	check(seen[1] < 8.1 and seen[2] == ["dortnal"] and horse.dash == 0.0, "bırakınca %.1f m/sn, %s" % [seen[1], seen[2]])
	await shift(true)
	var there := await until(func() -> bool: return player.target == Vector3.ZERO, 1200)
	await frames(60)
	check(there >= 0 and horse.speed < 0.1 and meters(horse.direction, road(0.3)) < 3.0, "deparla gidince de hedefte durdu (%.1f m yakınında)" % meters(horse.direction, road(0.3)))
	print("Düşmanın yanından")
	player.go_to(road(0.55))
	await frames(100)
	var enemy: PlanetEnemy = scene.add_enemy(scene.free_spot((horse.global_position + horse.facing * 9.0 + horse.facing.cross(horse.direction) * 7.0).normalized()))
	enemy.wait_time = INF
	enemy.set_physics_process(false) # fark etmesin: yalnızca yakında duran bir düşman
	await frames(25)
	var near := meters(horse.direction, enemy.direction)
	check(player.sheath.guard > 0.0, "düşman yakında (%.1f m), Beth tetikte" % near)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.shift_pressed = true
	event.position = root.get_final_transform() * (root.get_visible_rect().size * Vector2(0.5, 0.42))
	event.global_position = event.position
	for down: bool in [true, false]:
		event.pressed = down
		Input.parse_input_event(event.duplicate())
		await frames(3)
	await frames(20)
	check(player.ride.riding() and not player.ride.want_off, "Shift + tık indirmedi: at üstünde Shift depardır")
	enemy.queue_free()
	print("Yolun dışında")
	var far := Vector3.ZERO
	for side: float in [40.0, -40.0, 60.0, -60.0]:
		for t: float in [0.5, 0.45, 0.55]:
			var at := road(t, side)
			if far == Vector3.ZERO and not player.ride.road_at(at, 9.0) and horse.fits(at, horse.facing):
				far = at
	player.go_to(far)
	await until(func() -> bool: return not player.ride.on_road, 600)
	await frames(30)
	var top := 0.0
	for i in 60:
		await process_frame
		if absf(horse.tilt) < 0.2 and player.target != Vector3.ZERO:
			top = maxf(top, horse.speed)
	check(top < 9.1, "yolun dışında Shift: en çok %.1f m/sn" % top)
	print("Deparda inmek")
	await shift(true)
	player.go_to(road(0.35))
	check(await until(func() -> bool: return horse.speed > 10.5, 900) >= 0, "yeniden depar")
	var from := horse.direction
	await press(KEY_SPACE)
	check(await until(func() -> bool: return player.ride.state == PlanetRide.FOOT, 300) >= 0, "Boşluk: %.1f m'de durdu, indi" % meters(from, horse.direction))
	await shift(false)


## Atın çağrılması yola bağlı değil: rastgele yerlerin hepsinde kalkmalı, varılabilir olmalı, inilen yer boş olmalı
func everywhere() -> void:
	await open_scene("res://planet/planet_ride.tscn")
	var story: PlanetStory = scene.get_node("Hikaye")
	story.set_physics_process(false) # hikâye araya girmesin
	story.waiting.clear()
	scene.light.freed = 1.0 # Ravensgate de serbest
	var last := OS.get_cmdline_user_args()[-1]
	seed(int(last) if last.is_valid_int() else 1)
	var tried := 0
	var far := 0
	var steepest := 0.0
	var failed: Array[String] = []
	while tried < 60:
		var middle: Vector3 = story.places.values().pick_random()
		var way := PlanetMove.tangent(middle, Vector3.UP).rotated(middle, randf() * TAU)
		var at: Vector3 = (middle * scene.planet.radius + way * (randf_range(5, 60) if tried % 2 else randf_range(70, 400))).normalized()
		if scene.planet.steepness(at) > PlanetMove.CLIFF:
			continue # uçurumun üstü: oyuncu oraya hiç çıkamaz
		if scene.planet.height_at(at) < PlanetPlayer.SEA_LEVEL + 0.1:
			continue
		if not horse.buried:
			horse.sink(true)
		player.place(scene.free_spot(at))
		await frames(25) # çevresindeki engeller kurulsun
		for enemy in get_nodes_in_group("dusman"):
			enemy.queue_free()
		if not PlanetMove.open_at(scene.planet, scene.objects, scene.decor, player.direction):
			continue
		player.facing = PlanetMove.tangent(player.direction, way)
		tried += 1
		far += 0 if player.ride.road_at(player.direction, 9.0) else 1
		steepest = maxf(steepest, absf(scene.planet.height_at((player.direction * scene.planet.radius + player.facing).normalized()) - scene.planet.height_at(player.direction)))
		await press(KEY_X)
		var fit := not horse.buried and horse.fits(horse.direction, horse.facing)
		var on := await until(func() -> bool: return player.ride.riding() or player.ride.state == PlanetRide.FOOT, 700) >= 0 and player.ride.riding()
		await press(KEY_X)
		await until(func() -> bool: return player.ride.state == PlanetRide.FOOT, 300)
		if not fit or not on or not PlanetMove.open_at(scene.planet, scene.objects, scene.decor, player.direction):
			failed.append("%s (sığdı %s, bindi %s)" % [player.direction, fit, on])
	check(failed.is_empty(), "%d yerin %d'inde geldi, bindi (%d'i yoldan uzak, en dik %.0f°)" % [tried, tried - failed.size(), far, rad_to_deg(atan(steepest))])
	for line in failed:
		print("    " + line)
	print("Sığmadığı yer") # Duskmoor'da iki evin arası, 1,2 m
	if not horse.buried:
		horse.sink(true)
	player.place(Vector3(-0.826137, -0.233491, -0.512815).normalized())
	await frames(25)
	await press(KEY_X)
	await frames(5)
	check(horse.buried and player.ride.state == PlanetRide.FOOT and scene.hud.say_label.text == PlanetRide.NO_ROOM_LINE, "dar geçitte duvara girmiyor: «%s»" % scene.hud.say_label.text)


## Ekranın bu noktasında tıkı tutan bir arayüz parçası var mı
func covered(point: Vector2) -> bool:
	for control: Control in scene.hud.find_children("*", "Control", true, false):
		if control.is_visible_in_tree() and control.mouse_filter == Control.MOUSE_FILTER_STOP and control.get_global_rect().has_point(point):
			print("  (%s noktasını %s örtüyor)" % [point.round(), control.name])
			return true
	return false


func pictures() -> void:
	await open_scene("res://planet/planet_ride.tscn")
	var mode := "tps" if GameCamera.third_person else "izo"
	var story: PlanetStory = scene.get_node("Hikaye")
	story.waiting.clear()
	for enemy in get_nodes_in_group("dusman"):
		enemy.queue_free()
	for i in 3:
		scene.add_minion(scene.free_spot((player.global_position + player.facing * (2.0 + i)).normalized()))
	await frames(100)
	await shot(mode + "-1-yaya")
	await press(KEY_X)
	await until(func() -> bool: return player.ride.state == PlanetRide.MOUNT and player.ride.rider.progress > 0.55, 600)
	await shot(mode + "-2-biniyor")
	await until(func() -> bool: return player.ride.riding(), 600)
	await frames(60)
	await shot(mode + "-3-eyerde")
	# Gerçek fare: yolun 14 m ilerisine tıkla
	var goal := road(0.08 + 14.0 / 440.0)
	var on_screen: Vector2 = scene.camera.unproject_position(scene.planet.surface_point(goal))
	for nearer: float in [12.0, 10.0, 8.0, 6.0]: # can küresinin ya da haritanın altına düşerse tık oyuna geçmez: daha yakınına
		if not covered(on_screen):
			break
		goal = road(0.08 + nearer / 440.0)
		on_screen = scene.camera.unproject_position(scene.planet.surface_point(goal))
	await click(on_screen)
	await until(func() -> bool: return player.target == Vector3.ZERO, 420)
	check(meters(horse.direction, goal) < 2.5, "tıklanan yere sürdü (%.1f m yakınında; ekranda %s)" % [meters(horse.direction, goal), on_screen.round()])
	player.go_to(road(0.36))
	await frames(100)
	await shot(mode + "-4-dortnal")
	await frames(110)
	await shot(mode + "-5-dortnal")
	# Kendi kameramız: yanından, önünden
	var eye := Camera3D.new()
	eye.fov = 40
	scene.add_child(eye)
	eye.make_current()
	scene.hud.visible = false
	for view: Array in [["yan", -5.6, 1.0], ["on", -2.6, 5.0], ["arka", 3.2, -4.6]]:
		for i in 14:
			await process_frame
			var up := horse.direction
			var middle := horse.global_position + up * 1.6
			eye.global_position = middle + horse.facing.cross(up) * view[1] + horse.facing * view[2] + up * 0.5
			eye.look_at(middle, up)
		await shot("%s-6-%s" % [mode, view[0]])
	scene.camera.make_current()
	scene.hud.visible = true
	await press(KEY_X)
	await until(func() -> bool: return player.ride.state == PlanetRide.DISMOUNT and player.ride.rider.progress < 0.5, 300)
	await shot(mode + "-7-iniyor")
	await frames(110)
	await shot(mode + "-8-indi")
	print("Bekleyen ata tık")
	await press(KEY_X)
	await until(func() -> bool: return player.ride.riding(), 900)
	await press(KEY_SPACE)
	await until(func() -> bool: return player.ride.state == PlanetRide.FOOT, 300)
	player.go_to((player.direction * scene.planet.radius - horse.facing * 5.0).normalized()) # atın arkasına
	await until(func() -> bool: return player.target == Vector3.ZERO, 300)
	player.facing = horse.facing
	if GameCamera.third_person:
		scene.camera.ahead = horse.facing
	await frames(60)
	var spot: Vector2 = scene.camera.unproject_position(horse.global_position + horse.direction * 1.3)
	await click(spot + Vector2(0, 400) if spot.y < 300 else spot - Vector2(0, 260)) # atın çok uzağı
	check(player.ride.state == PlanetRide.FOOT, "atın uzağına tık bindirmiyor")
	await until(func() -> bool: return player.target == Vector3.ZERO, 400)
	await frames(40)
	spot = scene.camera.unproject_position(horse.global_position + horse.direction * 1.3)
	await shot(mode + "-9-bekliyor")
	await click(spot)
	check(await until(func() -> bool: return player.ride.riding(), 700) >= 0, "ata tıklayınca bindi (ekranda %s)" % spot.round())


func speed() -> void:
	await open_scene("res://planet/planet_ride.tscn")
	root.mode = Window.MODE_FULLSCREEN
	await create_timer(3.0).timeout
	var on_foot := "yaya" in OS.get_cmdline_user_args() # karşılaştırma: at yok, aynı yol aynı hızda
	if on_foot:
		horse.sink(true)
		player.move_speed = PlanetRide.ROAD_SPEED
	else:
		await press(KEY_X)
		await until(func() -> bool: return player.ride.riding(), 2000)
	for enemy in get_nodes_in_group("dusman"):
		enemy.queue_free()
	(scene.get_node("Hikaye") as PlanetStory).waiting.clear()
	await create_timer(1.0).timeout
	player.go_to(road(0.42))
	var times: Array[float] = []
	var clock := Time.get_ticks_usec()
	var from := player.direction
	while player.target != Vector3.ZERO and times.size() < 4000:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - clock) / 1000.0)
		clock = now
	var worst := times.duplicate()
	worst.sort()
	print("%s, %s: %.0f m, %d kare; ortanca %.1f ms, %%95 %.1f ms, en uzun %.1f / %.1f / %.1f ms; 33 ms'den uzun %d" % ["TPS" if GameCamera.third_person else "izometrik", root.size,
		meters(from, player.direction), times.size(), worst[worst.size() / 2], worst[int(worst.size() * 0.95)], worst[-1], worst[-2], worst[-3],
		times.filter(func(t: float) -> bool: return t > 33.0).size()])
	for i in times.size():
		if times[i] > 24.0:
			print("  %.1f ms: %d. kare (%.2f sn)" % [times[i], i, times.slice(0, i).reduce(func(sum: float, t: float) -> float: return sum + t, 0.0) / 1000.0])


func course() -> void:
	await open_scene("res://planet/planet_course.tscn")
	await frames(40)
	var ground: PlanetCourseFloor = scene.ground
	await press(KEY_X)
	check(await until(func() -> bool: return player.ride.riding(), 600) >= 0, "parkurda bindi")
	print("WASD")
	for code: Key in [KEY_W, KEY_D, KEY_S, KEY_A]:
		horse.place(ground.way(Vector2(0, 9.5)), ground.world_point(Vector2(3, 9.5)))
		await frames(3)
		await press(code, true, false)
		var before := horse.direction
		await frames(100)
		var asked := player.keyboard_direction()
		var off := rad_to_deg(horse.facing.angle_to(asked)) if asked != Vector3.ZERO else 180.0
		await press(code, false, true)
		check(meters(before, horse.direction) > 2.0, "%s: %.1f m gitti, istenen yönden %.0f° ayrı" % [OS.get_keycode_string(code), meters(before, horse.direction), off])
		await frames(20)
	print("Engel ve kenar") # yokuşun korkuluğuna ve döşemenin kenarına doğru
	for run: Array in [[Vector2(0, -4), Vector2(0, -20)], [Vector2(14, 9), Vector2(40, 9)]]:
		horse.place(ground.way(run[0]), ground.world_point(run[1]))
		player.target = ground.way(run[1])
		player.path = PackedVector3Array([player.target]) # yol aramadan, dosdoğru
		await frames(240)
		var at := ground.flat(horse.direction)
		check(PlanetMove.open_at(scene.planet, scene.objects, scene.decor, horse.direction), "%s → %s: (%.1f, %.1f)'de durdu, içine girmedi" % [run[0], run[1], at.x, at.y])
	await press(KEY_X)
	check(await until(func() -> bool: return player.ride.state == PlanetRide.FOOT, 300) >= 0, "indi")
