# Gezegende yürüme sahnesinin betiği: oyuncuyu düz bir kara noktasına koyar, kamerayı ve güneşi ona göre ayarlar.
# Güneş gezegene sabit değil: hep oyuncunun yerel gökyüzünde öğleden sonra açısında durur (gezegenin karanlık
# yüzüne yürüyünce gece olmasın; gün/gece döngüsü sonra).

extends Node3D

@onready var planet: Planet = $Arazi
@onready var player: PlanetPlayer = $Oyuncu
@onready var camera: PlanetCamera = $Kamera
@onready var sun: DirectionalLight3D = $Gunes
@onready var decor: PlanetDecor = $Dekor
@onready var objects: PlanetObjects = $Yapilar


func _ready() -> void:
	player.planet = planet
	planet.focus = player
	player.place(planet.find_spawn())
	camera.snap()
	planet.refine_now()
	decor.focus = player
	player.decor = decor
	decor.build_now()
	objects.focus = player
	player.objects = objects
	objects.build_now()


func _process(_delta: float) -> void:
	var up := player.global_position.normalized()
	var north := camera.north
	var east := north.cross(up)
	# Işığın geldiği yön: yukarıdan ~50°, kameranın sağ arkasından (gölgeler karakterin önüne düşsün)
	var from := (up * 1.2 + east * 0.8 - north * 0.4).normalized()
	sun.look_at_from_position(player.global_position + from * 50, player.global_position, north)
