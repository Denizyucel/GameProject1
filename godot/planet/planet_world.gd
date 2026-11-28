# Gezegende yürüme sahnesinin betiği (projenin başlangıç sahnesi): oyuncuyu bir kasabanın meydanında doğurur (SPAWN_TOWN,
# planet_regions.json'dan), kamerayı ve güneşi ona göre ayarlar. Doğuşun çevresine düşmanlar koyar (ENEMY_RING);
# mührü kırılanın yerinde altın kırılma efekti (effects/seal_break.tscn) oynar.
# Güneş gezegene sabit değil: hep oyuncunun yerel gökyüzünde öğleden sonra açısında durur (gezegenin karanlık
# yüzüne yürüyünce gece olmasın; gün/gece döngüsü sonra).

extends Node3D

@onready var planet: Planet = $Arazi
@onready var player: PlanetPlayer = $Oyuncu
@onready var camera: PlanetCamera = $Kamera
@onready var sun: DirectionalLight3D = $Gunes
@onready var decor: PlanetDecor = $Dekor
@onready var objects: PlanetObjects = $Yapilar
@onready var hud: CanvasLayer = $HUD

const REGIONS_PATH := "res://planet/planet_regions.json"
const SPAWN_TOWN := "Ashford" # doğulan kasaba (editördeki adıyla); bulunamazsa rastgele bir çimen (find_spawn)
# HUD'un eski oyuna bağlı parçaları (main.gd'nin cesetleri / golemi, düşmanlar, düz navmesh haritası, eski kamera):
# gezegende henüz karşılıkları yok, gizlenip durdurulur. İlgili özellik gezegene gelince açılacak.
const HUD_LATER := ["Beceriler", "Harita", "KameraSecimi"]
const SPAWN_SEARCH := 30.0 # meydanın ortası (çeşme) doluysa bu kadar çevresinde boş yer aranır (m)
const ENEMY_SCENE := preload("res://planet/planet_enemy.tscn")
const SEAL_BREAK := preload("res://effects/seal_break.tscn")
# Şimdilik (hikâye yerlerine taşınana kadar): doğuşun çevresinde, eşit aralıklı yönlerde bu uzaklıklarda (m) birer düşman
const ENEMY_RING := [26.0, 34.0, 42.0, 30.0, 38.0]


func _ready() -> void:
	for part: String in HUD_LATER:
		var node := hud.get_node(part) as CanvasItem
		node.visible = false
		node.process_mode = Node.PROCESS_MODE_DISABLED
	player.planet = planet
	planet.focus = player
	player.place(town_center())
	decor.focus = player
	player.decor = decor
	objects.focus = player
	player.objects = objects
	# Yapılar ve ağaçlar odağın çevresinde kurulur: önce kur, sonra meydanda boş yer ara (çeşmenin içinde doğmasın)
	decor.build_now()
	objects.build_now()
	player.place(free_spot(player.direction))
	place_enemies()
	camera.snap()
	planet.refine_now()


## SPAWN_TOWN'ın merkezi (meydan); yoksa eskisi gibi rastgele düz bir çimen
func town_center() -> Vector3:
	var regions: Variant = JSON.parse_string(FileAccess.get_file_as_string(REGIONS_PATH))
	if regions is Array:
		for region: Dictionary in regions:
			if region.get("n") == SPAWN_TOWN:
				var d: Array = region["d"]
				return Vector3(d[0], d[1], d[2]).normalized()
	push_warning("Doğuş kasabası bulunamadı: " + SPAWN_TOWN)
	return planet.find_spawn()


## Doğuşun çevresine ENEMY_RING düşmanları (her biri kendi yönünde en yakın boş yere)
func place_enemies() -> void:
	var here := player.direction
	var east := PlanetMove.tangent(here, Vector3.UP)
	var north := here.cross(east)
	for i in ENEMY_RING.size():
		var angle := TAU * i / ENEMY_RING.size() + 0.4
		var at := (here * planet.radius + (east * cos(angle) + north * sin(angle)) * float(ENEMY_RING[i])).normalized()
		var enemy: PlanetEnemy = ENEMY_SCENE.instantiate()
		enemy.planet = planet
		enemy.objects = objects
		enemy.decor = decor
		enemy.place(free_spot(at))
		$Dusmanlar.add_child(enemy)
		enemy.seal_broken.connect(on_seal_broken)


## Mührü kırıldı: yerinde altın kırılma (ruh yükselmez; adı olan düşmanlarda soul_rises), ekran sarsılır
func on_seal_broken(enemy: Node3D) -> void:
	var effect := SEAL_BREAK.instantiate()
	effect.release = false
	effect.with_soul = enemy.soul_rises
	PlanetMove.add_effect(self, effect, enemy.global_position, enemy.global_position.normalized())
	PlanetCamera.shake(0.6)


## near'a en yakın, yapı / gövde / deniz olmayan yer (halka halka genişleyerek)
func free_spot(near: Vector3) -> Vector3:
	var east := Vector3.UP.cross(near).normalized()
	var north := near.cross(east)
	var r := 0.0
	while r <= SPAWN_SEARCH:
		for a in 16:
			var angle := a / 16.0 * TAU
			var d := (near * planet.radius + (east * cos(angle) + north * sin(angle)) * r).normalized()
			if planet.height_at(d) > PlanetPlayer.SEA_LEVEL and not objects.blocked(d) and not decor.blocked(d):
				return d
		r += 1.0
	return near


func _process(_delta: float) -> void:
	var up := player.global_position.normalized()
	var north := camera.north
	var east := north.cross(up)
	# Işığın geldiği yön: yukarıdan ~50°, kameranın sağ arkasından (gölgeler karakterin önüne düşsün)
	var from := (up * 1.2 + east * 0.8 - north * 0.4).normalized()
	sun.look_at_from_position(player.global_position + from * 50, player.global_position, north)
