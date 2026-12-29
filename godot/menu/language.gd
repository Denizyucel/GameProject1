# Oyunun dili: Türkçe ya da İngilizce. İki menüdeki "Dil / Language" düğmesi bunu kullanır, seçim user://ayarlar.cfg'de kalır.
# Kodda ve sahnelerde yazılar Türkçe durur; İngilizceleri godot/ceviri/metinler.csv'de (Türkçesi "keys", İngilizcesi "en" sütununda).
# Godot etiketlere verilen yazıyı tabloda kendisi arar, yani düz bir yazı için kod gerekmez. Parçalardan kurulan yazıda
# ("%s · %d dk" gibi) her parça ayrı çevrilir: düğümde tr(...), static fonksiyonda Language.of(...).
# Tabloda olmayan yazı Türkçe görünür; eksikleri bulmak: node tools/text/check.mjs

class_name Language

const TURKISH := "tr"
const ENGLISH := "en"


## Oyun açılırken: son seçim
static func restore() -> void:
	var file := ConfigFile.new()
	file.load(ScreenSetting.PATH)
	TranslationServer.set_locale(file.get_value("dil", "secim", first()))


## Hiç seçilmediyse: bilgisayar Türkçeyse ya da Türkiye'ye ayarlıysa Türkçe, değilse İngilizce
static func first() -> String:
	return TURKISH if OS.get_locale_language() == "tr" or "_TR" in OS.get_locale() else ENGLISH


static func toggle() -> void:
	var next := ENGLISH if TranslationServer.get_locale().begins_with(TURKISH) else TURKISH
	TranslationServer.set_locale(next)
	var file := ConfigFile.new()
	file.load(ScreenSetting.PATH)
	file.set_value("dil", "secim", next)
	file.save(ScreenSetting.PATH)


static func of(text: String) -> String:
	return TranslationServer.translate(text)


## Görev satırı: yalnızca başlık çevrilir, iki boşluktan sonraki "↗ 380 m" ya da "2 / 5" olduğu gibi kalır
static func quest(row: String) -> String:
	var cut := row.find("  ")
	return of(row) if cut < 0 else of(row.left(cut)) + row.substr(cut)
