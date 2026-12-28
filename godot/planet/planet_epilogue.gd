# Epilog: Yıldızlı Gece (Hikaye.md). Vedadan sonra ekran karanlıkken kule yıkılmış olur (planet_tower.gd collapse) ve gece iner. Akış:
# 1) karanlıkta iki söz, sonra yıkıntının önünde Ruh Kıran (kendi kamerası); 2) nöbet biter: iskeletler ve golem ruhlarını bırakır;
# 3) oyuncu ağır ağır yürür: yolun iki yanındaki nöbetçiler o geçtikçe göğe çıkar, her ruh yeni yıldızlar yakar; 4) dış kapının ötesinde
# uyanan insanlar (planet_awakened.gd): ağlıyor, sarılıyorlar, kimse teşekkür etmiyor; 5) kılıcını toprağa saplar, yalnız yürür, yıldızlar
# ona fısıldar; en parlağı adını söyler; 6) kapanış yazıları. Enter: baştan, Esc: çık. Sözleri Claude yazdı, sonu Hikaye.md'den.
# Yerler avlunun ortasına göre (x, z) m (PlanetTower.spot). planet_act4.gd "Epilog" diye ekler; veda (farewell) başlatır.

class_name PlanetEpilogue
extends Node3D

signal planted
signal ended

const PEOPLE := preload("res://planet/planet_awakened.tscn")
const QUEST := "epilog"
const TITLE := "Yıkıntıdan çık"
const ROAD_TITLE := "Uzağa yürü"
const NAMES := ["Epilog", "Yıldızlı Gece"]
const BLUE := Color(0.72, 0.86, 1.0)
const OPENING := ["O gece Altın Kule yıkıldı.", "Dünyanın her yerinde insanlar, uzun bir uykudan uyanır gibi uyandı."]
const START := Vector2(0, -14)
const MOON := Vector3(0.72, 0.62, 0.3) # ayın geldiği yön (avluya göre): yıkıntının önü de surun içi de ışık alsın
const SPEED := 2.0 # m/sn
const FIRST_LINE := "Bir isim daha. En ağırı."
const DUTY_LINE := "Nöbet bitti. Hepiniz… gidin artık."
const DUTY_WORDS := "Kapıyı tuttuk… Sen çıktın."
const ROWS := {"first": -8.0, "last": 31.0, "gap": 2.6, "side": 3.3} # yolun iki yanındaki nöbetçiler (m)
const LET_GO := 5.5 # bu kadar yaklaşınca gider (m)
const GATE_Z := 36.0 # dış kapıdan çıktı
## Uyananlar, kapıdan kılıcın yerine giden yolda: [tür, yolun kaçıncı metresi, yan (+ sağ, m), yola ne kadar dönük, ileri ne kadar
## dönük, duruş]; "sar" olanlar sıradakiyle çift
const PERSONS := [
	["erkek", 5.0, -3.3, 0, 0, "sar"], ["kadin", 5.0, -3.3, 0, 0, "sar"],
	["erkek", 8.0, 2.9, 1.0, -0.5, "agla"], ["yasli", 9.6, 4.3, -0.3, 1.0, "gok"],
	["kadin", 13.0, -3.1, 1.0, -0.6, "cekil"], ["erkek", 14.4, -3.6, 1.0, -0.6, "cekil"],
	["yasli", 15.5, 3.4, 0, 0, "sar"], ["erkek", 15.5, 3.4, 0, 0, "sar"],
	["erkek", 20.5, -3.0, 1.0, -0.3, "agla"],
	["kadin", 22.5, 3.0, 1.0, -0.6, "cekil"], ["yasli", 24.0, 3.4, 1.0, -0.6, "cekil"],
]
const TURN := 0.55 # sarılan çiftin yola göre dönüklüğü (radyan)
const WORDS := [ # [yolun metresi, söz]
	[1.0, "Kadın: «Ellerin buz gibi… Ellerin buz gibi! Üşüyorsun!»"],
	[6.0, "Kasabalı: «Babam öldü. Yıllar önce ölmüş. Ben… ağlamayı unutmuşum.»"],
	[12.5, "Kadın: «Bakma ona. Kuleyi yıkan o. Gel buraya.»"],
	[20.0, "Yaşlı adam: «Ölüm geçiyor. Yol verin, geçsin gitsin.»"],
	[29.0, "Ağlıyorlar. Demek yaşıyorlar."],
]
const ROAD_FROM := Vector2(0, 40)
const LIGHTS := [Vector2(-5.6, 45), Vector2(5.6, 45), Vector2(-5.6, 57), Vector2(-15.5, 60.0)] # yoldaki lambaların ışığı; sonuncusu mumsuz bir yerde
const PLANT := Vector2(-24, 73) # şehre inen yoldan ayrılan boş yamaç
const PLANT_RANGE := 2.6
const AWAY := Vector2(-1.0, 0.1) # kılıçtan sonra yürüdüğü yön
const PLANT_LINE := "Bunu daha fazla taşımam gerekmiyor."
const HILT_HIGH := [1.32, 0.76] # kabzanın yerden yüksekliği: saplamadan önce, sonra (m)
const REACH := 0.5 # kabza bu kadar önünde (m)
const WALK := 1.15 # giderken (m/sn)
const WHISPERS := [[2.0, "Teşekkür ederiz…"], [3.6, "Artık üşümüyorum…"], [3.6, "Teşekkür ederiz…"]] # [bekleme, söz]
const LAST_WHISPER := "Beth…"
const STAR := Vector2(0.03, 0.33) # en parlak yıldız: yürüdüğü yöne göre (yana, yukarı) radyan
const CARDS := [ # yıldızların üstünde: [süre, yazı]
	[5.0, "İnsanlar onu hatırlamadı.\nNe bir heykeli oldu, ne de adına yazılmış bir destan."],
	[5.0, "Ama her gece, gökyüzü onun adını biliyordu."],
]
const END_TEXT := "SON"
const KEYS_TEXT := "Enter: ana menü     Esc: oyundan çık"
const TITLE_FONT := preload("res://fonts/baslik.tres")

var world: Node3D # planet_world.gd
var story: PlanetStory
var act: PlanetActFour
var tower: PlanetTower
var seal: PlanetBrokenSeal # kamerası, kılıcı ve duruş yardımcıları ortak
var stars: PlanetStars
var souls: PlanetSouls
var target := Node3D.new()
var people: Array[PlanetAwakened] = []
var layer := CanvasLayer.new()
var black := ColorRect.new()
var card := Label.new()
var walking := false
var over := false # kapanış yazıları bitti: tuş bekleniyor
var said := 0
var light_up := 0.12 # yıldızların varacağı oran
var leaving := Vector3.ZERO # kılıçtan sonra yürüdüğü yön (teğet)


func _ready() -> void:
	target.name = "Hedef"
	add_child(target)
	layer.layer = 20
	add_child(layer)
	black.color = Color(0, 0, 0, 0)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(black)
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	card.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.modulate.a = 0.0
	layer.add_child(card)
	set_physics_process(false)
	set_process(false)


## Ekran karanlık (veda bitti)
func begin() -> void:
	tower = act.tower
	seal = act.seal
	world.get_node("Perde2").control(false)
	black.color.a = 1.0
	await show_card(OPENING[0], 2.6)
	await show_card(OPENING[1], 0.0)
	set_up() # yazı dururken: ~1 sn'lik kurulum görülmesin
	for i in 6: # uzun karenin süresi zamanlayıcılara yazılmasın
		await get_tree().process_frame
	await wait(2.8)
	await hide_card()
	await look_back()
	start_walk()


## Zirveden inilir, kule yıkılır, gece iner; insanlar ve nöbetçiler yerine
func set_up() -> void:
	leave_summit()
	tower.collapse()
	world.light.tower = 0.0
	world.light.night = 1.0
	world.light.moon = (tower.place.basis * MOON).normalized()
	world.light.golden = -1.0
	for enemy: PlanetEnemy in get_tree().get_nodes_in_group("dusman"): # onların mührü de çözüldü
		if far(enemy.direction, tower.place.basis.y) < 260.0:
			enemy.queue_free()
	for corpse: Node3D in get_tree().get_nodes_in_group("ceset"):
		corpse.get_parent().queue_free()
	var player: PlanetPlayer = world.player
	world.stand(tower.spot(START), tower.place.basis.z)
	world.camera.face_now(player.facing)
	world.camera.zoom_target = 1.0
	player.set_calm(SPEED)
	stand_minions()
	act.battle.prepare()
	act.battle.army.line_up(guard())
	for entry: Array in PERSONS:
		add_person(entry)
	for at: Vector2 in LIGHTS:
		add_light(at, 3.4, Color(1.0, 0.72, 0.42), 1.5, 11.0)
	add_light(Vector2(0, -37), 5.0, PlanetSummit.SOUL, 5.0, 30.0) # yıkıntının içinden sızan ruh ışığı
	stars = PlanetStars.new()
	stars.name = "Yildizlar"
	add_child(stars)
	stars.setup(tower.place.basis.y)
	leaving = (tower.place.basis * Vector3(AWAY.x, 0, AWAY.y)).normalized()
	var up: Vector3 = tower.place.basis.y
	stars.add_star((leaving.rotated(up, STAR.x) * cos(STAR.y) + up * sin(STAR.y)).normalized())
	souls = PlanetSouls.new()
	souls.name = "Ruhlar"
	souls.up = up
	add_child(souls)
	souls.global_position = tower.place.origin
	set_process(true)


## İskeletler ve golem iki yanında, biraz gerisinde beklesin (açılış çekiminde önünü kapatmasınlar)
func stand_minions() -> void:
	var side := 1.0
	var row := 0
	for minion: PlanetMinion in get_tree().get_nodes_in_group("iskelet"):
		minion.target = null
		minion.attack = {}
		var at := START + Vector2(side * (2.6 + 0.9 * row), -1.5 - 0.8 * row)
		if minion == world.golem:
			at = START + Vector2(-6.5, -2.5)
		else:
			side = -side
			row += 1 if side > 0.0 else 0
		minion.place(world.free_spot(tower.spot(at)), tower.on_floor(START + Vector2(0, 20)))
	act.summit.hold_minions()


func add_light(at: Vector2, high: float, color: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	add_child(light)
	light.global_position = tower.on_floor(at) + tower.place.basis.y * high


func leave_summit() -> void:
	var summit := act.summit
	var ascent := act.ascent
	summit.here = false
	summit.visible = false
	summit.set_physics_process(false)
	if is_instance_valid(summit.boss):
		summit.boss.queue_free()
	for box: Array in ascent.removed:
		world.objects.add_block(box)
	ascent.removed.clear()
	tower.body.visible = true
	tower.set_process(true)
	world.camera.look_up = 0.0
	world.light.summit = false
	world.planet.spiral = null
	for title: String in PlanetSummit.HIDDEN:
		(world.get_node(title) as Node3D).visible = true
	world.hud.get_node("Harita").cave = false
	seal.key_light.visible = false
	if is_instance_valid(seal.souls):
		seal.souls.queue_free()


## Yolun iki yanındaki nöbetçiler: [yer, baktığı yön]
func guard() -> Array:
	var list := []
	var z: float = ROWS["first"]
	while z < ROWS["last"]:
		for s: float in [-1.0, 1.0]:
			list.append([Vector2(s * (float(ROWS["side"]) + randf_range(-0.15, 0.15)), z + randf_range(-0.2, 0.2)), Vector2(-s, randf_range(-0.12, 0.12))])
		z += ROWS["gap"]
	return list


func add_person(entry: Array) -> void:
	var person: PlanetAwakened = PEOPLE.instantiate()
	person.kind = entry[0]
	person.manner = entry[5]
	person.tone = people.size() + 1
	person.planet = world.planet
	var ahead := (PLANT - ROAD_FROM).normalized()
	var right := Vector2(-ahead.y, ahead.x)
	var aside := signf(entry[2])
	var at: Vector2 = ROAD_FROM + ahead * float(entry[1]) + right * float(entry[2])
	var way: Vector2 = ahead * float(entry[4]) - right * aside * float(entry[3])
	var second: bool = entry[5] == "sar" and not people.is_empty() and people.back().manner == "sar" and people.back().partner == null
	if entry[5] == "sar":
		way = ahead.rotated(TURN * aside) * (-1.0 if second else 1.0)
		at -= way * PlanetAwakened.HUG / 2.0
	person.place(tower.spot(at), tower.on_floor(at + way))
	person.back = tower.spot(at + right * aside * 1.9 + ahead * 0.5)
	add_child(person)
	people.append(person)
	if second:
		var first := people[people.size() - 2]
		first.embrace(person)
		person.embrace(first)


## Yıkıntının önünde: kamera Ruh Kıran'a kapıdan yana bakar, arkasında kulenin kırık dibi
func look_back() -> void:
	seal.camera.current = true
	tower.shown = true # izometrikte de hiçbir parça gizlenmesin
	world.hud.blackout.color.a = 0.0
	seal.shot(tower.place, Vector3(1.9, 1.2, -7.6), Vector3(-0.5, 3.4, -20.0), 52.0, Vector3(0.7, 1.7, -3.4), 9.0)
	for i in 4:
		await get_tree().process_frame
	act.battle.free_souls()
	PlanetActTwo.show_title(world.hud, NAMES, BLUE)
	create_tween().tween_property(black, "color:a", 0.0, 2.2)
	await wait(6.2)
	world.hud.say(FIRST_LINE)
	await wait(2.8)


func start_walk() -> void:
	tower.shown = false
	world.camera.current = true
	world.camera.face_now(world.player.facing)
	world.player.spawn_direction = world.player.direction
	seal.shown["Beceriler"] = false # dövüş bitti: yalnızca harita ve görev
	for title: String in ["CanKuresi", "ManaKuresi"]:
		seal.shown[title] = false
	seal.show_interface(true)
	QuestLog.active.start(QUEST, TITLE)
	target.global_position = tower.on_floor(Vector2(0, GATE_Z + 8.0))
	world.get_node("Perde2").control(true)
	act.summit.hold_minions()
	walking = true
	set_physics_process(true)
	await wait(0.6)
	world.hud.say(DUTY_LINE)
	await wait(1.6)
	for minion: Node3D in get_tree().get_nodes_in_group("iskelet"):
		souls.add(minion.global_position)
		if minion == world.golem:
			world.on_golem_fell(minion)
		else:
			world.release_minion(minion)
	await wait(1.0)
	world.hud.whisper(DUTY_WORDS, 4.5)


func _physics_process(_delta: float) -> void:
	if not walking:
		return
	var player: PlanetPlayer = world.player
	story.set_target(target, true)
	var here := local(player.direction)
	for at in act.battle.army.dismiss(here, LET_GO):
		souls.add(tower.on_floor(at))
		light_up += 0.62 / guard_count()
	var open := QuestLog.active.lines()
	if target.position != Vector3.ZERO and here.y > GATE_Z and not target.has_meta("yol"):
		target.set_meta("yol", true)
		target.global_position = tower.on_floor(PLANT)
		QuestLog.active.retitle(QUEST, ROAD_TITLE)
		player.spawn_direction = player.direction
	if said < WORDS.size() and (here - ROAD_FROM).dot((PLANT - ROAD_FROM).normalized()) > WORDS[said][0] and here.y > GATE_Z:
		world.hud.say(WORDS[said][1])
		said += 1
	if open.size() > 0 and here.distance_to(PLANT) < PLANT_RANGE:
		plant()


func guard_count() -> float:
	return 2.0 * ceilf((float(ROWS["last"]) - float(ROWS["first"])) / float(ROWS["gap"]))


func _process(delta: float) -> void:
	stars.amount = move_toward(stars.amount, light_up, 0.07 * delta)


# ---- Kılıç ve yalnız yürüyüş ----

func plant() -> void:
	walking = false
	set_physics_process(false)
	var player: PlanetPlayer = world.player
	var party: PlanetActTwo = world.get_node("Perde2")
	party.control(false)
	player.set_walking(false)
	story.set_target(target, false)
	QuestLog.active.finish(QUEST)
	await fade(1.0, 0.7)
	tower.shown = true
	seal.show_interface(false)
	var up: Vector3 = tower.spot(PLANT)
	var ahead := PlanetMove.tangent(up, leaving)
	player.place(up)
	player.facing = ahead
	player.apply_transform()
	player.bow.amount = 0.0
	player.animation_player.play("hareket/idle", 0.0)
	player.animation_player.speed_scale = 0.7
	seal.prepare_hers()
	seal.her_kneel.lean = 0.5
	seal.her_kneel.bow = 0.7
	seal.her_kneel.amount = 0.0
	seal.her_kneel.current = 0.0
	seal.her_pose.turns = [["Neck", Vector3.RIGHT, 0.16], ["Head", Vector3.RIGHT, 0.12]]
	seal.her_pose.aims = []
	seal.her_pose.amount = 1.0
	seal.her_pose.current = 1.0
	var ground := player.global_position + ahead * REACH
	var sword := seal.add_sword(ground + up * HILT_HIGH[0], ground, ahead.cross(up))
	hold(sword, ground, up, HILT_HIGH[0])
	var frame := Transform3D(Basis(up.cross(ahead), up, ahead), player.global_position) # z: ileri, x: solu
	seal.key_light.light_color = Color(0.6, 0.76, 1.0)
	seal.key_light.light_energy = 1.3
	seal.key_light.omni_range = 7.0
	seal.key_light.global_position = frame * Vector3(2.4, 2.6, 2.2)
	seal.key_light.visible = true
	seal.camera.current = true
	seal.shot(frame, Vector3(2.5, 1.25, 1.9), Vector3(0, 1.05, 0.2), 40.0, Vector3(2.0, 0.95, 1.7), 9.0)
	fade(0.0, 1.0)
	await wait(1.9)
	world.hud.say(PLANT_LINE)
	await wait(1.5)
	seal.her_kneel.amount = 1.0
	var press := create_tween()
	press.tween_method(func(high: float) -> void: hold(sword, ground, up, high), HILT_HIGH[0], HILT_HIGH[1], 1.0).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	await press.finished
	PlanetCamera.shake(0.3)
	planted.emit()
	light_up = 0.86
	await wait(2.4)
	# Kalkar: kollar iner
	seal.her_kneel.amount = 0.0
	seal.her_pose.amount = 0.0
	await wait(1.8)
	await walk_away(frame, ground, up)


## Kılıç dik durur, kabzası yerden high m yukarıda; eller kabzada
func hold(sword: Node3D, ground: Vector3, up: Vector3, high: float) -> void:
	var hilt := ground + up * high
	sword.global_position = hilt
	var side: Vector3 = (world.player as PlanetPlayer).facing.cross(up)
	seal.her_pose.aims = []
	for s: String in ["Right", "Left"]:
		var out := side * (0.02 if s == "Right" else -0.02) + up * (0.05 if s == "Right" else -0.03)
		var elbow: Vector3 = (world.player.global_position + hilt) / 2.0 + up * (high * 0.5 + 0.02) + side * (0.3 if s == "Right" else -0.3)
		seal.her_pose.aims.append([s + "Arm", s + "ForeArm", elbow])
		seal.her_pose.aims.append([s + "ForeArm", s + "Hand", hilt + out])


## Kılıç arkada kalır; o yürür, kamera yıldızlara kalkar
func walk_away(frame: Transform3D, ground: Vector3, up: Vector3) -> void:
	var player: PlanetPlayer = world.player
	seal.key_light.global_position = ground + up * 1.5 + frame.basis.x * 0.9 - frame.basis.z * 1.2
	seal.key_light.omni_range = 4.0
	seal.key_light.light_energy = 1.6
	seal.shot(frame, Vector3(0.9, 1.2, -2.3), Vector3(-0.1, 0.95, 5.0), 46.0, Vector3(0.9, 1.35, -2.8), 9.0)
	player.move_speed = WALK
	player.animation_player.play("hareket/egik", 0.0) # geçişte kollar bir an yana açılıyordu; kesmede başlar
	player.animation_player.speed_scale = WALK / maxf(player.bowed_clip_speed, 0.1)
	var steps := func(delta_time: float) -> void:
		var moved := PlanetMove.tangent(player.direction, leaving) * WALK * delta_time
		player.direction = (player.direction * world.planet.radius + moved).normalized()
		var want := PlanetMove.tangent(player.direction, leaving)
		player.facing = want
		player.apply_transform()
	var go := create_tween()
	var last := [0.0]
	go.tween_method(func(t: float) -> void:
		steps.call(t - last[0])
		last[0] = t, 0.0, 40.0, 40.0)
	await wait(6.5)
	seal.shot(frame, Vector3(0.9, 1.35, -2.8), Vector3(-0.1, 0.95, 5.0), 46.0, Vector3(0.7, 1.9, -3.4), 11.0, Vector3(-0.3, 6.6, 12.0))
	light_up = 1.0
	for line: Array in WHISPERS:
		await wait(line[0])
		world.hud.whisper(line[1], 3.4)
	await wait(4.2)
	var shine := create_tween()
	shine.tween_method(stars.light_single, 0.0, 1.0, 2.6).set_trans(Tween.TRANS_SINE)
	await wait(1.4)
	world.hud.whisper(LAST_WHISPER, 6.0)
	await wait(1.2)
	go.kill() # durur, başını kaldırır
	player.animation_player.play("hareket/idle", 0.4)
	player.animation_player.speed_scale = 0.7
	seal.her_pose.aims = []
	seal.her_pose.turns = [["Neck", Vector3.RIGHT, -0.25], ["Head", Vector3.RIGHT, -0.3]]
	seal.her_pose.amount = 1.0
	await wait(5.5)
	await close()


# ---- Kapanış ----

func close() -> void:
	create_tween().tween_property(black, "color:a", 0.45, 1.5)
	for line: Array in CARDS:
		await show_card(line[1], line[0])
	await fade(1.0, 2.5)
	card.add_theme_font_override("font", TITLE_FONT)
	await show_card(END_TEXT, 0.0, 74)
	var keys := Label.new()
	keys.text = KEYS_TEXT
	keys.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	keys.grow_horizontal = Control.GROW_DIRECTION_BOTH
	keys.offset_top = -110
	keys.offset_bottom = -80
	keys.add_theme_font_size_override("font_size", 16)
	keys.add_theme_color_override("font_color", Color(BLUE, 0.6))
	layer.add_child(keys)
	over = true
	ended.emit()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not over or key == null or not key.pressed or key.echo:
		return
	if key.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		PlanetSave.leave(get_tree())
	elif key.keycode == KEY_ESCAPE:
		PlanetPrepare.quit(get_tree())


func hide_card() -> void:
	var tween := create_tween()
	tween.tween_property(card, "modulate:a", 0.0, 0.8)
	await tween.finished


## Ortada yazı; time 0: kalır
func show_card(text: String, time: float, size := 27) -> void:
	card.text = text
	card.add_theme_font_size_override("font_size", size)
	card.add_theme_color_override("font_color", BLUE)
	card.add_theme_constant_override("line_spacing", 12)
	var tween := create_tween()
	tween.tween_property(card, "modulate:a", 1.0, 1.0)
	if time > 0.0:
		tween.tween_interval(time - 1.0)
		tween.tween_property(card, "modulate:a", 0.0, 0.8)
	await tween.finished


func fade(alpha: float, time: float) -> Signal:
	var tween := create_tween()
	tween.tween_property(black, "color:a", alpha, time)
	return tween.finished


func wait(time: float) -> Signal:
	return get_tree().create_timer(time).timeout


func local(way: Vector3) -> Vector2:
	var at: Vector3 = tower.place.affine_inverse() * (way * world.planet.radius)
	return Vector2(at.x, at.z)


func far(a: Vector3, b: Vector3) -> float:
	return a.distance_to(b) * world.planet.radius
