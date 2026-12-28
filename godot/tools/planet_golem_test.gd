# Altın Şampiyon → altın anahtar → rün halkası → kemik golemi zincirini dener (planet/planet_champion.gd, planet_golem.gd):
# şampiyon yolun kenarında boş yerde mi, yaklaşınca görev; halkaya anahtarsız gelince söz; gerçek tıkla dövüş; anahtar;
# mührün kırılması, golemin kalkışı, takibi, dövüşü, ölümü, bekleme ve gerçek 2 tuşuyla çağırma.
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_golem_test.gd -- <klasör>

extends SceneTree

var out_dir: String
var scene: Node3D
var player: PlanetPlayer
var story: PlanetStory
var chain: PlanetChampion
var hud: CanvasLayer


func _initialize() -> void:
	out_dir = OS.get_cmdline_user_args()[0]
	GameCamera.third_person = false
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await frames(5)
	player = scene.player
	hud = scene.hud
	story = scene.get_node("Hikaye")
	chain = scene.get_node("Sampiyon")
	story.waiting.clear() # öteki gruplar karışmasın
	story.set_process(false)
	await key(KEY_2)
	print("0. Hak yokken 2 tuşu: golem %s, golem karesi %s (ikisi de yok/false olmalı)" % [scene.golem, hud.get_node("Beceriler/Golem").visible])

	# 1) Önce halka (anahtarsız)
	var circle := chain.circle
	go(toward(circle, 7.0), circle)
	await create_timer(1.0).timeout
	var here := circle.global_position.normalized()
	var clear := range(24).filter(func(i): return not PlanetMove.open_at(player.planet, scene.objects, scene.decor, (circle.global_position + PlanetMove.tangent(here, Vector3.UP).rotated(here, TAU * i / 24) * (2.6 if i % 2 else 1.3)).normalized())).size()
	var heights: Array = range(12).map(func(i): return player.planet.height_at((circle.global_position + PlanetMove.tangent(here, Vector3.UP).rotated(here, TAU * i / 12) * 2.6).normalized()) - player.planet.height_at(here))
	print("1. Halka: çevresinde kapalı nokta %d (0 olmalı), kenarının yükseklik farkı %.2f..%.2f m" % [clear, heights.min(), heights.max()])
	await shot("1-halka-izo")
	GameCamera.third_person = true
	go(toward(circle, 7.0), circle)
	await create_timer(0.8).timeout
	await shot("1-halka-tps")
	player.go_to(here)
	await create_timer(3.0).timeout
	print("   Anahtarsız: alt yazı «%s», mühür açık mı %s (false), görev %s, haritada şampiyonun yeri mi %s" % [hud.say_label.text, circle.opened, lines(), chain.champion_spot.is_in_group("gorev_hedefi")])

	# 2) Şampiyon
	GameCamera.third_person = false
	go(toward(chain.champion_spot, 12.0), chain.champion_spot)
	await create_timer(1.0).timeout
	var champion := chain.champion
	print("2. Şampiyon '%s': can %.0f, boş yerde mi %s, istenen yere %.1f m, yola %.0f m; hedef mi %s" % [champion.style["name"], champion.health, PlanetMove.open_at(player.planet, scene.objects, scene.decor, champion.direction), champion.global_position.distance_to(chain.champion_spot.global_position), chain.CHAMPION_SIDE.x, champion.is_in_group("gorev_hedefi")])
	go(toward(champion, 6.5), champion)
	await create_timer(0.7).timeout
	await shot("2-sampiyon")
	GameCamera.third_person = true
	go(toward(champion, 4.0), champion)
	await create_timer(0.5).timeout
	await shot("2-sampiyon-tps")
	GameCamera.third_person = false
	go(toward(champion, 6.5), champion)
	await frames(4)
	await click(champion)
	print("   Tık: hedef şampiyon mu %s" % (player.attack_target == champion))
	var waited := 0.0
	while champion.alive and player.alive and waited < 40.0:
		await create_timer(0.1).timeout
		waited += 0.1
	print("   Dövüş: %.0f sn, şampiyon %s, oyuncunun canı %.0f; görev %s, alt yazı «%s»" % [waited, "ayakta" if champion.alive else "düştü", player.health, lines(), hud.say_label.text])
	if champion.alive:
		if not player.alive:
			await create_timer(4.5).timeout
		champion.hit(player.global_position, 999.0)
	await create_timer(0.75).timeout
	player.path.clear()
	await shot("3-anahtar")
	var keys := scene.get_children().filter(func(c): return c is GoldenKey)
	if not keys.is_empty() and not keys[0].taken:
		player.go_to(keys[0].global_position.normalized())
	waited = 0.0
	while not chain.has_key and waited < 6.0:
		await create_timer(0.1).timeout
		waited += 0.1
	print("3. Anahtar alındı mı %s, görev %s, alt yazı «%s»" % [chain.has_key, lines(), hud.say_label.text])
	await create_timer(0.2).timeout
	print("   Haritada hedef halka mı %s" % circle.is_in_group("gorev_hedefi"))

	# 4) Halka açılır, golem kalkar
	GameCamera.third_person = true
	go(toward(circle, 6.0), circle)
	player.go_to(here)
	waited = 0.0
	while not chain.rite_done and waited < 6.0:
		await create_timer(0.1).timeout
		waited += 0.1
	print("4. Halkaya gelince büyü başladı mı %s, alt yazı «%s»" % [player.cast_time >= 0, hud.say_label.text])
	waited = 0.0
	while scene.golem == null and waited < 6.0:
		await create_timer(0.05).timeout
		waited += 0.05
	await create_timer(0.9).timeout
	await shot("4-kalkis")
	await create_timer(1.6).timeout
	await shot("5-golem")
	var golem: PlanetGolem = scene.golem
	print("   Golem ayakta mı %s, can %.0f, eğikliği %.1f°, görev %s, golem karesi %s, fısıltı «%s», hedef kaldı mı %s (false)" % [golem.alive, golem.health, rad_to_deg(golem.global_basis.y.normalized().angle_to(golem.global_position.normalized())), lines(), hud.get_node("Beceriler/Golem").visible, hud.whisper_label.text, circle.is_in_group("gorev_hedefi")])

	# 5) Takip ve dövüş
	GameCamera.third_person = false
	player.go_to(player.direction.slerp(story.places["Son Işık Feneri"], 16.0 / player.planet.radius / player.direction.angle_to(story.places["Son Işık Feneri"])))
	await create_timer(6.0).timeout
	print("5. Takip: oyuncuya %.1f m, yerde mi %.2f m" % [golem.global_position.distance_to(player.global_position), golem.global_position.distance_to(player.planet.surface_point(golem.direction))])
	var enemy: PlanetEnemy = scene.add_enemy((golem.global_position + golem.facing * 4.5).normalized())
	var full := enemy.health
	player.set_process_unhandled_input(false)
	waited = 0.0
	while enemy.alive and waited < 15.0:
		await create_timer(0.1).timeout
		waited += 0.1
		if waited > 2.0 and waited < 2.15:
			await shot("6-dovus")
	print("   Golem %.0f canlık düşmanı %.1f sn'de yendi mi %s; golemin canı %.0f" % [full, waited, not enemy.alive, golem.health])
	player.set_process_unhandled_input(true)

	# 6) Ölüm, bekleme, yeniden çağırma
	golem.take_damage(999.0)
	await frames(3)
	print("6. Canı bitince: golem %s, bekleme %.0f sn" % [scene.golem, scene.golem_cooldown])
	await create_timer(1.0).timeout
	await key(KEY_2)
	print("   Beklerken 2: alt yazı «%s», golem %s" % [hud.say_label.text, scene.golem])
	await shot("7-bekleme")
	scene.golem_cooldown = 0.0
	player.mana = 30.0
	await key(KEY_2)
	print("   Mana 30 iken: büyü başladı mı %s (false)" % (player.cast_time >= 0))
	player.mana = 100.0
	await key(KEY_2)
	await create_timer(3.5).timeout
	print("   Mana 100 iken: golem ayakta mı %s, mana %.0f (50 + yenilenen), oyuncuya %.1f m" % [is_instance_valid(scene.golem) and scene.golem.alive, player.mana, scene.golem.global_position.distance_to(player.global_position) if scene.golem else -1.0])
	await key(KEY_2)
	print("   Ayaktayken 2: «%s»" % hud.say_label.text)
	quit()


func lines() -> Array:
	return scene.quests.lines().filter(func(l): return "Şampiyon" in l[0] or "halka" in l[0])


## who'dan, köyün geldiği yana distance metre
func toward(who: Node3D, distance: float) -> Vector3:
	var up := who.global_position.normalized()
	return scene.free_spot((who.global_position + PlanetMove.tangent(up, story.places["Coldharbour"]) * distance).normalized())


func go(at: Vector3, look_at: Node3D) -> void:
	player.path.clear()
	player.target = Vector3.ZERO
	player.place(at)
	player.facing = PlanetMove.tangent(player.direction, look_at.global_position - player.global_position)
	player.apply_transform()
	scene.decor.build_now()
	scene.objects.build_now()
	player.planet.refine_now()
	if scene.camera.third_person:
		scene.camera.ahead = player.facing
	scene.camera.snap()


func key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await frames(3)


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
