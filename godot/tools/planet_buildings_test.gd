# Gezegenin yapı modellerini dener: doğuşun yanına her türden birer örnek dizer (yere oturtulmuş, yerel "yukarı"ya göre),
# birkaç açıdan ve uzaklıktan görüntü alır. Modeller: node tools/planet/build_buildings.mjs → planet/buildings/.
# Yerleşimler (nereye ne konacağı) henüz yok; bu yalnızca vitrin.
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_buildings_test.gd -- <klasör>

extends SceneTree

const DIR := "res://planet/buildings/"
# Vitrin sırası: büyükler arkada, küçükler önde
const ROWS := [
	["cathedral", "church", "manor", "lighthouse", "clock"],
	["row", "row", "lodge", "lodge", "chapel", "ruin"],
	["maus", "gate", "fountain", "well", "angel", "lamp", "bench", "crates", "grave", "grave"],
]
const ROW_GAP := [0.0, 30.0, 52.0] # m, vitrinin arkasından öne
const SPACING := [34.0, 20.0, 6.0]

var out_dir: String


func _initialize() -> void:
	out_dir = OS.get_cmdline_user_args()[0]
	var scene: Node3D = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.arena = true
	root.add_child(scene)
	await process_frame
	var player: PlanetPlayer = scene.get_node("Oyuncu")
	var camera: PlanetCamera = scene.get_node("Kamera")
	var planet: Planet = scene.get_node("Arazi")
	var decor: PlanetDecor = scene.get_node("Dekor")
	decor.queue_free() # vitrinde ağaçlar binaların içinden çıkmasın

	var up := player.direction
	var north := camera.north
	var east := north.cross(up).normalized()
	var center := up * planet.radius - north * 40.0 # vitrin oyuncunun ekranda üstünde (kuzeyinde değil: kamera güneyden bakar)
	var count := 0
	var t0 := Time.get_ticks_msec()
	for r in ROWS.size():
		var row: Array = ROWS[r]
		for k in row.size():
			var type: String = row[k]
			var variant := k % 2 if type in ["row", "lodge", "grave"] else 0
			var offset: float = (k - (row.size() - 1) / 2.0) * SPACING[r]
			var at: Vector3 = (center + north * (ROW_GAP[2] - ROW_GAP[r] - 26.0) + east * offset).normalized()
			if place(scene, planet, "%s%s_%d.glb" % [DIR, type, variant], at, north):
				count += 1
	print("Vitrin: %d yapı, %d ms" % [count, Time.get_ticks_msec() - t0])
	planet.refine_now()

	for i in 20:
		await process_frame
	set_zoom(camera, 1.0)
	await shot("1-yakin")
	set_zoom(camera, 0.3)
	for i in 5:
		await process_frame
	await shot("2-uzak")
	# Vitrinin ortasına bak
	player.place((up * planet.radius - north * 28.0).normalized())
	set_zoom(camera, 0.25)
	camera.snap()
	for i in 10:
		await process_frame
	await shot("3-vitrin")
	camera.turn += PI
	for i in 60:
		await process_frame
	await shot("4-vitrin-arkadan")
	quit()


## Modeli gezegende bir yöne koy: tabanı yerde, yukarısı yerel yukarı, önü (+z) güneye (kameraya doğru)
func place(scene: Node3D, planet: Planet, path: String, at: Vector3, north: Vector3) -> bool:
	var packed := load(path) as PackedScene
	if packed == null:
		print("Yüklenemedi: ", path)
		return false
	var model := packed.instantiate() as Node3D
	scene.add_child(model)
	var forward := (-north - at * (-north).dot(at)).normalized()
	model.global_basis = Basis(at.cross(forward), at, forward)
	model.global_position = planet.surface_point(at)
	return true


## Kamera yakınlığı (oyunda tekerlek 0.6'nın altına inmez; vitrin için daha uzak)
func set_zoom(camera: PlanetCamera, value: float) -> void:
	camera.zoom = value
	camera.zoom_target = value


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
