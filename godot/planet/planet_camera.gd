# Gezegen kamerası: izometrik açı karakterin yerel çevresine göre. Gezegende "kuzey" yok; kamera kendi ileri yönünü
# (north, yüzeye teğet) taşır: karakter yürüdükçe bu yön yeni yerin yüzeyine yeniden yatırılır, böylece ekran
# kendiliğinden dönmez. Kamera = odak + (sağ + yukarı + geri) x OFFSET: üç eksende eşit = düz haritadaki izometrik açı.
# Tekerlek/pinch yakınlaştırır, Q / E kamerayı karakterin çevresinde 45° döndürür (yumuşak).
# Sol tuşla sürüklemek iki kipte de kamerayı karakterin çevresinde döndürür (_input): fare DRAG_START pikselden çok kayınca
# "dragged" olur, o basış artık yürütme tıklaması sayılmaz (planet_player.gd buna bakar). Yerinde basılı tutmak yürütür.
# TPS kipi (eski GameCamera'daki gibi; seçim GameCamera.third_person'da durur: HUD'daki düğme ve V tuşu değiştirir):
# perspektif, 60° fov, karakterin göğsüne 5.5 m / zoom uzaktan ~20° yukarıdan bakar. Bakış yönü (ahead) yüzeye teğet bir
# vektör; tıklamayla yürürken/kovalarken yavaşça karakterin arkasına döner, WASD'de dönmez, Q / E basılı tutunca döner.
# Arkada yapı varsa kamera karaktere yaklaşır (free_distance), duvarın içine girmez.
# Yamaçta kamera ile karakter arasına toprak girmesin diye yükselir (ground_lift).
# At üstünde (update_ride): binince biraz yükselir ve uzaklaşır, dörtnalda görüş genişler ve önüne doğru kayar; TPS'te WASD ile de atın arkasında kalır.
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
const TOGGLE_KEY := KEY_V
const DRAG_START := 8.0 # sol tuş basılıyken fare bu kadar kayınca (piksel, 1280 genişliğe göre) sürükleme sayılır
const DRAG_TURN := TAU / 1280.0 # sürüklenen piksel başına dönüş (radyan): ekran boyu sürüklemek bir tam tur
# TPS
const TPS_FOV := 60.0
const TPS_DISTANCE := 5.5 # yakınlık 1 iken karaktere uzaklık (m)
const TPS_PITCH := 0.35 # aşağı bakış (radyan, ~20°)
const TPS_LOOK_HEIGHT := 1.5 # karakterin göğsü
const TPS_FOLLOW_TURN := 2.5 # karakterin arkasına dönme sıkılığı
const TPS_KEY_TURN := 2.2 # Q / E ile dönme hızı (radyan / sn)
const TPS_SHAKE := 0.2 # izometriğe göre sarsıntı oranı (kamera çok yakın)
const TPS_GROUND_CLEARANCE := 0.6
const TPS_MIN_DISTANCE := 0.2 # arkada duvar varken en fazla bu kadar yaklaşır (m); yaklaştıkça yükselir
const TPS_LOOK_UP := 1.9 # look_up 1 iken bakılan nokta bu kadar yukarıda (m)
const RIDE_WIDE := 0.24 # dörtnalda izometrik görüşün genişlemesi (oran)
const RIDE_LEAD := 0.45 # bakılan nokta atın bu kadar saniye önünde
const RIDE_SMOOTH := 1.8
const RIDE_BACK := 0.05 # TPS'te at üstünde uzaklaşma (oran)
const RIDE_HIGH := 0.85 # TPS'te bakılan noktanın yükselmesi (m)
const SAIL_BACK := 0.6 # kayıkta TPS'te uzaklaşma (oran): 5,6 m'lik kayığın bütünü görünsün
const SAIL_WIDE := 0.3 # kayıkta izometrik görüşün genişlemesi (oran): uzak denize de tıklanabilsin
const RIDE_FOV := 8.0 # dörtnalda TPS görüş açısının açılması (derece)
const TPS_BACK_OFF := 3.0 # duvar bitince geri açılma sıkılığı
# Dövüş: ağır darbede görüntü bir an içeri atılır (punch), bitirici vuruşta kamera yaklaşıp alçalır (planet_combat.gd closeness)
const PUNCH_FADE := 5.0
const PUNCH_ZOOM := 0.07 # izometrikte görüşün daralması (oran)
const PUNCH_FOV := 7.0 # TPS'te görüş açısının daralması (derece)
const KICK := 0.3 # darbenin tekmesi: görüntü kılıcın gittiği yöne bu kadar kayar, yay gibi geri gelir (m; TPS'te x TPS_KICK)
const TPS_KICK := 0.4
const KICK_ROLL := 0.022 # TPS'te yana yatması (radyan)
const KICK_SPRING := 24.0 # yayın sertliği (1/sn)
const CLOSE_SMOOTH := 5.0
const CLOSE_ZOOM := 0.3
const CLOSE_TPS := 0.38
const CLOSE_PITCH := 0.45 # aşağı bakışın azalması (oran)

static var active: PlanetCamera

var focus := Vector3.ZERO
var farther := 0.0 # izometrikte, her eksende (m): yüksek bir dağ kameraya kadar uzanınca kamera onun dışına çekilir (planet_window.gd step_back)
var north := Vector3.FORWARD # ekranın "yukarı-sol" köşegenine denk gelen yüzey yönü (teğet)
var turn := 0.0 # Q / E ile istenen dönüş (radyan), north'a yavaşça aktarılır
var zoom := 1.0
var zoom_target := 1.0
var trauma := 0.0 # şu anki sarsıntı (0..1)
var third_person := false # şu an uygulanan kip (GameCamera.third_person değişince değişir)
var punched := 0.0 # darbenin itişi (0..1)
var kicked := Vector2.ZERO # tekmenin şimdiki kayması (ekranda sağ, yukarı; 1 = KICK)
var kick_speed := Vector2.ZERO
var closing := 0.0 # bitirici vuruş yakınlığı (0..1, yumuşak)
var look_up := 0.0 # TPS'te başını kaldırır (0..1): Ebediyet Kulesi'nin boyu görünsün (planet_tower.gd verir)
var saddled := 0.0 # at üstünde mi (0..1, yumuşak)
var boated := 0.0 # kayıkta mı (0..1, yumuşak)
var rush := 0.0 # hızı (0..1: dörtnal)
var tps_reach := TPS_DISTANCE # karaktere şimdiki uzaklık (duvar varsa kısalır)
var ahead := Vector3.FORWARD # TPS'te bakış yönü (yüzeye teğet)
var pressing := false # sol tuş oyun alanında basıldı, henüz bırakılmadı
var press_at := Vector2.ZERO
var dragged := false # son basış sürüklemeye dönüştü (sonraki basışa kadar kalır)
var turned_by_hand := false # TPS: oyuncu yürürken kamerayı kendisi çevirdi; yeni bir hedefe kadar arkaya dönme


static func shake(amount: float) -> void:
	if active:
		active.trauma = minf(active.trauma + amount, 1.0)


## Ağır darbe: görüntü bir an içeri atılır
static func punch(amount: float) -> void:
	if active:
		active.punched = minf(maxf(active.punched, amount), 1.0)


## Darbe: görüntü way yönüne (dünya) itilir, yay gibi geri gelir. Sarsıntıdan farkı yönünün olması
static func kick(way: Vector3, amount: float) -> void:
	if active:
		active.kick_speed += Vector2(way.dot(active.global_basis.x), way.dot(active.global_basis.y)) * amount * KICK_SPRING * 2.7 # e: yayın en uzağı 1 olsun


func _enter_tree() -> void:
	active = self


func _exit_tree() -> void:
	if active == self:
		active = null


func _ready() -> void:
	far = 4000.0
	apply_mode()
	snap()


## GameCamera.third_person'a göre izdüşümü ayarla
func apply_mode() -> void:
	third_person = GameCamera.third_person
	if third_person:
		projection = PROJECTION_PERSPECTIVE
		fov = TPS_FOV
		near = 0.1
		if target and "facing" in target:
			ahead = target.facing # karakterin arkasından başla
	else:
		projection = PROJECTION_ORTHOGONAL
		near = 0.05
		# TPS'ten dönünce aynı yöne baksın: izometrikte ekranın ilerisi north'tan 45° sağda
		var up := focus.normalized()
		if up != Vector3.ZERO and ahead != Vector3.ZERO:
			north = PlanetMove.tangent(up, ahead).rotated(up, -PI / 4)


## Odağı beklemeden hedefe al (doğuş, ışınlanma)
func snap() -> void:
	if target:
		focus = target.global_position
	if third_person:
		update_third_person(0.0)
	else:
		update_camera()


## Sol tuşla sürükleme. _input, _unhandled_input'tan önce çalışır: oyuncu tıklamaya bakarken "dragged" hazırdır
func _input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and button.button_index == MOUSE_BUTTON_LEFT:
		dragged = false if button.pressed else dragged
		# Ctrl + tık mızrak, Shift + tık düşman yakındayken vuruş; arayüz düğmesinin üstünde başlayan basış da sayılmaz
		var strike: bool = button.shift_pressed and target and target.has_method("shift_strikes") and target.call("shift_strikes")
		pressing = button.pressed and not strike and not button.ctrl_pressed and get_viewport().gui_get_hovered_control() == null
		press_at = button.position
	var motion := event as InputEventMouseMotion
	if motion == null or not pressing or not current:
		return
	if not motion.button_mask & MOUSE_BUTTON_MASK_LEFT: # bırakıldığını göremedik (pencere odağı, duraklama)
		pressing = false
		return
	if not dragged:
		if motion.position.distance_to(press_at) < DRAG_START or (target and target.get("holding")):
			return # henüz tık sayılır ya da karakter farenin peşinden yürüyor
		dragged = true
	turn_by_hand(-motion.relative.x * DRAG_TURN)


## Kamerayı karakterin çevresinde hemen döndür (radyan; eksi: görüş sağa döner)
func turn_by_hand(angle: float) -> void:
	var up := focus.normalized()
	turn = 0.0 # süren kendiliğinden dönüş varsa bırak
	turned_by_hand = true
	if third_person:
		ahead = PlanetMove.tangent(up, ahead).rotated(up, angle)
	else:
		north = PlanetMove.tangent(up, north).rotated(up, angle)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		if key.physical_keycode == TOGGLE_KEY:
			GameCamera.toggle()
		elif third_person:
			pass # TPS'te Q / E basılı tutulur (_process)
		elif key.physical_keycode == KEY_Q:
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


## Aynısı, beklemeden (ekran kararmışken)
func face_now(way: Vector3) -> void:
	var up := focus.normalized()
	ahead = PlanetMove.tangent(up, way)
	north = ahead.rotated(up, -PI / 4)
	turn = 0.0
	snap()


## İzometrikte yavaşça dön: way (dünya yönü) ekranın yukarısına gelsin. Uzun caddeler yandan bakınca evlerin arkasında kalıyordu
func face_ahead(way: Vector3) -> void:
	var up := focus.normalized()
	turn = PlanetMove.tangent(up, north).signed_angle_to(PlanetMove.tangent(up, way).rotated(up, -PI / 4), up)


## At üstünde mi, ne hızla gidiyor
func update_ride(delta: float) -> void:
	var ride: PlanetRide = target.get("ride") if target else null
	var on := ride != null and ride.mounted()
	var sail: PlanetSail = target.get("sail") if target else null # kayıkta da at üstündeki gibi: açılır, burnuna döner
	var fast := ride.horse.speed if on else 0.0
	var afloat := sail != null and (sail.driving() or sail.state == PlanetSail.ASHORE)
	if afloat:
		on = true
		fast = sail.speed
	var smooth := 1.0 - exp(-RIDE_SMOOTH * delta)
	boated = lerpf(boated, 1.0 if afloat else 0.0, smooth)
	saddled = lerpf(saddled, 1.0 if on else 0.0, smooth)
	rush = lerpf(rush, clampf(fast / PlanetHorse.FULL_SPEED, 0.0, PlanetHorse.DASH_SPEED / PlanetHorse.FULL_SPEED) if on else 0.0, smooth) # deparda 1'i geçer: kamera daha da açılır


func _process(delta: float) -> void:
	update_ride(delta)
	if target:
		var ahead_of_it := (target.facing as Vector3) * rush * PlanetHorse.FULL_SPEED * RIDE_LEAD if rush > 0.01 else Vector3.ZERO
		focus = focus.lerp(target.global_position + ahead_of_it, 1.0 - exp(-FOLLOW * delta))
	zoom = lerpf(zoom, zoom_target, 1.0 - exp(-ZOOM_SMOOTH * delta))
	trauma = maxf(trauma - SHAKE_FADE * delta, 0.0)
	punched *= exp(-PUNCH_FADE * delta)
	var real := minf(delta / maxf(Engine.time_scale, 0.01), 0.05) # donmada da sürsün
	kick_speed += (-kicked * KICK_SPRING * KICK_SPRING - kick_speed * 2.0 * KICK_SPRING) * real
	kicked += kick_speed * real
	var fight: PlanetCombat = target.get("combat") if target else null
	closing = lerpf(closing, fight.closeness() if fight else 0.0, 1.0 - exp(-CLOSE_SMOOTH * delta))
	var step := turn * (1.0 - exp(-TURN_SMOOTH * delta))
	turn -= step
	var up := focus.normalized()
	north = north.rotated(up, step) if up.cross(north).length() > 1e-4 else north
	if third_person != GameCamera.third_person:
		apply_mode()
	if third_person:
		update_third_person(delta)
	else:
		update_camera()


func update_third_person(delta: float) -> void:
	var up := focus.normalized()
	if up == Vector3.ZERO:
		return
	ahead = PlanetMove.tangent(up, ahead if ahead != Vector3.ZERO else north)
	var turn_keys := 0.0
	if Input.is_physical_key_pressed(KEY_Q):
		turn_keys += 1.0
	if Input.is_physical_key_pressed(KEY_E):
		turn_keys -= 1.0
	if turn_keys != 0.0:
		ahead = ahead.rotated(up, turn_keys * TPS_KEY_TURN * delta)
	elif following_by_click() and (not turned_by_hand or rush > 0.1):
		var want: Vector3 = PlanetMove.tangent(up, target.facing)
		ahead = ahead.rotated(up, ahead.signed_angle_to(want, up) * (1.0 - exp(-TPS_FOLLOW_TURN * delta)))
	fov = TPS_FOV + RIDE_FOV * rush - PUNCH_FOV * punched
	var eye := focus + up * (TPS_LOOK_HEIGHT + RIDE_HIGH * saddled)
	var distance := TPS_DISTANCE * (1.0 + RIDE_BACK * saddled + SAIL_BACK * boated) * (1.0 - CLOSE_TPS * closing) / zoom
	var free := free_distance(distance)
	# Duvara hemen yaklaş (içine girmesin), duvar bitince yumuşakça açıl
	tps_reach = free if free < tps_reach or delta == 0.0 else lerpf(tps_reach, free, 1.0 - exp(-TPS_BACK_OFF * delta))
	# Duvar yüzünden ne kadar yaklaştıysa o kadar yükselir: karaktere yukarıdan bakar, kafasının içine girmez
	var tight := 1.0 - tps_reach / distance
	var flat := cos(TPS_PITCH) * tps_reach
	var high := lerpf(sin(TPS_PITCH) * (1.0 - CLOSE_PITCH * closing), 0.75, tight) * distance
	high *= 1.0 - 0.8 * look_up * (1.0 - tight)
	var arm := up * high - ahead * flat
	global_position = eye + arm + up * ground_lift(eye, arm)
	look_at(eye + up * TPS_LOOK_UP * look_up * (1.0 - tight), up)
	apply_kick(KICK * TPS_KICK, KICK_ROLL)
	if trauma > 0:
		var reach := SHAKE_REACH * TPS_SHAKE * trauma * trauma
		global_position += (global_basis.x * randf_range(-1, 1) + global_basis.y * randf_range(-1, 1)) * reach


func apply_kick(reach: float, roll: float) -> void:
	if kicked.length_squared() < 1e-6:
		return
	global_position -= (global_basis.x * kicked.x + global_basis.y * kicked.y) * reach # kamera ters yana: görüntü kılıçla gider
	if roll > 0.0:
		rotate_object_local(Vector3.BACK, kicked.x * roll)


## Kamera ile karakter arasına yamaç girmesin: kol boyunca zeminin üstünde kalmak için kamera ne kadar yükselmeli (m)
func ground_lift(eye: Vector3, arm: Vector3) -> float:
	var planet: Planet = target.get("planet") if target else null
	if planet == null:
		return 0.0
	var lift := 0.0
	for t: float in [0.25, 0.5, 0.75, 1.0]:
		var p := eye + arm * t
		var ground := planet.radius + maxf(planet.height_at(p.normalized()), 0.0) + TPS_GROUND_CLEARANCE
		lift = maxf(lift, (ground - p.length()) / t)
	return lift


## Karakterin arkasında yapıya çarpmadan gidilebilen uzaklık (en çok wanted)
func free_distance(wanted: float) -> float:
	var objects: PlanetObjects = target.get("objects") if target else null
	if objects == null:
		return wanted
	var spiral: PlanetSpiral = objects.planet.spiral # kulenin içi: duvarı yuvarlak
	var s := 0.25
	while s < wanted + 0.4:
		var at := (focus - ahead * cos(TPS_PITCH) * s).normalized()
		if objects.wall_at(at) or (spiral and spiral.beyond_wall(at)):
			return clampf(s - 0.4, minf(TPS_MIN_DISTANCE, wanted), wanted)
		s += 0.25
	return wanted


## Karakter tıklamayla (yol bularak) yürüyor / kovalıyor mu: o zaman kamera arkasına geçer. WASD ile yürürken dönmez
## (dönseydi A'ya basılı tutunca karakter daire çizerdi); at üstünde döner: A / D dizgin gibi çalışır, W düz gider.
func following_by_click() -> bool:
	if target == null or not "walking" in target:
		return false
	var sail: PlanetSail = target.get("sail")
	if sail and sail.aboard():
		return sail.speed > 0.5 and sail.driving() and not (pressing and dragged) and not Input.is_physical_key_pressed(KEY_S) and not Input.is_physical_key_pressed(KEY_DOWN)
	var ride: PlanetRide = target.get("ride")
	if ride and ride.mounted():
		return ride.horse.speed > 0.5 and not (pressing and dragged) and not Input.is_physical_key_pressed(KEY_S) and not Input.is_physical_key_pressed(KEY_DOWN)
	return target.walking and target.keyboard_direction() == Vector3.ZERO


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
	global_position = focus + (right + up - north) * (OFFSET + farther)
	look_at(focus, up)
	size = VIEW_HEIGHT * (1.0 + RIDE_WIDE * rush + SAIL_WIDE * boated) * (1.0 - PUNCH_ZOOM * punched) * (1.0 - CLOSE_ZOOM * closing) / zoom
	if trauma > 0:
		var reach := SHAKE_REACH * trauma * trauma / zoom
		global_position += (global_basis.x * randf_range(-1, 1) + global_basis.y * randf_range(-1, 1)) * reach
	apply_kick(KICK / zoom, 0.0)
