# Ana menünün arka planını oyundan çeker: Ruh Kıran, arkası dönük, yanan kütüphanenin önünde. Kütüphane ya da Ruh Kıran'ın modeli
# değişince yeniden çalıştır (~12 sn), sonra `godot --headless --path godot --import`.
# Çalıştırma: godot --path godot --resolution 1920x1080 -s tools/menu_picture.gd [-- <çıktı.jpg> [gece 0..1] [geri] [yan] [yukarı]]

extends SceneTree

const OUT := "res://menu/arka-plan.jpg"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var number := func(i: int, usual: float) -> float: return float(args[i]) if args.size() > i else usual
	var world: Node3D = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	await process_frame
	world.hud.visible = false
	world.get_node("Pencere").set_process(false) # izometrikte duvar silen pencere
	world.light.night = number.call(1, 0.75)
	var player: PlanetPlayer = world.player
	var library: Vector3 = world.get_node("Hikaye").places[PlanetStory.START]
	var up := player.direction
	var ahead := PlanetMove.tangent(up, library)
	player.facing = ahead
	player.apply_transform()
	var side := ahead.cross(up)
	var camera := Camera3D.new()
	camera.near = 0.1
	camera.far = 4000.0
	camera.fov = 42.0
	world.add_child(camera)
	var aside := side * float(number.call(3, -2.9))
	camera.global_position = player.global_position - ahead * float(number.call(2, 5.8)) + aside + up * float(number.call(4, 1.4))
	camera.look_at(player.global_position + ahead * 12.0 + up * 3.0 + aside * 1.15, up)
	camera.current = true
	for i in 150: # alevler, sis ve gece otursun
		await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	print("Yazıldı: ", picture.get_size(), " ", error_string(picture.save_jpg(args[0] if args.size() > 0 else OUT, 0.92)))
	quit()
