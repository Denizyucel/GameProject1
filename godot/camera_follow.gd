# Oyun kamerası, iki kip (HUD'da sağ üstteki düğme ya da V tuşu değiştirir: GameCamera.toggle):
#   - İzometrik (varsayılan): ortografik, yukarıdan; hedefi (karakteri) yumuşakça takip eder, hiç dönmez.
#   - TPS (üçüncü şahıs): perspektif, karakterin arkasından ve biraz yukarıdan bakar. Karakter tıklamayla yürürken
#     ya da kovalarken kamera yavaşça onun arkasına döner; WASD ile yürürken dönmez (W hep ekranın ilerisi kalsın).
#     Q / E kamerayı karakterin çevresinde elle döndürür.
# İki kipte de tekerlek/pinch yakınlaştırır (TPS'te karaktere yaklaşır).
# Ekran sarsıntısı: GameCamera.shake(miktar) her yerden çağrılır (vuruş, hasar, mühür kırılması). Miktarlar
# "sarsıntı"da (0..1) birikir, hızla söner; kamera ekran düzleminde (sağ/yukarı) rastgele kayar. Kayma
# sarsıntının karesiyle orantılı: küçük darbeler hafif, üst üste gelenler belirgin olur.

class_name GameCamera
extends Camera3D

static var active: GameCamera # sahnedeki oyun kamerası (ara sahnede yok: shake hiçbir şey yapmaz)
## Seçili kip: true = TPS. static: sahne yeniden yüklenince (açılıştan oyuna geçiş) seçim kaybolmasın
static var third_person := false

@export var target: Node3D
const OFFSET := Vector3(20, 20, 20) # hedefe göre konumu; üç eksende eşit = izometrik açı
const FOLLOW := 5.0 # takip sıkılığı (büyüdükçe daha hızlı yetişir)
const VIEW_HEIGHT := 18.0 # yakınlaşma 1 iken ekranda görünen yükseklik (metre)
const MIN_ZOOM := 0.6
const MAX_ZOOM := 3.0
const ZOOM_STEP := 1.15 # tekerleğin her tıkında yakınlaşma oranı
const ZOOM_SMOOTH := 12.0
const SHAKE_REACH := 1.0 # sarsıntı 1 iken en fazla kayma (metre, yakınlaşma 1'de; ekranda ~40 piksel). Kılıç ~5, mühür ~14 piksel
const SHAKE_FADE := 2.0 # sarsıntının saniyede sönen miktarı (kılıç ~0.17 sn, mühür ~0.3 sn sürer)
const TOGGLE_KEY := KEY_V

# TPS
const TPS_FOV := 60.0 # dikey görüş açısı (derece)
const TPS_DISTANCE := 5.5 # yakınlaşma 1 iken karaktere uzaklık (metre); en uzak ~9 m, en yakın ~2 m
const TPS_PITCH := 0.35 # aşağı bakış açısı (radyan, ~20°)
const TPS_LOOK_HEIGHT := 1.5 # karakterin neresine bakar (göğüs, metre)
const TPS_FOLLOW_TURN := 2.5 # karakterin arkasına dönme sıkılığı
const TPS_KEY_TURN := 2.2 # Q / E ile dönme hızı (radyan / saniye)
const TPS_SHAKE := 0.2 # izometriğe göre sarsıntı oranı (kamera çok yakın: aynı metre ekranda çok daha büyük)

var focus := Vector3.ZERO
var zoom := 1.0
var zoom_target := 1.0
var trauma := 0.0 # şu anki sarsıntı (0 = yok, 1 = en güçlü)
var yaw := 0.0 # TPS'te kameranın yatayda baktığı yön (karakterin rotation.y'si gibi: 0 = +z)
var iso_basis: Basis # izometrik bakış (sahnedeki dönüş); TPS'ten dönünce geri konur


## Ekranı sars: amount 0..1 (kılıç darbesi ~0.35, hasar almak ~0.5, mühür kırılması ~0.6)
static func shake(amount: float) -> void:
	if active:
		active.trauma = minf(active.trauma + amount, 1.0)


## İzometrik ↔ TPS
static func toggle() -> void:
	third_person = not third_person
	if active:
		active.apply_mode()


func _enter_tree() -> void:
	active = self


func _exit_tree() -> void:
	if active == self:
		active = null


func _ready() -> void:
	iso_basis = global_transform.basis
	if target:
		focus = Terrain.on_ground(target.global_position)
	global_position = focus + OFFSET
	apply_mode()


func apply_mode() -> void:
	if third_person:
		projection = PROJECTION_PERSPECTIVE
		fov = TPS_FOV
		if target:
			yaw = target.rotation.y # karakterin arkasından başla
	else:
		projection = PROJECTION_ORTHOGONAL
		global_transform.basis = iso_basis


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.physical_keycode == TOGGLE_KEY:
		toggle()
	var wheel := event as InputEventMouseButton
	if wheel and wheel.pressed:
		if wheel.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_target = clampf(zoom_target * ZOOM_STEP, MIN_ZOOM, MAX_ZOOM)
		elif wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_target = clampf(zoom_target / ZOOM_STEP, MIN_ZOOM, MAX_ZOOM)
	var pinch := event as InputEventMagnifyGesture # trackpad'de iki parmakla yakınlaşma
	if pinch:
		zoom_target = clampf(zoom_target * pinch.factor, MIN_ZOOM, MAX_ZOOM)


func _process(delta: float) -> void:
	if target:
		# Hedefin konumu hep y = 0'da; engebeli zeminde göründüğü yükseklik eklenir (levels/terrain.gd)
		focus = focus.lerp(Terrain.on_ground(target.global_position), 1.0 - exp(-FOLLOW * delta))
	trauma = maxf(trauma - SHAKE_FADE * delta, 0.0)
	zoom = lerpf(zoom, zoom_target, 1.0 - exp(-ZOOM_SMOOTH * delta))
	if third_person:
		update_third_person(delta)
	else:
		var reach := SHAKE_REACH * trauma * trauma / zoom # yakınlaşınca metre küçülür: ekrandaki kayma aynı kalır
		global_position = focus + OFFSET + shake_offset(reach)
		size = VIEW_HEIGHT / zoom


func update_third_person(delta: float) -> void:
	var turn := 0.0
	if Input.is_physical_key_pressed(KEY_Q):
		turn += 1.0
	if Input.is_physical_key_pressed(KEY_E):
		turn -= 1.0
	if turn != 0.0:
		yaw += turn * TPS_KEY_TURN * delta
	elif following_by_click():
		yaw = lerp_angle(yaw, target.rotation.y, 1.0 - exp(-TPS_FOLLOW_TURN * delta))
	var distance := TPS_DISTANCE / zoom
	var eye := focus + Vector3.UP * TPS_LOOK_HEIGHT
	var ahead := Vector3(sin(yaw), 0, cos(yaw))
	global_position = eye - ahead * cos(TPS_PITCH) * distance + Vector3.UP * sin(TPS_PITCH) * distance
	look_at(eye, Vector3.UP)
	global_position += shake_offset(SHAKE_REACH * TPS_SHAKE * trauma * trauma)


## Karakter tıklamayla (yol bularak) yürüyor mu: o zaman kamera arkasına geçer. WASD ile yürürken dönmez; dönseydi
## yön tuşları da kamerayla birlikte döner, A'ya basılı tutunca karakter daire çizerdi.
func following_by_click() -> bool:
	if target == null or not "walking" in target or not target.walking:
		return false
	return target.keyboard_direction() == Vector3.ZERO


func shake_offset(reach: float) -> Vector3:
	if reach <= 0.0:
		return Vector3.ZERO
	var axes := global_transform.basis
	return (axes.x * randf_range(-1, 1) + axes.y * randf_range(-1, 1)) * reach
