# Yeni dövüşü dener: zincir (üç vuruş sırayla mı, üçüncüsü yere seriyor mu), bitirici vuruş, sıçrama, F ile karşılama, bir vuruşta birkaç düşman,
# hafif darbenin düşmanın vuruşunu kesmemesi. Sonuçları yazar; "resim" ile her olaydan kareler dizer.
# Çalıştırma: godot --path godot --resolution 1280x720 --fixed-fps 60 -s tools/planet_fight_test.gd -- <klasör> [resim] [tps] [yalnız bunlar: zincir bitirici sicrama karsila kalabalik]
# (--headless ile yalnızca sayılar, ~25 sn.)
# girdi: gerçek tık, F, WASD ve yere tıkla vuruşun sürmesi / kesilmesi (pencereli, 1280 x 720). hiz: tam ekranda kalabalık dövüşün kare süreleri, en
# uzun kareler ve o an ne olduğu (--fixed-fps yerine --disable-vsync ile, tek başına; ~25 sn).

extends SceneTree

const FAR := 26.0

var out := ""
var args: PackedStringArray
var world: Node3D
var player: PlanetPlayer
var camera: PlanetCamera
var problems := 0
var strip: Array[Image] = []


func _initialize() -> void:
	args = OS.get_cmdline_user_args()
	out = args[0]
	seed(7)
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
	await wait(0.5)
	if args.has("hiz"):
		await measure()
		quit()
		return
	if args.has("girdi"):
		await girdi()
		print("Sorun: %d" % problems)
		quit()
		return
	for title: String in ["zincir", "bitirici", "sicrama", "karsila", "kalabalik"]:
		var only := ["zincir", "bitirici", "sicrama", "karsila", "kalabalik"].filter(func(t: String) -> bool: return args.has(t))
		if only.is_empty() or only.has(title):
			await call(title)
			await clean()
	print("Sorun: %d" % problems)
	quit()


func check(ok: bool, what: String) -> void:
	print(("  tamam  " if ok else "  SORUN  ") + what)
	if not ok:
		problems += 1


## Oyuncunun önüne, ahead m uzağa düşman; style verilirse o tarzda. frozen: saldırmaz (yalnızca tepki verir)
func foe(ahead: float, style := {}, side := 0.0, frozen := true) -> PlanetEnemy:
	var right := player.direction.cross(player.facing)
	var at: Vector3 = (player.direction * world.planet.radius + player.facing * ahead + right * side).normalized()
	var own: Dictionary = (style if not style.is_empty() else PlanetEnemy.STYLES[0]).duplicate() # canı planet_enemy.gd HARDER ile çarpılır
	var enemy: PlanetEnemy = world.add_enemy(at, world.ENEMY_SCENE, func(e: PlanetEnemy) -> void: e.custom_style = own)
	enemy.direction = at
	enemy.face_now(player.global_position)
	if frozen:
		enemy.cooldown = 99.0
	return enemy


func clean() -> void:
	player.attack_target = null
	for enemy: Node in world.get_node("Dusmanlar").get_children():
		enemy.queue_free()
	await wait(1.6)
	player.health = player.max_health
	player.combat.leap_left = 0.0
	HitStop.duration_usec = 1


func zincir() -> void:
	print("Zincir (Muhafız)")
	player.combat.leap_left = 99.0
	var enemy := foe(2.2, PlanetEnemy.STYLES[3])
	await wait(0.2)
	player.attack_target = enemy
	var names := []
	var reacted := []
	var began := player.combat.clock
	var healths := [enemy.health]
	while player.combat.clock - began < 3.2 and enemy.alive:
		var title: String = player.attack.get("name", "")
		if title != "" and (names.is_empty() or names[-1] != title):
			names.append(title)
		if enemy.reaction.kind != "" and (reacted.is_empty() or reacted[-1] != enemy.reaction.kind):
			reacted.append(enemy.reaction.kind)
		if enemy.health != healths[-1]:
			healths.append(enemy.health)
			print("    %.2f sn  can %.0f  uzaklık %.2f m" % [player.combat.clock - began, enemy.health, player.ground_distance(enemy.global_position)])
		await frame(names.size() < 4)
	save("zincir")
	print("    vuruşlar %s, tepkiler %s" % [names, reacted])
	check(names.slice(0, 3) == ["savurus", "ters", "indirme"], "üç vuruş sırayla")
	check(reacted.has("bukulme") and reacted.has("yikilma"), "ilk ikisinde bükülür, üçüncüde yere serilir")


func bitirici() -> void:
	print("Bitirici vuruş")
	player.combat.leap_left = 99.0
	var enemy := foe(1.6, PlanetEnemy.STYLES[3])
	await wait(0.2)
	enemy.take_strike(player.global_position, 17.0, 3)
	var began := player.combat.clock
	while enemy.reaction.kind != "yerde" and player.combat.clock - began < 3.0:
		await frame()
	print("    yere serildi: %.2f sn, %.2f m geride" % [player.combat.clock - began, player.ground_distance(enemy.global_position)])
	player.attack_target = enemy
	var finishing := false
	var closest := INF
	while enemy.alive and player.combat.clock - began < 6.0:
		finishing = finishing or player.combat.doing("bitirici")
		await frame()
		if player.combat.doing("bitirici") and absf(player.combat.time - float(PlanetCombat.FINISHER["hit"])) < 0.12:
			closest = minf(closest, tip().distance_to(enemy.chest_point()))
			if args.has("ayrinti"):
				var own := player.global_transform.affine_inverse()
				print("      %.2f  uç %s  göğüs %s" % [player.combat.time, own * tip(), own * enemy.chest_point()])
	print("    ucun ölçülen yeri %s, kalçası / göğsü oyuncudan %.2f / %.2f m" % [player.combat.finisher["tip"], player.ground_distance(enemy.global_position), player.ground_distance(enemy.chest_point())])
	print("    mühür kırıldı: %.2f sn; kılıcın ucu göğsüne en çok %.2f m" % [player.combat.clock - began, closest])
	for i in 40:
		await frame()
	save("bitirici")
	check(finishing and not enemy.alive, "yerdekini bitirici vuruşla kırdı")
	check(closest < 0.45, "kılıç göğsüne iniyor")
	enemy = foe(1.6, PlanetEnemy.STYLES[3])
	await wait(0.2)
	enemy.take_strike(player.global_position, 17.0, 3)
	began = player.combat.clock
	while enemy.reaction.active() and player.combat.clock - began < 6.0:
		await frame()
	print("    dokunulmazsa kalkıyor: %.2f sn" % (player.combat.clock - began))
	check(not enemy.reaction.active() and enemy.alive and enemy.model.quaternion.is_equal_approx(enemy.reaction.model_turn), "ayağa kalktı, dik duruyor")
	save("kalkis")


func tip() -> Vector3:
	var pivot := player.sword.get_parent() as Node3D
	return pivot.global_position + pivot.global_basis.y.normalized() * PlanetSwordTrail.TIP


func sicrama() -> void:
	print("Sıçrama")
	player.combat.leap_left = 0.0
	var enemy := foe(5.0, PlanetEnemy.STYLES[3])
	var other := foe(5.6, PlanetEnemy.STYLES[1], 1.4)
	await wait(0.2)
	player.attack_target = enemy
	var began := player.combat.clock
	var leaped := false
	var highest := 0.0
	while player.combat.clock - began < 2.6:
		leaped = leaped or player.combat.doing("sicrama")
		if player.combat.doing("sicrama"):
			highest = maxf(highest, player.skeleton.get_bone_global_pose(player.skeleton.find_bone("mixamorig_Hips")).origin.y * player.skeleton.global_basis.get_scale().x)
		await frame()
	save("sicrama")
	print("    kalçanın en yükseği %.2f m, canlar %.0f / %.0f, tepki %s / %s" % [highest, enemy.health, other.health, enemy.reaction.kind, other.reaction.kind])
	check(leaped and enemy.health < enemy.style["health"], "uzaktaki düşmana sıçradı ve vurdu")
	check(other.health < other.style["health"], "yanındaki de savruldu")


func karsila() -> void:
	print("Karşılama (F)")
	player.combat.leap_left = 99.0
	var enemy := foe(1.5, PlanetEnemy.STYLES[1], 0.0, false)
	await until(func() -> bool: return enemy.attack_time >= 0, 6.0)
	var before := player.health
	var glint := false
	while enemy.attack_time >= 0 and not enemy.attack_has_hit:
		glint = glint or not world.get_node("Dusmanlar").find_children("*", "PlanetGlint", true, false).is_empty()
		var left := (PlanetEnemy.claw_hit_moment - enemy.attack_progress()) * enemy.animation_player.get_animation("hareket/pence").length / float(enemy.style["attack_speed"])
		if left < 0.28 and not player.combat.doing("karsilama"):
			player.combat.start_parry()
		await frame()
	print("    can %.0f → %.0f, düşman %s, parıltı %s" % [before, player.health, enemy.reaction.kind, glint])
	check(glint, "pençe inmeden parladı")
	check(player.health == before and enemy.reaction.kind == "savrulma", "karşılandı: hasar yok, düşman sendeledi")
	var heavy := false
	var since := player.combat.clock
	while player.combat.clock - since < 1.6:
		heavy = heavy or player.combat.doing("indirme")
		await frame()
	save("karsila")
	check(heavy and enemy.health < enemy.style["health"], "ardından ağır karşılık")
	await clean()
	enemy = foe(1.5, PlanetEnemy.STYLES[1], 0.0, false)
	before = player.health
	await until(func() -> bool: return enemy.attack_time >= 0, 6.0)
	player.combat.start_parry() # çok erken
	await until(func() -> bool: return enemy.attack_time < 0 or enemy.attack_has_hit, 4.0)
	await wait(0.1)
	check(player.health < before, "erken basınca darbe iniyor")
	await clean()
	enemy = foe(1.5, PlanetEnemy.STYLES[1], 0.0, false)
	await until(func() -> bool: return enemy.attack_time >= 0 and enemy.attack_progress() > 0.35, 6.0)
	enemy.take_strike(player.global_position, 9.0, 1)
	check(enemy.attack_time >= 0, "hafif darbe başlamış vuruşu kesmiyor")
	enemy.take_strike(player.global_position, 17.0, 3)
	check(enemy.attack_time < 0 and enemy.reaction.kind == "yikilma", "ağır darbe kesiyor")


func kalabalik() -> void:
	print("Kalabalık: dört düşman, sürekli tıklama")
	player.combat.leap_left = 0.0
	var foes: Array[PlanetEnemy] = []
	for i in 4:
		foes.append(foe(4.0 + (i % 2) * 0.7, PlanetEnemy.STYLES[i], (i - 1.5) * 1.5, false))
	var began := player.combat.clock
	var next := 0.0
	var used := {}
	while player.combat.clock - began < 25.0 and foes.any(func(e: Variant) -> bool: return is_instance_valid(e) and e.alive) and player.alive:
		if player.combat.clock > next:
			next = player.combat.clock + 0.3
			var alive := foes.filter(func(e: Variant) -> bool: return is_instance_valid(e) and e.alive)
			alive.sort_custom(func(a: Node3D, b: Node3D) -> bool: return player.ground_distance(a.global_position) < player.ground_distance(b.global_position))
			if player.combat.active():
				player.combat.click(player.attack_target if player.is_target_valid() else alive[0], false, null)
			elif not player.is_target_valid():
				player.attack_target = alive[0]
		if player.combat.active():
			used[player.attack["name"]] = used.get(player.attack["name"], 0) + int(player.combat.landed and player.combat.time - float(player.attack["hit"]) < 0.02)
		await frame()
	save("kalabalik")
	print("    %.1f sn, can %.0f, hareketler %s" % [player.combat.clock - began, player.health, used.keys()])
	check(player.alive and not foes.any(func(e: Variant) -> bool: return is_instance_valid(e) and e.alive), "hepsi kırıldı")


func girdi() -> void:
	print("Gerçek girdi")
	player.combat.leap_left = 99.0
	var enemy := foe(2.0, PlanetEnemy.STYLES[3])
	await wait(0.6)
	click(on_screen(enemy))
	await until(func() -> bool: return player.combat.doing("savurus") and player.combat.landed, 2.0)
	check(player.combat.landed and player.attack_target == enemy, "tık vuruşu başlattı")
	var from := player.combat.clock
	await until(func() -> bool: return player.combat.doing("ters"), 2.0)
	var lazy := player.combat.clock - from
	await until(func() -> bool: return player.combat.landed, 2.0)
	click(on_screen(enemy))
	await wait(0.05)
	check(player.combat.queued, "vuruş sürerken tık sıraya girdi")
	await until(func() -> bool: return player.combat.doing("indirme"), 2.0)
	print("    tıklamadan sıradaki vuruş %.2f sn sonra" % lazy)
	await clean()
	enemy = foe(2.0, PlanetEnemy.STYLES[3])
	await wait(0.6)
	click(on_screen(enemy))
	await until(func() -> bool: return player.combat.landed, 2.0)
	click(Vector2(900, 560)) # yere
	await until(func() -> bool: return not player.combat.active(), 2.0)
	await wait(0.2)
	check(player.walking and player.attack_target == null, "vuruş sürerken yere tık: bitince yürüyor")
	player.stop() if player.has_method("stop") else player.path.clear()
	await clean()
	enemy = foe(2.0, PlanetEnemy.STYLES[3])
	await wait(0.6)
	click(on_screen(enemy))
	await until(func() -> bool: return player.combat.landed, 2.0)
	key(KEY_S, true)
	from = player.combat.clock
	await until(func() -> bool: return not player.combat.active(), 2.0)
	await wait(0.15)
	check(player.walking, "WASD toparlanmayı kesti (%.2f sn)" % (player.combat.clock - from))
	key(KEY_S, false)
	await clean()
	key(KEY_F, true)
	await wait(0.05)
	key(KEY_F, false)
	check(player.combat.doing("karsilama"), "F kılıcı kaldırdı")
	await until(func() -> bool: return not player.combat.active(), 2.0)
	player.set_bowed(true)
	check(not player.combat.start_parry(), "başı eğikken F yok")
	player.set_bowed(false)


func on_screen(enemy: Node3D) -> Vector2:
	return root.get_camera_3d().unproject_position(enemy.global_position + enemy.direction)


func click(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		Input.parse_input_event(event)


func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


## Tam ekranda kalabalık dövüş: kare süreleri ve takılmalar
func measure() -> void:
	root.mode = Window.MODE_FULLSCREEN
	await create_timer(3.0).timeout
	var times := PackedFloat32Array()
	var slow := []
	var last := [Time.get_ticks_usec()]
	var watch := func() -> void:
		var here := Time.get_ticks_usec()
		times.append((here - last[0]) / 1000.0)
		if times[-1] > 25.0:
			slow.append("%.0f ms (%s %.2f)" % [times[-1], player.attack.get("name", "-"), player.combat.time])
		last[0] = here
	process_frame.connect(watch)
	await karsila()
	await kalabalik()
	process_frame.disconnect(watch)
	times.sort()
	print("Kare: ortanca %.1f ms, %%95 %.1f ms, en uzun %.1f ms; 25 ms'den uzun %d: %s" % [times[times.size() / 2], times[int(times.size() * 0.95)], times[-1], slow.size(), slow])


# --- Yardımcılar ---

func wait(seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		await physics_frame
		left -= 1.0 / 60.0


func until(what: Callable, limit: float) -> void:
	var left := limit
	while left > 0.0 and not what.call():
		await physics_frame
		left -= 1.0 / 60.0


var count := 0

## Bir kare ilerle; resim istendiyse her 5. kareyi sakla
func frame(keep := true) -> void:
	await physics_frame
	count += 1
	if args.has("resim") and keep and count % 5 == 0 and strip.size() < 40:
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		var size := shot.get_size()
		var cut := Vector2i.ONE * int(size.y * (0.62 if args.has("tps") else 0.4))
		shot = shot.get_region(Rect2i((size - cut) / 2, cut))
		shot.resize(300, 300, Image.INTERPOLATE_LANCZOS)
		shot.convert(Image.FORMAT_RGB8)
		strip.append(shot)


func save(title: String) -> void:
	if strip.is_empty():
		return
	const COLUMNS := 8
	var sheet := Image.create(300 * COLUMNS, 300 * int(ceil(strip.size() / float(COLUMNS))), false, Image.FORMAT_RGB8)
	for i in strip.size():
		sheet.blit_rect(strip[i], Rect2i(0, 0, 300, 300), Vector2i(i % COLUMNS, i / COLUMNS) * 300)
	sheet.save_jpg("%s/%s%s.jpg" % [out, title, "-tps" if args.has("tps") else ""], 0.85)
	strip.clear()
