# Dönerek çıkan merdivenin zemini (Act IV, tırmanış; planet_climb.gd). Gezegende her şey "bu yönde zemin ne kadar yüksek"
# sorusuyla ayakta durur (Planet.height_at); üst üste binen katlarda bunun tek bir cevabı yoktur. Burada cevap, oyuncunun o an
# olduğu tura en yakın kattır: oyuncu yürüdükçe açısı (along) turları da sayarak ilerler, zemin de onunla birlikte.
# Planet.spiral doluyken bu yarıçapın içindeki bütün zemin soruları (yürüme, yol bulma, tıklama, kamera) buraya gelir.
# Merdivenin dışı (boşluk, duvar) -1 döner: deniz gibi yürünmez.

class_name PlanetSpiral
extends RefCounted

const REACH := 20.0 # m
const OUTSIDE := -1.0
const TREADS := 12 # bir dilimdeki basamak (tools/planet/climb.mjs STAIRS)
const CAMERA_WALL := 0.35 # TPS kamerası duvara bundan çok yaklaşmaz (m)

var at: Vector3 # ortası (yön)
var x: Vector3
var z: Vector3 # giriş yanı (açı 0)
var base := 0.0 # merkezden dibine uzaklık (m)
var step := 0.0 # dilim (radyan)
var rise := 0.0
var every := 6
var count := 30
var walk := Vector2.ZERO # yürünen iç ve dış yarıçap
var wall := 0.0
var along := 0.0 # oyuncunun açısı, turlarıyla birlikte (radyan)
var near := 1.0


func _init(frame: Transform3D, data: Dictionary) -> void:
	at = frame.basis.y
	x = frame.basis.x
	z = frame.basis.z
	base = frame.origin.length()
	step = deg_to_rad(data["step"])
	rise = data["rise"]
	every = data["every"]
	count = data["count"]
	walk = Vector2(data["walk"][0], data["walk"][1])
	wall = data["wall"]
	near = cos(REACH / base)


func covers(direction: Vector3) -> bool:
	return direction.dot(at) > near


## Yön → (yarıçap, açı): açı along'a en yakın turda
func polar(direction: Vector3) -> Vector2:
	var k := (base + level(along)) / direction.dot(at)
	var px := direction.dot(x) * k
	var pz := direction.dot(z) * k
	var angle := atan2(px, pz)
	return Vector2(sqrt(px * px + pz * pz), angle + TAU * roundf((along - angle) / TAU))


## Açının dilim cinsinden yeri: 0..count + 1, tam sayılar dilim sınırı
func slice(angle: float) -> float:
	return angle / step + 0.5


## Bu açıda merdivenin dibinden yüksekliği (m)
func level(angle: float) -> float:
	var s := clampf(slice(angle), 0.0, count + 0.999)
	var k := int(s)
	var flat := k / every + 1 # bundan önceki sahanlıklar
	if k % every == 0:
		return (k - flat + 1) * rise
	return (k - flat + s - k) * rise


## Dilimin alt ucunun yüksekliği
func slice_level(k: int) -> float:
	return level((k - 0.4999) * step)


func height(direction: Vector3) -> float:
	var p := polar(direction)
	var s := slice(p.y)
	if p.x < walk.x or p.x > walk.y or s < 0.02 or s > count + 0.98:
		return OUTSIDE
	return (base + level(p.y)) / direction.dot(at) - Planet.active.radius


## Görünen basamak (Planet.tread): eğim basamakların ortasından geçer
func tread(direction: Vector3) -> Vector2:
	var s := slice(polar(direction).y)
	if s < 1.0 or s > count + 1.0 or int(s) % every == 0:
		return Vector2.ZERO
	return Vector2(0.5 - fposmod(s * TREADS, 1.0), 0.5) * rise / TREADS


## Kamera duvarın dışına çıkmasın
func beyond_wall(direction: Vector3) -> bool:
	return covers(direction) and polar(direction).x > wall - CAMERA_WALL


## (yarıçap, açı) → yön
func spot(radius: float, angle: float) -> Vector3:
	return point(radius, angle, level(angle)).normalized()


## (yarıçap, açı, yükseklik) → dünya noktası
func point(radius: float, angle: float, high: float) -> Vector3:
	return at * (base + high) + (x * sin(angle) + z * cos(angle)) * radius


func follow(direction: Vector3) -> void:
	if covers(direction):
		along = polar(direction).y
