# Dokuların öncesi / sonrası karşılaştırması: hep aynı yerlerden, oyunun iki kamerasına yakın açılarla (izometrik ve
# omuz hizası) görüntü alır, kare süresini yazar. Dünya planet_ground_test.gd'ninki (oyuncusuz).
# Çalıştırma:  godot --path godot --resolution 1280x720 --disable-vsync -s tools/planet_texture_test.gd -- <klasör>

extends "res://tools/planet_ground_test.gd"

const PLACES := ["Coldharbour", "Ashford", "St. Aldric Manastırı"]


func _initialize() -> void:
	out_dir = OS.get_cmdline_user_args()[0]
	var t0 := Time.get_ticks_msec()
	build_world()
	await process_frame
	print("Açılış: %d ms" % (Time.get_ticks_msec() - t0))
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string("res://planet/planet_regions.json"))
	var number := 0
	for name: String in PLACES:
		for region: Dictionary in list:
			if region["n"] == name or (name.begins_with("St.") and String(region["n"]).begins_with("St. Aldric")):
				var d: Array = region["d"]
				number += 1
				await views(Vector3(d[0], d[1], d[2]).normalized(), "%d" % number)
				break
	for type: int in [0, 2, 3, 11]: # çimen, orman, kara orman, kaya
		var t := Time.get_ticks_msec()
		var at := find_type(type)
		if Time.get_ticks_msec() - t > 1000:
			print("(tür %d arandı: %d ms)" % [type, Time.get_ticks_msec() - t])
		if at != Vector3.ZERO:
			number += 1
			await views(at, "%d" % number)
	print("Toplam %.1f sn" % (Time.get_ticks_msec() / 1000.0))
	quit()


func views(up: Vector3, name: String) -> void:
	((load("res://planet/planet_env.tres") as Environment).sky.sky_material as ShaderMaterial).set_shader_parameter("up", up)
	await shot(up, name + "-izo") # odak, güneş ve izometrik kamera burada kurulur
	var at := planet.surface_point(up)
	var north := (Vector3.UP - up * up.dot(Vector3.UP)).normalized()
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 60
	var side := north.cross(up)
	var eye := planet.surface_point((at - north * 14.0 + side * 5.0).normalized()) + up * 2.6
	camera.look_at_from_position(eye, at + up * 1.6 + north * 4.0, up)
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/zemin-%s-tps.png" % [out_dir, name])
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 18.0
