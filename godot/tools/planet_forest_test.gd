# Sisli Orman tam ekranda: Coldharbour - Sessizlik Manastırı yolunun birkaç yerinde iki kamerayla kare süresi ve resim
# (sınır 16.7 ms; bir şey eklenince önce / sonra karşılaştır). ~30 sn.
# Çalıştırma:  godot --path godot --disable-vsync -s tools/planet_forest_test.gd -- <klasör> [yolun oranı ...]

extends SceneTree


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var world: Node3D = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	for i in 10:
		await process_frame
	root.mode = Window.MODE_FULLSCREEN
	await create_timer(1.8).timeout
	var story := world.get_node("Hikaye") as PlanetStory
	for part: String in args.slice(1) if args.size() > 1 else PackedStringArray(["0.0", "0.2", "0.44", "0.7", "0.95"]):
		var here := story.route_spot("Coldharbour", "Sessizlik Manastırı", float(part), Vector2.ZERO)
		var ahead := PlanetMove.tangent(here, story.route_spot("Coldharbour", "Sessizlik Manastırı", float(part) + 0.05, Vector2.ZERO) - here)
		world.player.facing = ahead
		world.player.place(here)
		world.decor.build_now()
		world.objects.build_now()
		world.planet.refine_now()
		for tps: bool in [false, true]:
			GameCamera.third_person = tps
			world.camera.ahead = ahead
			world.camera.apply_mode()
			world.camera.snap()
			await create_timer(0.8).timeout
			var times := []
			for i in 60:
				var start := Time.get_ticks_usec()
				await process_frame
				times.append((Time.get_ticks_usec() - start) / 1000.0)
			times.sort()
			var kind := "TPS" if tps else "izometrik"
			print("%s (%s): %.1f ms (yavaşı %.1f), 3D ölçeği %.2f" % [part, kind, times[30], times[56], root.scaling_3d_scale])
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/orman-%s-%s.jpg" % [args[0], part, kind], 0.92)
	quit()
