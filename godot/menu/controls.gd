# Kontroller paneli: hangi tuş ne yapar. Ana menü ve duraklatma menüsü aynı paneli kullanır. Yeni bir tuş ekleyince KEYS'e yaz.

extends PanelContainer

signal closed

const KEYS := [
	["Sol tık", "Oraya git · düşmana saldır"],
	["Art arda tık", "Vuruş zinciri: üçüncüsü yere serer"],
	["F", "Darbeyi karşıla (pençe parlayınca)"],
	["Sol tık (basılı)", "Farenin peşinden koş"],
	["W A S D", "Koş"],
	["Shift (basılı)", "Daha hızlı koş · at depar atar"],
	["R", "Yürümeye · koşmaya geç"],
	["Boşluk", "Takla at, darbeden kaç · attan in"],
	["Shift + sol tık", "Düşman yakındayken yerinde vuruş"],
	["Sağ tık", "Kemik mızrağı"],
	["1", "Yakındaki cesetten iskelet kaldır"],
	["2", "Kemik golemini çağır (kazanılınca)"],
	["X", "Köz atını çağır · gönder"],
	["B", "Kıyıda kayıkçıyı çağır · kayıktan in"],
	["Sol tuşla sürükle · Q E", "Kamerayı döndür"],
	["Tekerlek", "Yakınlaş · uzaklaş"],
	["V", "Kamera: izometrik / omuz üstü"],
	["M", "Dünya haritası · yol tarifi"],
	["Esc", "Bu menü · konuşmayı geç"],
]
const KEY_COLOR := Color(1.0, 0.62, 0.4) # köz


func _ready() -> void:
	for line: Array in KEYS:
		for i in 2:
			var label := Label.new()
			label.text = line[i]
			if i == 0:
				label.add_theme_color_override("font_color", KEY_COLOR)
			$Duzen/Liste.add_child(label)
	$Duzen/Geri.pressed.connect(close)
	visibility_changed.connect(func() -> void:
		if is_visible_in_tree():
			$Duzen/Geri.grab_focus())


func close() -> void:
	visible = false
	closed.emit()
