# Altın kurtları dener (planet_wolf.gd): sezme, halkaya dizilme, sırayla atılma, F ile karşılama, vurulunca savrulma, kaç darbede kırıldığı,
# ceset kalmaması, ayak kayması ve bir sürünün verdiği hasar. "resim" ile atılıştan ve sürüden kareler dizer; "hiz" tam ekranda 6 kurt + 3 düşmanla
# kare süresini ölçer; "denge" oyuncuyu kendi dövüştürüp canını yazar (--fixed-fps olmadan: HitStop gerçek saate bakar).
# Çalıştırma: godot --headless --path godot --fixed-fps 60 -s tools/planet_wolf_test.gd -- <klasör>   (~15 sn)
#   godot --path godot --resolution 1280x720 --fixed-fps 60 -s tools/planet_wolf_test.gd -- <klasör> resim [tps]
#   godot --path godot --disable-vsync -s tools/planet_wolf_test.gd -- <klasör> hiz [tps]      godot --headless --path godot -s ... -- <klasör> denge [1+3 2+6 ...]

extends SceneTree

var out := ""
var args: PackedStringArray
var world: Node3D
var player: PlanetPlayer
var camera: PlanetCamera
var problems := 0


func _initialize() -> void:
	args = OS.get_cmdline_user_args()
	out = args[0]
	seed(5)
	GameCamera.third_person = args.has("tps")
	world = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	world.arena = true
	root.add_child(world)
	current_scene = world
	await process_frame
	player = world.player
	camera = world.get_node("Kamera")
	for enemy: Node in world.get_node("Dusmanlar").get_children():
		enemy.queue_free()
	await wait(0.4)
	if args.has("resim"):
		await pictures()
	elif args.has("hiz"):
		await speed()
	elif args.has("denge"):
		await balance()
	else:
		await rules()
		print("Sorun: %d" % problems)
	quit()


func check(ok: bool, what: String) -> void:
	print(("  tamam  " if ok else "  SORUN  ") + what)
	if not ok:
		problems += 1


func wait(seconds: float) -> void:
	await create_timer(seconds, true, true).timeout


func ahead(distance: float, side := 0.0) -> Vector3:
	var right := player.direction.cross(player.facing)
	return (player.direction * world.planet.radius + player.facing * distance + right * side).normalized()


func clean() -> void:
	for enemy: Node in world.get_node("Dusmanlar").get_children():
		enemy.queue_free()
	player.health = player.max_health
	player.attack_target = null
	await wait(0.6)


func one(distance: float) -> PlanetWolf:
	var wolf: PlanetWolf = world.add_enemy(ahead(distance), load(PlanetWolf.SCENE_FILE))
	wolf.direction = ahead(distance)
	wolf.face_now(player.global_position)
	wolf.apply_transform()
	return wolf


func rules() -> void:
	# 1. Sezme, halka, sıra
	var wolves := PlanetWolf.place_pack(world, ahead(16.0), 6)
	var moods := {}
	var most := 0
	var first_bite := -1.0
	var gaps: Array[float] = []
	var slides := {"walk": [], "run": []}
	var toes: Array = []
	var time := 0.0
	var start := player.health
	var hits := 0
	var last := player.health
	player.go_to(player.global_position + player.facing * 6.0)
	while time < 16.0:
		await physics_frame
		time += 1.0 / 60.0
		player.health_changed.emit(player.health, player.max_health)
		var leaping := 0
		for wolf in wolves:
			moods[wolf.mood] = moods.get(wolf.mood, 0) + 1
			leaping += 1 if wolf.attack_time >= 0 else 0
			slide(wolf, slides)
		most = maxi(most, leaping)
		if player.health < last - 0.5:
			hits += 1
			if first_bite < 0:
				first_bite = time
		last = player.health
		if time > 6.0 and Engine.get_physics_frames() % 20 == 0:
			for wolf in wolves:
				gaps.append(wolf.global_position.distance_to(player.global_position))
	gaps.sort()
	print("  haller: ", moods, "  ilk ısırık %.1f sn, %d ısırık, giden can %.0f (16 sn, oyuncu kıpırdamıyor)" % [first_bite, hits, start - player.health])
	print("  uzaklık ortanca %.1f m, en yakın %.1f, en uzak %.1f" % [gaps[gaps.size() / 2], gaps[0], gaps.back()])
	for clip: String in slides:
		var list: Array = slides[clip]
		list.sort()
		if not list.is_empty():
			print("  ayak kayması %s: ortanca %.2f m/sn (%d ölçüm)" % [clip, list[list.size() / 2], list.size()])
	check(moods.has("hirla") and moods.has("sar") and (moods.has("atil") or moods.has("isir")) and moods.has("cekil"), "sezer, hırlar, sarar, atılır, çekilir")
	check(most <= PlanetWolf.MOST_LEAPING, "aynı anda en çok %d kurt atıldı" % most)
	check(hits >= 2, "ısırıyor")
	await clean()
	# 2. Kaç darbede kırılır, ceset kalır mı, savrulma
	for spec: Array in [[9.0, 1, 2, "hafif"], [17.0, 3, 1, "ağır"], [15.0, 0, 1, "mızrak"]]:
		var wolf := one(1.6)
		wolf.cooldown = 99.0
		await wait(0.3)
		var blows := 0
		var from := wolf.global_position
		while wolf.alive and blows < 9:
			if spec[1] > 0:
				wolf.take_strike(player.global_position, spec[0], spec[1])
			else:
				wolf.hit(player.global_position, spec[0])
			blows += 1
			if blows == 1:
				await wait(0.35)
				print("  %s darbede %.1f m savruldu" % [spec[3], wolf.global_position.distance_to(from)])
		check(blows == spec[2], "%s: %d darbede kırıldı" % [spec[3], blows])
		await wait(1.5)
		check(not is_instance_valid(wolf) and get_nodes_in_group("ceset").is_empty(), "  beden silindi, ceset yok")
	await clean()
	# 3. Karşılama ve yarıda kesme
	var wolf := one(3.4)
	wolf.chasing = true
	wolf.foe = player
	wolf.set_mood("sar", 0.0)
	wolf.cooldown = 0.0
	player.face_now(wolf.global_position) if player.has_method("face_now") else null
	var pressed := false
	var before := player.health
	for i in 240:
		await physics_frame
		if wolf.attack_time >= 0 and not pressed:
			var spec: Dictionary = PlanetWolf.LEAPS[wolf.mood]
			var left: float = spec["hold"] + float(spec["hit"]) / float(spec["speed"]) - wolf.attack_time
			if left < 0.2:
				pressed = true
				player.combat.start_parry()
		if pressed and wolf.mood == "irkil":
			break
	check(pressed and wolf.mood == "irkil" and player.health >= before, "F ile karşılandı: can gitmedi, kurt savruldu")
	await clean()
	wolf = one(3.4)
	wolf.chasing = true
	wolf.foe = player
	wolf.set_mood("sar", 0.0)
	wolf.cooldown = 0.0
	for i in 240:
		await physics_frame
		if wolf.attack_time > 0.2:
			break
	wolf.take_strike(player.global_position, 9.0, 1)
	check(wolf.attack_time < 0 and wolf.mood == "irkil", "vurulunca atılışı yarıda kaldı")
	await clean()


## Yere basan ayağın kayması (m/sn)
var feet_before := {}
func slide(wolf: PlanetWolf, into: Dictionary) -> void:
	var clip := wolf.current.trim_prefix("hareket/")
	if not into.has(clip):
		feet_before.erase(wolf)
		return
	var now := []
	for toe: String in ["frontToe.L", "frontToe.R", "rearToe.L", "rearToe.R"]:
		var at: Vector3 = wolf.skeleton.global_transform * wolf.skeleton.get_bone_global_pose(wolf.skeleton.find_bone(toe)).origin
		now.append([at, (at - wolf.global_position).dot(wolf.direction)])
	if feet_before.has(wolf):
		for i in 4:
			if now[i][1] < 0.03 and feet_before[wolf][i][1] < 0.03:
				(into[clip] as Array).append(PlanetMove_flat(now[i][0] - feet_before[wolf][i][0], wolf.direction) * 60.0)
	feet_before[wolf] = now


func PlanetMove_flat(v: Vector3, up: Vector3) -> float:
	return (v - up * v.dot(up)).length()


func shot(title: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, title])


func pictures() -> void:
	camera.zoom = 1.5
	var master: PlanetEnemy = world.add_enemy(ahead(13.0))
	var wolves := PlanetWolf.place_pack(world, ahead(11.0), 6, [master])
	await wait(1.2)
	await shot("suru-0")
	for i in 7:
		await wait(0.9)
		await shot("suru-%d" % (i + 1))
	await clean()
	camera.zoom = 2.0
	var wolf := one(4.0)
	wolf.chasing = true
	wolf.foe = player
	wolf.set_mood("sar", 0.0)
	wolf.cooldown = 0.0
	while wolf.attack_time < 0:
		await physics_frame
	for i in 16:
		await shot("atil-%02d" % i)
		for k in 3:
			await physics_frame
	player.attack_target = wolf
	wolf.cooldown = 99.0
	for i in 60:
		await physics_frame
		if wolf.health < 15.0:
			break
	for i in 12:
		await shot("vur-%02d" % i)
		for k in 4:
			await physics_frame


func speed() -> void:
	root.mode = Window.MODE_EXCLUSIVE_FULLSCREEN if OS.has_feature("macos") else Window.MODE_FULLSCREEN
	await wait(3.0)
	for with_wolves: bool in [false, true, false, true]:
		var masters: Array = []
		for i in 3:
			masters.append(world.add_enemy(ahead(9.0 + i, i * 2.0 - 2.0)))
		if with_wolves:
			PlanetWolf.place_pack(world, ahead(9.0), 6, masters)
		await wait(2.0)
		var times: Array[float] = []
		var before := Time.get_ticks_usec()
		for i in 420:
			await process_frame
			var now := Time.get_ticks_usec()
			times.append((now - before) / 1000.0)
			before = now
			player.health = player.max_health
		times.sort()
		print("  %s: ortanca %.1f ms, %%95 %.1f, en uzun %.1f" % ["6 kurt + 3 düşman" if with_wolves else "3 düşman       ", times[210], times[399], times[419]])
		await clean()


## Oyuncu en yakınına vurur (F ve takla yok): bir düşman + 3 kurt, iki düşman + 6 kurt
func balance() -> void:
	for spec: Array in [[1, 3], [1, 0], [2, 6], [2, 0], [3, 6], [3, 0], [5, 6], [5, 0]]:
		if args.size() > 2 and not args.has("%d+%d" % spec): # yalnız bunlar (hepsi birden ~5 dk; ayrı ayrı aynı anda çalıştır)
			continue
		var results: Array[String] = []
		for round in 2:
			player.health = player.max_health
			var masters: Array = []
			for i in spec[0]:
				masters.append(world.add_enemy(ahead(12.0, i * 2.5 - 1.0)))
			if spec[1] > 0:
				PlanetWolf.place_pack(world, ahead(12.0), spec[1], masters)
			var began := Time.get_ticks_msec()
			var least := player.health
			while Time.get_ticks_msec() - began < 45000 and player.alive:
				await physics_frame
				least = minf(least, player.health)
				var next: Node3D = player.combat.nearest(40.0, -1.0, player.facing)
				if next == null:
					break
				if not player.is_target_valid():
					player.attack_target = next
			results.append("%.0f sn, en düşük can %.0f%s" % [(Time.get_ticks_msec() - began) / 1000.0, least, "" if player.alive else " ÖLDÜ"])
			if not player.alive:
				await wait(5.0)
			await clean()
		print("  %d düşman + %d kurt: %s" % [spec[0], spec[1], " | ".join(results)])
