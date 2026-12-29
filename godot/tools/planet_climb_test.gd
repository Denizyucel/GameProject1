# Tırmanış (planet_climb.gd, planet_spiral.gd): kulenin kapısından girer, yol bularak zirvenin kapısına kadar yürür (sahanlıklarda
# görüntü alır), inip çıkmayı, ortadaki boşluğa düşmemeyi, girişten geri çıkmayı dener.
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_climb_test.gd -- <klasör> [izo]   (~45 sn)

extends SceneTree

const SPEED := 3.0

var out_dir := ""
var scene: Node3D
var player: PlanetPlayer
var ascent: PlanetClimb
var heard: Array[String] = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	GameCamera.third_person = "izo" not in args
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.start_act = 10
	root.add_child(scene)
	current_scene = scene
	await process_frame
	player = scene.player
	ascent = scene.get_node("Perde4").ascent
	ascent.at_the_top.disconnect(scene.get_node("Perde4").summit.begin) # burada kulede kal (zirve: planet_tyrant_test.gd varis)
	scene.has_golem = true
	scene.spawn_golem(scene.free_spot(player.direction))
	await create_timer(1.6).timeout
	print("1. Kapının önü: görev %s, golem %s" % [scene.quests.lines().back(), is_instance_valid(scene.golem)])
	await shot("1-kapi")
	player.go_to(ascent.tower.spot(Vector2(0, -23)))
	var start := Time.get_ticks_msec()
	while not ascent.inside and Time.get_ticks_msec() - start < 9000:
		await process_frame
	await create_timer(1.2).timeout
	var golem_at: Vector3 = scene.golem.global_position
	print("2. İçeride %s; yükseklik %.2f, dilim %.2f (0.5), görev %s" % [ascent.inside, high(), slice(), scene.quests.lines().back()])
	await shot("2-giris")
	# Ortadaki boşluğa yürümeye çalış: korkulukta durmalı
	var spiral := ascent.spiral
	for i in 40:
		var step := PlanetMove.step(scene.planet, scene.objects, scene.decor, player.direction, PlanetMove.tangent(player.direction, spiral.at - player.direction), 0.1)
		player.direction = step[0]
	print("3. Boşluğa 4 m: yarıçap %.2f (en az %.2f)" % [spiral.polar(player.direction).x, spiral.walk.x])
	await try_input()
	# Zirveye: dörtte bir tur ileriye tıklar gibi
	Engine.time_scale = SPEED
	Engine.max_physics_steps_per_frame = 8
	var ticks := Engine.get_physics_frames()
	var search := 0.0
	var next_shot := 1
	var still := 0.0
	var worst := 0.0
	var last := player.global_position
	var steepest := 0.0
	while not ascent.over and Engine.get_physics_frames() - ticks < 60 * 110:
		if not player.walking or player.path.size() < 2:
			player.go_to(spiral.spot(11.6, minf(spiral.along + TAU * 0.3, spiral.count * spiral.step)))
			search = maxf(search, player.pather.last_ms)
		await physics_frame
		hear()
		var moved := player.global_position.distance_to(last)
		steepest = maxf(steepest, absf(player.global_position.length() - last.length()))
		last = player.global_position
		still = still + 1.0 / 60.0 if moved < 0.01 else 0.0
		worst = maxf(worst, still)
		if slice() >= [2.8, 5.6, 9.6, 11.7, 17.6, 21.8, 23.8, 28.0, 99.0][next_shot - 1]:
			await shot("4-%d" % next_shot)
			next_shot += 1
	print("4. Tepede %s: %.0f sn, yükseklik %.1f m, dilim %.2f; en uzun duraklama %.1f sn, bir adımda en çok %.2f m yükseldi, yol arama en çok %.0f ms" % [
		ascent.over, (Engine.get_physics_frames() - ticks) / 60.0 * SPEED, high(), slice(), worst, steepest, search])
	Engine.time_scale = 1.0
	await create_timer(0.6).timeout
	hear()
	await shot("5-tepe")
	print("   Görev %s; golem yerinde %s" % [scene.quests.lines().back(), scene.golem.global_position.distance_to(golem_at) < 0.1])
	print("   Duyulanlar:\n     " + "\n     ".join(heard))
	# Nişlerin karşısından
	for k: int in [6, 12, 18, 24]:
		spiral.along = k * spiral.step
		player.place(spiral.spot(9.8, spiral.along))
		player.facing = PlanetMove.tangent(player.direction, spiral.point(15.0, spiral.along, 0.0) - spiral.point(9.8, spiral.along, 0.0))
		player.apply_transform()
		scene.camera.face_now(player.facing)
		await create_timer(1.0).timeout
		await shot("7-nis-%d" % k)
		if GameCamera.third_person: # yakından
			scene.camera.zoom_target = 2.6
			player.place(spiral.spot(12.6, spiral.along + 0.12))
			player.facing = PlanetMove.tangent(player.direction, spiral.point(15.0, spiral.along - 0.05, 0.0) - spiral.point(12.6, spiral.along + 0.12, 0.0))
			player.apply_transform()
			scene.camera.face_now(player.facing)
			scene.camera.look_up = 0.6
			await create_timer(0.7).timeout
			await shot("8-yakin-%d" % k)
			scene.camera.zoom_target = 1.0
	# Aşağı in, girişten çık
	player.place(spiral.spot(11.6, 1.0 * spiral.step))
	spiral.along = spiral.step
	player.place(spiral.spot(11.6, 1.0 * spiral.step))
	await physics_frame
	await physics_frame
	player.go_to(spiral.spot(14.0, 0.0))
	start = Time.get_ticks_msec()
	while ascent.inside and Time.get_ticks_msec() - start < 6000:
		await process_frame
	await create_timer(1.3).timeout
	print("5. Dışarıda %s, zemin %.1f m, golem %.1f m yanında" % [not ascent.inside, scene.planet.height_at(player.direction), scene.golem.global_position.distance_to(player.global_position)])
	await shot("6-disari")
	quit()


## Gerçek fare tıklaması (merdivenin ilerisine) ve ileri tuşu: ikisi de yukarı götürmeli; ortadaki boşluğa tık yere düşürmemeli
func try_input() -> void:
	var spiral := ascent.spiral
	player.place(spiral.spot(11.6, 0.0))
	player.facing = PlanetMove.tangent(player.direction, spiral.point(11.6, 1.2, 0.0) - spiral.point(11.6, 0.0, 0.0))
	player.apply_transform()
	scene.camera.face_now(player.facing)
	await create_timer(0.3).timeout
	var before := slice()
	for i in 3:
		click(scene.camera.unproject_position(spiral.point(11.6, spiral.along + 0.7, spiral.level(spiral.along + 0.7))))
		await create_timer(1.4).timeout
	var clicked := slice()
	key(true)
	await create_timer(1.6).timeout
	key(false)
	var walked := slice()
	click(scene.camera.unproject_position(spiral.point(3.0, spiral.along + 0.3, spiral.level(spiral.along))))
	await create_timer(1.2).timeout
	print("   Girdi: 3 tıkla dilim %.1f → %.1f, ileri tuşuyla → %.1f; boşluğa tıktan sonra yarıçap %.1f, dilim %.1f, yürüyor %s" % [
		before, clicked, walked, spiral.polar(player.direction).x, slice(), player.walking])


func click(at: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = root.get_final_transform() * at
		event.global_position = event.position
		Input.parse_input_event(event)
		await process_frame


func key(down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_W
	event.pressed = down
	Input.parse_input_event(event)


func high() -> float:
	return player.global_position.length() - ascent.spiral.base


func slice() -> float:
	return ascent.spiral.slice(ascent.spiral.along)


func hear() -> void:
	var line: String = (scene.hud.get_node("Konusma") as Label).text
	if line != "" and (heard.is_empty() or heard.back() != line):
		heard.append(line)


func shot(file: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(file + ".png"))
