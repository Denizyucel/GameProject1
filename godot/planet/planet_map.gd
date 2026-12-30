# Dünya haritası: M açar, M ya da Esc kapatır; açıkken oyun durur (duraklatma menüsü gibi bütünüyle: ağaç ve oyun hızı).
# Ara sahnede, konuşmada ve mektupta açılmaz. Masanın üstünde pirinç ayaklı bir küre; üstünde gezegenin elle çizilmiş eski haritası.
# Açılınca masadaki küreden oyuncunun yerine yaklaşır. Tekerlek / iki parmakla açma yakınlaştırır (en uzakta masa ve kürenin tamamı),
# sürüklemek (ya da iki parmakla kaydırmak) küreyi döndürür. Haritanın yukarısı hep kuzey (NORTH).
# Resmi planet_map.gdshader çizer; çizimin kendisi tools/textures/make_map.mjs'den, masa tools/textures/make_desk.py'den (harita/).
# Buradan yalnızca yerleşimlerin adları, rota, işaret ve oyuncunun oku çizilir. Yer adları planet_regions.json'dan.
# Tık (sürüklemeden) işaret koyar ya da işareti oraya taşır, işaretin kendisine tık kaldırır; bir yerin adına ya da çizimine tık o yerin
# ortasını seçer. İşaret ve ona giden rota (kırmızı şerit; tekneyle geçilen yer kesik çizgi) planet_navigator.gd'de durur, burada çizilir.

class_name PlanetMap
extends CanvasLayer

@export var planet: Planet
@export var player: PlanetPlayer

@onready var ground: ColorRect = $Zemin
@onready var marks: Control = $Isaretler
@onready var hint: Label = $Ipucu
@onready var status: Label = $Durum # işaretin / rotanın durumu

const NORTH := Vector3(0.31, 0.92, 0.24) # haritanın kuzeyi (make_map.mjs NORTH ile aynı; burada birim değil)
const DESK_POLE := [20.0, 12.0] # masadaki kürenin ekseni: ekranda sola, bize doğru yatıklığı (derece; make_desk.py POLE ile aynı)
const DESK_LOW := 0.93 # masadayken kürenin ortası ekranın ortasından bu kadar yarıçap yukarıda (ayağı da görünsün)
const GLOBE_SIZE := 0.44 # yakınlık 1'de kürenin yarıçapı (ekran yüksekliğine oranı)
const MIN_ZOOM := 0.455 # masa ve kürenin tamamı
const MAX_ZOOM := 4.5 # daha yakında çizim bulanıklaşıyor
const DESK_ZOOM := [0.6, 1.35] # bu iki yakınlık arasında masadan haritaya geçilir: halka kaybolur, küre dikleşir, ışık düzelir
const ZOOM_STEP := 1.15
const ZOOM_SMOOTH := 12.0
const FLY_SMOOTH := 3.6 # açılışta masadan yaklaşma (küçüldükçe yavaşlar)
const PAN_SPEED := 12.0 # iki parmakla kaydırma: hareketin bir birimi kaç piksel
const CLICK_SLIP := 8.0 # basılıyken fare toplam bundan az kaydıysa tıktır, işaret koyar (px); çoksa sürükleme
const PICK_PLACE := 14.0 # yerin ortasına en az bu kadar yakın tık o yeri seçer (px; yakında çizimin kendi boyu)
const PICK_PIN := 17.0
const EDGE := 0.2 # yerler gezegenin arka yüzünde ve tam kenarında gösterilmez (yönün haritanın ortasıyla açısının kosinüsü)
const STRIP := 4.5 # rotanın kalınlığı (px)
const NOTE_TIME := 2500 # "Denize işaret konmaz" yazısının süresi (ms)
const SEARCHING_TEXT := "Rota aranıyor…"
const ROUTE_TEXT := "Rota: %d m"
const FERRY_TEXT := "Rota: %d m, tekneyle"
const NO_WAY_TEXT := "Oraya karadan yol yok"
const INDOORS_TEXT := "Rota dışarı çıkınca çizilir"
const SEA_TEXT := "Denize işaret konmaz"
const MAX_LATITUDE := 1.3 # küre bundan çok öne / arkaya yatmaz (radyan)
const HERO := Color(0.80, 0.13, 0.05) # oyuncu: köz kırmızısının kâğıtta okunan koyusu
const INK := Color(0.17, 0.09, 0.045)
const PAPER := Color(0.93, 0.79, 0.52, 0.85) # yazıların çevresindeki açık pay: altındaki çizimden ayrılsın
const TITLE_FONT := preload("res://fonts/baslik.tres") # bütün yer adları
const REGIONS_PATH := "res://planet/planet_regions.json"
# Yer türü: [adı görünmeye başladığı yakınlık, yazı boyu, çizimin yarı boyu (m; ad altına yazılır)]. Sıra = öncelik: adlar çakışınca
# üsttekinin adı yazılır, alttakininki yakınlaşınca çıkar. Çizimlerin kendisi make_map.mjs PLACES'te.
const KINDS := {
	"cap": [0.8, 34, 34.0],
	"town": [0.8, 25, 22.0],
	"village": [1.3, 20, 16.0],
	"estate": [1.7, 15, 17.0],
	"abbey": [1.7, 15, 17.0],
	"light": [1.7, 15, 24.0],
	"shrine": [1.7, 15, 14.0],
	"forest": [1.7, 15, 13.0],
}

var places: Array[Dictionary] = [] # {name, kind, direction}, KINDS sırasıyla
var north := NORTH.normalized()
var latitude := 0.0 # haritanın ortasındaki yer (radyan)
var longitude := 0.0
var view := Basis.IDENTITY # ekran (sağ, yukarı, bize doğru) → gezegende yön
var globe_at := Vector2.ZERO # kürenin ortası (px)
var zoom := MIN_ZOOM
var zoom_target := 1.9
var flying := false # açılışta masadan yaklaşıyor
var speed := 1.0 # açılmadan önceki oyun hızı
var last_tick := 0 # yakınlaşma gerçek saatle ilerler (oyun hızı 0)
var pressed := false # sol tuşa harita açıkken basıldı
var slipped := 0.0 # o basışta fare toplam ne kadar kaydı (px)
var titles: Array = [] # ekrandaki yer adları: [Rect2, yerin yönü] (çizerken dolar); ada tık o yeri seçer
var note_until := 0 # SEA_TEXT bu ana kadar yazar (ms)


func _ready() -> void:
	visible = false
	set_process(false)
	marks.draw.connect(draw_marks)
	var regions: Variant = JSON.parse_string(FileAccess.get_file_as_string(REGIONS_PATH))
	if regions is Array:
		for region: Dictionary in regions:
			var d: Array = region["d"]
			places.append({"name": region["n"], "kind": region["k"], "direction": Vector3(d[0], d[1], d[2]).normalized()})
	var order := KINDS.keys()
	places.sort_custom(func(a, b): return order.find(a["kind"]) < order.find(b["kind"]))


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		# Harfe bakılır (fiziksel yerine değil): M her klavye düzeninde M olsun
		if key.keycode == KEY_M or (visible and key.keycode == KEY_ESCAPE):
			get_viewport().set_input_as_handled()
			if visible:
				close()
			elif can_open():
				open()


## Fare: haritanın altındaki arayüz (kamera düğmesi, küreler) duymasın diye ondan önce alınır
func _input(event: InputEvent) -> void:
	if not visible or not (event is InputEventMouse or event is InputEventGesture):
		return
	get_viewport().set_input_as_handled()
	var button := event as InputEventMouseButton
	if button and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			pressed = not button.double_click # çift tıkın ikincisi, birincinin koyduğu işareti kaldırmasın
			slipped = 0.0
		elif pressed:
			pressed = false
			if slipped < CLICK_SLIP:
				click(button.position)
	elif button and button.pressed:
		if button.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(ZOOM_STEP)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(1.0 / ZOOM_STEP)
	elif event is InputEventMagnifyGesture:
		zoom_by(event.factor)
	elif event is InputEventPanGesture:
		drag(-event.delta * PAN_SPEED)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		slipped += event.relative.length()
		drag(event.relative)


## İşaret koy, taşı ya da kaldır
func click(at: Vector2) -> void:
	var navigator := PlanetNavigator.active
	if navigator == null:
		return
	if navigator.pin != Vector3.ZERO and facing(navigator.pin) > 0.0 and at.distance_to(to_map(navigator.pin) - Vector2(0, 14)) < PICK_PIN:
		navigator.clear_pin()
		return
	var spot := from_map(at)
	for title: Array in titles:
		if (title[0] as Rect2).has_point(at):
			spot = title[1]
	for place in places:
		var reach := maxf(PICK_PLACE, float(KINDS[place["kind"]][2]) * globe_radius() / planet.radius)
		if facing(place["direction"]) > EDGE and to_map(place["direction"]).distance_to(at) < reach:
			spot = place["direction"]
			break
	if spot == Vector3.ZERO: # gezegenin dışı
		return
	if planet.height_at(spot) < PlanetMove.SEA_LEVEL:
		note_until = Time.get_ticks_msec() + NOTE_TIME
		return
	note_until = 0
	navigator.set_pin(spot)


## Oyun durmuşken (duraklatma menüsü), konuşurken, mektup okurken ve ara sahnede (arayüz gizli) açılmaz
func can_open() -> bool:
	var hud := get_parent().get_node("HUD")
	return not (get_tree().paused or hud.talk_open or hud.note_open or get_parent().has_node("Acilis")) and hud.globe.is_visible_in_tree()


## Haritayı oyuncu ortada açar ve oyunu durdurur. Oyun hızı da 0 olur: hikâyenin beklemeleri (create_timer) yalnızca ağaç
## durunca sayılmaya devam ediyor, konuşmalar haritanın altında başlayabilirdi (menu/pause_menu.gd ile aynı).
func open() -> void:
	if not ground.material.get_shader_parameter("heights"):
		load_ground()
	look_at_place(player.direction)
	zoom = MIN_ZOOM
	zoom_target = maxf(zoom_target, DESK_ZOOM[1]) # masaya bakarken kapatıldıysa bile harita okunacak kadar yaklaşsın
	flying = true
	player.holding = false # fare basılıyken açılırsa bırakıldığını duyamaz: kapanınca kendiliğinden yürümesin
	speed = HitStop.normal
	HitStop.normal = 0.0
	Engine.time_scale = 0.0
	get_tree().paused = true
	last_tick = Time.get_ticks_usec()
	pressed = false
	note_until = 0
	visible = true
	set_process(true)
	update_view()


func close() -> void:
	visible = false
	set_process(false)
	HitStop.normal = speed
	Engine.time_scale = speed
	get_tree().paused = false


## Kâğıdın rengi için arazi verisi (küçük haritanın okuduğu doku) ve gürültü (ilk açılışta bir kez)
func load_ground() -> void:
	ground.material.set_shader_parameter("heights", planet.data_textures()[1])
	ground.material.set_shader_parameter("noise", PlanetMaterials.noise_cube())


## Haritanın ortasına bu yönü al
func look_at_place(direction: Vector3) -> void:
	latitude = clampf(asin(clampf(direction.dot(north), -1.0, 1.0)), -MAX_LATITUDE, MAX_LATITUDE)
	longitude = atan2(direction.dot(north.cross(Vector3.BACK).normalized()), direction.dot(meridian(0.0)))


## Ekvatorda bu boylamdaki yön
func meridian(angle: float) -> Vector3:
	var east := north.cross(Vector3.BACK).normalized()
	return east * sin(angle) + east.cross(north) * cos(angle)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var delta := minf((now - last_tick) / 1_000_000.0, 0.05) # ilk kare geç gelirse masadan yaklaşma atlanmasın
	last_tick = now
	zoom *= pow(zoom_target / zoom, 1.0 - exp(-(FLY_SMOOTH if flying else ZOOM_SMOOTH) * delta))
	if absf(zoom / zoom_target - 1.0) < 0.01:
		flying = false
	update_view()


func zoom_by(factor: float) -> void:
	flying = false
	zoom_target = clampf(zoom_target * factor, MIN_ZOOM, MAX_ZOOM)


## Küreyi fareyle birlikte döndür: tutulan yer imlecin altında kalır
func drag(pixels: Vector2) -> void:
	longitude -= pixels.x / globe_radius() / maxf(cos(latitude), 0.35)
	latitude = clampf(latitude + pixels.y / globe_radius(), -MAX_LATITUDE, MAX_LATITUDE)


## Kürenin ekrandaki yarıçapı (px)
func globe_radius() -> float:
	return ground.size.y * GLOBE_SIZE * zoom


## 0: masadaki küre, 1: harita okunuyor
func reading() -> float:
	return smoothstep(DESK_ZOOM[0], DESK_ZOOM[1], zoom)


func update_view() -> void:
	var near := reading()
	# Okurken: ortada (latitude, longitude), yukarısı kuzey. Masada: küre kendi eksenine takılı, yalnızca o eksende döner.
	var front := meridian(longitude)
	var center := (front * cos(latitude) + north * sin(latitude)).normalized()
	var up := PlanetMove.tangent(center, north)
	var roll := deg_to_rad(DESK_POLE[0])
	var lean := deg_to_rad(DESK_POLE[1])
	var pole := Vector3(-sin(roll) * cos(lean), cos(roll) * cos(lean), sin(lean)) # ekranda
	var toward := (Vector3.BACK - pole * pole.z).normalized()
	var on_desk := Basis(north.cross(front), north, front) * Basis(pole.cross(toward), pole, toward).transposed()
	view = Basis(on_desk.get_rotation_quaternion().slerp(Basis(up.cross(center), up, center).get_rotation_quaternion(), near))
	globe_at = ground.size * 0.5 - Vector2(0, globe_radius() * DESK_LOW * (1.0 - near))
	var material: ShaderMaterial = ground.material
	material.set_shader_parameter("area", ground.size)
	material.set_shader_parameter("globe_at", globe_at)
	material.set_shader_parameter("globe_px", globe_radius())
	material.set_shader_parameter("view", view)
	material.set_shader_parameter("ring", 1.0 - smoothstep(0.0, 0.16, near))
	material.set_shader_parameter("reading", near)
	status.text = status_text()
	status.visible = status.text != ""
	marks.queue_redraw()


func status_text() -> String:
	var navigator := PlanetNavigator.active
	if Time.get_ticks_msec() < note_until:
		return SEA_TEXT
	if navigator == null or navigator.pin == Vector3.ZERO:
		return ""
	if navigator.indoors():
		return INDOORS_TEXT
	match navigator.state:
		PlanetNavigator.READY: return tr(ROUTE_TEXT if navigator.sea < 0 else FERRY_TEXT) % (roundi(navigator.left / 5.0) * 5)
		PlanetNavigator.NO_WAY: return NO_WAY_TEXT
	return SEARCHING_TEXT


## Gezegendeki bir yönün haritadaki yeri (px)
func to_map(direction: Vector3) -> Vector2:
	var seen := direction * view # view'in tersi: gezegende yön → ekran
	return globe_at + Vector2(seen.x, -seen.y) * globe_radius()


## Haritadaki bir noktanın (px) gezegendeki yönü; kürenin dışındaysa ZERO
func from_map(at: Vector2) -> Vector3:
	var p := (at - globe_at) / globe_radius()
	if p.length() >= 1.0:
		return Vector3.ZERO
	return (view * Vector3(p.x, -p.y, sqrt(1.0 - p.length_squared()))).normalized()


## Yön küre üstünde bize ne kadar dönük (1 ortada, 0 kenarda, eksi arkada)
func facing(direction: Vector3) -> float:
	return direction.dot(view.z)


## Rota, yerleşimlerin adları (mürekkeple, çizimin altına), oyuncu, en üstte işaret
func draw_marks() -> void:
	draw_route()
	titles.clear()
	var screen := Rect2(Vector2.ZERO, marks.size)
	var metre := globe_radius() / planet.radius
	var taken: Array[Rect2] = [hint.get_rect()] # yazılan adların (ve alttaki kutuların) yerleri: üst üste binmesinler
	if status.visible:
		taken.append(status.get_rect())
	var hero_box := Rect2(to_map(player.direction), Vector2.ZERO).grow(14.0) # oyuncunun oku
	for place in places:
		var kind: Array = KINDS[place["kind"]]
		var shown := smoothstep(kind[0] * 0.9, kind[0] * 1.1, zoom) * smoothstep(0.42, 0.6, facing(place["direction"]))
		var at := to_map(place["direction"])
		if shown <= 0.0 or not screen.has_point(at):
			continue
		var title := tr(place["name"])
		var text_size := TITLE_FONT.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, kind[1])
		var box := Rect2(at + Vector2(-text_size.x * 0.5, kind[2] * metre + 1.0), text_size)
		if box.intersects(hero_box): # ad okun altında kalmasın: çizimin üstüne yazılır
			box.position.y = minf(at.y - kind[2] * metre, hero_box.position.y) - 2.0 - text_size.y
		if taken.any(func(other: Rect2) -> bool: return other.intersects(box)):
			continue
		taken.append(box)
		titles.append([box, place["direction"]])
		var baseline := box.position + Vector2(0, TITLE_FONT.get_ascent(kind[1]))
		marks.draw_string_outline(TITLE_FONT, baseline, title, HORIZONTAL_ALIGNMENT_LEFT, -1, kind[1], 7, Color(PAPER, PAPER.a * shown))
		marks.draw_string(TITLE_FONT, baseline, title, HORIZONTAL_ALIGNMENT_LEFT, -1, kind[1], Color(INK, shown))
	if facing(player.direction) > 0:
		draw_player()
	draw_pin()


## Oyuncudan işarete kırmızı şerit; denizi geçen parça kesik çizgi. Kürenin arka yüzünde kalan yerleri çizilmez
func draw_route() -> void:
	var navigator := PlanetNavigator.active
	if navigator == null or navigator.indoors():
		return
	for edge: bool in [true, false]: # önce koyu kenarı, sonra kendisi
		var color := PlanetNavigator.ROUTE_EDGE if edge else PlanetNavigator.ROUTE_COLOR
		var width := STRIP + 3.0 if edge else STRIP
		for strip: Array in navigator.strips():
			var line := PackedVector2Array()
			for i in strip[0].size() + 1:
				if i < strip[0].size() and facing(strip[0][i]) > 0.05:
					line.append(to_map(strip[0][i]))
					continue
				if line.size() > 1:
					if strip[1]:
						for k in range(0, line.size() - 1, 2):
							marks.draw_line(line[k], line[k + 1], color, width, true)
					else:
						marks.draw_polyline(line, color, width, true)
				line.clear()


func draw_pin() -> void:
	var navigator := PlanetNavigator.active
	if navigator and navigator.pin != Vector3.ZERO and facing(navigator.pin) > 0.0:
		PlanetNavigator.draw_pin(marks, to_map(navigator.pin), lerpf(0.6, 1.0, reading()))


## Oyuncu: baktığı yöne dönük kırmızı ok
func draw_player() -> void:
	var at := to_map(player.direction)
	var ahead := (to_map((player.direction + player.facing * 0.01).normalized()) - at).normalized()
	var side := Vector2(-ahead.y, ahead.x)
	var size := lerpf(0.6, 1.0, reading())
	var arrow := func(s: float) -> PackedVector2Array:
		return PackedVector2Array([at + ahead * 14.0 * s, at - ahead * 9.0 * s + side * 9.5 * s, at - ahead * 4.5 * s, at - ahead * 9.0 * s - side * 9.5 * s])
	marks.draw_colored_polygon(arrow.call(1.5 * size), INK)
	marks.draw_colored_polygon(arrow.call(1.28 * size), PAPER)
	marks.draw_colored_polygon(arrow.call(size), HERO)
