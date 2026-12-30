# Haritadaki işareti ve kırmızı rotayı dener (planet_navigator.gd, planet_route.gd).
# "kurallar": gerçek M ve tıklarla işaret koyma, taşıma, kaldırma; sürükleme ve çift tık işareti bozmuyor; deniz; rota yürüdükçe kısalıyor,
#   sapınca yenileniyor, varınca bitiyor; tekneli rota; karadan yolu olmayan ada; içerideyken gizli; kayıt; aramanın süresi. ~15 sn:
#   godot --headless --path godot -s tools/planet_pin_test.gd -- <klasör> kurallar
# "resim": iki haritanın görüntüleri, iki kamerada (~25 sn):
#   godot --path godot --resolution 1280x720 -s tools/planet_pin_test.gd -- <klasör> resim

extends SceneTree

var out_dir: String
var world: Node3D
var player: PlanetPlayer
var map: PlanetMap
var navigator: PlanetNavigator
var places: Dictionary
var failed := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	world = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	await wait(20)
	TranslationServer.set_locale("tr")
	player = world.player
	map = world.get_node("DunyaHaritasi")
	navigator = world.get_node("Navigasyon")
	places = (world.get_node("Hikaye") as PlanetStory).places
	if args.size() > 1 and args[1] == "resim":
		await pictures()
	else:
		await rules()
		print("SONUÇ: %s" % ("hepsi tamam" if failed == 0 else "%d HATA" % failed))
	world.free() # süren arama varsa bitmesini bekler
	quit(failed)


func rules() -> void:
	check("baştan işaret yok", navigator.pin == Vector3.ZERO and navigator.progress().is_empty())
	press(KEY_M)
	await wait(3)
	# İşaret koy: Coldharbour'un işaretine tık (en uzak yakınlıkta da görünsün diye harita oraya çevrilir)
	var village: Vector3 = places["Coldharbour"]
	aim(village)
	await wait(2)
	var third_person := GameCamera.third_person
	var began := Time.get_ticks_msec()
	click(map.to_map(village) + Vector2(3, 2))
	check("yerin işaretine tık o yerin ortasını seçer", navigator.pin.is_equal_approx(village))
	var slowest := await until_found()
	print("  ilk rota %d ms sonra geldi (ağ %.0f ms, arama %.1f ms); bu sırada en uzun kare %.0f ms" % [Time.get_ticks_msec() - began, navigator.route.build_ms, navigator.route.search_ms, slowest])
	check("oyun durmuşken rota bulunur (%d m, kuş uçuşu %d m)" % [navigator.left, metres(player.direction, village)], paused and navigator.state == PlanetNavigator.READY and navigator.left > metres(player.direction, village) and navigator.left < 600.0)
	await wait(2)
	check("rota oyuncudan işarete", navigator.points[0].is_equal_approx(player.direction) and navigator.points[-1].is_equal_approx(village))
	check("durum yazısı «%s»" % map.status.text, map.status.text.begins_with("Rota: "))

	# Sürükleme işareti oynatmaz; tık taşır; çift tık kaldırmaz; işarete tık kaldırır
	mouse(Vector2(500, 300), true)
	move(Vector2(500, 300), Vector2(560, 330))
	mouse(Vector2(560, 330), false)
	check("sürüklemek işaret koymaz", navigator.pin.is_equal_approx(village))
	aim(village)
	await wait(2)
	var other := land_near(village, 60.0)
	click(map.to_map(other))
	check("başka yere tık işareti taşır (%.1f m şaştı)" % metres(navigator.pin, other), metres(navigator.pin, other) < 3.0)
	mouse(map.to_map(other), true, true)
	mouse(map.to_map(other), false)
	check("çift tıkın ikincisi işareti kaldırmaz", navigator.pin != Vector3.ZERO)
	click(map.to_map(navigator.pin) - Vector2(0, 14))
	check("işaretin kendisine tık kaldırır", navigator.pin == Vector3.ZERO and navigator.points.is_empty())
	await wait(2)
	check("durum yazısı silinir", map.status.text == "")

	# Deniz ve gezegenin dışı
	var sea := sea_near(places["Son Işık Feneri"])
	aim(sea)
	await wait(2)
	click(map.to_map(sea))
	await wait(1)
	check("denize işaret konmaz («%s»)" % map.status.text, navigator.pin == Vector3.ZERO and map.status.text == PlanetMap.SEA_TEXT)
	map.zoom = 1.0
	map.zoom_target = 1.0
	click(Vector2(20, 360))
	check("gezegenin dışına tık bir şey yapmaz", navigator.pin == Vector3.ZERO)
	click((world.hud.get_node("KameraSecimi") as Control).get_global_rect().get_center())
	check("haritanın altındaki kamera düğmesine basılmaz", GameCamera.third_person == third_person)
	navigator.clear_pin()

	# Karadan yolu olmayan ada: işaret kalır, şerit yok
	aim(places["Whitby Cross"])
	click(map.marks.size * 0.5)
	await until_found()
	await wait(2)
	check("ada: «%s», şerit yok (arama %.1f ms)" % [map.status.text, navigator.route.search_ms], navigator.state == PlanetNavigator.NO_WAY and navigator.strips().is_empty() and map.status.text == PlanetMap.NO_WAY_TEXT)
	# Act II'nin kasabası: hikâyedeki gibi tekneyle
	navigator.set_pin(places["Nettlecombe"])
	await until_found()
	await wait(2)
	var act_two: PlanetActTwo = world.get_node("Perde2")
	check("Nettlecombe: «%s» (arama %.1f ms)" % [map.status.text, navigator.route.search_ms], map.status.text.ends_with("tekneyle") and navigator.sea > 0 and navigator.points[navigator.sea].is_equal_approx(act_two.shores[0]["land"]) and navigator.points[navigator.sea + 1].is_equal_approx(act_two.shores[1]["land"]))

	# Kayıt: aynı işaret geri gelir; işaretsiz (eski) kayıt da olur
	var save: PlanetSave = world.get_node("Kayit")
	var kept: Dictionary = JSON.parse_string(JSON.stringify(save.state(), "", true, true))
	var pin := navigator.pin
	navigator.clear_pin()
	navigator.restore(kept["pin"])
	check("kayıttan aynı işaret (%.3f m fark)" % metres(navigator.pin, pin), metres(navigator.pin, pin) < 0.01)
	navigator.clear_pin()
	navigator.restore({}.get("pin", []))
	check("işareti olmayan kayıt", navigator.pin == Vector3.ZERO)

	# Oyunda: yürüdükçe kısalır, sapınca yenilenir, varınca biter
	press(KEY_M)
	await wait(2)
	navigator.set_pin(village)
	await until_found()
	var full := navigator.left
	var trail := navigator.points.duplicate()
	for i in range(1, 12):
		stand(trail[i])
		await look()
	check("yürüdükçe kısalır (%d → %d m, %d nokta kaldı)" % [full, navigator.left, navigator.points.size()], navigator.left < full - 80.0 and navigator.points[0].is_equal_approx(player.direction) and navigator.points.size() <= trail.size() - 9)
	var searches := navigator.asked_at
	var ahead := PlanetMove.tangent(player.direction, village)
	var aside: Vector3 = (player.direction * world.planet.radius + player.direction.cross(ahead) * 45.0).normalized()
	stand(aside)
	await look()
	await until_found()
	check("45 m sapınca bulunduğu yerden yeniden aranır", navigator.asked_at > searches and navigator.points[0].is_equal_approx(aside))
	world.hud.get_node("Harita").cave = true
	await look()
	check("içerideyken rota gizli, işaret duruyor", navigator.indoors() and navigator.pin != Vector3.ZERO and map.status_text() == PlanetMap.INDOORS_TEXT)
	world.hud.get_node("Harita").cave = false
	stand(land_near(village, 8.0))
	await look()
	check("varınca işaret kalkar («%s»)" % world.hud.whisper_label.text, navigator.pin == Vector3.ZERO and navigator.state == PlanetNavigator.NONE and world.hud.whisper_label.text == PlanetNavigator.ARRIVED_LINE)
	# Tekneden inince rota sürer: ötede inilen kıyıdan başlar
	act_two.side = PlanetActTwo.HOME
	stand(act_two.shores[0]["land"])
	navigator.set_pin(places["Nettlecombe"])
	await until_found()
	stand(act_two.shores[1]["land"])
	await look()
	check("tekneden inince rota karada sürer (%d m)" % navigator.left, navigator.sea == -1 and navigator.state == PlanetNavigator.READY and navigator.left < 600.0)


func pictures() -> void:
	press(KEY_M)
	navigator.set_pin(places["Coldharbour"])
	await until_found()
	aim(player.direction)
	await shot("1-harita-koy")
	navigator.set_pin(places["Nettlecombe"])
	await until_found()
	aim((places["Son Işık Feneri"] + places["Nettlecombe"]).normalized())
	map.zoom = 1.0
	map.zoom_target = 1.0
	await shot("2-harita-tekne")
	aim(places["Nettlecombe"])
	map.zoom = 4.5
	map.zoom_target = 4.5
	await shot("3-harita-yakin")
	navigator.set_pin(places["Whitby Cross"])
	await until_found()
	aim(places["Whitby Cross"])
	map.zoom = 2.2
	map.zoom_target = 2.2
	await shot("4-harita-ada")
	press(KEY_M)
	navigator.set_pin(places["Coldharbour"])
	await until_found()
	await create_timer(0.5).timeout
	await shot("5-kucuk-harita")
	var trail := navigator.points.duplicate()
	GameCamera.third_person = true
	await visit(trail[20], "6-yolda-tps")
	GameCamera.third_person = false
	await visit(trail[-5], "7-koyde")
	navigator.set_pin(places["Nettlecombe"])
	await visit((world.get_node("Perde2") as PlanetActTwo).shores[0]["land"] * 1.0, "8-tekne-kiyisi", 14.0)
	navigator.set_pin(places["Ravensgate"])
	await visit(places["Nettlecombe"], "9-kasabada")
	GameCamera.third_person = false


## Oyuncuyu oraya götür (away m berisine), rota yenilensin, görüntüsünü al
func visit(at: Vector3, title: String, away := 0.0) -> void:
	var back := PlanetMove.tangent(at, places["Sessizlik Manastırı"] - at) * away
	world.stand((at * world.planet.radius + back).normalized(), navigator.points[-1] - at if navigator.points else player.facing)
	await create_timer(1.6).timeout
	await until_found()
	await create_timer(0.3).timeout
	await shot(title)


## Arama bitene kadar bekle; bu sıradaki en uzun kareyi (ms) döndürür
func until_found() -> float:
	var slowest := 0.0
	var began := Time.get_ticks_msec()
	while navigator.state == PlanetNavigator.SEARCHING and Time.get_ticks_msec() - began < 8000:
		var before := Time.get_ticks_usec()
		await process_frame
		slowest = maxf(slowest, (Time.get_ticks_usec() - before) / 1000.0)
	return slowest


## Navigasyonun oyuncuya bakması için gereken gerçek süre
func look() -> void:
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < PlanetNavigator.LOOK_EVERY + 30:
		await process_frame


func stand(at: Vector3) -> void:
	player.direction = at
	player.apply_transform()


## Haritayı bu yere çevir (sürüklemiş gibi)
func aim(at: Vector3) -> void:
	map.flying = false
	map.zoom_target = maxf(map.zoom_target, 1.9)
	map.zoom = map.zoom_target
	map.look_at_place(at)
	map.update_view()


func metres(a: Vector3, b: Vector3) -> float:
	return a.distance_to(b) * world.planet.radius


func land_near(at: Vector3, away: float) -> Vector3:
	return around(at, away, func(h: float) -> bool: return h > 2.0)


func sea_near(at: Vector3) -> Vector3:
	return around(at, 220.0, func(h: float) -> bool: return h < -2.0)


func around(at: Vector3, away: float, fits: Callable) -> Vector3:
	var east := PlanetMove.tangent(at, Vector3.UP)
	for k in 24:
		var there: Vector3 = (at * world.planet.radius + east.rotated(at, TAU * k / 24) * away).normalized()
		if fits.call(world.planet.height_at(there)):
			return there
	return at


func check(what: String, ok: bool) -> void:
	print("%s %s" % ["  tamam:" if ok else "  HATA: ", what])
	if not ok:
		failed += 1


func wait(frames: int) -> void:
	for i in frames:
		await process_frame


func press(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		root.push_input(event)


func click(at: Vector2) -> void:
	mouse(at, true)
	mouse(at, false)


func mouse(at: Vector2, down: bool, double := false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.pressed = down
	event.double_click = double
	event.position = at
	event.global_position = at
	root.push_input(event, true) # true: yer arayüzün ölçüsünde (--headless'ta pencere 64 x 64, yoksa küçültülürdü)


func move(from: Vector2, to: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = to
	event.relative = to - from
	root.push_input(event, true)


func shot(title: String) -> void:
	await wait(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, title])
