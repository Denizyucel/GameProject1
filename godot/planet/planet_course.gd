# Deneme parkuru: karakterlerin hareketlerini hep aynı yerde görüp karşılaştırmak için ayrı bir sahne; oyunun parçası değil
# (planet/planet_course.tscn açıkken F6). Gezegen sahnesini (planet_walk.tscn) deneme alanı kipiyle kullanır: aynı oyuncu,
# kamera, ışık ve kurallar; hikâye ve düşman yok. Denizin üstünde taş bir döşeme (planet_course_floor.gd) ve altı durak:
# düz koşu, keskin dönüş, yokuş, merdiven, hedef kuklaları (planet_dummy.gd), slalom.
# Tuşlar (KEYS): K karakter parkuru kendi koşar (run; yürüyünce ya da tıklayınca bırakır), T ağır çekim, C yandan / önden
# kamera, R başa dön, H panel. 1 iskelet kaldırır (ceset hep yenilenir), 2 golem; bekleme ve mana sınırı yok. X köz atını çağır /
# gönder (oyundaki gibi). 4: binicisiz at düz koşu şeridinde kendi kendine döner, her basışta bir hız yukarı (yürüyüş, tırıs, dörtnal, dur).
# Panel anlık ölçüleri yazar (characters/motion_meter.gd). Kendiliğinden ölçüm: tools/planet_course_test.gd.

extends "res://planet/planet_world.gd"

signal part_started(title: String)
signal part_ended(title: String)

const ABOVE_SEA := 3.0 # döşemenin denizden yüksekliği (m)
const START := Vector2(-20, 12)
const DUMMY := Vector2(-6, 2) # kılıç kuklası
const ROW := [Vector2(6, 2), Vector2(8.5, 2), Vector2(11, 2)] # mızrak bunları delip geçer
const SPEAR_FROM := Vector2(0, 2)
const CORPSE_AT := Vector2(-11, 4)
const CORPSE_BACK := 2.0 # ceset kullanılınca bu kadar sonra yenisi (sn)
const POLES_X := -20.0
const POLES := [-8.0, -4.0, 0.0, 4.0] # slalom direkleri (z)
const WEAVE := 1.3 # direğin bu kadar yanından geçilir (m)
# Durak tabelaları: yazı, (x, z)
const SIGNS := [
	["1  Düz koşu", Vector2(-15, 14.6)],
	["2  Keskin dönüş", Vector2(23.4, 5)],
	["3  Yokuş", Vector2(13, -15.2)],
	["4  Merdiven", Vector2(-3, -15.2)],
	["5  Hedefler", Vector2(-6, -1.6)],
	["6  Slalom", Vector2(-23.4, -2)],
]
# Kendi koşusu: [ad, yol]. Yolu boş olanlar yerinde yapılan hareketler (run)
const ROUTE := [
	["Düz koşu", [Vector2(18, 12)]],
	["Keskin dönüş", [Vector2(20, 11), Vector2(20, 3), Vector2(20, 9), Vector2(20, 0), Vector2(15, 0), Vector2(15, -5), Vector2(20, -5), Vector2(20, -10)]],
	["Yokuş yukarı", [Vector2(18.5, -12), Vector2(7, -12)]],
	["Merdiven aşağı", [Vector2(-6, -12)]],
	["Merdiven yukarı", [Vector2(1, -12)]],
	["Yokuş aşağı", [Vector2(18, -12)]],
	["Kuklalara yürüyüş", [Vector2(17, -7), Vector2(-3, -6), SPEAR_FROM]],
	["Mızrak", []],
	["Kılıç", []],
	["Büyüler", []],
	["Slalom", []],
]
const REST := 0.5 # hareketlerin arasında durduğu süre (sn)
const SETTLE := 0.4 # sn
const SPEEDS := [1.0, 0.5, 0.25, 0.1] # T ile sırayla
const VIEWS := ["oyun kamerası", "yandan", "önden"]
const VIEW_DISTANCE := 4.6
const VIEW_TURN := 3.0
const SIGN_HIDE := 7.0 # tabelalar kameraya bundan yakınken gizlenir: yandan bakınca karakteri kapatıyordu (m)
const HORSE_AT := Vector2(-16, 9.6)
const HORSE_LAP := [Vector2(12, 13.5), Vector2(16.5, 9.5), Vector2(12, 5.5), Vector2(-12, 5.5), Vector2(-16.5, 9.5), Vector2(-12, 13.5)] # atın turu
const HORSE_SPEEDS := [0.0, 2.1, 4.5, 8.0, 11.0] # 4 ile sırayla (m/sn)
const KEYS := "K  kendi koşsun     T  ağır çekim     C  kamera açısı\nV  izometrik / TPS     R  başa dön     H  paneli gizle\nShift + tık  kılıç     sağ tık  mızrak     Boşluk  takla\n1  iskelet     2  golem     X  atı çağır / gönder     4  at kendi koşsun"
const CLIPS := {"idle": "bekleme", "walk": "koşu", "egik": "eğik yürüyüş", "vurus": "kılıç", "buyu": "büyü", "takla": "takla"}
const STONE := "res://textures/f_tas_doseme/color.jpg"

var ground: PlanetCourseFloor
var frame := Transform3D.IDENTITY # parkurun ortası: +y yukarı, +x doğu, +z güney
var stage := Node3D.new()
var paints := {} # renk → malzeme
var dummies: Array[PlanetDummy] = []
var meter: MotionMeter
var running := false
var run_id := 0 # her koşunun numarası: bırakılınca eski koşu kendini durdurur
var speed_index := 0
var view := 0
var view_camera := Camera3D.new()
var view_way := Vector3.FORWARD # yan / ön kameranın "ileri"si
var info := Label.new()
var panel := PanelContainer.new()
var corpse_wait := 0.0
var horse: PlanetHorse
var horse_speed := 0 # HORSE_SPEEDS'te
var horse_next := 0 # HORSE_LAP'ta
var idle_time := 0.0


## _init'te değil: miras alınan sahnenin betiği değişirken Godot eski değerleri (arena = false) geri yüklüyor
func _enter_tree() -> void:
	arena = true


## Deneme alanının yeri: kıyısı görünen bir deniz; zemin oyuncu konmadan önce hazır olsun
func start_direction() -> Vector3:
	var up := find_sea()
	var east := PlanetMove.tangent(up, Vector3.UP.cross(up))
	frame = Transform3D(Basis(east, up, east.cross(up)), up * (planet.radius + ABOVE_SEA))
	ground = PlanetCourseFloor.new(frame)
	planet.spiral = ground
	return ground.way(START)


## 80 m çevresi deniz, 200 m ötesinde kara olan yer (küreye eşit dağılmış noktalar arasında); Ravensgate'in altın ışığından uzak
func find_sea() -> Vector3:
	var capital: Vector3 = PlanetStory.load_places()[PlanetLight.CENTER]
	var best := Vector3.UP
	var most := -1
	const COUNT := 3000
	for i in COUNT:
		var y := 1.0 - 2.0 * (i + 0.5) / COUNT
		var turn := i * GOLDEN_ANGLE
		var at := Vector3(cos(turn) * sqrt(1.0 - y * y), y, sin(turn) * sqrt(1.0 - y * y))
		if planet.height_at(at) > -2.0 or at.distance_to(capital) * planet.radius < PlanetLight.NONE + 60.0 or absf(y) > 0.95:
			continue
		var side := PlanetMove.tangent(at, Vector3.UP)
		var land := 0
		for k in 12:
			var way := side.rotated(at, k * TAU / 12)
			if planet.height_at((at * planet.radius + way * 45.0).normalized()) > -1.0 or planet.height_at((at * planet.radius + way * 80.0).normalized()) > -0.5:
				land = -1
				break
			if planet.height_at((at * planet.radius + way * 200.0).normalized()) > 4.0:
				land += 1
		if land > most:
			most = land
			best = at
	return best


## Deneme alanının düşmanları yerine parkur (planet_world.gd en son bunu çağırır)
func place_enemies() -> void:
	has_golem = true
	for title: String in ["Harita", "Gorevler"]:
		var part: Control = hud.get_node(title)
		part.visible = false
		part.process_mode = Node.PROCESS_MODE_DISABLED
	stage.name = "Parkur"
	add_child(stage)
	stage.global_transform = frame
	build_floor()
	build_slope()
	build_marks()
	for spot: Vector2 in [DUMMY] + ROW:
		add_dummy(spot)
	put_corpse()
	horse = make_horse()
	give_horse(horse)
	view_camera.name = "BakisKamerasi"
	view_camera.fov = 45.0
	add_child(view_camera)
	build_panel()
	meter = MotionMeter.new(player.skeleton, ground.above)
	planet.refine_now()
	restart()


# --- Yapı ---

func paint(color: Color, grid := 0.0) -> ShaderMaterial:
	var key := [color, grid]
	if not paints.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://planet/planet_course.gdshader")
		m.set_shader_parameter("to_course", Projection(frame.affine_inverse()))
		m.set_shader_parameter("tint", color)
		m.set_shader_parameter("grid", grid)
		if ResourceLoader.exists(STONE):
			m.set_shader_parameter("stone", load(STONE))
		paints[key] = m
	return paints[key]


func add_mesh(mesh: Mesh, material: Material, at: Vector3, turn := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	node.rotation = turn
	stage.add_child(node)
	return node


func add_box(size: Vector3, material: Material, at: Vector3, turn := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return add_mesh(mesh, material, at, turn)


## (x, z)'de, yarı boyu half olan engel (PlanetObjects.blocks biçiminde)
func block(at: Vector2, half: Vector2) -> void:
	objects.add_block([ground.world_point(at), frame.basis.x, frame.basis.z, frame.basis.y, half.x, half.y, "parkur"])


func build_floor() -> void:
	var half := PlanetCourseFloor.HALF
	add_box(Vector3(half.x * 2, 0.6, half.y * 2), paint(Color(0.5, 0.49, 0.47), 1.0), Vector3(0, -0.3, 0))
	for x: float in [-20.0, 0.0, 20.0]: # denizin içine inen ayaklar
		for z: float in [-12.0, 12.0]:
			add_box(Vector3(2.4, 14, 2.4), paint(Color(0.34, 0.34, 0.33)), Vector3(x, -7.6, z))


func build_slope() -> void:
	var z := PlanetCourseFloor.LANE_Z
	var high := PlanetCourseFloor.HIGH
	var ramp: Array = PlanetCourseFloor.RAMP
	var stairs: Array = PlanetCourseFloor.STAIRS
	var wide := PlanetCourseFloor.LANE_HALF * 2
	var stone := paint(Color(0.56, 0.53, 0.48), 1.0)
	var rail := paint(Color(0.4, 0.38, 0.36))
	# Yokuş: üçgen prizma; dik kenarı sahanlıkta (-x)
	var prism := PrismMesh.new()
	prism.left_to_right = 0.0
	prism.size = Vector3(ramp[0] - ramp[1], high, wide)
	add_mesh(prism, stone, Vector3((ramp[0] + ramp[1]) / 2, high / 2, z))
	add_box(Vector3(ramp[1] - stairs[0], high, wide), stone, Vector3((ramp[1] + stairs[0]) / 2, high / 2, z))
	var count := PlanetCourseFloor.STEPS
	var deep: float = (stairs[0] - stairs[1]) / count
	for i in count: # 0: en üstteki basamak
		var top := high * (count - i) / count
		add_box(Vector3(deep, top, wide), stone, Vector3(stairs[0] - deep * (i + 0.5), top / 2, z))
	# Kenarlarda alçak korkuluk: yandan düşülmesin
	for side: float in [-1.0, 1.0]:
		var edge := z + side * (wide / 2 + 0.1)
		for piece: Array in [[ramp[0], 0.0, ramp[1], high], [ramp[1], high, stairs[0], high], [stairs[0], high, stairs[1], 0.0]]:
			var from := Vector2(piece[0], piece[1])
			var to := Vector2(piece[2], piece[3])
			var middle := (from + to) / 2
			add_box(Vector3(from.distance_to(to), 0.5, 0.2), rail, Vector3(middle.x, middle.y + 0.2, edge), Vector3(0, 0, (from - to).angle()))
		block(Vector2((ramp[0] + stairs[1]) / 2, edge), Vector2((ramp[0] - stairs[1]) / 2 - 0.4, 0.1))


func build_marks() -> void:
	var ember := paint(Color(0.62, 0.2, 0.13))
	var bone := paint(Color(0.8, 0.77, 0.7))
	# Slalom direkleri
	for i in POLES.size():
		var pole := CylinderMesh.new()
		pole.top_radius = 0.1
		pole.bottom_radius = 0.12
		pole.height = 1.7
		add_mesh(pole, ember if i % 2 == 0 else bone, Vector3(POLES_X, 0.85, POLES[i]))
		block(Vector2(POLES_X, POLES[i]), Vector2(0.12, 0.12))
	# Koşu şeridinin başı ve sonu, keskin dönüşün köşeleri, mızrağın atıldığı yer
	for x: float in [START.x, 18.0]:
		add_box(Vector3(0.12, 0.02, 2.4), ember, Vector3(x, 0.01, 12))
	for p: Vector2 in ROUTE[1][1].slice(1):
		var disc := CylinderMesh.new()
		disc.top_radius = 0.28
		disc.bottom_radius = 0.28
		disc.height = 0.02
		add_mesh(disc, ember, Vector3(p.x, 0.01, p.y))
	add_box(Vector3(0.12, 0.02, 1.6), ember, Vector3(SPEAR_FROM.x, 0.01, SPEAR_FROM.y))
	for sign: Array in SIGNS:
		var at: Vector2 = sign[1]
		add_box(Vector3(0.08, 2.0, 0.08), bone, Vector3(at.x, 1.0, at.y)).visibility_range_begin = SIGN_HIDE
		var text := Label3D.new() # 3B dünyada duran yazı
		text.text = sign[0]
		text.font_size = 72
		text.pixel_size = 0.006
		text.outline_size = 18
		text.modulate = Color(0.93, 0.88, 0.78)
		text.outline_modulate = Color(0.06, 0.05, 0.05)
		text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		text.position = Vector3(at.x, 2.35, at.y)
		text.visibility_range_begin = SIGN_HIDE
		stage.add_child(text)


func add_dummy(spot: Vector2) -> void:
	var dummy := PlanetDummy.new()
	dummy.name = "Kukla%d" % (dummies.size() + 1)
	dummy.direction = ground.way(spot)
	dummy.ground = planet.surface_point(dummy.direction).length()
	dummy.facing = -frame.basis.x if spot != DUMMY else frame.basis.x
	$Dusmanlar.add_child(dummy)
	dummies.append(dummy)


func put_corpse() -> void:
	var holder := Node3D.new()
	add_child(holder)
	holder.global_transform = Transform3D(frame.basis, ground.world_point(CORPSE_AT))
	var corpse := CORPSE.instantiate()
	holder.add_child(corpse)
	corpse.tree_exited.connect(holder.queue_free)


func build_panel() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Panel"
	add_child(layer)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.05, 0.05, 0.06, 0.72)
	back.set_corner_radius_all(6)
	back.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", back)
	panel.position = Vector2(20, 20)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_theme_font_size_override("font_size", 14)
	info.add_theme_color_override("font_color", Color(0.9, 0.87, 0.8))
	panel.add_child(info)
	layer.add_child(panel)


# --- Tuşlar ---

func _input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if running and click and click.pressed and click.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		stop()
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_K:
			if running:
				stop()
			else:
				run()
		KEY_T:
			set_speed((speed_index + 1) % SPEEDS.size())
		KEY_C:
			set_view((view + 1) % VIEWS.size())
		KEY_R:
			restart()
		KEY_4, KEY_KP_4:
			if horse.buried:
				horse.rise(ground.way(HORSE_AT), frame.basis.x)
			horse_speed = (horse_speed + 1) % HORSE_SPEEDS.size()
		KEY_H:
			panel.visible = not panel.visible


## At turunu atar: önündeki noktaya yaklaşınca sıradakine döner
func _physics_process(_delta: float) -> void:
	if horse == null or horse_speed == 0:
		return
	if player.ride.mounted() or horse.buried:
		horse_speed = 0
		return
	if ground.flat(horse.direction).distance_to(HORSE_LAP[horse_next]) < 3.5:
		horse_next = (horse_next + 1) % HORSE_LAP.size()
	horse.want = PlanetMove.tangent(horse.direction, ground.way(HORSE_LAP[horse_next]) - horse.direction)
	horse.want_speed = HORSE_SPEEDS[horse_speed]


## Ağır çekim. Fizik adımı da sıklaşır: karakterin yeri fizik karelerinde ilerliyor, yoksa ağır çekimde takılarak kayardı
func set_speed(index: int) -> void:
	speed_index = index
	HitStop.normal = SPEEDS[index]
	Engine.time_scale = SPEEDS[index]
	Engine.physics_ticks_per_second = roundi(60.0 / SPEEDS[index])


func _exit_tree() -> void:
	set_speed(0)


func set_view(index: int) -> void:
	view = index
	if view == 0:
		camera.make_current()
		return
	view_way = player.facing
	view_camera.make_current()
	update_view(0.0)


func update_view(delta: float) -> void:
	var up := player.direction
	view_way = PlanetMove.tangent(up, view_way)
	# Tuşla yürürken dönmez: yönler kameraya göre, dönseydi karakter daire çizerdi (TPS kamerasındaki gibi)
	if player.keyboard_direction() == Vector3.ZERO:
		view_way = view_way.rotated(up, view_way.signed_angle_to(player.facing, up) * (1.0 - exp(-VIEW_TURN * delta)))
	var side := view_way.cross(up) if view == 1 else view_way
	var middle := player.global_position + up * 0.95
	view_camera.global_position = middle + side * VIEW_DISTANCE + up * 0.35
	view_camera.look_at(middle, up)


func restart(from := START) -> void:
	stop()
	player.place(ground.way(from))
	player.facing = frame.basis.x
	player.apply_transform()
	camera.face_now(player.facing) # koşu yönü ekranın yukarısı
	view_way = player.facing


# --- Kendi koşusu ---

func stop() -> void:
	run_id += 1
	running = false
	player.target = Vector3.ZERO
	player.path.clear()


## Karakter bütün durakları (only verildiyse yalnızca o bölümleri) sırayla dolaşır. Her bölümün başında ve sonunda
## part_started / part_ended. from: nereden başlasın
func run(only := [], from := START) -> void:
	restart(from)
	run_id += 1
	running = true
	var id := run_id
	await rest(id)
	for part: Array in ROUTE:
		if id != run_id:
			return
		var title: String = part[0]
		if not only.is_empty() and not title in only:
			continue
		if title in ["Mızrak", "Kılıç", "Büyüler", "Slalom"]: # önce yerine yürür; ölçüme girmesin
			await walk({"Mızrak": [SPEAR_FROM], "Kılıç": [DUMMY + Vector2(1.5, 0)], "Büyüler": [Vector2(-9, 4)],
				"Slalom": [Vector2(-14, -10), Vector2(POLES_X, POLES[0] - 3)]}[title], id)
			await rest(id)
		if id != run_id:
			return
		part_started.emit(title)
		match title:
			"Mızrak":
				for move: Dictionary in player.spear_moves.duplicate():
					await throw_spear(move, id)
			"Kılıç":
				for move: Dictionary in player.combat.all_moves():
					await strike(move, id)
			"Büyüler":
				for spell: String in player.spell_names.duplicate():
					await cast(spell, id)
			"Slalom":
				var points := []
				for i in POLES.size():
					points.append(Vector2(POLES_X + (WEAVE if i % 2 == 0 else -WEAVE), POLES[i]))
				await walk(points + [START], id)
			_:
				await walk(part[1], id)
		if id != run_id:
			return
		part_ended.emit(title)
	await rest(id)
	if id == run_id:
		running = false


func walk(points: Array, id: int) -> void:
	if id != run_id:
		return
	var path := PackedVector3Array()
	for p: Vector2 in points:
		path.append(ground.way(p))
	player.path = path
	player.target = path[-1]
	while id == run_id and player.target != Vector3.ZERO:
		await get_tree().physics_frame


func strike(move: Dictionary, id: int) -> void:
	if id != run_id:
		return
	player.combat.start(move, dummies[0].global_position, dummies[0])
	await until_free(id)


## Oyuncu mızrak hareketini rastgele seçer: listede yalnızca istenen varken başlat, sonra listeyi geri ver
func throw_spear(move: Dictionary, id: int) -> void:
	var all := player.spear_moves
	while id == run_id:
		player.spear_moves = [move] as Array[Dictionary]
		var thrown := player.start_spear(dummies[1].global_position)
		player.spear_moves = all
		if thrown:
			break
		await get_tree().physics_frame # bekleme süresi
	await until_free(id)


func cast(spell: String, id: int) -> void:
	if id != run_id:
		return
	var all := player.spell_names
	player.spell_names = [spell] as Array[String]
	player.start_cast(ground.world_point(CORPSE_AT))
	player.spell_names = all
	await until_free(id)


func until_free(id: int) -> void:
	while id == run_id and player.is_busy():
		await get_tree().physics_frame
	await rest(id)


func rest(id: int) -> void:
	var left := REST
	while id == run_id and left > 0.0:
		await get_tree().physics_frame
		left -= get_physics_process_delta_time()


func _process(delta: float) -> void:
	super(delta)
	golem_cooldown = 0.0
	if player.mana < player.max_mana:
		player.mana = player.max_mana
		player.mana_changed.emit(player.mana, player.max_mana)
	if running and player.keyboard_direction() != Vector3.ZERO:
		stop()
	corpse_wait = 0.0 if not get_tree().get_nodes_in_group("ceset").is_empty() else corpse_wait + delta
	if corpse_wait > CORPSE_BACK:
		put_corpse()
	if idle_time < SETTLE: # açılışta bekleme duruşu otursun, sonra ayağın olağan yüksekliği bir kez ölçülür
		idle_time = idle_time + delta if player.animation_player.current_animation == "hareket/idle" else 0.0
		if idle_time >= SETTLE:
			meter.calibrate()
	meter.sample(delta, player.direction, player.animation_player.current_animation)
	if view > 0:
		update_view(delta)
	if panel.visible:
		update_panel()


func update_panel() -> void:
	var clip := player.animation_player.current_animation.trim_prefix("hareket/")
	var number := clip.lstrip("abcdefghijklmnopqrstuvwxyz")
	var title: String = CLIPS.get(clip.trim_suffix(number), clip)
	var numbers := ("%.2f m/sn     Basan ayak: %+.0f cm" % [meter.slide_now, meter.gap_now * 100.0]).replace(".", ",")
	info.text = "DENEME PARKURU%s\n\nHareket: %s %s     Hız: x%s     Bakış: %s\nAyak kayması: %s\n\n%s" % [
		"  (kendi koşuyor)" if running else "", title, number, str(SPEEDS[speed_index]).replace(".", ","), VIEWS[view], numbers, KEYS]
