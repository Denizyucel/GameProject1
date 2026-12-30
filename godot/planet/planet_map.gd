# Dünya haritası: M açar, M ya da Esc kapatır; açıkken oyun durur (duraklatma menüsü gibi bütünüyle: ağaç ve oyun hızı).
# Ara sahnede, konuşmada ve mektupta açılmaz. Dünya küre olduğu için harita da küre: ortasında
# oyuncu, yukarısı ekranın yukarısı (yürürken hangi yöne gidiyorsan haritada da o yön). Tekerlek / iki parmakla açma
# yakınlaştırır (bütün gezegenden tek kasabaya), sürüklemek (ya da iki parmakla kaydırmak) gezegeni döndürür.
# Zemini planet_map.gdshader çizer (arazi verisini ekran kartı okur, dünya ikinci kez çizilmez); üstüne buradan
# yerleşimlerin adları ve oyuncunun oku çizilir. Yer adları planet_regions.json'dan.
# Tık (sürüklemeden) işaret koyar ya da işareti oraya taşır, işaretin kendisine tık kaldırır; bir yerin adına ya da işaretine tık o yerin
# ortasını seçer. İşaret ve ona giden rota (kırmızı şerit; tekneyle geçilen yer kesik çizgi) planet_navigator.gd'de durur, burada çizilir.

class_name PlanetMap
extends CanvasLayer

@export var planet: Planet
@export var player: PlanetPlayer

@onready var ground: ColorRect = $Zemin
@onready var marks: Control = $Isaretler
@onready var status: Label = $Durum # işaretin / rotanın durumu

# Zemin türlerinin haritadaki renkleri (Planet.GROUND sırası): eski kâğıda yakın, soluk tonlar; yollar ve sokaklar en
# açık renk, bir bakışta seçilsin
const COLORS := ["#6f6b4c", "#7a5c3e", "#6b5038", "#4c4638", "#d6bb90", "#b5ad9f", "#d2cab9", "#57563f", "#6c5a62",
	"#8c7347", "#9c8b6b", "#87817a"]
const GLOBE_SIZE := 0.44 # yakınlık 1'de gezegenin yarıçapı (ekran yüksekliğine oranı): bütün gezegen görünür
const MIN_ZOOM := 1.0
const MAX_ZOOM := 6.0 # daha yakında arazi verisinin 5 m'lik kareleri bulanıklaşıyor
const ZOOM_STEP := 1.15
const ZOOM_SMOOTH := 12.0
const PAN_SPEED := 12.0 # iki parmakla kaydırma: hareketin bir birimi kaç piksel
const CLICK_SLIP := 8.0 # basılıyken fare toplam bundan az kaydıysa tıktır, işaret koyar (px); çoksa sürükleme
const PICK_PLACE := 14.0 # yerin işaretine bu kadar yakın tık o yeri seçer (px)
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
const HERO := Color(1.0, 0.38, 0.18) # oyuncu köz kırmızısı (küçük haritayla aynı)
const OUTLINE := Color(0.05, 0.035, 0.03, 0.9)
const TOWN := Color(1, 0.86, 0.55) # HUD başlıklarının rengi
const PLACE := Color(0.93, 0.88, 0.82) # HUD metinlerinin rengi
const TITLE_FONT := preload("res://fonts/baslik.tres") # kasaba ve köy adları; ötekiler düz yazı (küçükken okunsun)
const REGIONS_PATH := "res://planet/planet_regions.json"
# Yer türü: [adı görünmeye başladığı yakınlık, yazı boyu, işaretin yarıçapı]. Sıra = öncelik: adlar çakışınca
# üsttekinin adı yazılır, alttakininki yakınlaşınca çıkar.
const KINDS := {
	"cap": [1.0, 34, 7.0],
	"town": [1.0, 25, 5.0],
	"village": [1.3, 20, 3.5],
	"estate": [2.0, 14, 3.0],
	"abbey": [2.0, 14, 3.0],
	"light": [2.0, 14, 3.0],
	"shrine": [2.0, 14, 3.0],
	"forest": [2.0, 14, 3.0],
}

var places: Array[Dictionary] = [] # {name, kind, direction}, KINDS sırasıyla
var center := Vector3.BACK # haritanın ortasındaki yön (gezegenin merkezinden)
var up := Vector3.UP # haritanın yukarısı (yüzeye teğet)
var zoom := 2.2
var zoom_target := 2.2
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
	if navigator.pin != Vector3.ZERO and navigator.pin.dot(center) > 0.0 and at.distance_to(to_map(navigator.pin) - Vector2(0, 14)) < PICK_PIN:
		navigator.clear_pin()
		return
	var spot := from_map(at)
	for title: Array in titles:
		if (title[0] as Rect2).has_point(at):
			spot = title[1]
	for place in places:
		if place["direction"].dot(center) > EDGE and to_map(place["direction"]).distance_to(at) < PICK_PLACE:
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
	center = player.direction
	up = PlanetMove.tangent(center, get_viewport().get_camera_3d().global_basis.y)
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


## Arazi verisini gölgelendiriciye ver (ilk açılışta bir kez); küçük haritanın okuduğu dokular
func load_ground() -> void:
	var palette := PackedVector3Array()
	for html: String in COLORS:
		var color := Color.html(html)
		palette.append(Vector3(color.r, color.g, color.b))
	ground.material.set_shader_parameter("types", planet.data_textures()[0])
	ground.material.set_shader_parameter("heights", planet.data_textures()[1])
	ground.material.set_shader_parameter("palette", palette)
	ground.material.set_shader_parameter("planet_radius", float(planet.radius))


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var delta := (now - last_tick) / 1_000_000.0
	last_tick = now
	zoom = lerpf(zoom, zoom_target, 1.0 - exp(-ZOOM_SMOOTH * delta))
	update_view()


func zoom_by(factor: float) -> void:
	zoom_target = clampf(zoom_target * factor, MIN_ZOOM, MAX_ZOOM)


## Gezegeni fareyle birlikte döndür: tutulan yer imlecin altında kalır
func drag(pixels: Vector2) -> void:
	center = (center + (up * pixels.y - right() * pixels.x) / globe_radius()).normalized()
	up = PlanetMove.tangent(center, up)


func right() -> Vector3:
	return up.cross(center)


## Gezegenin ekrandaki yarıçapı (px)
func globe_radius() -> float:
	return ground.size.y * GLOBE_SIZE * zoom


func update_view() -> void:
	var material: ShaderMaterial = ground.material
	material.set_shader_parameter("area", ground.size)
	material.set_shader_parameter("globe_px", globe_radius())
	material.set_shader_parameter("center", center)
	material.set_shader_parameter("right_dir", right())
	material.set_shader_parameter("up_dir", up)
	status.text = status_text()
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
	return marks.size * 0.5 + Vector2(direction.dot(right()), -direction.dot(up)) * globe_radius()


## Haritadaki bir noktanın (px) gezegendeki yönü; gezegenin dışındaysa ZERO
func from_map(at: Vector2) -> Vector3:
	var p := (at - marks.size * 0.5) / globe_radius()
	if p.length() >= 1.0:
		return Vector3.ZERO
	return (right() * p.x - up * p.y + center * sqrt(1.0 - p.length_squared())).normalized()


## Rota, yerleşimlerin işaretleri ve adları, işaret, en üstte oyuncu
func draw_marks() -> void:
	draw_route()
	titles.clear()
	var screen := Rect2(Vector2.ZERO, marks.size)
	var taken: Array[Rect2] = [] # yazılan adların yerleri: üst üste binmesinler
	var hero_box := Rect2(to_map(player.direction), Vector2.ZERO).grow(14.0) # oyuncunun oku
	for place in places:
		if place["direction"].dot(center) < EDGE:
			continue
		var at := to_map(place["direction"])
		if not screen.has_point(at):
			continue
		var kind: Array = KINDS[place["kind"]]
		var named: bool = place["kind"] in ["cap", "town", "village"]
		var color := TOWN if place["kind"] in ["cap", "town"] else PLACE
		draw_place(at, kind[2], color, named)
		if zoom < kind[0]:
			continue
		var title := tr(place["name"])
		var font: Font = TITLE_FONT if named else ThemeDB.fallback_font
		var text_size := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, kind[1])
		var box := Rect2(at + Vector2(-text_size.x * 0.5, kind[2] + 2.0), text_size)
		if box.intersects(hero_box): # ad okun altında kalmasın: üste yazılır
			box.position.y = minf(at.y - kind[2], hero_box.position.y) - 2.0 - text_size.y
		if taken.any(func(other: Rect2) -> bool: return other.intersects(box)):
			continue
		taken.append(box)
		titles.append([box, place["direction"]])
		var baseline := box.position + Vector2(0, font.get_ascent(kind[1]))
		marks.draw_string_outline(font, baseline, title, HORIZONTAL_ALIGNMENT_LEFT, -1, kind[1], 6, OUTLINE)
		marks.draw_string(font, baseline, title, HORIZONTAL_ALIGNMENT_LEFT, -1, kind[1], color)
	if player.direction.dot(center) > 0:
		draw_player()
	draw_pin()


## Oyuncudan işarete kırmızı şerit; denizi geçen parça kesik çizgi. Gezegenin arka yüzünde kalan yerleri çizilmez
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
				if i < strip[0].size() and strip[0][i].dot(center) > 0.05:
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
	if navigator and navigator.pin != Vector3.ZERO and navigator.pin.dot(center) > 0.0:
		PlanetNavigator.draw_pin(marks, to_map(navigator.pin), 1.0)


## Yerleşim işareti: kasaba ve köylerde dolu baklava, ötekilerde (malikâne, manastır, fener...) içi boş halka
func draw_place(at: Vector2, radius: float, color: Color, filled: bool) -> void:
	if filled:
		marks.draw_colored_polygon(diamond(at, radius + 2.0), OUTLINE)
		marks.draw_colored_polygon(diamond(at, radius), color)
	else:
		marks.draw_circle(at, radius + 1.5, OUTLINE)
		marks.draw_arc(at, radius, 0, TAU, 20, color, 1.5, true)


func diamond(at: Vector2, radius: float) -> PackedVector2Array:
	return PackedVector2Array([at + Vector2(0, -radius), at + Vector2(radius, 0), at + Vector2(0, radius), at + Vector2(-radius, 0)])


## Oyuncu: baktığı yöne dönük köz kırmızısı ok
func draw_player() -> void:
	var at := to_map(player.direction)
	var ahead := Vector2(player.facing.dot(right()), -player.facing.dot(up)).normalized()
	var side := Vector2(-ahead.y, ahead.x)
	var arrow := func(s: float) -> PackedVector2Array:
		return PackedVector2Array([at + ahead * 13.0 * s, at - ahead * 8.0 * s + side * 9.0 * s, at - ahead * 4.0 * s, at - ahead * 8.0 * s - side * 9.0 * s])
	marks.draw_colored_polygon(arrow.call(1.35), OUTLINE)
	marks.draw_colored_polygon(arrow.call(1.0), HERO)
