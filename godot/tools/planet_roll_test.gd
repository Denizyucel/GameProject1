# Kaçınma taklası denemesi (deneme parkurunda, gerçek Boşluk tuşuyla): fareye ve WASD'ye doğru yuvarlanma, hasar almama,
# bekleme, vuruşu yarıda kesme, engelde durma, yokuş, düşmanın içinden geçme.
#   godot --path godot --resolution 1280x720 --fixed-fps 60 -s tools/planet_roll_test.gd   (~20 sn; 1. madde farenin o anki yerini kullanır)

extends SceneTree

var course: Node3D
var player: PlanetPlayer


func _initialize() -> void:
	GameCamera.third_person = false # fare her yönü gösterebilsin
	course = (load("res://planet/planet_course.tscn") as PackedScene).instantiate()
	root.add_child(course)
	current_scene = course
	await frames(60)
	player = course.player
	await toward_mouse()
	await toward_keys()
	await safe_time()
	await cancels()
	await slopes()
	await walls()
	await through_enemy()
	quit()


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func press(code: Key, down := true) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## Parkurda (x, z) noktasına koy, (x, z) yönüne baksın; bekleme sıfır, can tam
func stand(at: Vector2, toward: Vector2) -> void:
	player.place(course.ground.way(at))
	player.facing = player.tangent(course.ground.way(at + toward) * player.planet.radius - player.global_position)
	player.apply_transform()
	player.roll_ready = 0.0
	player.health = player.max_health
	await frames(20)


## Boşluk'a bas (ya da verilen yöne takla at), taklanın bitmesini bekle. Döndürür: [gidilen yol (m), süre (sn), başlangıçtaki bakış]
func roll(toward := Vector3.ZERO) -> Array:
	var from := player.global_position
	if toward == Vector3.ZERO:
		press(KEY_SPACE)
		press(KEY_SPACE, false)
	else:
		player.start_roll(toward)
	await frames(2)
	var way := player.facing
	var count := 2
	while player.roll_time >= 0.0 and count < 200:
		await physics_frame
		count += 1
	return [player.global_position.distance_to(from), count / 60.0, way]


func toward_mouse() -> void:
	await stand(Vector2(-10, 12), Vector2(1, 0))
	var want: Variant = player.ground_under(root.get_mouse_position())
	var aim := player.tangent(want - player.global_position) if want != null else player.facing
	var result: Array = await roll()
	print("1. Fareye doğru: %.2f m, %.2f sn; yönü fareden %.0f° sapıyor" % [result[0], result[1], rad_to_deg(aim.angle_to(result[2]))])


func toward_keys() -> void:
	await stand(Vector2(0, 6), Vector2(1, 0))
	press(KEY_D)
	await frames(15)
	var want := player.keyboard_direction()
	var result: Array = await roll()
	await frames(3)
	print("2. D basılı: %.2f m; ekranın sağından %.0f° sapıyor; biter bitmez koşuyor mu %s" % [result[0], rad_to_deg(want.angle_to(result[2])), player.walking])
	press(KEY_D, false)
	await frames(10)


func safe_time() -> void:
	await stand(Vector2(-10, 12), Vector2(1, 0))
	press(KEY_SPACE)
	press(KEY_SPACE, false)
	await frames(3)
	player.take_damage(20.0)
	var early := player.health
	while player.roll_time >= 0.0 and player.roll_time < PlanetPlayer.ROLL_SAFE + 0.03:
		await physics_frame
	player.take_damage(20.0)
	var late := player.health
	while player.roll_time >= 0.0:
		await physics_frame
	press(KEY_SPACE)
	press(KEY_SPACE, false)
	await frames(2)
	var again := player.roll_time >= 0.0
	await frames(45)
	press(KEY_SPACE)
	press(KEY_SPACE, false)
	await frames(2)
	print("3. Hasar: taklanın başında can %.0f (100), sonunda %.0f (80); hemen yeniden atılıyor mu %s (false), biraz sonra %s (true)" % [
		early, late, again, player.roll_time >= 0.0])
	await frames(70)


func cancels() -> void:
	await stand(Vector2(-10, 12), Vector2(1, 0))
	player.start_attack(course.ground.world_point(Vector2(-5, 12)))
	await frames(10)
	var busy := player.is_busy()
	var result: Array = await roll()
	player.set_bowed(true)
	player.roll_ready = 0.0
	press(KEY_SPACE)
	press(KEY_SPACE, false)
	await frames(2)
	print("4. Vururken (%s) takla: %.2f m, vuruş kesildi mi %s; başı eğikken atıyor mu %s (false); ayak düzeltmesi açık mı %s" % [
		busy, result[0], player.attack.is_empty(), player.roll_time >= 0.0, player.feet.active])
	player.set_bowed(false)


## Yokuşta ve merdivende: karakter zeminde mi, bedeni eğime yatıp geri doğruluyor mu
func slopes() -> void:
	for entry: Array in [["yokuş yukarı", 15.5, -1], ["yokuş aşağı", 8.5, 1], ["merdiven aşağı", -0.2, -1], ["merdiven yukarı", -4.6, 1]]:
		await stand(Vector2(entry[1], -12), Vector2(entry[2], 0))
		var before := player.planet.height_at(player.direction)
		player.start_roll(player.facing)
		var lean := 0.0
		var from := player.global_position
		while player.roll_time >= 0.0:
			lean = maxf(lean, rad_to_deg(player.model.quaternion.angle_to(player.model_turn)))
			await physics_frame
		print("5. %s: %.2f m, zemin %+.2f m değişti, beden en çok %.0f° yattı, sonunda %.0f°" % [entry[0], player.global_position.distance_to(from),
			player.planet.height_at(player.direction) - before, lean, rad_to_deg(player.model.quaternion.angle_to(player.model_turn))])


func walls() -> void:
	await stand(Vector2(17, 12), Vector2(1, 0))
	var result: Array = await roll(player.facing)
	print("6. Döşemenin kenarına doğru (x 17 → en çok 26): %.2f m" % result[0])
	await stand(Vector2(24, 12), Vector2(1, 0))
	result = await roll(player.facing)
	print("   kenardan 2 m içeride: %.2f m gitti, denize düştü mü %s" % [result[0], player.planet.height_at(player.direction) < PlanetMove.SEA_LEVEL])


func through_enemy() -> void:
	await stand(Vector2(-10, 12), Vector2(1, 0))
	var enemy: PlanetEnemy = course.add_enemy(course.ground.way(Vector2(-7.6, 12)))
	await frames(5)
	enemy.set_physics_process(false)
	var result: Array = await roll(player.facing)
	print("7. 2,4 m ötedeki düşmanın içinden: %.2f m gitti, düşmandan %.2f m ötede" % [result[0], player.global_position.distance_to(enemy.global_position)])
