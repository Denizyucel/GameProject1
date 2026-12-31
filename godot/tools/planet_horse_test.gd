# Köz atı (planet/planet_horse.gd): oyunun ışığında duruşu, boyu (yanında Ruh Kıran), üç yürüyüşü ve toynakların zemine basışı.
#   godot --path godot --resolution 1280x720 --fixed-fps 60 -s tools/planet_horse_test.gd -- <klasör> <yol | parkur>
# yol: Coldharbour'dan çıkan orman yolunda yan yana, durağan ve koşarken (~20 sn). parkur: düz zeminde her hızda toynak kayması ve yerden uzaklığı (sayılar; başına
# --headless eklenebilir, ~15 sn).

extends SceneTree

const TOES := ["frontToe.L", "frontToe.R", "rearToe.L", "rearToe.R"]

var out_dir := ""
var scene: Node3D
var horse: PlanetHorse
var toes := {} # kemik → dünyadaki yeri, son çizimde


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	if "parkur" in args:
		await course()
	else:
		await road()
	quit()


func frames(count: int) -> void:
	for i in count:
		await process_frame


func shot(title: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, title])


func open_scene(path: String) -> void:
	scene = (load(path) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await frames(5)


func watch() -> void:
	horse.skeleton.skeleton_updated.connect(func() -> void:
		for title: String in TOES:
			toes[title] = horse.skeleton.global_transform * horse.skeleton.get_bone_global_pose(horse.skeleton.find_bone(title)).origin)


func course() -> void:
	await open_scene("res://planet/planet_course.tscn")
	horse = scene.horse
	horse.rise(scene.ground.way(scene.HORSE_AT), scene.frame.basis.x)
	watch()
	await frames(100) # topraktan çıksın
	var rest := INF
	for title: String in TOES:
		rest = minf(rest, scene.ground.above(toes[title]))
	print("Dururken toynak kemiği zeminden %.1f cm (0 sayılır)" % (rest * 100))
	var eye := Camera3D.new() # yerden, yandan
	eye.fov = 40
	scene.add_child(eye)
	scene.hud.visible = false
	scene.panel.visible = false
	for level: int in [1, 2, 3, 4]:
		for pressed: bool in [true, false]: # gerçek 4 tuşu
			var key := InputEventKey.new()
			key.physical_keycode = KEY_4
			key.pressed = pressed
			Input.parse_input_event(key)
			await process_frame
		if scene.horse_speed != level:
			push_error("4 tuşu atı hızlandırmadı")
		eye.make_current()
		await frames(120)
		var last := toes.duplicate()
		var slides: Array[float] = []
		var low := INF
		var fastest := 0.0
		var before := horse.facing
		for i in 330:
			await process_frame
			var straight := before.angle_to(horse.facing) < 0.004 # kavisteki yana kayma sayılmaz
			before = horse.facing
			for title: String in TOES:
				var high: float = scene.ground.above(toes[title]) - rest
				low = minf(low, high)
				if high < 0.02 and straight:
					slides.append(((toes[title] as Vector3) - (last[title] as Vector3)).length() * 60.0)
			last = toes.duplicate()
			eye.global_position = horse.global_position + horse.facing.cross(horse.direction) * 5.0 + horse.direction * 0.45
			eye.look_at(horse.global_position + horse.direction * 0.95, horse.direction)
			fastest = maxf(fastest, horse.speed)
			if i in [200, 205, 210]:
				await shot("parkur-%s-%d" % [horse.player.current_animation, i])
		slides.sort() # ortanca: toynağın değip kalktığı tek tük kareler sayıyı şişirmesin
		print("%-8s hız %.1f m/sn (x%.2f)  düz giderken basan toynağın kayması %.2f m/sn  en alçak %+.1f cm" % [horse.player.current_animation, fastest, horse.player.speed_scale,
			slides[slides.size() / 2] if not slides.is_empty() else -1.0, low * 100])
	await bump()
	from_slope()


## Ruh Kıran atın içinden geçemez (planet_crowd.gd)
func bump() -> void:
	scene.horse_speed = 0
	await frames(100)
	var ground: PlanetCourseFloor = scene.ground
	horse.place(ground.way(Vector2(0, 9)), ground.world_point(Vector2(0, 10)))
	scene.player.place(ground.way(Vector2(-3, 9)))
	scene.player.go_to(ground.way(Vector2(3, 9)))
	var near := INF
	for i in 130:
		await process_frame
		near = minf(near, scene.player.direction.distance_to(horse.direction) * scene.planet.radius)
	print("Ata doğru yürüyünce en çok yaklaştığı %.2f m (1,0 dolayı olmalı), at %.2f m itildi" % [near, ground.flat(horse.direction).distance_to(Vector2(0, 9))])


## Yokuşta gövde eğiliyor mu
func from_slope() -> void:
	var ground: PlanetCourseFloor = scene.ground
	scene.horse_speed = 0
	horse.place(ground.way(Vector2(12, -12)), ground.world_point(Vector2(9, -12)))
	print("Yokuşta eğim %.1f°" % rad_to_deg(horse.tilt))


func road() -> void:
	GameCamera.third_person = false
	await open_scene("res://planet/planet_walk.tscn")
	var player: PlanetPlayer = scene.player
	var story: PlanetStory = scene.get_node("Hikaye")
	story.waiting.clear()
	story.set_process(false)
	var spot := func(t: float, side: float) -> Vector3: return story.route_spot("Coldharbour", "Sessizlik Manastırı", t, Vector2(side, 0))
	var at: Vector3 = spot.call(0.1, 0.0)
	player.place(at)
	player.facing = PlanetMove.tangent(at, (spot.call(0.12, 0.0) as Vector3) - at)
	player.apply_transform()
	scene.camera.face_now(player.facing)
	horse = preload("res://planet/planet_horse.tscn").instantiate()
	horse.planet = scene.planet
	horse.objects = scene.objects
	horse.decor = scene.decor
	var beside: Vector3 = scene.free_spot(spot.call(0.106, -2.2))
	horse.place(beside, beside * scene.planet.radius + player.facing + player.facing.cross(player.direction))
	scene.add_child(horse)
	await frames(100)
	await shot("1-izo")
	GameCamera.third_person = true
	await frames(60)
	await shot("2-tps")
	scene.hud.visible = false
	# Yanından ve önünden yakın
	var eye := Camera3D.new()
	eye.fov = 42
	scene.add_child(eye)
	eye.make_current()
	var look := func(side: float, ahead: float, high: float) -> void:
		var up := horse.direction
		var right := horse.facing.cross(up)
		var middle := horse.global_position + up * 1.15
		eye.global_position = middle + right * side + horse.facing * ahead + up * high
		var there := eye.global_position.normalized()
		eye.global_position = there * maxf(eye.global_position.length(), scene.planet.radius + scene.planet.height_at(there) + 0.7) # toprağın üstünde
		eye.look_at(middle, up)
	look.call(-5.2, 1.6, 0.5)
	await frames(3)
	await shot("3-yan")
	look.call(-2.4, 3.6, 0.5)
	await frames(3)
	await shot("4-on")
	# Yol boyunca: tırıs, dörtnal
	var way := PlanetMove.tangent(horse.direction, (spot.call(0.35, 0.0) as Vector3) - horse.direction)
	horse.place(spot.call(0.11, 0.0), (spot.call(0.13, 0.0) as Vector3) * scene.planet.radius)
	for run: Array in [["5-tiris", 4.5], ["6-dortnal", 8.0]]:
		horse.want_speed = run[1]
		for i in 75:
			horse.want = PlanetMove.tangent(horse.direction, way)
			await process_frame
			look.call(-5.0, 2.4, 0.5)
			if i in [60, 67, 74]:
				await shot("%s-%d" % [run[0], i])
	print("At yolda %.0f m gitti, hız %.1f, eğim %.1f°" % [horse.direction.distance_to(spot.call(0.11, 0.0)) * scene.planet.radius, horse.speed, rad_to_deg(horse.tilt)])
