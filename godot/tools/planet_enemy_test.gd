# Altın Ölümsüz'ün (planet_enemy.gd) vitrini: her animasyondan bir an, oyuncunun yanında yan yana; yürüme hızı ve
# darbe anı ölçülür. Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_enemy_test.gd -- <klasör>

extends SceneTree

const POSES := [["idle", 0.3], ["idle2", 0.3], ["walk", 0.3], ["run", 0.3], ["pence", 0.45], ["gosteri", 0.4], ["olum", 0.5]]


func _initialize() -> void:
	var out_dir: String = OS.get_cmdline_user_args()[0]
	GameCamera.third_person = true
	var scene: Node3D = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.arena = true
	root.add_child(scene)
	current_scene = scene
	for i in 5:
		await process_frame
	scene.get_node("HUD").visible = false
	var player: PlanetPlayer = scene.get_node("Oyuncu")
	var up := player.direction
	var planet: Planet = player.planet
	player.place((up * planet.radius + PlanetMove.tangent(up, scene.camera.ahead) * 16.0).normalized()) # çeşmeden uzak
	up = player.direction
	for old in scene.get_node("Dusmanlar").get_children():
		old.free()
	scene.camera.snap()
	await process_frame
	var ahead: Vector3 = scene.camera.ahead
	var right := ahead.cross(up)
	for i in POSES.size():
		var enemy: PlanetEnemy = scene.ENEMY_SCENE.instantiate()
		enemy.custom_style = PlanetEnemy.STYLES[0]
		enemy.planet = planet
		enemy.objects = scene.objects
		enemy.decor = scene.decor
		enemy.place((up * planet.radius + ahead * 3.5 + right * (i - 3) * 1.9).normalized())
		enemy.facing = -ahead
		scene.get_node("Dusmanlar").add_child(enemy)
		enemy.set_physics_process(false)
		enemy.apply_transform()
		var clip: String = "hareket/" + POSES[i][0]
		enemy.animation_player.play(clip)
		enemy.animation_player.seek(enemy.animation_player.get_animation(clip).length * POSES[i][1], true)
		enemy.animation_player.pause()
		if i == 0:
			print("Yürüme %.2f m/sn, koşma %.2f m/sn, darbe anı %.2f, yere varma %.2f sn" % [
				PlanetEnemy.clip_speeds["walk"], PlanetEnemy.clip_speeds["run"], PlanetEnemy.claw_hit_moment, PlanetEnemy.landing_moment])
	for i in 10:
		await process_frame
	await shot(out_dir + "/vitrin-tps.png")
	scene.camera.zoom = 2.2
	scene.camera.zoom_target = 2.2
	player.visible = false
	for i in 10:
		await process_frame
	await shot(out_dir + "/vitrin-yakin.png")
	GameCamera.third_person = false
	scene.camera.zoom = 1.6
	scene.camera.zoom_target = 1.6
	player.visible = true
	for i in 10:
		await process_frame
	await shot(out_dir + "/vitrin-izo.png")
	quit()


func shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
