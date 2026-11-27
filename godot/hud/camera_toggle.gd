# Sağ üstte, küçük haritanın solunda kamera kipi düğmesi: tıklayınca izometrik ↔ TPS (GameCamera.toggle; V tuşu da).
# Üzerinde şu anki kip yazar. Görünüşü küçük haritayla aynı: yarı saydam koyu zemin, bronz çerçeve.

extends Button

const BORDER := Color(0.42, 0.33, 0.2, 1) # küçük haritanın çerçevesiyle aynı bronz
const BACKGROUND := Color(0.04, 0.03, 0.05, 0.72)
const HOVER := Color(0.1, 0.07, 0.06, 0.85)
const TEXT := Color(0.9, 0.86, 0.78) # kemik beyazı
const TEXT_HOVER := Color(1.0, 0.55, 0.3) # köz

var shown_mode := -1 # yazının hangi kip için yazıldığı (V tuşuyla değişince de güncellensin)


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE # Boşluk / Enter konuşma kutusunu ilerletirken bu düğmeye basmasın
	tooltip_text = "Kamera görünümünü değiştir (V)"
	add_theme_stylebox_override("normal", box(BACKGROUND))
	add_theme_stylebox_override("hover", box(HOVER))
	add_theme_stylebox_override("pressed", box(HOVER))
	add_theme_color_override("font_color", TEXT)
	add_theme_color_override("font_hover_color", TEXT_HOVER)
	add_theme_color_override("font_pressed_color", TEXT_HOVER)
	add_theme_font_size_override("font_size", 15)
	pressed.connect(GameCamera.toggle)


func box(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = BORDER
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.content_margin_left = 10
	style.content_margin_right = 10
	return style


func _process(_delta: float) -> void:
	var mode := 1 if GameCamera.third_person else 0
	if mode != shown_mode:
		shown_mode = mode
		text = "Kamera: TPS" if GameCamera.third_person else "Kamera: İzometrik"
