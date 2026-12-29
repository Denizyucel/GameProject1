# Gezegendeki Saklanan Anne görevini baştan sona dener (planet/planet_mother.gd): kadın ve Lorelai köyde, boş yerde mi; yanında
# dövüş varken konuşma bekliyor mu; konuşma, Lorelai'ı tanıma, gerçek tıkla dövüp mührünü kırma, ruhun fısıltısı, dönüş ve
# veda. "gec": mühür kadınla konuşmadan kırılır. "bak": yalnızca yerlerin görüntüsü.
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_mother_test.gd -- <klasör> [gec|bak]

extends SceneTree

var out_dir: String
var scene: Node3D
var player: PlanetPlayer
var story: PlanetStory
var hud: CanvasLayer
var mother: PlanetVillager
var daughter: PlanetEnemy
var quest: Node


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	var mode := args[1] if args.size() > 1 else ""
	GameCamera.third_person = false
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await frames(5)
	player = scene.player
	story = scene.get_node("Hikaye")
	hud = scene.hud
	go(story.village_spot(Vector2(0, -28)))
	await create_timer(1.2).timeout
	quest = story.mother_quest
	mother = quest.mother
	daughter = quest.daughter
	var enemies := get_nodes_in_group("dusman")
	print("0. Kadın boş yerde mi %s, istenen yere %.1f m; Lorelai '%s' boş yerde mi %s, can %.0f, boy %.2f; meydanda 15 m içinde %d düşman (4 olmalı); kadına en yakın düşman %.0f m" % [
		clear(mother.direction), meters(mother.direction, story.village_spot(PlanetStory.MOTHER_AT)), daughter.style["name"], clear(daughter.direction), daughter.health, daughter.style["size"],
		enemies.filter(func(e): return e.global_position.distance_to(daughter.global_position) < 15.0).size(),
		enemies.map(func(e): return e.global_position.distance_to(mother.global_position)).min()])
	if mode == "bak":
		await look()
	elif mode == "gec":
		await late_run()
	else:
		await full_run()
	quit()


## Yerler: köye girerken, kadının ve Lorelai'ın yanında; iki kamerada
func look() -> void:
	for tps in [false, true]:
		GameCamera.third_person = tps
		var tag := "tps" if tps else "izo"
		go(story.village_spot(Vector2(0, -28)), mother.direction)
		await create_timer(1.0).timeout
		await shot("giris-" + tag)
		go(story.village_spot(PlanetStory.MOTHER_AT + Vector2(2, -4)), mother.direction)
		await create_timer(1.0).timeout
		await shot("kadin-" + tag)
		hud.talk_open = false
		if tps: # konuşma kendiliğinden başlamasın diye uzaktan bakılır
			continue
		go(story.village_spot(Vector2(5, 0)), daughter.direction)
		await create_timer(0.8).timeout
		await shot("meydan-" + tag)


func full_run() -> void:
	GameCamera.third_person = true
	var others := get_nodes_in_group("dusman").filter(func(e): return e != daughter)
	# 1) Yanında kovalayan düşman varken konuşma başlamaz
	var chaser: PlanetEnemy = others[0]
	chaser.set_physics_process(false)
	chaser.direction = story.village_spot(PlanetStory.MOTHER_AT + Vector2(5, -5))
	chaser.apply_transform()
	chaser.chasing = true
	go(beside(mother, 1.8), mother.direction)
	await create_timer(0.8).timeout
	print("1. Yanında dövüş varken: konuşma açık mı %s (false olmalı)" % hud.talk_open)
	for e in others:
		e.free()
	await wait_talk()
	print("   Dövüş bitince: %d söz, ilki «%s», oyun durdu mu %s, birbirlerine açıları %.0f° / %.0f°" % [hud.talk_lines.size(), hud.talk_lines[0][1], paused, off(player, mother), off(mother, player)])
	await create_timer(1.6).timeout
	await shot("1-konusma")
	await finish_talk()
	print("   Görevler %s; adı başında mı %s, haritada hedef mi %s, işaret %s (false olmalı), oyun durdu mu %s" % [lines(), quest.name_tag != null, daughter.is_in_group("gorev_hedefi"), mother.marker.visible, paused])

	# 2) Lorelai: yürüyerek yaklaş, tanır; sonra gerçek tıkla dövüş
	go(story.village_spot(Vector2(2, -8)))
	player.go_to(daughter.direction)
	var waited := 0.0
	while not quest.spotted and waited < 12.0:
		await create_timer(0.1).timeout
		waited += 0.1
	print("2. Yürüyünce tanıdı mı %s (%.1f sn, %.1f m), alt yazı «%s», görevler %s" % [quest.spotted, waited, daughter.global_position.distance_to(player.global_position), hud.say_label.text, lines()])
	await create_timer(0.3).timeout
	await shot("2-lorelai")
	GameCamera.third_person = false
	scene.camera.snap()
	await frames(3)
	await click(daughter)
	print("   Tık: hedef Lorelai mı %s" % (player.attack_target == daughter))
	waited = 0.0
	while not quest.freed and waited < 15.0:
		await create_timer(0.1).timeout
		waited += 0.1
	print("3. Mühür kırıldı mı %s (%.1f sn), fısıltı «%s», görevler %s, işaret %s, hedef kadın mı %s, mavi ruh %s" % [quest.freed, waited, hud.whisper_label.text, lines(), mother.marker.visible, mother.is_in_group("gorev_hedefi"), soul()])
	await create_timer(1.1).timeout
	await shot("3-ruh")
	await create_timer(2.6).timeout
	print("   sonra alt yazı «%s»" % hud.say_label.text)

	# 4) Kadına yürüyerek dön
	player.go_to(mother.direction)
	await wait_talk(25.0)
	print("4. Dönüş: %d söz, ilki «%s»" % [hud.talk_lines.size(), hud.talk_lines[0][1]])
	await create_timer(1.6).timeout
	await shot("4-veda")
	await finish_talk()
	await create_timer(2.5).timeout
	print("   Görevler %s; işaret %s, hedef %s, bakıyor mu %s (üçü de false olmalı), ilk yönüne dönüşü %.0f° kaldı, alt yazı «%s»" % [lines(), mother.marker.visible, mother.is_in_group("gorev_hedefi"), mother.watches, rad_to_deg(mother.facing.angle_to(mother.home_facing)), hud.say_label.text])
	await shot("5-sirtini-doner")
	go(story.village_spot(PlanetStory.MOTHER_AT + Vector2(0, -9)))
	await create_timer(0.3).timeout
	go(beside(mother, 1.8), mother.direction)
	await create_timer(0.4).timeout
	print("5. Yeniden gelince: kutu %s (false olmalı), alt yazı «%s»" % [hud.talk_open, hud.say_label.text])


func late_run() -> void:
	for e in get_nodes_in_group("dusman"):
		if e != daughter:
			e.free()
	go(beside(daughter, 3.0), daughter.direction)
	await create_timer(0.5).timeout
	print("G1. Konuşmadan yaklaşınca: tanıdı mı %s (false olmalı)" % quest.spotted)
	daughter.hit(player.global_position, 999.0)
	await create_timer(0.3).timeout
	print("G2. Fısıltı «%s», görevler %s, işaret %s (true olmalı)" % [hud.whisper_label.text, lines(), mother.marker.visible])
	go(beside(mother, 1.8), mother.direction)
	await wait_talk()
	print("G3. Tek konuşma: %d söz, ikincisi «%s»" % [hud.talk_lines.size(), hud.talk_lines[1][1]])
	await finish_talk()
	print("    Görevler %s, alt yazı «%s»" % [lines(), hud.say_label.text])


func lines() -> Array:
	return scene.quests.lines().filter(func(l): return not "Coldharbour" in l[0] and not "Sessizlik" in l[0])


func soul() -> bool:
	return scene.get_children().any(func(c): return "with_soul" in c and c.with_soul and not c.release)


func clear(at: Vector3) -> bool:
	return PlanetMove.open_at(player.planet, scene.objects, scene.decor, at)


func meters(a: Vector3, b: Vector3) -> float:
	return a.distance_to(b) * player.planet.radius


## İkisinin arasındaki açı: a'nın baktığı yön ile b'ye giden yön
func off(a: Node3D, b: Node3D) -> float:
	return rad_to_deg(a.facing.angle_to(PlanetMove.tangent(a.direction, b.global_position)))


## Yanında, rotanın geldiği yanda boş bir nokta
func beside(who: Node3D, distance: float) -> Vector3:
	var back := PlanetMove.tangent(who.direction, story.places[PlanetStory.START])
	return (who.global_position + back * distance).normalized()


func wait_talk(limit := 5.0) -> void:
	var waited := 0.0
	while not hud.talk_open and waited < limit:
		await create_timer(0.1).timeout
		waited += 0.1
	if not hud.talk_open:
		print("   KUTU AÇILMADI: kadına %.1f m" % player.global_position.distance_to(mother.global_position))


func finish_talk() -> void:
	hud.advance_talk(true)
	await create_timer(0.4).timeout


func go(at: Vector3, look_at := Vector3.ZERO) -> void:
	player.path.clear()
	player.target = Vector3.ZERO
	player.place(at)
	if look_at != Vector3.ZERO:
		player.facing = PlanetMove.tangent(player.direction, look_at * player.planet.radius - player.global_position)
		player.apply_transform()
	scene.decor.build_now()
	scene.objects.build_now()
	player.planet.refine_now()
	if scene.camera.third_person:
		scene.camera.ahead = player.facing
	scene.camera.snap()


func click(who: Node3D) -> void:
	var at: Vector2 = scene.camera.unproject_position(who.global_position + who.direction)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = root.get_screen_transform() * at
		event.global_position = event.position
		Input.parse_input_event(event)
		await frames(2)


func frames(count: int) -> void:
	for i in count:
		await process_frame


func shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir + "/" + file + ".png")
