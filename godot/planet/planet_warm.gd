# Isınma: ekran kartı bir görünüşü (gölgelendirici + şekil türü) ilk kez çizerken onu derler ve oyun o sırada durur. Oyunu ilk kez açan birinde
# altın at ~6 sn, kulenin yükselişi ~5 sn donduruyordu (macOS derleneni sakladığı için sonraki açılışlarda görünmez).
# planet/isinma.scn hikâyede görünen her görünüşün tek üçgenlik bir örneğini tutar. Oyun başlayınca bunlar kameranın arkasında, birkaç karede bir
# tane sahneye eklenir: ekran kartı onları oyun sürerken arka planda derler, oyun durmaz (~9 sn, hikâyenin sırasıyla). Menüden gelince bu iş
# "Yükleniyor" ekranında bitmiş olur (planet_prepare.gd); burada yalnızca hareketler hesaplanır.
# Yeni bir düşman, efekt ya da gölgelendirici eklenince katalogu yenile: tools/looks.sh. Donma var mı: tools/cold.sh. planet_world.gd kurar.

class_name PlanetWarm
extends Node3D

const CATALOGUE := "res://planet/isinma.scn"
const EVERY := 3 # kaç karede bir görünüş
const BEHIND := 6.0 # kameranın bu kadar arkasında (m)
const SMALL := 0.002 # boy çarpanı

static var kept: Array[Resource] = [] # malzemeler silinirse derlenenler de silinir; menüye dönüp yeniden başlayınca da hazır
static var done := 0 # hazırlanan görünüş sayısı: yarıda menüye dönülürse sonraki oyun kaldığı yerden sürdürür
static var finished := false

var world: Node3D # planet_world.gd
var book: Node # katalog; sahnede değil, görünüşler ondan tek tek alınır
var looks: Array[Node] = []
var frame := 0


func _ready() -> void:
	process_priority = 1000 # kamera yerini aldıktan sonra
	prepare_motions()
	if not finished and ResourceLoader.exists(CATALOGUE):
		open_book()
	else:
		queue_free()


## Hareketler her türün ilki kurulurken hesaplanır (30-70 ms): yolda takılmasın
func prepare_motions() -> void:
	var first := [world.ENEMY_SCENE, world.MINION]
	if world.start_act == 1:
		first.append(PlanetStory.LORELAI)
	for scene: PackedScene in first:
		var one: Node3D = scene.instantiate()
		one.planet = world.planet
		one.direction = world.player.direction
		if one is PlanetEnemy:
			one.custom_style = PlanetStory.MOTHER_QUEST.DAUGHTER_STYLE # torbadan tarz çekmesin
		add_child(one)
		one.free()


func open_book() -> void:
	book = (load(CATALOGUE) as PackedScene).instantiate()
	looks = book.get_children().slice(done)
	for one: Node in book.find_children("*"):
		one.owner = null


func add_next() -> void:
	if looks.is_empty():
		finished = true
		queue_free()
		return
	var look: Node3D = looks.pop_front()
	book.remove_child(look)
	keep(look)
	look.scale = Vector3.ONE * SMALL
	add_child(look)
	done += 1


func _exit_tree() -> void:
	if book:
		book.free()


static func keep(look: Node3D) -> void:
	for shape: GeometryInstance3D in [look] + look.get_children() if look is GeometryInstance3D else look.get_children():
		if shape is GPUParticles3D:
			kept.append_array([shape.process_material, shape.draw_pass_1])
		else:
			kept.append(shape.material_override)


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		global_transform = Transform3D(camera.global_basis.orthonormalized(), camera.global_position + camera.global_basis.z.normalized() * BEHIND)
	if frame % EVERY == 0:
		add_next()
	frame += 1
