# Gezegende kemik mızrağını dener: düşmana gerçek sağ tık (mızrak, mana, 15 hasar), arka arkaya iki düşmanı delip geçme,
# binaya atınca duvarda kırılma, Ctrl + tık, 0.8 sn bekleme (hızlı iki tıkta tek mızrak).
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_spear_test.gd -- <klasör>

extends SceneTree

var out_dir: String
var scene: Node3D
var player: PlanetPlayer
var planet: Planet
var camera: PlanetCamera


func _initialize() -> void:
	out_dir = OS.get_cmdline_user_args()[0]
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.arena = true
	root.add_child(scene)
	await process_frame
	player = scene.get_node("Oyuncu")
	planet = scene.get_node("Arazi")
	camera = scene.get_node("Kamera")
	var enemies: Array = scene.get_node("Dusmanlar").get_children()
	for i in 20:
		await process_frame
	var east := PlanetMove.tangent(player.direction, camera.global_basis.x)

	# 1) 8 m sağdaki düşmana sağ tık
	var first: PlanetEnemy = enemies[0]
	var second: PlanetEnemy = enemies[1]
	first.place(open_near((player.direction * planet.radius + east * 6.0).normalized()))
	# İkincisi tam çizgide: oyuncudan birinciye uzanan çizginin 9.5 m'sinde
	var along := PlanetMove.tangent(player.direction, first.global_position - player.global_position)
	second.place((player.direction * planet.radius + along * 9.5).normalized())
	# Delip geçmeyi ölçmek için ikisi de yerinde dursun (yoksa fark edip yer değiştiriyorlar)
	first.set_physics_process(false)
	second.set_physics_process(false)
	await frames(3)
	var hp1 := first.health
	var hp2 := second.health
	var mana := player.mana
	click(camera.unproject_position(first.global_position + first.direction * 1.0), MOUSE_BUTTON_RIGHT, false)
	await frames(3)
	print("1. Sağ tık: mızrak büyüsü başladı mı %s, mana %.0f → %.0f" % [not player.spear.is_empty(), mana, player.mana])
	var line_dir := PlanetMove.tangent(player.direction, first.global_position - player.global_position)
	var rel := second.global_position - player.global_position
	var side := rel - line_dir * rel.dot(line_dir) - player.direction * rel.dot(player.direction)
	print("   İkinci düşman çizgiden %.2f m yanda, %.1f m ötede" % [side.length(), rel.dot(line_dir)])
	var flying: PlanetSpear = null
	var broke := -1.0
	for i in 150:
		await physics_frame
		if flying == null:
			for child in scene.get_children():
				if child is PlanetSpear:
					flying = child
		elif is_instance_valid(flying) and flying.broken:
			broke = flying.travelled
			break
	print("   Mızrak %.1f m'de kırıldı" % broke)
	await shot("1-mizrak")
	await create_timer(0.5).timeout
	print("   İlk düşman (%s) canı %.0f → %.0f; arkasındaki (%s) %.0f → %.0f (delip geçmeli)" % [
		first.style["name"], hp1, first.health, second.style["name"], hp2, second.health])
	first.set_physics_process(true)
	second.set_physics_process(true)

	# 2) Hızlı iki sağ tık: bekleme (0.8 sn) yüzünden tek mızrak; harcanan manayla sayılır (mızrak başı 12)
	while count_spears() > 0:
		await process_frame
	await create_timer(0.5).timeout
	var mana2 := player.mana
	click(Vector2(900, 360), MOUSE_BUTTON_RIGHT, false)
	await create_timer(0.3).timeout
	click(Vector2(900, 360), MOUSE_BUTTON_RIGHT, false)
	await frames(2)
	print("2. Hızlı iki sağ tık: harcanan mana %.0f (12 olmalı: tek mızrak; arada ~1.5 yenilenir)" % (mana2 - player.mana))

	# 3) Binaya at: duvarda kırılmalı
	await create_timer(1.5).timeout
	var objects: PlanetObjects = scene.get_node("Yapilar")
	var best: Array = []
	for box: Array in objects.nearby:
		if (box[4] as float) > 2.5 and (best.is_empty() or (box[0] as Vector3).distance_to(player.global_position) < (best[0] as Vector3).distance_to(player.global_position)):
			best = box
	var wall_at: Vector3 = best[0]
	var to_wall := wall_at.distance_to(player.global_position)
	player.start_spear(wall_at)
	var spear_node: PlanetSpear = null
	for i in 60:
		await physics_frame
		for child in scene.get_children():
			if child is PlanetSpear and not (child as PlanetSpear).broken and (child as PlanetSpear).travelled < 0.5:
				spear_node = child
		if spear_node:
			break
	var broke_at := -1.0
	for i in 120:
		await physics_frame
		if not is_instance_valid(spear_node):
			break
		if spear_node.broken:
			broke_at = spear_node.travelled
			break
	print("3. Binaya: yapının merkezi %.1f m (yarı genişlik %.1f / %.1f), mızrak %.1f m'de kırıldı (14 m'den önce, merkezden önce olmalı)" % [
		to_wall, best[4], best[5], broke_at])
	await shot("2-duvar")

	# 4) Ctrl + sol tık
	await create_timer(1.0).timeout
	var mana4 := player.mana
	click(Vector2(500, 300), MOUSE_BUTTON_LEFT, true)
	await frames(3)
	print("4. Ctrl + tık: mızrak büyüsü başladı mı %s, mana %.0f → %.0f, yürümeye başladı mı %s" % [not player.spear.is_empty(), mana4, player.mana, player.target != Vector3.ZERO])
	await create_timer(1.0).timeout
	quit()


func count_spears() -> int:
	var n := 0
	for child in scene.get_children():
		if child is PlanetSpear:
			n += 1
	return n


func open_near(near: Vector3) -> Vector3:
	var east := PlanetMove.tangent(near, Vector3.UP)
	var north := near.cross(east)
	for r in range(0, 20):
		for a in 12:
			var angle := a / 12.0 * TAU
			var d := (near * planet.radius + (east * cos(angle) + north * sin(angle)) * r * 0.5).normalized()
			if PlanetMove.open_at(planet, scene.get_node("Yapilar"), scene.get_node("Dekor"), d):
				return d
	return near


func click(at: Vector2, button: MouseButton, ctrl: bool) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		event.ctrl_pressed = ctrl
		event.position = at
		event.global_position = at
		Input.parse_input_event(event)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
