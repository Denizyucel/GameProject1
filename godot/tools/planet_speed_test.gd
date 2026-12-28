# Gezegende tam ekran kare süresi: en ağır yerlerde, 3D çözünürlük sınırı (planet_resolution.gd) kapalı / açık; aynı
# çalıştırmada dönüşümlü ölçülür (ayrı çalıştırmalar bilgisayarın yüküne göre 5 ms oynar). Gerçek piksel sayısını kaydedilen
# görüntüden yazar: root.get_texture().get_size() yanıltır (pencere büyüdükçe olduğundan büyük sayı verir).
# Çalıştırma:  godot --path godot --disable-vsync -s tools/planet_speed_test.gd -- <klasör>
# Ek: "secim" → birkaç sınırı karşılaştırır.

extends SceneTree

var settings := {"tam": 1 << 30, "oyun": PlanetResolution.MAX_PIXELS} # ad → en çok kaç piksel

var scene: Node3D
var player: PlanetPlayer
var limiter: PlanetResolution


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("secim"):
		settings = {"tam": 1 << 30, "1440p": 2560 * 1440, "1080p": 1920 * 1080, "900p": 1600 * 900, "810p": 1440 * 810, "720p": 1280 * 720}
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Oyuncu")
	await frames(10)
	limiter = scene.get_node("Cozunurluk") # planet_world._ready ekler
	print("Pencere %s: ölçek %.2f, yöntem %d (0 düz, 1 FSR), msaa %d" % [root.size, root.scaling_3d_scale, root.scaling_3d_mode, root.msaa_3d])
	root.mode = Window.MODE_FULLSCREEN
	await create_timer(1.8).timeout
	await RenderingServer.frame_post_draw
	print("Tam ekran %s, görüntü %s: ölçek %.2f, yöntem %d, msaa %d" % [root.size, root.get_texture().get_image().get_size(), root.scaling_3d_scale, root.scaling_3d_mode, root.msaa_3d])
	var places := PlanetStory.load_places()
	await measure("Doğuş (izometrik)")
	# Kütüphanenin içi, kapıya bakarken: ateşlerin hepsi görünür
	player.place((scene.objects.library_at * Vector3(0, 0, -6)).normalized())
	player.facing = PlanetMove.tangent(player.direction, scene.objects.library_at.basis.z)
	player.apply_transform()
	for third: bool in [false, true]:
		GameCamera.third_person = third
		scene.camera.ahead = player.facing
		scene.camera.snap()
		await create_timer(0.5).timeout
		await measure("Kütüphanenin içi (%s)" % ("TPS" if third else "izometrik"))
	GameCamera.third_person = false
	await pictures("Dogus", args[0])
	for name: String in ["Coldharbour", "Ravensgate"]:
		go(places[name])
		if name == "Coldharbour":
			await play()
		await create_timer(0.6).timeout
		for tps in [false, true]:
			GameCamera.third_person = tps
			scene.camera.snap()
			await create_timer(0.4).timeout
			await measure(name + (" (TPS)" if tps else " (izometrik)"))
		await pictures(name, args[0])
	GameCamera.third_person = false
	root.mode = Window.MODE_WINDOWED
	await create_timer(1.5).timeout
	print("Yeniden pencere %s: ölçek %.2f, yöntem %d, msaa %d" % [root.size, root.scaling_3d_scale, root.scaling_3d_mode, root.msaa_3d])
	quit()


## Gerçek oyun: ekran eşlemesi (vsync) açık, köyde iki kamerada yürüyüş; ekranın yetişemediği kareler sayılır
func play() -> void:
	limiter.max_pixels = PlanetResolution.MAX_PIXELS
	limiter.fit()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	for tps in [false, true]:
		GameCamera.third_person = tps
		scene.camera.snap()
		await create_timer(0.7).timeout
		var count := 0
		var late := 0
		var start := Time.get_ticks_usec()
		var last := start
		while Time.get_ticks_usec() - start < 5000000:
			if player.path.is_empty():
				var way := Vector2.from_angle(count * 0.7) * 18.0
				var at: Vector3 = player.direction * player.planet.radius + scene.camera.global_basis.x * way.x + scene.camera.global_basis.y * way.y
				player.go_to(at.normalized())
			await process_frame
			var now := Time.get_ticks_usec()
			count += 1
			if now - last > 25000:
				late += 1
			last = now
		print("Yürürken (%s): saniyede %.1f kare, 25 ms'yi aşan %d / %d" % ["TPS" if tps else "izometrik", count / ((last - start) / 1e6), late, count])
	GameCamera.third_person = false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)


func use(setting: String) -> void:
	limiter.max_pixels = settings[setting]
	limiter.fit()


func measure(name: String) -> void:
	var times := {}
	for round in 3:
		for setting: String in settings:
			use(setting)
			await frames(5)
			if not times.has(setting):
				times[setting] = []
			for i in 10:
				var t := Time.get_ticks_usec()
				await process_frame
				times[setting].append((Time.get_ticks_usec() - t) / 1000.0)
	var line := name + ":"
	for setting: String in times:
		times[setting].sort()
		line += "  %s %.1f (yavaşı %.1f) ms" % [setting, times[setting][15], times[setting][27]]
	print(line)


func pictures(name: String, out_dir: String) -> void:
	for setting: String in settings:
		use(setting)
		await frames(4)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s-%s.png" % [out_dir, name, setting])


func go(at: Vector3) -> void:
	player.place(at)
	scene.objects.build_now()
	scene.decor.build_now()
	player.place(scene.free_spot(at))
	scene.planet.refine_now()
	scene.camera.snap()


func frames(count: int) -> void:
	for i in count:
		await process_frame
