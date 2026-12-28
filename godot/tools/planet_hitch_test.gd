# Yolda takılma var mı: Act I rotasını (manastır → Coldharbour → Sessizlik → Son Işık) hızlı ilerler, geç kalan kareleri ve o karede
# sahneye ne eklendiğini yazar. Yeni bir karakter / bölüm koyarken çalıştır: 30 ms'yi aşan kare oyunda takılma olarak hissedilir.
# Çalıştırma:  godot --path godot --disable-vsync --resolution 1280x720 -s tools/planet_hitch_test.gd [-- <sınır ms>]

extends SceneTree

const SPEED := 16.0 # m/sn (yürüyüşün 5 katı)
const BOX := ["Dusmanlar", "Iskeletler"]

var world: Node3D
var added: Array[String] = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var limit := float(args[0]) if not args.is_empty() else 30.0
	var start := Time.get_ticks_msec()
	world = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	await process_frame
	print("Açılış: %d ms" % (Time.get_ticks_msec() - start))
	for i in 60:
		await process_frame
	world.get_node("Hikaye/Mektup").free() # rota üstünden geçiyor: okununca oyun durur, kimse konmazdı
	node_added.connect(on_added)
	var player: PlanetPlayer = world.player
	var stops := PlanetStory.load_places()
	var late := 0
	var worst := 0.0
	var times := []
	var at := player.direction
	for stop: Array in PlanetStory.STOPS:
		var goal: Vector3 = stops[stop[0]]
		var walked := 0.0
		var last := Time.get_ticks_usec()
		added.clear()
		print("→ %s" % stop[0])
		while at.distance_to(goal) * player.planet.radius > 30.0:
			await process_frame
			var now := Time.get_ticks_usec()
			var ms := (now - last) / 1000.0
			last = now
			times.append(ms)
			worst = maxf(worst, ms)
			if ms > limit:
				late += 1
				print("   %4.0f m: %5.1f ms  %s" % [walked, ms, ", ".join(added) if not added.is_empty() else "(yeni düğüm yok)"])
			added.clear()
			var step := SPEED * minf(ms / 1000.0, 0.05)
			walked += step
			at = (at + PlanetMove.tangent(at, goal) * step / player.planet.radius).normalized()
			player.health = player.max_health
			player.direction = at
			player.facing = PlanetMove.tangent(at, goal)
			player.apply_transform()
	print("Konanlar: Anne %s, Yüzbaşı %s, düşman %d, oyun duruyor mu %s" % [world.has_node("Anne"), is_instance_valid(world.get_node("Hikaye").captain), world.get_node("Dusmanlar").get_child_count(), paused])
	times.sort()
	print("Kare: ortanca %.1f ms, %d kareden %d tanesi %.0f ms'yi aştı, en kötüsü %.1f ms" % [times[times.size() / 2], times.size(), late, limit, worst])
	quit()


## Yalnızca anlamlı olanlar: karakterler, hikâye parçaları; arazi / dekor parçaları sayısıyla
func on_added(node: Node) -> void:
	var parent := node.get_parent()
	if parent == world or parent.name in BOX or parent is PlanetStory or parent is PlanetDecor or parent is PlanetObjects:
		added.append(str(node.name))
