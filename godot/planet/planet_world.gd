# Gezegende yürüme sahnesinin betiği (projenin başlangıç sahnesi): oyuncuyu bir kasabanın meydanında doğurur (SPAWN_TOWN,
# planet_regions.json'dan), kamerayı ve güneşi ona göre ayarlar. Doğuşun çevresine düşmanlar koyar (ENEMY_RING);
# mührü kırılanın yerinde altın kırılma efekti (effects/seal_break.tscn) oynar; düşen düşmandan ceset kalır, 1 tuşu en
# yakın cesetten iskelet kaldırır (eski main.gd'nin kuralları). Beceri çubuğu (hud/skill_bar.gd) durumu buradan okur:
# player, nearest_corpse, has_golem, golem, golem_cooldown, GOLEM_COOLDOWN, GOLEM_MANA.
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
const HUD_LATER := ["Harita", "KameraSecimi"]
const SPAWN_SEARCH := 30.0 # meydanın ortası (çeşme) doluysa bu kadar çevresinde boş yer aranır (m)
const ENEMY_SCENE := preload("res://planet/planet_enemy.tscn")
const SEAL_BREAK := preload("res://effects/seal_break.tscn")
# Şimdilik (hikâye yerlerine taşınana kadar): doğuşun çevresinde, eşit aralıklı yönlerde bu uzaklıklarda (m) birer düşman
const ENEMY_RING := [26.0, 34.0, 42.0, 30.0, 38.0]
const CORPSE := preload("res://minions/corpse.tscn")
const MINION := preload("res://planet/planet_minion.tscn")
# İskelet kaldırma (eski main.gd ile aynı)
const RAISE_KEYS := [KEY_1, KEY_KP_1] # üst sıradaki 1 ve sayı tuş takımındaki 1 (fiziksel tuş)
const RAISE_RANGE := 8.0 # oyuncudan en fazla bu uzaklıktaki ceset kaldırılabilir (m)
const RAISE_MOMENT := 0.5 # iskelet büyünün bu anında (0..1) kalkar
const MAX_MINIONS := 5 # fazlasında rastgele biri serbest kalır
const GOLDEN_ANGLE := PI * (3.0 - sqrt(5.0)) # iskeletlerin efendisinin çevresindeki yerleri birbirinden uzak düşsün
# Golem gezegende henüz yok; beceri çubuğu bu adları okuduğu için duruyor (has_golem false: golem karesi gizli)
const GOLEM_COOLDOWN := 20.0
const GOLEM_MANA := 50.0

var minions: Array[Node3D] = []
var raised_count := 0
var cast_target: Node3D # bu büyüyle kalkacak ceset; kalkınca null
var has_golem := false
var golem: Node3D
var golem_cooldown := 0.0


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
		enemy.buried.connect(func(_flat: Vector3) -> void: on_buried(enemy))


## Mührü kırıldı: yerinde altın kırılma (ruh yükselmez; adı olan düşmanlarda soul_rises), ekran sarsılır
func on_seal_broken(enemy: Node3D) -> void:
	var effect := SEAL_BREAK.instantiate()
	effect.release = false
	effect.with_soul = enemy.soul_rises
	PlanetMove.add_effect(self, effect, enemy.global_position, enemy.global_position.normalized())
	PlanetCamera.shake(0.6)


## Düşmanın bedeni yere vardı: yerinde ceset (minions/corpse.tscn). Ceset kodu +Y'yi yukarı sayar (rastgele dönüş,
## gömülme): yere göre döndürülmüş bir taşıyıcının içine konur; ceset silinince taşıyıcı da silinir.
func on_buried(enemy: Node3D) -> void:
	var up: Vector3 = enemy.global_position.normalized()
	var holder := Node3D.new()
	holder.name = "Ceset"
	add_child(holder)
	holder.global_basis = PlanetMove.surface_basis(up, Vector3.FORWARD)
	holder.global_position = up * (planet.radius + maxf(planet.height_at(up), 0.0))
	var corpse := CORPSE.instantiate()
	holder.add_child(corpse)
	corpse.tree_exited.connect(holder.queue_free)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.physical_keycode in RAISE_KEYS:
		raise_dead()


## 1 tuşu: en yakın cesede büyü yapmaya başla (yarısında iskelet kalkar, _process izler)
func raise_dead() -> bool:
	if player.is_busy():
		return false
	var corpse := nearest_corpse()
	if corpse == null:
		return false
	if player.mana < player.RAISE_MANA:
		player.not_enough_mana.emit()
		return false
	if player.start_cast(corpse.global_position) < 0:
		return false
	player.spend_mana(player.RAISE_MANA)
	cast_target = corpse
	return true


func nearest_corpse() -> Node3D:
	var best: Node3D = null
	var best_distance := RAISE_RANGE
	for corpse in get_tree().get_nodes_in_group("ceset"):
		var distance: float = corpse.global_position.distance_to(player.global_position)
		if distance <= best_distance:
			best = corpse
			best_distance = distance
	return best


## Büyü sürerken ceset ilk yarıda giderek parlar; yarısında iskelet kalkar
func update_raise() -> void:
	if cast_target == null:
		return
	var progress: float = player.cast_progress()
	if progress < 0 or not is_instance_valid(cast_target):
		if is_instance_valid(cast_target):
			cast_target.set_glow(0.0) # büyü yarıda kaldı (oyuncu öldü)
		cast_target = null
		return
	cast_target.set_glow(progress / RAISE_MOMENT)
	if progress >= RAISE_MOMENT:
		raise_skeleton(cast_target)
		cast_target = null


func raise_skeleton(corpse: Node3D) -> void:
	if minions.size() >= MAX_MINIONS:
		release_minion(minions.pick_random())
	corpse.sink()
	var minion: PlanetMinion = MINION.instantiate()
	minion.planet = planet
	minion.objects = objects
	minion.decor = decor
	minion.leader = player
	minion.slot_angle = raised_count * GOLDEN_ANGLE
	raised_count += 1
	minion.place(corpse.global_position.normalized(), player.global_position) # efendisine dönük kalksın
	$Iskeletler.add_child(minion)
	minion.fell.connect(release_minion) # canı biterse ruhu serbest kalır
	minions.append(minion)
	hud.set_minions(minions.size())


## İskeleti serbest bırak: ruhu mavi ışıkla yükselir, kemikleri yok olur
func release_minion(minion: Node3D) -> void:
	var effect := SEAL_BREAK.instantiate()
	effect.release = true
	PlanetMove.add_effect(self, effect, minion.global_position, minion.global_position.normalized())
	minions.erase(minion)
	minion.queue_free()
	hud.set_minions(minions.size())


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
	update_raise()
	var up := player.global_position.normalized()
	var north := camera.north
	var east := north.cross(up)
	# Işığın geldiği yön: yukarıdan ~50°, kameranın sağ arkasından (gölgeler karakterin önüne düşsün)
	var from := (up * 1.2 + east * 0.8 - north * 0.4).normalized()
	sun.look_at_from_position(player.global_position + from * 50, player.global_position, north)
