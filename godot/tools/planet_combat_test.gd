# Gezegende dövüşü dener: düşmanlar yere dik oturuyor mu; yakına gelen düşman fark edip pençeyle vuruyor mu; düşmana
# gerçek tıkla karakter kovalayıp öldürene kadar vuruyor mu; mührü kırılınca efekt çıkıyor mu; düşman barı görünüyor mu;
# Shift + tık olduğu yerde vuruyor mu.
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_combat_test.gd -- <klasör>

extends SceneTree

var out_dir: String
var broken := 0


func _initialize() -> void:
	out_dir = OS.get_cmdline_user_args()[0]
	var scene: Node3D = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.arena = true
	root.add_child(scene)
	await process_frame
	var player: PlanetPlayer = scene.get_node("Oyuncu")
	var camera: PlanetCamera = scene.get_node("Kamera")
	var planet: Planet = scene.get_node("Arazi")
	var hud: CanvasLayer = scene.get_node("HUD")
	var enemies: Array = scene.get_node("Dusmanlar").get_children()
	for i in 20:
		await process_frame

	# 1) Yerleşim: yerde mi, dik mi
	var lines := []
	for enemy: PlanetEnemy in enemies:
		var up := enemy.direction
		var ground := planet.radius + maxf(planet.height_at(up), 0.0)
		lines.append("%.0f m (yerden %.2f, diklik %.2f)" % [enemy.global_position.distance_to(player.global_position), enemy.global_position.length() - ground, enemy.global_basis.y.normalized().dot(up)])
		enemy.seal_broken.connect(func(_e: Node3D) -> void: broken += 1)
	print("1. %d düşman: %s" % [enemies.size(), ", ".join(lines)])

	# 2) En yakın düşmanı oyuncunun 3 m önüne getir: fark edip vurmalı
	var nearest: PlanetEnemy = enemies[0]
	for enemy: PlanetEnemy in enemies:
		if enemy.global_position.distance_to(player.global_position) < nearest.global_position.distance_to(player.global_position):
			nearest = enemy
	var east := PlanetMove.tangent(player.direction, camera.global_basis.x)
	nearest.place(free_near(planet, scene, (player.direction * planet.radius + east * 3.0).normalized()))
	var health_before := player.health
	await create_timer(4.0).timeout
	await shot("1-dusman-saldiriyor")
	print("2. Yakındaki düşman (%s): kovalıyor mu %s, oyuncunun canı %.0f → %.0f" % [nearest.style["name"], nearest.chasing, health_before, player.health])

	# 3) Düşmana gerçek tık: kovala, ölene kadar vur
	var chest := nearest.global_position + nearest.direction * 1.0
	click(camera.unproject_position(chest), false)
	await frames(3)
	print("3. Düşmana tık: hedef seçildi mi %s, düşman barı görünüyor mu %s" % [player.attack_target == nearest, (hud.get_node("DusmanCani") as CanvasItem).modulate.a > 0.01 and (hud.get_node("DusmanCani") as CanvasItem).visible])
	await shot("2-dovus")
	var t := 0.0
	var seen_effect := false
	while t < 25.0 and nearest.alive:
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	await frames(6)
	for child in scene.get_children():
		if child.scene_file_path == "res://effects/seal_break.tscn":
			seen_effect = true
	await shot("3-muhur-kirildi")
	print("   %s: %.1f sn, mühür kırıldı sinyali %d, efekt sahnede mi %s, oyuncunun canı %.0f" % [
		"öldü" if not nearest.alive else "ÖLMEDİ", t, broken, seen_effect, player.health])

	# 4) Shift + tık: olduğu yerde vurur
	await create_timer(1.0).timeout
	click(Vector2(700, 300), true)
	await frames(3)
	print("4. Shift + tık: vuruyor mu %s (%s), yürüyor mu %s" % [not player.attack.is_empty(), player.attack.get("name", "-"), player.walking])
	await create_timer(1.5).timeout
	quit()


func free_near(planet: Planet, scene: Node3D, near: Vector3) -> Vector3:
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


func click(at: Vector2, shift: bool) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.shift_pressed = shift
		event.position = at
		event.global_position = at
		Input.parse_input_event(event)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
