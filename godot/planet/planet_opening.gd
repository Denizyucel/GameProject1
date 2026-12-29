# Açılış sahnesi (Hikaye.md: "X gece mühürleri çalar, kütüphaneyi yakar. Ruh Kıran küller arasında uyanır."): oyunun kendi
# dünyasında, St. Aldric Manastırı'nda, kütüphane daha sağlamken (planet_library_whole.gd). X burada insan (planet_x.gd); üç gümüş
# mührü tersine çevirip içine alınca altına döner: zirvede karşımıza çıkacak Işık Tiranı bu gece doğar. Sonra kütüphaneyi yakar,
# kaideye Beth'e yazdığı mektubu bırakır (planet_letter.gd) ve çıkıp gider. Ruh Kıran sahnede görünmez (kullanıcı istedi).
# Yeni Oyun'dan sonra oynar (planet_world.gd ekler); Esc, Boşluk, Enter ya da tık geçer. Bitince kütüphane yıkıntıdır, oyun başlar.
# Zaman çizelgesi tek yerde: SHOTS (çekimler) ve events (olaylar), ikisi de saniyeyle. Ölçüler kütüphaneye göre (x, yükseklik, z) m:
# +z kapı, -z vitraylı arka duvar, kaide (0, 3).

class_name PlanetOpening
extends Node3D

signal finished

const SINEMA := preload("res://cutscenes/sinema.gdshader")
const BARS := 0.11 # sinema şeritlerinin boyu (ekranın oranı)
const PLACE_CARD := "St. Aldric Manastırı\nYangın gecesi"
const WORDS_AT := 0.815 # sözler alt şeridin hemen üstünde: oyundaki yerinde yüzleri örtüyordu
const HINT := "Geçmek için Esc"
const LINE_ONE := "X: «Artık kimse gitmek zorunda kalmayacak.»"
const LINE_TWO := "X: «Bir gün beni anlayacaksın, Beth.»"
const HAND := preload("res://fonts/baslik.tres")
const PAGE_WORDS := [["Beth,", 38, 78], ["Onun son gecesinde", 176, 39], ["ellerini tuttum. Sen", 242, 39], ["vakti geldi dedin,", 308, 39], ["ben henüz erken…", 374, 39], ["X", 456, 68]] # [yazı, yeri, boyu]
const PAGE_AT := Vector2(-0.05, 2.98)
const ACT_TITLE := ["Act I", "Kül Vadisi"] # bitince, oyunun başında
const ACT_COLOR := Color(0.93, 0.56, 0.4)
const MOON := Vector3(0.75, 0.72, 0.38) # ay ışığının geldiği yön (kütüphaneye göre): sağ pencerelerden kaideye düşer
const STAND := Vector2(0, 4.75) # X'in kaidenin önünde durduğu yer
const FALLEN := Vector2(0, 5.95) # üçüncü mühür onu buraya savurur
const LENGTH := 57.3
## Çekimler: from: başladığı sn; eye / look: [ilk, son] yer; fov: [ilk, son]; near_x: bakılan yer X'e göre (z hariç yere sabit değil),
## power: mumların gücü; soft: arkası ne kadar bulanık (0..1); head: X'in başını ne kadar izler (0..1)
const SHOTS := [
	{"from": 0.0, "eye": [Vector3(5.2, 7.5, 31), Vector3(3.2, 1.9, 24.5)], "look": [Vector3(0, 7.5, 9), Vector3(-0.3, 3.9, 9)], "fov": [48, 48], "power": 3.2, "soft": 0.0},
	{"from": 7.5, "eye": [Vector3(0.75, 2.98, 0.9), Vector3(0.42, 2.86, 1.5)], "look": [Vector3(0.05, 2.62, 4.2), Vector3(0.0, 2.6, 4.2)], "fov": [46, 42], "power": 1.0, "soft": 1.0},
	{"from": 12.6, "eye": [Vector3(0.85, 2.15, 2.5), Vector3(0.75, 2.2, 2.6)], "look": [Vector3(-0.1, 1.75, -3), Vector3(-0.12, 2.0, -3)], "fov": [52, 52], "follow": true, "power": 1.0, "soft": 0.3},
	{"from": 17.6, "eye": [Vector3(1.35, 1.8, 3.7), Vector3(1.12, 1.82, 3.95)], "look": [Vector3(0.05, 1.68, 4.7), Vector3(0.04, 1.7, 4.7)], "fov": [36, 31], "power": 1.0, "soft": 1.0},
	{"from": 21.6, "eye": [Vector3(2.9, 1.0, 5.6), Vector3(2.5, 1.25, 5.3)], "look": [Vector3(-0.3, 2.2, 3.9), Vector3(-0.3, 2.35, 3.9)], "fov": [54, 50], "power": 0.8, "soft": 0.3},
	{"from": 25.6, "eye": [Vector3(-2.5, 1.7, 4.15), Vector3(-1.85, 1.45, 4.2)], "look": [Vector3(0.0, 2.05, 4.5), Vector3(0.0, 1.6, 4.95)], "fov": [60, 52], "power": 0.6, "soft": 0.4},
	{"from": 28.95, "eye": [Vector3(-3.1, 0.75, 4.1), Vector3(-2.7, 0.85, 4.3)], "look": [Vector3(0.7, 1.75, 6.3), Vector3(0.6, 1.6, 6.2)], "fov": [64, 58], "power": 0.6, "soft": 0.0},
	{"from": 31.1, "eye": [Vector3(1.3, 1.1, 4.05), Vector3(0.62, 0.36, 4.0)], "look": [Vector3(0, 1.2, 5.6), Vector3(0.02, 0.42, 5.0)], "fov": [56, 56], "power": 0.6, "soft": 0.6},
	{"from": 34.2, "eye": [Vector3(1.15, 0.6, 3.75), Vector3(0.72, 1.45, 4.35)], "look": [Vector3(0, 0.75, 5.8), Vector3(0, 1.75, 5.95)], "head": 0.8, "fov": [48, 38], "power": 0.6, "soft": 0.8},
	{"from": 39.2, "eye": [Vector3(-0.95, 1.2, 9.3), Vector3(-0.7, 1.5, 8.7)], "look": [Vector3(0.35, 2.7, 2), Vector3(0.3, 2.8, 2)], "fov": [60, 60], "power": 0.4, "soft": 0.0},
	{"from": 44.2, "eye": [Vector3(0.42, 3.4, 1.85), Vector3(0.28, 3.3, 2.0)], "look": [Vector3(0.0, 2.44, 3.2), Vector3(0.0, 2.42, 3.3)], "fov": [50, 47], "power": 0.4, "soft": 0.9},
	{"from": 47.6, "eye": [Vector3(0.9, 0.8, 17.6), Vector3(1.0, 1.25, 18.8)], "look": [Vector3(0, 2.3, 10), Vector3(0, 2.6, 10)], "fov": [48, 46], "power": 0.4, "soft": 0.2},
	{"from": 52.8, "eye": [Vector3(5.0, 1.7, 35.5), Vector3(6.2, 3.6, 39.5)], "look": [Vector3(0, 6.3, 10), Vector3(0, 7.3, 10)], "fov": [50, 50], "power": 0.4, "soft": 0.0},
]
const GRASS_FROM := 19.0 # kamera salonun ortasından bundan uzaktaysa otlar çizilir (m): kapının önünde ve içeride görünmüyorlar, bedeli 1-2 ms
const FOCUS_DEPTH := 2.2 # odaktan bu kadar geride bulanıklık başlar (m)

var world: Node3D # planet_world.gd
var library: PlanetLibrary
var letter: PlanetLetter
var hall: PlanetLibraryWhole
var x: PlanetX
var camera := Camera3D.new()
var film := CanvasLayer.new()
var card := Label.new()
var page := MeshInstance3D.new() # X'in bıraktığı mektup
var clock := 0.0
var events: Array = [] # [saniye, yapılacak]; sırayla
var shot := -1
var running := false
var shadow_range := 120.0
var jolt := 0.0 # kameranın sarsıntısı (0..1)
var words_home := 0.0
var before := {} # sahnede gizlenen arayüz → saydamlığı


func _ready() -> void:
	library = world.get_node("Hikaye/Kutuphane")
	letter = world.get_node("Hikaye/Mektup")
	(world.get_node("Perde2") as PlanetActTwo).control(false)
	world.player.visible = false
	for title: String in PlanetTower.HIDDEN + ["DusmanCani"]:
		var part: Control = world.hud.get_node(title)
		before[part] = part.modulate.a
		part.modulate.a = 0.0 # görünürlüğünü oyun kendisi de değiştiriyor (görev listesi)
	words_home = world.hud.say_label.anchor_top
	place_words(WORDS_AT)
	letter.set_process(false) # görev sahne bitince açılsın
	letter.page.visible = false
	world.get_node("IsimSayfalari").visible = false
	library.show_ruin(false)
	hall = PlanetLibraryWhole.new()
	hall.library = library
	add_child(hall)
	x = PlanetX.new()
	x.planet = world.planet
	x.frame = library.place
	add_child(x)
	x.skin.layers = 2 # halı üstüne yansımasın
	x.cape.layers = 2
	x.place(Vector2(0.2, 21.0), Vector2(0, 0))
	shadow_range = world.sun.directional_shadow_max_distance
	world.sun.directional_shadow_max_distance = 55.0
	(world.get_node("Cozunurluk") as PlanetResolution).film(true) # havadaki ışık (hacimli sis) pahalı
	world.light.moon = (library.place.basis * MOON).normalized()
	world.light.night = 1.0
	world.light.update()
	hall.seals.chest = x.chest_place
	add_camera()
	add_film()
	events = [
		[0.0, func() -> void:
			world.hud.fade(0.0, 1.8)
			x.walk(Vector2(0, 12.2), 1.5)],
		[1.6, func() -> void: create_tween().tween_property(card, "modulate:a", 1.0, 1.0)],
		[5.8, func() -> void: create_tween().tween_property(card, "modulate:a", 0.0, 0.9)],
		[7.5, func() -> void: x.place(Vector2(0, 12.6), Vector2(0, 0))],
		[8.4, func() -> void: hall.open_doors(2.2)],
		[9.8, func() -> void: x.walk(Vector2(0, 8.6), 1.25)],
		[12.6, func() -> void:
			x.place(Vector2(0, 9.6), Vector2(0, 0))
			x.walk(STAND, 1.15)],
		[18.3, func() -> void: world.hud.say(LINE_ONE)],
		[21.6, func() -> void: # kollarını kaldırır, mühürler uyanır
			x.play("guc", 0.5, 0.62)
			hall.seals.turn(3.6)],
		[25.2, func() -> void: hall.seals.circle(1.5)],
		[25.6, func() -> void: x.pace(0.8, 0.5)],
		[27.0, func() -> void: hall.seals.enter(0, 0.45)],
		[27.45, func() -> void: struck(0.3, 0.35)],
		[27.85, func() -> void: hall.seals.enter(1, 0.45)],
		[28.3, func() -> void: struck(0.5, 0.45)],
		[28.55, func() -> void: hall.seals.enter(2, 0.45)],
		[29.0, func() -> void: # üçüncüsü: altın dalga, mumlar söner, raflar boşalır
			struck(0.7, 1.0)
			x.gust(26.0, 1.1)
			hall.seals.wave()
			hall.candles_out()
			x.warm(0.75, 0.3)
			x.gild(2.15, 6.4, Tween.TRANS_QUAD, Tween.EASE_IN)],
		[29.35, func() -> void: x.pace(0.3, 0.25)],
		[31.1, func() -> void: # dizlerinin üstüne çöker, yere kapanır
			x.place(FALLEN, Vector2(0, 0))
			x.play("donus", 0.0, 0.95)
			x.animation_player.seek(0.35, true)],
		[35.4, func() -> void: # doğrulurken halesi açılır, altın soğur
			x.gild(PlanetX.FULL, 3.0)
			x.warm(0.0, 2.6)],
		[39.2, func() -> void:
			x.place(STAND, Vector2(0, 0))
			x.play("cek", 0.0, 1.0)],
		[40.1, func() -> void: hall.sparks(x.chest_place())],
		[44.2, func() -> void:
			lay_page()
			x.play("bekle", 0.0)
			x.place(Vector2(0, 5.4), Vector2(0, 12))
			x.walk(Vector2(0, 14.0), 1.3)],
		[47.6, func() -> void:
			hall.burn_through()
			x.place(Vector2(0, 9.4), Vector2(0, 20))
			x.walk(Vector2(-0.5, 22.0), 1.35)],
		[48.8, func() -> void: world.hud.say(LINE_TWO)],
		[LENGTH - 2.2, func() -> void: world.hud.fade(1.0, 2.0)],
		[LENGTH, finish],
	]
	make_page()
	frame_shot()
	warm_up()


## Ekran karanlıkken her şey bir kez çizilir (altın, alev, kıvılcım, mühürlerin gücü, mektup): ekran kartı onları ilk görüşünde hazırlıyor, bu
## sahnenin ortasında takılma olurdu
func warm_up() -> void:
	x.set_gold(PlanetX.FULL * 0.5)
	x.place(Vector2(0.6, 1.0), Vector2(0, 8))
	page.global_position = library.on_floor(Vector3(-0.5, 1.6, 0.5))
	hall.throw_spark(library.on_floor(Vector3(0, 1, 0)), PlanetLibraryWhole.FIRES[1])
	hall.seals.rehearse()
	for look: Array in [[Vector3(0, 1.8, 9), Vector3(0, 1.8, 0)], [Vector3(0, 2.0, -4), Vector3(0, 1.8, 6)], [Vector3(0, 6, 34), Vector3(0, 6, 8)]]:
		camera.global_position = library.on_floor(look[0])
		camera.look_at(library.on_floor(look[1]), library.place.basis.y)
		for i in 4:
			await get_tree().process_frame
	await get_tree().create_timer(PlanetLibraryWhole.SPARK_TIME).timeout
	hall.put_out()
	hall.seals.reset()
	page.visible = false
	x.set_gold(-1.0)
	x.place(Vector2(0.2, 21.0), Vector2(0, 0))
	running = true


## Sözlerin ekrandaki yüksekliği (0 üst, 1 alt)
func place_words(at: float) -> void:
	world.hud.say_label.anchor_top = at
	world.hud.say_label.anchor_bottom = at


func add_camera() -> void:
	camera.near = 0.05
	camera.far = 4000.0
	var focus := CameraAttributesPractical.new()
	focus.dof_blur_far_transition = 5.0
	focus.dof_blur_amount = 0.07
	camera.attributes = focus
	var air: Environment = world.light.env.duplicate() # gök ortak kalır
	air.volumetric_fog_enabled = true # ay ışığı ve alevler havada görünsün
	air.volumetric_fog_density = 0.018
	air.volumetric_fog_albedo = Color(0.62, 0.68, 0.8)
	air.volumetric_fog_anisotropy = 0.5
	air.volumetric_fog_length = 48.0
	air.volumetric_fog_ambient_inject = 0.0
	air.glow_enabled = true # alevlerin ve altının çevresinde ışık halesi
	air.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	air.glow_intensity = 0.5
	air.glow_strength = 0.9
	air.glow_bloom = 0.0
	air.glow_hdr_threshold = 1.0
	camera.environment = air
	add_child(camera)
	camera.current = true


## Film görünümü: renk, kenar kararması, gren ve üst-alt siyah şeritler (arayüzün altında: sözler ve kararma üstte kalır)
func add_film() -> void:
	film.layer = 0
	add_child(film)
	var look := ColorRect.new()
	look.set_anchors_preset(Control.PRESET_FULL_RECT)
	look.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = SINEMA
	look.material = material
	film.add_child(look)
	for low: bool in [false, true]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_right = 1.0
		bar.anchor_top = 1.0 - BARS if low else 0.0
		bar.anchor_bottom = 1.0 if low else BARS
		film.add_child(bar)
	card.text = PLACE_CARD
	card.add_theme_font_size_override("font_size", 22)
	card.add_theme_color_override("font_color", Color(0.86, 0.87, 0.9))
	card.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	card.add_theme_constant_override("outline_size", 5)
	card.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	card.offset_left = 64
	card.offset_top = -164
	card.modulate.a = 0.0
	film.add_child(card)
	var hint := Label.new()
	hint.text = HINT
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.55, 0.55, 0.58))
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 28)
	film.add_child(hint)


## Mektubun kâğıdı. Yazısı bir SubViewport'a (ekrana çıkmayan küçük bir tuval) yazılır
func make_page() -> void:
	var canvas := SubViewport.new()
	canvas.size = Vector2i(440, 580)
	canvas.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(canvas)
	var paper := ColorRect.new()
	paper.color = Color(0.78, 0.69, 0.53)
	paper.size = canvas.size
	canvas.add_child(paper)
	for line: Array in PAGE_WORDS:
		var words := Label.new()
		words.text = line[0]
		words.position = Vector2(46, line[1])
		words.add_theme_font_override("font", HAND)
		words.add_theme_font_size_override("font_size", line[2])
		words.add_theme_color_override("font_color", Color(0.12, 0.07, 0.05))
		canvas.add_child(words)
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.44, 0.58)
	page.mesh = plane
	var look := StandardMaterial3D.new()
	look.albedo_texture = canvas.get_texture()
	look.roughness = 0.95
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.emission_enabled = true
	look.emission_texture = canvas.get_texture()
	look.emission_energy_multiplier = 0.35
	plane.material = look
	add_child(page)
	var light := OmniLight3D.new()
	light.light_color = PlanetLetter.GOLD
	light.light_energy = 0.9
	light.omni_range = 2.5
	light.position.y = 0.5
	page.add_child(light)


## Mühürlerin yerine: kaidenin üstüne süzülüp yatar
func lay_page() -> void:
	page.visible = true
	var flat := library.place.basis * Basis(Vector3.UP, PI + 0.22) # yazının üstü kapıya: kamera kaidenin arkasından bakar
	var rest := library.on_floor(Vector3(PAGE_AT.x, library.tops[PlanetLetter.DAIS] + 0.035, PAGE_AT.y))
	create_tween().tween_method(func(t: float) -> void:
		page.global_basis = flat * Basis(Vector3.RIGHT, 0.5 * (1.0 - t)) * Basis(Vector3.BACK, 0.35 * (1.0 - t))
		page.global_position = rest + library.place.basis * Vector3(0.12 * (1.0 - t), 0.3 * (1.0 - t), 0.1 * (1.0 - t)), 0.0, 1.0, 1.3) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if not running:
		return
	clock += delta
	jolt = move_toward(jolt, 0.0, delta * 1.3)
	while running and not events.is_empty() and clock >= float(events[0][0]):
		(events.pop_front()[1] as Callable).call()
	if running:
		frame_shot()


## Mühür göğsüne girdi: altın oradan far'a yayılır, kamera sarsılır
func struck(far: float, force: float) -> void:
	jolt = force
	x.gild(far, 0.25, Tween.TRANS_CUBIC, Tween.EASE_OUT)


## Kamerayı clock'taki yerine koy
func frame_shot() -> void:
	var now := 0
	while now + 1 < SHOTS.size() and clock >= float(SHOTS[now + 1]["from"]):
		now += 1
	var plan: Dictionary = SHOTS[now]
	var until: float = SHOTS[now + 1]["from"] if now + 1 < SHOTS.size() else LENGTH
	var t := smoothstep(0.0, 1.0, (clock - float(plan["from"])) / (until - float(plan["from"])))
	var ahead := Vector3(0, 0, x.spot.y) if plan.get("follow", false) else Vector3.ZERO
	var look := library.on_floor((plan["look"][0] as Vector3).lerp(plan["look"][1], t) + ahead)
	if plan.has("head"):
		look = look.lerp(x.head.global_position, plan["head"])
	var up := library.place.basis.y
	camera.fov = lerpf(plan["fov"][0], plan["fov"][1], t)
	camera.global_position = library.on_floor((plan["eye"][0] as Vector3).lerp(plan["eye"][1], t) + ahead) \
			+ library.place.basis * Vector3(sin(clock * 0.9) * 0.012, sin(clock * 1.3) * 0.01, 0) + library.place.basis * Vector3(sin(clock * 71.0), sin(clock * 83.0 + 1.0), sin(clock * 59.0 + 2.0)) * jolt * jolt * 0.07 # elde taşınan kamera gibi hafif salınım
	camera.look_at(look, up)
	var focus := camera.attributes as CameraAttributesPractical
	focus.dof_blur_far_enabled = plan["soft"] > 0.0
	focus.dof_blur_far_distance = camera.global_position.distance_to(look) + lerpf(FOCUS_DEPTH * 5.0, FOCUS_DEPTH, plan["soft"])
	if now != shot:
		shot = now
		hall.candle_power = plan["power"]
		world.get_node("Otlar").visible = camera.global_position.distance_to(library.place.origin) > GRASS_FROM


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var click := event as InputEventMouseButton
	if not running:
		return
	if (key and key.pressed and not key.echo and key.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]) or (click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT):
		get_viewport().set_input_as_handled()
		running = false
		await world.hud.fade(1.0, 0.45)
		finish()


## Ekran karanlıkken: sahnenin her şeyi silinir, kütüphane yıkıntıya döner, oyun başlar
func finish() -> void:
	running = false
	place_words(words_home)
	world.hud.say_label.modulate.a = 0.0
	library.show_ruin(true)
	letter.page.visible = true
	letter.set_process(true)
	world.get_node("IsimSayfalari").visible = true
	world.sun.directional_shadow_max_distance = shadow_range
	(world.get_node("Cozunurluk") as PlanetResolution).film(false)
	world.get_node("Otlar").visible = true
	world.light.moon = Vector3.ZERO
	world.light.night = 0.0
	world.player.visible = true
	for part: Control in before:
		part.modulate.a = before[part]
	world.camera.current = true
	(world.get_node("Perde2") as PlanetActTwo).control(true)
	hall.queue_free()
	x.queue_free()
	film.queue_free()
	camera.queue_free()
	finished.emit()
	world.hud.fade(0.0, 1.6)
	PlanetActTwo.show_title(world.hud, ACT_TITLE, ACT_COLOR)
	world.hud.say.call_deferred(PlanetStory.FIRST_WORDS)
	queue_free()
