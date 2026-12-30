# Act I rotasını dener (planet_story.gd): doğuş harabenin yanında mı, yanıyor mu; TPS kamerası duvarın dışında mı; rota
# baştan sona yürünebiliyor mu (oyundaki adım kuralıyla, takılırsa yol bulmayla; animasyonsuz, hızlı); düşman grupları
# boş yere mi konuyor; duraklar görev listesinde ilerliyor mu ve doğuş noktası oluyor mu.
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_story_test.gd -- <klasör>

extends SceneTree

const STRIDE := 0.4 # bir adım (m)
const PER_FRAME := 12 # karede kaç adım

var out_dir: String
var scene: Node3D
var player: PlanetPlayer
var camera: PlanetCamera
var planet: Planet


func _initialize() -> void:
	out_dir = OS.get_cmdline_user_args()[0]
	GameCamera.third_person = false
	scene = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Oyuncu")
	camera = scene.get_node("Kamera")
	planet = scene.get_node("Arazi")
	await create_timer(2.0).timeout
	var story: PlanetStory = scene.get_node("Hikaye")
	print("1. Doğuş: başlangıç durağına %.0f m, ateş %d, düşman %d (0 olmalı)" % [
		player.direction.distance_to(story.places[PlanetStory.START]) * planet.radius, story.get_node("Kutuphane").find_children("Alev", "", true, false).size(), near_enemies(60.0)])
	await shot("1-izometrik")
	await zoomed(0.45, "2-izometrik-uzak")
	GameCamera.third_person = true
	var inside := 0
	for i in 8:
		camera.ahead = PlanetMove.tangent(player.direction, camera.ahead).rotated(player.direction, TAU / 8)
		await frames(3)
		if scene.objects.wall_at(camera.global_position.normalized()):
			inside += 1
		if i % 3 == 0:
			await shot("3-tps-%d" % i)
	print("2. TPS: 8 yönün %d tanesinde kamera yapının içinde (0 olmalı)" % inside)

	story.get_node("Mektup").queue_free() # kaidenin yanından geçerken not açılıp oyunu durduruyordu: duraklar ilerlemiyordu
	player.set_physics_process(false)
	for s in PlanetStory.STOPS.size():
		await walk_to(story.places[PlanetStory.STOPS[s][0]], PlanetStory.STOPS[s][0])
		await create_timer(0.6).timeout
		var bad := 0
		for enemy: PlanetEnemy in scene.get_node("Dusmanlar").get_children().filter(func(node: Node) -> bool: return node is PlanetEnemy): # aralarında parıltı efekti de olabiliyor
			if scene.objects.blocked_far(enemy.direction) or scene.decor.blocked_far(enemy.direction) or planet.height_at(enemy.direction) < PlanetMove.SEA_LEVEL:
				bad += 1
		print("   durak %d, düşman %d (%d kötü yerde), doğuş noktası taşındı mı %s, görevler %s" % [
			story.stop, scene.get_node("Dusmanlar").get_child_count(), bad,
			player.spawn_direction.distance_to(player.direction) * planet.radius < 60.0, QuestLog.active.lines()])
		camera.snap()
		await shot("4-durak-%d-tps" % (s + 1))
	quit()


## Hedefe doğru oyunun adım kuralıyla yürü; takılırsa yol bul
func walk_to(goal: Vector3, title: String) -> void:
	var walked := 0.0
	var rescues := 0
	var route := PackedVector3Array()
	var shots := 0
	var straight := player.direction.distance_to(goal) * planet.radius
	while player.direction.distance_to(goal) * planet.radius > 30.0 and walked < straight * 2.5:
		for i in PER_FRAME:
			var aim := goal
			if not route.is_empty():
				if player.direction.distance_to(route[0]) * planet.radius < 0.6:
					route.remove_at(0)
				if not route.is_empty():
					aim = route[0]
			var before := player.direction
			var heading := player.step(player.tangent(aim), STRIDE)
			walked += STRIDE
			if heading == Vector3.ZERO or heading.dot(PlanetMove.tangent(before, aim)) < 0.3:
				rescues += 1
				if rescues > 60:
					print("3. %s: TAKILDI, kalan %.0f m" % [title, player.direction.distance_to(goal) * planet.radius])
					return
				var ahead := (player.direction * planet.radius + player.tangent(goal) * 60.0).normalized()
				player.go_to(ahead)
				route = PackedVector3Array(player.path)
				player.path.clear()
			else:
				player.facing = heading
		player.apply_transform()
		camera.ahead = PlanetMove.tangent(player.direction, player.facing)
		await process_frame
		if title == "Coldharbour" and shots == 0 and walked > 200.0:
			shots = 1
			camera.snap()
			await shot("4-kul-yolu")
	print("3. %s: %.0f m düz uzaklık, %.0f m yürüyüş, %d kez yol arandı, kalan %.0f m" % [title, straight, walked, rescues, player.direction.distance_to(goal) * planet.radius])


func near_enemies(reach: float) -> int:
	return scene.get_node("Dusmanlar").get_children().filter(func(e: Node3D) -> bool: return e.global_position.distance_to(player.global_position) < reach).size()


func zoomed(value: float, name: String) -> void:
	camera.zoom = value
	camera.zoom_target = value
	await frames(5)
	await shot(name)
	camera.zoom = 1.0
	camera.zoom_target = 1.0


func frames(n: int) -> void:
	for i in n:
		await process_frame


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
