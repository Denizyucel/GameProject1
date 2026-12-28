# Gezegende itişmeyi dener (planet/planet_crowd.gd): 5 iskelet + golem ile 5 düşman üst üste başlayıp dövüşür; her karede en
# çok iç içe geçen ikili ölçülür. Sonra oyuncu iskeletlerin arasından geçer, köylüye karşıdan yürür, köylünün üstüne tıklar,
# bir duvarın dibinde golemle sıkışır. Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_crowd_test.gd -- <klasör> [yok]
# yok: itişme kapalı (karşılaştırmak için)

extends SceneTree

var scene: Node3D
var player: PlanetPlayer
var crowd: PlanetCrowd


func _initialize() -> void:
	var out_dir: String = OS.get_cmdline_user_args()[0]
	var off := "yok" in OS.get_cmdline_user_args()
	GameCamera.third_person = false
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.arena = true
	root.add_child(scene)
	current_scene = scene
	await create_timer(0.5).timeout
	player = scene.player
	crowd = scene.get_node("Kalabalik")
	crowd.set_physics_process(not off)
	player.set_process_unhandled_input(false)
	for old in scene.get_node("Dusmanlar").get_children():
		old.free()
	scene.camera.zoom = 1.8
	scene.camera.zoom_target = 1.8
	player.place(scene.free_spot(near(player.direction, 0, 14)))
	scene.camera.snap()

	# 1) Dövüş: herkes iki noktaya üst üste konur
	var at := player.direction
	for i in 5:
		var minion: PlanetMinion = load("res://planet/planet_minion.tscn").instantiate()
		add(minion, near(at, 2, 0))
		minion.slot_angle = i * 2.4
		minion.max_health = 9999.0
		minion.health = 9999.0
	scene.spawn_golem(near(at, 2.5, 0))
	scene.golem.health = 9999.0
	scene.golem.rise_time = 1.4
	await create_timer(1.2).timeout
	var resting := await watch(1.0)
	print("0. Ayakta beklerken en sıkışık ikili %%%d (100 = tam yan yana), %s" % [resting[0] * 100, resting[1]])
	for i in 5:
		var enemy: PlanetEnemy = scene.add_enemy(near(at, 6, 0))
		enemy.health = 200.0
	player.health = 9999.0
	var result: Array = await watch(3.0)
	await shot(out_dir + "/1-dovus.png")
	var rest: Array = await watch(4.0)
	var lost := 0.0
	for enemy in get_nodes_in_group("dusman"):
		lost += 200.0 - enemy.health
	print("1. Dövüş: en sıkışık ikili %%%d (%s); yarıdan fazla iç içe kare %d / %d; engel içinde kalan %d; düşmanların kaybettiği can %.0f (ölen %d), iskelet ve golemin aldığı hasar %.0f" % [
		minf(result[0], rest[0]) * 100, result[1] if result[0] < rest[0] else rest[1], result[2] + rest[2], result[3] + rest[3], result[4] + rest[4], lost, 5 - get_nodes_in_group("dusman").size(),
		get_nodes_in_group("iskelet").reduce(func(sum, m): return sum + 9999.0 - m.health, 0.0)])

	# 2) İskeletlerin arasından geç
	for enemy in get_nodes_in_group("dusman"):
		enemy.free()
	await create_timer(1.5).timeout
	await cross("2. İskeletlerin ve golemin arasından", player.direction, scene.golem.direction, 8.0)

	# 3) Köylü: tam karşıdan geçiş ve üstüne tıklama
	for minion in get_nodes_in_group("iskelet"):
		minion.free()
	var villager: PlanetVillager = load("res://planet/planet_villager.tscn").instantiate()
	villager.planet = player.planet
	villager.place(near(player.direction, 3, 0), player.global_position)
	scene.add_child(villager)
	var stood: Vector3 = villager.direction
	await cross("3. Köylünün içinden", player.direction, villager.direction, 6.0)
	player.go_to(villager.direction)
	await create_timer(2.5).timeout
	print("   Köylüye tık: yanında durdu mu %s, arası %.2f m (0.75 olmalı), köylü kıpırdadı mı %.2f m" % [player.target == Vector3.ZERO, player.global_position.distance_to(villager.global_position), stood.distance_to(villager.direction) * 1250])
	villager.free()

	# 4) Duvar dibi: golem oyuncunun üstüne konur, oyuncu yapının içine itilmemeli
	var wall := Vector3.ZERO
	for turn in 16:
		for step in range(2, 60):
			var spot := near(player.direction, step * 0.5 * cos(TAU * turn / 16), step * 0.5 * sin(TAU * turn / 16))
			if wall == Vector3.ZERO and not PlanetMove.open_at(player.planet, scene.objects, scene.decor, spot):
				wall = near(player.direction, (step - 1) * 0.5 * cos(TAU * turn / 16), (step - 1) * 0.5 * sin(TAU * turn / 16))
	player.place(wall)
	scene.golem = null
	scene.spawn_golem(wall)
	scene.golem.rise_time = 1.45
	var squeezed: Array = await watch(1.5)
	print("4. Duvar dibinde golemle üst üste: ara %.2f m (1.25 olmalı), engel içinde kalan %d kare (0 olmalı)" % [player.global_position.distance_to(scene.golem.global_position), squeezed[4]])
	quit()


func add(minion: PlanetMinion, at: Vector3) -> void:
	minion.planet = player.planet
	minion.objects = scene.objects
	minion.decor = scene.decor
	minion.leader = player
	minion.place(at)
	scene.get_node("Iskeletler").add_child(minion)
	minion.rise_time = minion.rise_duration - 0.02


func near(from: Vector3, right: float, ahead: float) -> Vector3:
	var east := PlanetMove.tangent(from, scene.camera.global_basis.x)
	return (from * player.planet.radius + east * right + from.cross(east) * ahead).normalized()


## Verilen süre boyunca her fizik karesi: [en küçük ara / gereken ara, hangi ikili, yarıdan çok iç içe kare, kare, engel içinde]
func watch(seconds: float) -> Array:
	var result := [INF, "", 0, 0, 0]
	for k in int(seconds * Engine.physics_ticks_per_second):
		await physics_frame
		await process_frame
		var bodies := crowd.gather()
		var worst := INF
		for i in bodies.size():
			if not PlanetMove.open_at(player.planet, scene.objects, scene.decor, bodies[i]["node"].direction):
				result[4] += 1
			for j in range(i + 1, bodies.size()):
				var ratio: float = bodies[i]["node"].global_position.distance_to(bodies[j]["node"].global_position) / (bodies[i]["radius"] + bodies[j]["radius"])
				worst = minf(worst, ratio)
				if ratio < result[0] and k > 30: # ilk yarım saniye ayrılmaları için
					result[0] = ratio
					result[1] = "%s - %s" % [bodies[i]["node"].name, bodies[j]["node"].name]
		result[2] += int(worst < 0.5 and k > 30)
		result[3] += 1
	return result


## from'dan through'nun içinden geçip öte yana yürü
func cross(label: String, from: Vector3, through: Vector3, length: float) -> void:
	var goal := (from * player.planet.radius + PlanetMove.tangent(from, (through - from) * player.planet.radius) * length).normalized()
	player.go_to(goal)
	var time := 0.0
	while player.direction.distance_to(goal) * player.planet.radius > 0.5 and time < 8.0:
		await physics_frame
		time += 1.0 / Engine.physics_ticks_per_second
	print("%s geçiş: %s, %.1f sn (boş yolda %.1f)" % [label, "vardı" if time < 8.0 else "VARAMADI", time, length / 3.0])


func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
