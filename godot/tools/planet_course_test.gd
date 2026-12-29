# Deneme parkurunun (planet/planet_course.tscn) ölçümü: karakter bütün durakları kendi koşar; her bölüm için ayak kayması,
# basan ayağın zeminden uzaklığı ve en büyük tek karelik sıçrama yazılır, her durakta görüntü alınır.
#   godot --path godot --resolution 1280x720 --fixed-fps 60 --disable-vsync -s tools/planet_course_test.gd -- <klasör> <duz|egim|dovus|tuslar> [izo] [yan]
# duz: koşu, dönüş, slalom. egim: yokuş, merdiven. dovus: mızrak, kılıç, büyüler. Her biri bir dakikadan kısa. tuslar: gerçek tuş ve tıklarla
# ağır çekim, kamera, iskelet, golem, tıklayarak yokuşa çıkma (~20 sn).
# Yalnızca sayılar için başına --headless ekle: görüntü almaz, pencere istemez, birkaçı aynı anda çalışabilir.
# --fixed-fps 60 şart: sıçrama kare süresine bağlı, yalnızca aynı sürede karşılaştırılabilir.

extends SceneTree

const SHOTS := {"Düz koşu": 5.0, "Keskin dönüş": 2.9, "Yokuş yukarı": 2.6, "Merdiven aşağı": 3.4, "Merdiven yukarı": 1.4, "Yokuş aşağı": 3.6,
	"Mızrak": 0.55, "Kılıç": 0.5, "Büyüler": 0.7, "Slalom": 3.0} # bölümün başından bu kadar sonra (sn)

# Kip → [bölümler, başlangıç yeri]
const MODES := {
	"duz": [["Düz koşu", "Keskin dönüş", "Slalom"], Vector2(-20, 12)],
	"egim": [["Yokuş yukarı", "Merdiven aşağı", "Merdiven yukarı", "Yokuş aşağı"], Vector2(18.5, -11.5)],
	"dovus": [["Mızrak", "Kılıç", "Büyüler"], Vector2(-2, 2)],
}

var out_dir := ""
var scene: Node3D
var part := ""
var since := 0.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0]
	GameCamera.third_person = not "izo" in args
	scene = (load("res://planet/planet_course.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	for i in 40:
		await process_frame
	if scene.meter == null:
		push_error("Parkur kurulamadı")
		quit(1)
		return
	if "yan" in args:
		scene.set_view(1)
	if "tuslar" in args:
		await keys()
		quit()
		return
	var mode: Array = MODES[args[1]]
	var parts: Array = mode[0]
	var meter: MotionMeter = scene.meter
	print("Bölüm               süre   kayma     basan ayak (en alçak / orta)   en büyük sıçrama")
	scene.part_started.connect(func(title: String) -> void:
		part = title
		since = 0.0
		meter.reset())
	scene.part_ended.connect(func(title: String) -> void:
		print("%-18s %5.1f sn  %.2f m/sn  %+5.1f / %+5.1f cm            %4.1f cm  %s, %s" % [title, since, meter.slide(),
			meter.gap_low * 100, meter.gap() * 100, meter.pop * 100, meter.pop_joint, meter.pop_clip])
		part = "")
	scene.run(parts, mode[1])
	var taken := {}
	var spent := 0.0
	while scene.running and spent < 200.0:
		await process_frame
		var delta: float = scene.get_process_delta_time()
		since += delta
		spent += delta
		if SHOTS.has(part) and not taken.has(part) and since >= SHOTS[part]:
			taken[part] = true
			await shot("%d-%s" % [taken.size(), part.to_lower().replace(" ", "-")])
	var hits := []
	for dummy: PlanetDummy in scene.dummies:
		hits.append(dummy.hits)
	print("Bitti: %s (%.0f sn); kuklaların aldığı vuruş: %s; fotoğraf: %d / %d" % [
		"evet" if not scene.running else "HAYIR, süre doldu", spent, hits, taken.size(), parts.size()])
	quit()


func keys() -> void:
	var player: PlanetPlayer = scene.player
	await shot("tus-0-baslangic")
	# Ağır çekim: karakter her karede eşit ilerlemeli (takılmamalı) ve yavaşlamalı
	await tap(KEY_T)
	await tap(KEY_T)
	player.go_to(scene.ground.way(Vector2(0, 12)))
	for i in 40:
		await process_frame
	var last := player.global_position
	var steps: Array[float] = []
	for i in 40:
		await process_frame
		steps.append(player.global_position.distance_to(last) * 1000.0)
		last = player.global_position
	print("Ağır çekim x%.2f: karede %.1f - %.1f mm (normalde 50)" % [Engine.time_scale, steps.min(), steps.max()])
	await tap(KEY_C)
	await wait(0.4)
	await shot("tus-1-yandan-agir")
	await tap(KEY_C)
	await wait(0.4)
	await shot("tus-2-onden")
	await tap(KEY_C)
	await tap(KEY_T)
	await tap(KEY_T)
	print("Hız yeniden x%.2f, fizik %d Hz, kamera %s" % [Engine.time_scale, Engine.physics_ticks_per_second, scene.camera.current])
	await tap(KEY_R)
	print("Başa dönüş: %.2f m uzakta" % (player.direction.distance_to(scene.ground.way(scene.START)) * scene.planet.radius))
	# 1 ve 2: iskelet ve golem; ceset yenilenir
	player.place(scene.ground.way(Vector2(-9, 5)))
	await tap(KEY_1)
	await wait(4.0)
	await tap(KEY_2)
	await wait(4.0)
	print("İskelet %d, golem %s, yeni ceset %d" % [scene.minions.size(), is_instance_valid(scene.golem), get_nodes_in_group("ceset").size()])
	await shot("tus-3-iskelet-golem")
	# Tıklayarak sahanlığa: yol yokuştan ya da merdivenden dolanmalı
	var goal: Vector3 = scene.ground.way(Vector2(4, -12))
	player.go_to(goal)
	print("Yol araması %.0f ms, %d köşe" % [player.pather.last_ms, player.path.size()])
	await wait(16.0)
	print("Sahanlıkta: %.1f m uzakta, yükseklik %.1f m; golem %.1f m yanında" % [player.direction.distance_to(goal) * scene.planet.radius,
		scene.ground.lift(scene.ground.flat(player.direction)), scene.golem.global_position.distance_to(player.global_position)])
	await shot("tus-4-sahanlik")
	# K başlatır, gerçek tık bırakır
	await tap(KEY_K)
	await wait(1.5)
	var ran: bool = scene.running
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(640, 420)
	Input.parse_input_event(click)
	await wait(0.2)
	print("K: koştu %s, tık bıraktırdı %s" % [ran, not scene.running])


func tap(key: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
		await process_frame


func wait(seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		await process_frame
		left -= scene.get_process_delta_time()


func shot(title: String) -> void:
	if DisplayServer.get_name() == "headless": # penceresiz: yalnızca sayılar
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir + "/" + title + ".png")
