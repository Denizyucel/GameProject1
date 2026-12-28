# X'in mektubu (Act I, Yanık Kütüphane): mühürleri çaldığı gece kaidenin üstüne, onların yerine bıraktığı kâğıt. Salona
# girince görev açılır; Ruh Kıran kaidenin yanına gelince mektubu kendiliğinden alır: ekran kararır, oyun durur, mektup
# okunur; kapanınca görev biter, altındaki kırık gümüş mühür en fazla manayı REWARD kadar artırır.
# Kâğıdın kendisi items/name_page.gd (isim sayfalarıyla aynı; ışığı altın: X'in rengi).
# planet_story.gd "Mektup" düğümü olarak ekler. Metni Claude yazdı; değiştirilebilir.

class_name PlanetLetter
extends Node3D

const PAGE := preload("res://items/name_page.gd")
const QUEST := "mektup"
const TITLE := "Yanık Kütüphane'de X'in izini ara"
const DAIS := "muhur-kaidesi" # library.json'daki adı
const REACH := 1.9 # kaidenin ortasına bu kadar yaklaşınca alınır (m); kaidenin kendisi 1.15 m'ye kadar yaklaştırıyor
const QUEST_RANGE := 11.0 # bu kadar yaklaşınca görev açılır (m); doğuş ~18 m uzakta, yani salona girerken
const GOLD := Color(1.0, 0.72, 0.28)
const NOTE_TITLE := "Yarım kalan bir mektup"
const NOTE_TEXT := """Beth,

Onun son gecesinde ellerini tuttum. Sen «vakti geldi» dedin, ben «henüz değil». Acısını dindiremedim; sen ise onu uğurlamaya hazırdın.

Mühürleri alıyorum. Onları ters çevireceğim. Artık kimse gitmek zorunda kalmayacak, kimse arkasında ağlayan birini bırakmayacak.

Anlamayacağını biliyorum. Ama bir gün, sen de yorulduğunda, bana teşekkür edeceksin.

— X"""
const REWARD := 20.0
const REWARD_LINE := "Altında kırık bir gümüş mühür… işine yaramamış. Elimde hâlâ ılık."
const REWARD_HINT := "Gümüş mühür: en fazla mana +%d"

var world: Node3D # planet_world.gd
var library: PlanetLibrary
var page: NamePage


func _ready() -> void:
	for item: Array in PlanetObjects.library_details()["furniture"]:
		if item[0] == DAIS:
			page = PAGE.new()
			page.name = "Kagit"
			page.on_planet = true
			page.glow = GOLD
			page.pickup_radius = REACH
			page.position = library.on_floor(Vector3(item[1], library.tops[DAIS], item[2]))
			page.basis = PlanetMove.surface_basis(page.position.normalized(), library.place.basis.z)
			add_child(page)
			page.picked.connect(func(_page: NamePage) -> void: read())


func _process(_delta: float) -> void:
	if world.player.global_position.distance_to(page.global_position) < QUEST_RANGE:
		world.quests.start(QUEST, TITLE)
		page.add_to_group(PlanetStory.TARGET_GROUP) # küçük haritada hedef halkası
		set_process(false)


func read() -> void:
	set_process(false)
	page.remove_from_group(PlanetStory.TARGET_GROUP)
	var player: PlanetPlayer = world.player
	stop(player)
	await world.hud.fade(1.0, 0.6)
	stop(player) # kararırken tıklanmış olabilir
	get_tree().paused = true
	world.hud.show_note(NOTE_TITLE, NOTE_TEXT)
	await world.hud.note_closed
	get_tree().paused = false
	await world.hud.fade(0.0, 0.6)
	world.quests.start(QUEST, TITLE)
	world.quests.finish(QUEST)
	player.raise_max_mana(REWARD)
	world.hud.say(REWARD_LINE)
	world.hud.whisper(tr(REWARD_HINT) % REWARD)


## Kayıttan: mektup alınmış
func skip() -> void:
	set_process(false)
	page.queue_free()


func stop(player: PlanetPlayer) -> void:
	player.target = Vector3.ZERO
	player.path.clear()
	player.holding = false
