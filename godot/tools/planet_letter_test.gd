# X'in mektubunu dener (planet/planet_letter.gd): kaidenin üstünde mi, görev salona girince mi açılıyor, kaideye gerçek
# tıkla gidince okunuyor mu (oyun durur), gerçek tık kapatınca görev, mana ve söz.
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_letter_test.gd -- <klasör>

extends SceneTree

var out_dir: String
var scene: Node3D
var player: PlanetPlayer
var hud: CanvasLayer


func _initialize() -> void:
	out_dir = OS.get_cmdline_user_args()[0]
	GameCamera.third_person = false
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await create_timer(2.0).timeout
	player = scene.player
	hud = scene.hud
	var letter: PlanetLetter = scene.get_node("Hikaye/Mektup")
	var library: PlanetLibrary = scene.get_node("Hikaye/Kutuphane")
	print("1. Doğuşta: mektup %.1f m uzakta, kaidenin üstü %.2f m, mektup görevi açık mı %s (false)" % [player.global_position.distance_to(letter.page.global_position), library.tops[letter.DAIS], scene.quests.is_open(letter.QUEST)])
	var goal := library.on_floor(Vector3(0, 0, -3))
	player.go_to(goal)
	await create_timer(4.5).timeout
	print("2. Salonda: %.1f m, görev %s, haritada hedef mi %s, okundu mu %s (false)" % [player.global_position.distance_to(letter.page.global_position), scene.quests.lines(), letter.page.is_in_group("gorev_hedefi"), hud.note_open])
	await shot("1-izo")
	GameCamera.third_person = true
	player.facing = PlanetMove.tangent(player.direction, letter.page.global_position)
	player.apply_transform()
	scene.camera.ahead = player.facing
	scene.camera.snap()
	await create_timer(0.6).timeout
	await shot("2-tps")
	GameCamera.third_person = false
	scene.camera.snap()
	await create_timer(0.3).timeout
	var before := player.max_mana
	await click(scene.camera.unproject_position(library.on_floor(Vector3(0, 0, 3))))
	var waited := 0.0
	while not hud.note_open and waited < 6.0:
		await create_timer(0.1).timeout
		waited += 0.1
	await create_timer(0.7).timeout
	print("3. Kaideye tık: %.1f sn'de okundu mu %s, oyun durdu mu %s, mana hâlâ %.0f" % [waited, hud.note_open, paused, player.max_mana])
	await shot("3-mektup")
	await click(Vector2(640, 360))
	await create_timer(0.9).timeout
	print("4. Kapandı: oyun durdu mu %s (false), görev %s, en fazla mana %.0f → %.0f, alt yazı «%s», fısıltı «%s», oyuncu yürüyor mu %s (false)" % [paused, scene.quests.lines(), before, player.max_mana, hud.say_label.text, hud.whisper_label.text, player.target != Vector3.ZERO])
	await create_timer(0.6).timeout
	await shot("4-sonra")
	print("   Mektup kalktı mı %s, hedef kaldı mı %s (false)" % [not is_instance_valid(letter.page), get_nodes_in_group("gorev_hedefi").any(func(n): return n.get_parent() == letter)])
	player.go_to(library.on_floor(Vector3(0, 0, 14)))
	await create_timer(5.0).timeout
	print("5. Sonra kapıdan çıktı: salona göre %s, okuma yeniden açıldı mı %s (false)" % [(library.place.affine_inverse() * player.global_position).snappedf(0.1), hud.note_open])
	quit()


func click(at: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = root.get_screen_transform() * at
		event.global_position = event.position
		Input.parse_input_event(event)
		await process_frame
		await process_frame


func shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir + "/" + file + ".png")
