# Dünya haritası: M açar, M ya da Esc kapatır; açıkken oyun durur. Dünya küre olduğu için harita da küre: ortasında
# oyuncu, yukarısı ekranın yukarısı (yürürken hangi yöne gidiyorsan haritada da o yön). Tekerlek / iki parmakla açma
# yakınlaştırır (bütün gezegenden tek kasabaya), sürüklemek (ya da iki parmakla kaydırmak) gezegeni döndürür.
# Zemini planet_map.gdshader çizer (arazi verisini ekran kartı okur, dünya ikinci kez çizilmez); üstüne buradan
# yerleşimlerin adları ve oyuncunun oku çizilir. Yer adları planet_regions.json'dan.

class_name PlanetMap
extends CanvasLayer

@export var planet: Planet
@export var player: PlanetPlayer

@onready var ground: ColorRect = $Zemin
@onready var marks: Control = $Isaretler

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
const HERO := Color(1.0, 0.38, 0.18) # oyuncu köz kırmızısı (küçük haritayla aynı)
const OUTLINE := Color(0.05, 0.035, 0.03, 0.9)
const TOWN := Color(1, 0.86, 0.55) # HUD başlıklarının rengi
const PLACE := Color(0.93, 0.88, 0.82) # HUD metinlerinin rengi
const TITLE_FONT := preload("res://fonts/AguafinaScript-Regular.ttf") # "ş" yok: yalnızca kasaba ve köy adlarında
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


func _ready() -> void:
	visible = false
	set_process(false)
	marks.draw.connect(draw_marks)
	for region: Dictionary in Planet.load_regions():
		var d: Array = region["d"]
		places.append({"name": region["n"], "kind": region["k"], "direction": Vector3(d[0], d[1], d[2]).normalized()})
	var order := KINDS.keys()
	places.sort_custom(func(a, b): return order.find(a["kind"]) < order.find(b["kind"]))


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		# Harfe bakılır (fiziksel yerine değil): M her klavye düzeninde M olsun
		if key.keycode == KEY_M or (visible and key.keycode == KEY_ESCAPE):
			if visible:
				close()
			else:
				open()
			get_viewport().set_input_as_handled()
			return
	if not visible:
		return
	var button := event as InputEventMouseButton
	if button and button.pressed:
		if button.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(ZOOM_STEP)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(1.0 / ZOOM_STEP)
	elif event is InputEventMagnifyGesture:
		zoom_by(event.factor)
	elif event is InputEventPanGesture:
		drag(-event.delta * PAN_SPEED)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		drag(event.relative)


## Haritayı oyuncu ortada açar ve oyunu durdurur. Oyun zaten durmuşsa (not, konuşma) açılmaz.
func open() -> void:
	if get_tree().paused:
		return
	if not ground.material.get_shader_parameter("heights"):
		load_ground()
	center = player.direction
	up = PlanetMove.tangent(center, get_viewport().get_camera_3d().global_basis.y)
	player.holding = false # fare basılıyken açılırsa bırakıldığını duyamaz: kapanınca kendiliğinden yürümesin
	get_tree().paused = true
	visible = true
	set_process(true)
	update_view()


func close() -> void:
	visible = false
	set_process(false)
	get_tree().paused = false


## Arazi verisini ekran kartına ver (ilk açılışta bir kez): her küp yüzü bir katman
func load_ground() -> void:
	var side := planet.grid + 1
	var height_layers: Array[Image] = []
	var type_layers: Array[Image] = []
	for f in 6:
		height_layers.append(Image.create_from_data(side, side, false, Image.FORMAT_RF, planet.heights[f].to_byte_array()))
		type_layers.append(Image.create_from_data(side, side, false, Image.FORMAT_R8, planet.types[f]))
	var heights := Texture2DArray.new()
	heights.create_from_images(height_layers)
	var types := Texture2DArray.new()
	types.create_from_images(type_layers)
	var palette := PackedVector3Array()
	for html: String in COLORS:
		var color := Color.html(html)
		palette.append(Vector3(color.r, color.g, color.b))
	ground.material.set_shader_parameter("heights", heights)
	ground.material.set_shader_parameter("types", types)
	ground.material.set_shader_parameter("palette", palette)
	ground.material.set_shader_parameter("planet_radius", float(planet.radius))


func _process(delta: float) -> void:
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
	marks.queue_redraw()


## Gezegendeki bir yönün haritadaki yeri (px)
func to_map(direction: Vector3) -> Vector2:
	return marks.size * 0.5 + Vector2(direction.dot(right()), -direction.dot(up)) * globe_radius()


## Yerleşimlerin işaretleri ve adları, sonra oyuncu (hepsinin üstünde)
func draw_marks() -> void:
	var screen := Rect2(Vector2.ZERO, marks.size)
	var taken: Array[Rect2] = [] # yazılan adların yerleri: üst üste binmesinler
	var hero_at := to_map(player.direction)
	for place in places:
		if place["direction"].dot(center) < 0.2: # gezegenin arka yüzünde ya da kenarında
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
		var font: Font = TITLE_FONT if named else ThemeDB.fallback_font
		var text_size := font.get_string_size(place["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, kind[1])
		var gap: float = 14.0 if at.distance_to(hero_at) < 20.0 else kind[2] + 2.0 # oyuncunun oku adın üstüne binmesin
		var box := Rect2(at + Vector2(-text_size.x * 0.5, gap), text_size)
		if taken.any(func(other: Rect2) -> bool: return other.intersects(box)):
			continue
		taken.append(box)
		var baseline := box.position + Vector2(0, font.get_ascent(kind[1]))
		marks.draw_string_outline(font, baseline, place["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, kind[1], 6, OUTLINE)
		marks.draw_string(font, baseline, place["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, kind[1], color)
	if player.direction.dot(center) > 0:
		draw_player()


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
