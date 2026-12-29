# Oyuna girmeden önceki hazırlık (menu/main_menu.gd prepare() çağırır). Ekran kartı her görünüşü ilk kez çizerken derler; oyunu ilk kez açan
# birinde bu, dünya kurulurken ekranı iki dakika donduruyordu. Burada aynı iş "Yükleniyor" ekranının arkasında, ilerleme çubuğuyla yapılır:
# katalogdaki görünüşler (planet/isinma.scn; planet_warm.gd) kameranın arkasına grup grup konur, Godot her grubu o karede bütün çekirdeklerle derler.
# macOS derleneni saklar: sonraki açılışlarda hepsi bir saniye kadar sürer. Beklemeyi kısaltan öteki iki ayar pakette: CLAUDE.md MAC UYGULAMASI.

class_name PlanetPrepare
extends Node3D

signal progress(part: float) # 0..1

const GROUP := 6 # bir karede derlenen görünüş: büyürse toplam kısalır ama çubuk daha seyrek ilerler
const SMALL := 0.002
const BEHIND := 6.0 # kameranın bu kadar arkasında (m): derlenir ama çizilmez
const LONG := 5000 # ms; bundan uzun sürdüyse ilk açılıştır

static var first_launch := false


## Menü açılınca: katalog arka planda okunmaya başlar (~2 sn), oyuna basınca beklenmesin
static func begin() -> void:
	if not PlanetWarm.finished:
		ResourceLoader.load_threaded_request(PlanetWarm.CATALOGUE)


func run() -> void:
	var start := Time.get_ticks_msec()
	first_launch = true
	add_child(PlanetResolution.new()) # görüntü oyundaki ayarla çizilsin
	var camera := Camera3D.new()
	add_child(camera)
	camera.make_current()
	var sky := WorldEnvironment.new()
	sky.environment = load("res://planet/planet_env.tres")
	add_child(sky)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	add_child(sun)
	while ResourceLoader.load_threaded_get_status(PlanetWarm.CATALOGUE) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	var book: Node = (ResourceLoader.load_threaded_get(PlanetWarm.CATALOGUE) as PackedScene).instantiate()
	for one: Node in book.find_children("*"):
		one.owner = null
	var looks := book.get_children().slice(PlanetWarm.done)
	for i in looks.size():
		var look: Node3D = looks[i]
		book.remove_child(look)
		PlanetWarm.keep(look)
		look.scale = Vector3.ONE * SMALL
		look.position = Vector3(0, 0, BEHIND)
		add_child(look)
		PlanetWarm.done += 1
		if i % GROUP == GROUP - 1:
			await get_tree().process_frame # grup çizilip derlensin
			progress.emit(float(i + 1) / looks.size())
	book.free()
	# Godot'nun arka plana bıraktığı derlemeler de bitsin: aynı kuyruğa konan boş işe sıra gelince öndekiler bitmiştir
	await get_tree().process_frame
	var last := WorkerThreadPool.add_task(func() -> void: pass)
	while not WorkerThreadPool.is_task_completed(last):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(last)
	PlanetWarm.finished = true
	first_launch = Time.get_ticks_msec() - start > LONG
	queue_free()


## Oyundan çıkış (düğmeler ve pencerenin kapatılması). Arka planda derleme sürerken Godot kapanamıyor, takılıp kalıyor: ilk açılışta oyunu
## doğrudan bitir, sonrakilerde 3 sn içinde kapanamazsa macOS bitirsin. Kayıt bundan önce yazılmış olmalı
static func quit(tree: SceneTree) -> void:
	if OS.has_feature("template"): # editörde ve denemelerde gerek yok
		if first_launch:
			OS.kill(OS.get_process_id())
		elif OS.get_name() == "macOS":
			OS.create_process("/bin/sh", ["-c", "sleep 3; kill -9 %d 2>/dev/null" % OS.get_process_id()])
	tree.quit()
