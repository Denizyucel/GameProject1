# Gezegen kamerası: izometrik açı karakterin yerel çevresine göre. Gezegende "kuzey" yok; kamera kendi ileri yönünü
# (north, yüzeye teğet) taşır: karakter yürüdükçe bu yön yeni yerin yüzeyine yeniden yatırılır, böylece ekran
# kendiliğinden dönmez. Kamera = odak + (sağ + yukarı + geri) x OFFSET: üç eksende eşit = düz haritadaki izometrik açı.
# Tekerlek/pinch yakınlaştırır, Q / E kamerayı karakterin çevresinde 45° döndürür (yumuşak).
# PlanetCamera.shake(miktar 0..1): darbe sarsıntısı (eski GameCamera.shake ile aynı: birikir, saniyede 2 söner, ekran düzleminde).

class_name PlanetCamera
extends Camera3D

@export var target: Node3D
const OFFSET := 60.0 # her eksende (m); ortografikte uzaklık görüntüyü değiştirmez, yalnızca tepelerin kesilmemesi için uzak
const FOLLOW := 5.0
const VIEW_HEIGHT := 18.0
const MIN_ZOOM := 0.6
const MAX_ZOOM := 3.0
const ZOOM_STEP := 1.15
const ZOOM_SMOOTH := 12.0
const TURN_SMOOTH := 8.0
const SHAKE_REACH := 1.0 # sarsıntı 1 iken en fazla kayma (m, yakınlık 1'de)
const SHAKE_FADE := 2.0 # saniyede sönen sarsıntı

static var active: PlanetCamera

var focus := Vector3.ZERO
var north := Vector3.FORWARD # ekranın "yukarı-sol" köşegenine denk gelen yüzey yönü (teğet)
var turn := 0.0 # Q / E ile istenen dönüş (radyan), north'a yavaşça aktarılır
var zoom := 1.0
var zoom_target := 1.0
var trauma := 0.0 # şu anki sarsıntı (0..1)


static func shake(amount: float) -> void:
	if active:
		active.trauma = minf(active.trauma + amount, 1.0)


func _enter_tree() -> void:
	active = self


func _exit_tree() -> void:
	if active == self:
		active = null


func _ready() -> void:
	projection = PROJECTION_ORTHOGONAL
	far = 4000.0
	snap()


## Odağı beklemeden hedefe al (doğuş, ışınlanma)
func snap() -> void:
	if target:
		focus = target.global_position
	update_camera()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		if key.physical_keycode == KEY_Q:
			turn += PI / 4
		elif key.physical_keycode == KEY_E:
			turn -= PI / 4
	var wheel := event as InputEventMouseButton
	if wheel and wheel.pressed:
		if wheel.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_target = clampf(zoom_target * ZOOM_STEP, MIN_ZOOM, MAX_ZOOM)
		elif wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_target = clampf(zoom_target / ZOOM_STEP, MIN_ZOOM, MAX_ZOOM)
	var pinch := event as InputEventMagnifyGesture
	if pinch:
		zoom_target = clampf(zoom_target * pinch.factor, MIN_ZOOM, MAX_ZOOM)


func _process(delta: float) -> void:
	if target:
		focus = focus.lerp(target.global_position, 1.0 - exp(-FOLLOW * delta))
	zoom = lerpf(zoom, zoom_target, 1.0 - exp(-ZOOM_SMOOTH * delta))
	trauma = maxf(trauma - SHAKE_FADE * delta, 0.0)
	var step := turn * (1.0 - exp(-TURN_SMOOTH * delta))
	turn -= step
	var up := focus.normalized()
	north = north.rotated(up, step) if up.cross(north).length() > 1e-4 else north
	update_camera()


func update_camera() -> void:
	var up := focus.normalized()
	if up == Vector3.ZERO:
		return
	var n := north - up * north.dot(up)
	if n.length() < 1e-4:
		n = Vector3.RIGHT - up * Vector3.RIGHT.dot(up)
	north = n.normalized()
	var right := north.cross(up) # kuzeye bakınca sağ
	# Düz haritada kamera (+x, +y, +z) köşesindeydi ve -z'ye "ileri" diyorduk: ileri = north, geri = -north
	global_position = focus + (right + up - north) * OFFSET
	look_at(focus, up)
	size = VIEW_HEIGHT / zoom
	if trauma > 0:
		var reach := SHAKE_REACH * trauma * trauma / zoom
		global_position += (global_basis.x * randf_range(-1, 1) + global_basis.y * randf_range(-1, 1)) * reach
