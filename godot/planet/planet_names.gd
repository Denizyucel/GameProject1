# Unutulan İsimler görevi gezegende (Act I rotası): kütüphanenin yangınından rüzgârla savrulmuş beş kayıt sayfası, yolun
# biraz dışında (küçük haritada nabız atan köz noktası). Sayfanın kendisi items/name_page.gd. İlki alınınca görev açılır;
# her birinde Ruh Kıran adı ve son sözü okur; beşincide en fazla can REWARD kadar artar.
# planet_world.gd "IsimSayfalari" düğümü olarak ekler. Sayfalar oyuncu yaklaşınca konur (uzakta yapılar bilinmiyor).

class_name PlanetNames
extends Node3D

const PAGE := preload("res://items/name_page.gd")
const QUEST := "isimler"
const TITLE := "Unutulan İsimler"
const REWARD := 10.0
const DONE_LINE := "Beş isim daha. Derimde hâlâ yer var."
const DONE_PAUSE := 4.2 # son sayfanın sözünden sonra (saniye)
const PLACE_RANGE := 120.0 # oyuncu bu kadar yaklaşınca konur (m)
const CHECK_EVERY := 0.5
## Her sayfa: at = [nereden, nereye, yolun neresinde (0..1)] + yolun (sağına, ilerisine) metre
const PAGES := [
	# Harabenin çıkışında, yıkık duvarların önünde
	{"at": [PlanetStory.START, "Coldharbour", 0.0], "side": Vector2(9, 21), "person": "Taşçı Oruç", "line": "«Duvarımı bitiremedim.» Duvarı hâlâ yolun kenarında duruyor."},
	# Kül Yolu'nun tepesinden inerken, rüzgârlı sırtta
	{"at": [PlanetStory.START, "Coldharbour", 0.42], "side": Vector2(-12, 0), "person": "Değirmenci Ferhan", "line": "«Unutulmaktan korkuyorum.» Unutmadım."},
	# Köyde, bir evin kapısının önünde
	{"at": [PlanetStory.START, "Coldharbour", 1.0], "side": Vector2(20, 11), "person": "Mira, ebe", "line": "«Kızımın doğumunu görmeden gitmem.» Gördü, sonra gitti."},
	# Sisli Orman'ın ortası
	{"at": ["Coldharbour", "Sessizlik Manastırı", 0.68], "side": Vector2(12, 0), "person": "Ela, yedi yaşında", "line": "«Karanlıkta yanımda kalır mısın?» Kaldım."},
	# Yüzbaşı'dan önceki son sayfa
	{"at": ["Sessizlik Manastırı", "Son Işık Feneri", 0.62], "side": Vector2(-11, 0), "person": "Adı yanmış", "line": "Tek satır kalmış: «Kardeşine iyi bak.»"},
]

var world: Node3D # planet_world.gd
var story: PlanetStory
var waiting: Array = [] # henüz konmamış: [yeri (yön), PAGES'teki sırası]
var taken: Array = [] # alınmış sayfalar (PAGES'teki sıraları)
var check_left := 0.0


func _ready() -> void:
	for i in PAGES.size():
		var at: Array = PAGES[i]["at"]
		waiting.append([story.route_spot(at[0], at[1], at[2], PAGES[i]["side"]), i])


func _process(delta: float) -> void:
	check_left -= delta
	if check_left > 0:
		return
	check_left = CHECK_EVERY
	for spot: Array in waiting.duplicate():
		if world.player.direction.distance_to(spot[0]) * world.planet.radius < PLACE_RANGE:
			waiting.erase(spot)
			place_page(spot[0], spot[1])


## Kayıttan: bunlar alınmış
func restore(saved: Array) -> void:
	taken = saved.map(func(i: Variant) -> int: return int(i))
	waiting = waiting.filter(func(spot: Array) -> bool: return not spot[1] in taken)


func place_page(at: Vector3, index: int) -> void:
	var spec: Dictionary = PAGES[index]
	var page: NamePage = PAGE.new()
	page.on_planet = true
	page.person = spec["person"]
	page.line = spec["line"]
	var up: Vector3 = world.free_spot(at)
	page.basis = PlanetMove.surface_basis(up, Vector3.FORWARD)
	page.position = world.planet.surface_point(up)
	add_child(page)
	page.picked.connect(on_picked.bind(index))


func on_picked(page: NamePage, index: int) -> void:
	taken.append(index)
	world.quests.start(QUEST, TITLE, PAGES.size())
	world.quests.advance(QUEST)
	world.hud.say("%s. %s" % [tr(page.person), tr(page.line)])
	if world.quests.is_done(QUEST):
		world.player.raise_max_health(REWARD)
		await get_tree().create_timer(DONE_PAUSE).timeout
		world.hud.say(DONE_LINE)
