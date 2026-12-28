# Gezegende ceset ve iskelet kaldırmayı dener: düşman ölünce ceset kalıyor mu; beceri çubuğunda iskelet karesi görünüp
# parlıyor mu; gerçek 1 tuşuyla büyü, ceset parlaması, iskeletin kalkışı ve HUD rozeti; iskelet yakındaki düşmana
# saldırıyor mu; canı bitince serbest kalıyor mu.
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_raise_test.gd -- <klasör>

extends SceneTree

var out_dir: String


func _initialize() -> void:
	out_dir = OS.get_cmdline_user_args()[0]
	var scene: Node3D = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.arena = true
	root.add_child(scene)
	current_scene = scene # beceri çubuğu durumu current_scene'den okur
	await process_frame
	var player: PlanetPlayer = scene.get_node("Oyuncu")
	var planet: Planet = scene.get_node("Arazi")
	var camera: PlanetCamera = scene.get_node("Kamera")
	var hud: CanvasLayer = scene.get_node("HUD")
	var enemies: Array = scene.get_node("Dusmanlar").get_children()
	for i in 20:
		await process_frame

	# 1) Bir düşmanı oyuncunun 4 m yanına getirip öldür: ceset kalmalı
	var east := PlanetMove.tangent(player.direction, camera.global_basis.x)
	var first: PlanetEnemy = enemies[0]
	first.place(free_near(scene, planet, (player.direction * planet.radius + east * 4.0).normalized()))
	first.hit(player.global_position, 999.0)
	await create_timer(2.5).timeout
	var corpses := get_nodes_in_group("ceset")
	var slot: Node = hud.get_node("Beceriler/Iskelet")
	print("1. Düşman öldü: ceset sayısı %d, cesedin oyuncuya uzaklığı %.1f m, beceri çubuğu görünüyor mu %s, iskelet karesi kullanılabilir mi %s" % [
		corpses.size(), corpses[0].global_position.distance_to(player.global_position) if corpses.size() > 0 else -1.0,
		(hud.get_node("Beceriler") as CanvasItem).visible, slot.get("usable")])
	await shot("1-ceset")

	# 2) Gerçek 1 tuşu: büyü, ceset parlar, yarısında iskelet kalkar
	var mana_before := player.mana
	key(KEY_1)
	await frames(3)
	print("2. 1 tuşu: büyü yapıyor mu %s, mana %.0f → %.0f" % [player.cast_time >= 0, mana_before, player.mana])
	await create_timer(0.5).timeout
	await shot("2-buyu")
	await create_timer(2.5).timeout
	var minions: Array = scene.get_node("Iskeletler").get_children()
	var rozet: Label = hud.get_node("ManaKuresi/Rozet")
	if minions.is_empty():
		print("   İSKELET KALKMADI")
		quit()
		return
	var minion: PlanetMinion = minions[0]
	var ground := planet.radius + maxf(planet.height_at(minion.direction), 0.0)
	print("   İskelet: sayı %d, ayakta mı %s, yerden %.2f m, diklik %.2f, rozet «%s», ceset kaldı mı %d" % [
		minions.size(), minion.alive, minion.global_position.length() - ground, minion.global_basis.y.normalized().dot(minion.direction), rozet.text, get_nodes_in_group("ceset").size()])
	await shot("3-iskelet")

	# 3) Oyuncu yürür: iskelet takip etmeli
	var walk_to := free_near(scene, planet, (player.direction * planet.radius - east * 8.0).normalized())
	player.go_to(walk_to)
	await create_timer(4.0).timeout
	print("3. Oyuncu 8 m yürüdü: iskeletin oyuncuya uzaklığı %.1f m" % minion.global_position.distance_to(player.global_position))

	# 4) Başka düşmanı iskeletin 3 m yanına getir: saldırmalı
	var second: PlanetEnemy = enemies[1]
	second.place(free_near(scene, planet, (minion.direction * planet.radius + east * 3.0).normalized()))
	var health_before: float = second.health
	await create_timer(5.0).timeout
	await shot("4-iskelet-dovusuyor")
	print("4. İskeletin yanında düşman (%s): canı %.0f → %.0f, iskeletin canı %.0f" % [second.style["name"], health_before, second.health, minion.health])

	# 5) İskeletin canı biterse serbest kalır
	minion.take_damage(999.0)
	await frames(5)
	print("5. İskelet öldü: kalan iskelet %d, rozet «%s»" % [scene.get_node("Iskeletler").get_child_count(), rozet.text])
	quit()


func free_near(scene: Node3D, planet: Planet, near: Vector3) -> Vector3:
	var objects: PlanetObjects = scene.get_node("Yapilar")
	var decor: PlanetDecor = scene.get_node("Dekor")
	var east := PlanetMove.tangent(near, Vector3.UP)
	var north := near.cross(east)
	for r in range(0, 20):
		for a in 12:
			var angle := a / 12.0 * TAU
			var d := (near * planet.radius + (east * cos(angle) + north * sin(angle)) * r * 0.5).normalized()
			if PlanetMove.open_at(planet, objects, decor, d):
				return d
	return near


func key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
