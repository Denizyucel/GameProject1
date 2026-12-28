# Gezegende toplanan şeyleri dener: Unutulan İsimler'in beş sayfası (boş ve ulaşılabilir yerde mi; yoldan yürüyüp alma,
# görev, ödül; planet/planet_names.gd) ve can iksiri (sıçrama, can tamken alınmama, 25 can, düşme sıklığı).
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_items_test.gd -- <klasör>

extends SceneTree

var out_dir: String
var scene: Node3D
var player: PlanetPlayer


func _initialize() -> void:
	out_dir = OS.get_cmdline_user_args()[0]
	GameCamera.third_person = false
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await frames(5)
	player = scene.player
	var story: PlanetStory = scene.get_node("Hikaye")
	var names: PlanetNames = scene.get_node("IsimSayfalari")
	await create_timer(0.7).timeout
	print("0. Doğuşta konmuş sayfa: %d, bekleyen %d (5 olmalı toplam)" % [names.get_child_count(), names.waiting.size()])
	story.set_process(false) # düşman, köylü ve durak karışmasın
	for i in PlanetNames.PAGES.size():
		var spec: Dictionary = PlanetNames.PAGES[i]
		var route: Array = spec["at"]
		var want := story.route_spot(route[0], route[1], route[2], spec["side"])
		var start := story.route_spot(route[0], route[1], route[2], Vector2(0, spec["side"].y))
		GameCamera.third_person = i % 2 == 1
		go(scene.free_spot(start), want)
		await create_timer(0.7).timeout
		var page: NamePage = null
		for child in names.get_children():
			if child is NamePage and child.person == spec["person"]:
				page = child
		if page == null:
			print("%d. %s: SAYFA YOK" % [i + 1, spec["person"]])
			continue
		await shot("sayfa-%d" % (i + 1))
		var up := page.global_position.normalized()
		var moved := up.distance_to(want) * player.planet.radius
		var far := page.global_position.distance_to(player.global_position)
		var lean := rad_to_deg(page.global_basis.y.angle_to(up))
		player.go_to(up)
		var waited := 0.0
		while not page.taken and waited < 14.0:
			await create_timer(0.1).timeout
			waited += 0.1
		print("%d. %s: istenen yerden %.1f m, eğikliği %.1f°, yoldan %.0f m; yürüyünce alındı mı %s (%.1f sn), görev %s, alt yazı «%s»" % [i + 1, page.person, moved, lean, far, page.taken, waited, quest(), scene.hud.say_label.text])
		await create_timer(0.4).timeout
	print("   Can %.0f / %.0f (110 / 110 olmalı)" % [player.health, player.max_health])
	await create_timer(PlanetNames.DONE_PAUSE).timeout
	print("   Son söz «%s»" % scene.hud.say_label.text)

	GameCamera.third_person = false
	go(scene.free_spot(story.village_spot(Vector2(8, 9))), story.places["Coldharbour"])
	await frames(3)
	var side := PlanetMove.tangent(player.direction, scene.camera.global_basis.x)
	var potion: Node3D = scene.drop_potion((player.global_position + side * 3.0).normalized())
	var top := 0.0
	while potion.pop_time >= 0:
		top = maxf(top, potion.global_position.length() - player.planet.surface_point(potion.global_position.normalized()).length())
		await process_frame
	await create_timer(0.5).timeout
	await shot("iksir")
	var spot := potion.global_position.normalized()
	print("6. İksir: sıçrama tepesi %.1f m, yerden %.2f m, oyuncuya %.1f m" % [top, potion.global_position.distance_to(player.planet.surface_point(spot)), potion.global_position.distance_to(player.global_position)])
	go(spot, spot)
	await create_timer(0.3).timeout
	print("   Can tamken alındı mı %s (false olmalı)" % potion.taken)
	player.take_damage(60.0)
	await create_timer(0.6).timeout
	print("   60 hasardan sonra can %.0f (75 olmalı), iksir silindi mi %s" % [player.health, not is_instance_valid(potion)])

	# Düşme sıklığı: kuralın kendisi 10000 ölümde; sonra gerçek ölümle (olasılık tuttuğu ilk ana kadar) ve Lorelai gibi biriyle
	var potions := 0
	var closest := 999
	var last := -999
	for i in 10000:
		if scene.potion_falls():
			potions += 1
			closest = mini(closest, i - last)
			last = i
	print("7. 10000 ölümde %d iksir (~1430 beklenir), iki iksir arası en az %d ölüm (3 olmalı)" % [potions, closest])
	var tries := 0
	while bottles() == 0 and tries < 40:
		tries += 1
		await kill(false)
	print("   Gerçek ölümle %d. düşmandan düştü" % tries)
	for bottle in scene.get_children().filter(func(c): return "HEAL" in c):
		bottle.free()
	for i in 8:
		scene.kills_since_potion = 99
		await kill(true)
	print("   Adı olan 8 düşmandan %d iksir (0 olmalı)" % bottles())
	quit()


func bottles() -> int:
	return scene.get_children().filter(func(c): return "HEAL" in c).size()


## Bir düşmanı koy, bedeni yere vardı say, kaldır
func kill(named: bool) -> void:
	var enemy: PlanetEnemy = scene.add_enemy(player.direction)
	enemy.soul_rises = named
	enemy.buried.emit(enemy.global_position)
	enemy.queue_free()
	await process_frame


func quest() -> Array:
	return scene.quests.lines().filter(func(l): return PlanetNames.TITLE in l[0])


func go(at: Vector3, look_at: Vector3) -> void:
	player.path.clear()
	player.target = Vector3.ZERO
	player.place(at)
	player.facing = PlanetMove.tangent(player.direction, look_at * player.planet.radius - player.global_position)
	player.apply_transform()
	scene.decor.build_now()
	scene.objects.build_now()
	player.planet.refine_now()
	if scene.camera.third_person:
		scene.camera.ahead = player.facing
	scene.camera.snap()


func frames(count: int) -> void:
	for i in count:
		await process_frame


func shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir + "/" + file + ".png")
