# Ruh Kıran'ın yürümesi, koşması, Shift'i ve kını (planet/planet_gait.gd, planet_sheath.gd), gerçek tuş ve tıklarla, deneme parkurunda.
#   godot --path godot --resolution 1280x720 --fixed-fps 60 -s tools/planet_gait_test.gd -- <klasör> <kurallar | resim> [sol | capraz | arka | at]
# kurallar: ~15 sn, başına --headless eklenebilir. resim: yakından izler (yola çıkma, koşu, Shift, durma, vuruş; at: at üstünde), 0,1 sn'de bir kare
# (<klasör>/0000.jpg ...); küçük pencere yeter (--resolution 480x540).

extends SceneTree

var scene: Node3D
var player: PlanetPlayer
var bad := 0
var out_dir := ""
var view := "sol"
var camera: Camera3D
var taken := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	GameCamera.third_person = true
	scene = (load("res://planet/planet_course.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await frames(40)
	player = scene.player
	for dummy in get_nodes_in_group("dusman"): # hedef kuklaları tehlike sayılmasın
		dummy.remove_from_group("dusman")
	if "resim" in args:
		view = args[2] if args.size() > 2 else "sol"
		await pictures()
	else:
		await rules()
		print("Sorun: %d" % bad)
	quit()


func frames(count: int) -> void:
	for i in count:
		await process_frame


func check(right: bool, what: String) -> void:
	print("  %s  %s" % ["tamam" if right else "YANLIŞ", what])
	bad += 0 if right else 1


func key(code: Key, on: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = on
	Input.parse_input_event(event)


func tap(code: Key) -> void:
	key(code, true)
	await frames(2)
	key(code, false)


## Sol tuşla 60 piksel sürükle; kamera döndü mü?
func drag(shift: bool) -> bool:
	var before: Vector3 = scene.camera.ahead
	var at := root.get_visible_rect().size * Vector2(0.5, 0.7)
	for i in 8:
		var event: InputEventMouse = InputEventMouseMotion.new() if i in range(1, 7) else InputEventMouseButton.new()
		event.shift_pressed = shift
		event.position = root.get_final_transform() * (at + Vector2(10.0 * i, 0))
		event.global_position = event.position
		if event is InputEventMouseButton:
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = i == 0
		else:
			event.button_mask = MOUSE_BUTTON_MASK_LEFT
			event.relative = root.get_final_transform().basis_xform(Vector2(10, 0))
		Input.parse_input_event(event)
		await process_frame
	return before.angle_to(scene.camera.ahead) > 0.05


## Oyuncunun ekranda ilerisindeki (ileri m, sağa m) yere tık; held: kaç kare basılı
func click(ahead: float, right: float, shift := false, held := 2) -> void:
	var up := player.direction
	var forward := PlanetMove.tangent(up, -root.get_viewport().get_camera_3d().global_basis.z)
	var at := player.global_position + forward * ahead + forward.cross(up) * right
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.shift_pressed = shift
		event.position = root.get_final_transform() * root.get_viewport().get_camera_3d().unproject_position(at) # --headless iken pencere 64 piksel
		event.global_position = event.position
		Input.parse_input_event(event)
		await frames(held if down else 2)


func playing() -> String:
	return player.animation_player.current_animation.trim_prefix("hareket/")


func rules() -> void:
	var sheath := player.sheath
	print("Yola çıkma")
	check(sheath.in_hand() and playing() == "idle", "dururken kılıç elinde")
	var from := player.direction
	key(KEY_W, true)
	await frames(12)
	check(player.walking and playing() == "yuru_kilic" and sheath.sheathing(), "hemen yürüyor, kılıcını kınına koyuyor (%s, 0,2 sn'de %.2f m)" % [playing(), player.direction.distance_to(from) * player.planet.radius])
	await frames(60)
	check(playing() == "kos" and not sheath.in_hand() and not player.sword.visible and sheath.belt_sword.visible, "kılıç kınında, koşuyor (%s)" % playing())
	check(absf(player.move_speed - PlanetGait.RUN) < 0.01, "koşu %.1f m/sn" % player.move_speed)
	key(KEY_SHIFT, true)
	await frames(30)
	check(playing() == "hizli" and absf(player.move_speed - PlanetGait.SPRINT) < 0.01, "Shift: %.1f m/sn (%s)" % [player.move_speed, playing()])
	key(KEY_SHIFT, false)
	await frames(30)
	check(playing() == "kos", "Shift bırakıldı: %s" % playing())
	key(KEY_W, false)
	await frames(20)
	check(playing() == "idle" and not sheath.in_hand(), "durdu, kılıç kınında kaldı")
	print("Yürüme")
	await tap(KEY_R)
	key(KEY_S, true)
	await frames(40)
	check(playing() == "yuru" and absf(player.move_speed - PlanetGait.WALK) < 0.01, "R: yürüyor (%.1f m/sn)" % player.move_speed)
	await tap(KEY_R)
	await frames(30)
	check(playing() == "kos", "yeniden R: koşuyor")
	key(KEY_S, false)
	await frames(60)
	await click(1.8, 0.0)
	await frames(20)
	check(playing() == "yuru", "yakına tık: yürüyor (%s)" % playing())
	await frames(80)
	await click(5.0, 0.0)
	await frames(30)
	check(playing() == "kos", "uzağa tık: koşuyor (%s)" % playing())
	print("Shift + tık")
	await click(4.0, 1.5, true)
	await frames(6)
	check(player.walking and player.attack.is_empty(), "yoldayken: vurmadı, yeni yere gidiyor")
	await frames(150)
	check(not player.walking, "vardı, duruyor")
	key(KEY_SHIFT, true)
	await click(7.0, 0.0, true)
	await frames(40)
	check(playing() == "hizli" and player.attack.is_empty(), "dururken önce Shift, sonra tık: hızlı koşuyor (%s)" % playing())
	key(KEY_SHIFT, false)
	await frames(170)
	key(KEY_SHIFT, true)
	click(6.0, 0.0, true, 60) # beklemeden: tuş basılıyken bakılır
	await frames(50)
	check(playing() == "hizli" and player.holding, "Shift ile basılı tutma: farenin peşinden hızlı koşuyor (%s)" % playing())
	key(KEY_SHIFT, false)
	await frames(170)
	check(await drag(true), "Shift basılıyken sürükleme: kamera dönüyor")
	print("Düşman yaklaşınca")
	key(KEY_W, true)
	await frames(60)
	check(not sheath.in_hand(), "tehlike yok: kılıç yine kınında")
	key(KEY_W, false)
	var ahead := (player.global_position + player.facing * 7.0).normalized()
	var enemy: PlanetEnemy = scene.add_enemy(ahead)
	enemy.set_physics_process(false)
	await frames(45)
	check(sheath.in_hand() and player.sword.visible, "7 m'de düşman: kılıcını çekti")
	await click(1.5, 0.0, true)
	await frames(4)
	check(not player.attack.is_empty() and not player.walking, "Shift + tık: yerinde vuruyor")
	await frames(100)
	check(not await drag(true), "düşman yakınken Shift + sürükleme kamerayı döndürmüyor")
	await frames(100)
	key(KEY_S, true)
	await frames(20)
	check(playing() == "kos_kilic", "dövüşte kılıç elinde koşuyor (%s)" % playing())
	key(KEY_S, false)
	enemy.queue_free()
	await frames(200)
	check(sheath.in_hand() and playing() == "idle", "düşman gitti: dururken kılıç elinde kalır")
	key(KEY_W, true)
	await frames(60)
	check(not sheath.in_hand() and playing() == "kos", "yola çıkınca kınına koydu")
	key(KEY_W, false)
	await frames(20)
	print("Başı eğik (taşlanma)")
	player.set_bowed(true)
	await frames(5)
	check(not player.sword.visible and sheath.belt_sword.visible, "kılıç kınında")
	player.set_bowed(false)
	await frames(5)
	check(player.sword.visible and not sheath.belt_sword.visible, "bitince elinde")
	print("At")
	scene.give_horse()
	await tap(KEY_X)
	for i in 600:
		await process_frame
		if player.ride.riding():
			break
	check(player.ride.riding() and not sheath.in_hand(), "bindi, kılıç kınında")


func pictures() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	for layer in scene.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	camera = Camera3D.new()
	camera.fov = 32
	scene.add_child(camera)
	if view == "at":
		scene.give_horse()
		await tap(KEY_X)
		await film(420)
		key(KEY_W, true)
		await film(180)
		return
	await film(20)
	key(KEY_W, true)
	await film(130)
	key(KEY_SHIFT, true)
	await film(70)
	key(KEY_SHIFT, false)
	await film(40)
	key(KEY_W, false)
	await film(30)
	player.start_attack(player.global_position + player.facing * 2.0)
	await film(80)


func film(count: int) -> void:
	for i in count:
		await process_frame
		var up := player.direction
		var ahead := player.facing
		var left := up.cross(ahead)
		var way: Vector3 = {"sol": left, "capraz": (ahead + left * 0.9).normalized(), "arka": (-ahead + left * 0.8).normalized(), "at": (left - ahead * 0.5).normalized()}[view]
		var at := player.global_position + up * (1.5 if view == "at" else 0.95)
		camera.look_at_from_position(at + way * (8.0 if view == "at" else 4.6) + up * 0.5, at, up)
		camera.current = true
		if i % 6 == 0:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/%04d.jpg" % [out_dir, taken], 0.9)
			taken += 1
