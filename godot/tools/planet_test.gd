# Gezegeni uzaydan birkaç açıdan görüntüler ve kurulma süresini yazar.
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_test.gd -- <klasör>

extends SceneTree


func _initialize() -> void:
	var out_dir: String = OS.get_cmdline_user_args()[0]
	var t0 := Time.get_ticks_msec()
	var scene: Node3D = (load("res://planet/planet.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	print("Kurulma: %d ms, karo sayısı %d" % [Time.get_ticks_msec() - t0, scene.get_node("Arazi").get_child_count() - 1])
	var camera: Camera3D = scene.get_node("Kamera")
	var views := [Vector3(0, 0.6, 1), Vector3(1, 0.3, -0.4), Vector3(-0.7, -0.2, -0.7), Vector3(0.2, -1, 0.3)]
	for k in views.size():
		var dir: Vector3 = (views[k] as Vector3).normalized()
		camera.global_position = dir * 4300
		camera.look_at(Vector3.ZERO, Vector3.UP if absf(dir.y) < 0.95 else Vector3.FORWARD)
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/gezegen-%d.png" % [out_dir, k + 1])
	# Yakın: kıyıya 300 m'den
	var planet: Planet = scene.get_node("Arazi")
	var near := land_point(planet)
	var side := near.cross(Vector3.UP).normalized()
	camera.global_position = near * (planet.radius + 160) - side * 220
	camera.look_at(near * planet.radius, near)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/gezegen-yakin.png" % out_dir)
	quit()


## Kara üstünde, alçak (5-15 m) ve çevresi çimen/orman olan ilk köşenin yönü
func land_point(planet: Planet) -> Vector3:
	var f := 4
	var gw := planet.grid + 1
	for j in range(40, planet.grid - 40, 7):
		for i in range(40, planet.grid - 40, 7):
			var h := planet.heights[f][j * gw + i]
			if h > 5 and h < 15 and planet.types[f][j * gw + i] in [0, 1, 2]:
				return planet.vertex_dir(f, i, j)
	return Vector3.UP
