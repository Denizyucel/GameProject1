# Tam ekran seçimi: iki menüdeki düğme bunu kullanır, seçim user://ayarlar.cfg'de kalır (oyun kaydından ayrı).

class_name ScreenSetting

const PATH := "user://ayarlar.cfg"


static func is_full() -> bool:
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]


static func toggle() -> void:
	var full := not is_full()
	apply(full)
	var file := ConfigFile.new()
	file.load(PATH)
	file.set_value("ekran", "tam", full)
	file.save(PATH)


static func apply(full: bool) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if full else DisplayServer.WINDOW_MODE_WINDOWED)


## Oyun açılırken: son seçim (hiç seçilmediyse pencere olduğu gibi kalır)
static func restore() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) == OK and file.get_value("ekran", "tam", false) and not is_full():
		apply(true)


static func label() -> String:
	return "Tam ekran: Açık" if is_full() else "Tam ekran: Kapalı"
