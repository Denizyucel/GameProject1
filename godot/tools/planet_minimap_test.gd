# Gezegenin küçük haritasını dener: haritadaki yer ile ekrandaki yer uyuşuyor mu (iki kamerada), zemin gölgelendiricisi
# planet.gd'nin sorgularıyla aynı yeri mi gösteriyor, hedef oku; başlangıç, köy, fener (Yüzbaşı) görüntüleri, çizim süresi.
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_minimap_test.gd -- <klasör>

extends SceneTree

var out_dir: String
var scene: Node3D
var player: PlanetPlayer
var map: Control


func _initialize() -> void:
	out_dir = OS.get_cmdline_user_args()[0]
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Oyuncu")
	map = scene.get_node("HUD/Harita")
	await frames(30)
	var story: PlanetStory = scene.get_node("Hikaye")
	print("Harita görünüyor mu %s, betiği %s" % [map.is_visible_in_tree(), map.get_script().resource_path])
	await directions("izometrik")
	await look("1-baslangic")
	go(story.places["Coldharbour"], 30.0)
	await look("2-koy")
	GameCamera.third_person = true
	await directions("TPS")
	await look("3-koy-tps")
	go(story.places["Ravensgate"], 25.0)
	await look("4-baskent")
	for f in 6: # küp yüzlerinin her birinde bir yer: eşleme altısında da doğru mu
		player.place(Planet.cube_dir(f, 0.31, -0.23))
		await frames(3)
		await compare(f)
	GameCamera.third_person = false
	story.stop = PlanetStory.STOPS.size()
	go(story.places["Son Işık Feneri"], 36.0)
	await create_timer(0.8).timeout
	await look("5-fener")
	print("Yüzbaşı hedef mi %s, durak hedef mi %s" % [story.captain.is_in_group("gorev_hedefi"), story.target.is_in_group("gorev_hedefi")])
	quit()


## Karakterin 8 m sağındaki / önündeki nokta haritada ve ekranda aynı yönde mi
func directions(mode: String) -> void:
	await frames(5)
	var camera := root.get_camera_3d()
	var worst := 0.0
	for i in 4: # ekranın sağı, ilerisi, solu, gerisi
		var way: Vector3 = [map.right, map.ahead, -map.right, -map.ahead][i]
		var at := player.global_position + way * 3.0
		var on_map: Vector2 = map.to_map(at) - map.size * 0.5
		var on_screen := camera.unproject_position(at) - camera.unproject_position(player.global_position)
		worst = maxf(worst, absf(rad_to_deg(on_map.angle_to(on_screen))))
	print("%s: harita ile ekran yönü en çok %.1f° farklı" % [mode, worst])


## Haritanın ortasına yakın noktalarda çizilen renk, planet.gd'ye göre deniz / kara ayrımıyla uyuşuyor mu
func compare(f: int) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var ratio := Vector2(image.get_size()) / root.get_visible_rect().size
	var good := 0
	var total := 0
	for x in range(-50, 51, 10):
		for y in range(-50, 51, 10):
			var m := Vector2(x, y) * 0.8
			if m.length() < 8.0 or m.length() > 36.0:
				continue
			var d: Vector3 = (map.up * scene.planet.radius + map.right * m.x + map.ahead * m.y).normalized()
			var expected := Vector3.ZERO
			var h: float = scene.planet.height_at(d)
			var kind: int = scene.planet.type_at(d)
			var uniform_kind := true # geçişte değil, tek türün içinde olsun
			for side in [Vector2(5, 0), Vector2(-5, 0), Vector2(0, 5), Vector2(0, -5)]:
				var near: Vector3 = (d * scene.planet.radius + map.right * side.x + map.ahead * side.y).normalized()
				if scene.planet.type_at(near) != kind or (scene.planet.height_at(near) > 0.3) != (h > 0.3):
					uniform_kind = false
			if not uniform_kind:
				continue
			var palette: PackedVector3Array = map.ground.get_shader_parameter("palette")
			expected = palette[kind] if h > 0.3 else Vector3(0.09, 0.14, 0.18)
			var pixel := image.get_pixelv(Vector2i((map.get_global_transform_with_canvas() * (map.size * 0.5 + Vector2(m.x, -m.y) * map.size.x / 110.0)) * ratio))
			var got := Vector3(pixel.r, pixel.g, pixel.b)
			total += 1
			if got.normalized().dot(expected.normalized()) > 0.985: # renk tonu aynı (gölge parlaklığı değiştirir)
				good += 1
	print("Küp yüzü %d: %d / %d noktanın rengi planet.gd ile aynı" % [f, good, total])


func go(at: Vector3, distance: float) -> void:
	var toward := PlanetMove.tangent(at, player.direction - at)
	player.place((at * player.planet.radius + toward * distance).normalized())
	scene.objects.build_now()
	scene.decor.build_now()
	player.place(scene.free_spot(player.direction))
	scene.planet.refine_now()
	scene.camera.snap()


func look(name: String) -> void:
	await create_timer(0.7).timeout
	var started := Time.get_ticks_usec()
	map.collect_houses()
	var spent := (Time.get_ticks_usec() - started) / 1000.0
	print("%s: %d yapı / duvar (liste %.1f ms), %.0f fps" % [name, map.houses.size(), spent, Engine.get_frames_per_second()])
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])


func frames(count: int) -> void:
	for i in count:
		await process_frame
