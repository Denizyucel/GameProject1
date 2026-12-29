# Epilog denemesi (planet_epilogue.gd): baştan sona. Yıkıntı kuruldu mu, nöbetçiler ve insanlar yerinde mi; oyuncu yolu gerçekten yürür
# (go_to), nöbetçiler gidiyor mu, yıldızlar artıyor mu; kılıç saplanıyor mu, kapanış ve baştan başlama. 2 sn'de bir görüntü.
# "yol": açılış ve yürüyüş, kılıca kadar (~60 sn). "son": yürüyüşü atlar, kılıçtan kapanışa ve Enter'a (~60 sn).
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_epilogue_test.gd -- <klasör> <yol|son> [izo]

extends SceneTree

var out_dir := ""
var scene: Node3D
var event: PlanetEpilogue
var time := 0.0
var marks := {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	GameCamera.third_person = "izo" not in args
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.start_act = 13
	root.add_child(scene)
	current_scene = scene
	await process_frame
	event = scene.get_node("Perde4").epilogue
	event.planted.connect(func() -> void: marks["kilic"] = time)
	event.ended.connect(func() -> void: marks["son"] = time)
	var player: PlanetPlayer = scene.player
	if "izo" in args: # yanında iskeletler ve golem varken: nöbet bitince onlar da gider
		scene.has_golem = true
		event.act.battle.add_ally(Vector2(3, -8))
		event.act.battle.add_ally(Vector2(-3, -8))
		scene.spawn_golem(event.tower.spot(Vector2(0, -9)))
	var ending := "son" in args
	Engine.time_scale = 4.0 if ending else 1.0
	var began := Time.get_ticks_msec()
	var next := 1.0
	var count := 0
	var asked := -10.0
	var start := Vector2.ZERO
	while not marks.has("son") and time < 100.0 and (ending or not marks.has("kilic")):
		await process_frame
		time = (Time.get_ticks_msec() - began) / 1000.0
		if event.walking:
			if not marks.has("yuru"):
				marks["yuru"] = time
				start = event.local(player.direction)
				if ending:
					Engine.time_scale = 1.0
					player.place(event.tower.spot(PlanetEpilogue.PLANT - Vector2(-6, 0)))
				print("1. %.0f sn sonra yürüyüş: kule yıkık %s, nöbetçi %d, insan %d, yer %s, gece %.0f, düşman %d" % [time, event.tower.collapsed,
					guards(), event.people.size(), start, scene.light.night, get_nodes_in_group("dusman").size()])
			if time - asked > 3.0 and time - marks["yuru"] > 2.0:
				asked = time
				player.go_to(event.target.global_position.normalized())
		if time > next:
			next += 2.0
			count += 1
			await shot("%02d" % count)
	print("   kalan iskelet ve golem %d" % get_nodes_in_group("iskelet").size())
	print("2. Yürüyüş %.0f sn (%s → kılıç), kalan nöbetçi %d, yıldız %.2f" % [marks.get("kilic", 0.0) - marks.get("yuru", 0.0), start, guards(), event.stars.amount])
	if not ending:
		quit()
		return
	print("3. Kılıç %s, bitiş %s sn, tuş bekliyor mu %s" % [marks.get("kilic", "yok"), marks.get("son", "yok"), event.over])
	await create_timer(0.5).timeout
	await shot("son")
	var key := InputEventKey.new()
	key.keycode = KEY_ENTER
	key.pressed = true
	Input.parse_input_event(key)
	await create_timer(1.0).timeout
	print("4. Enter: ana menüye döndü mü %s" % (current_scene != null and current_scene.scene_file_path == PlanetSave.MENU_SCENE))
	await shot("bastan")
	quit()


func guards() -> int:
	return event.act.battle.army.bones.filter(func(one: Variant) -> bool: return one.state == "nobet").size()


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
