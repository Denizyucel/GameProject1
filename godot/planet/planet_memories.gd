# Üç donmuş anı (Act III, Hafıza Mahzeni; Hikaye.md): çocuk ikizler, annenin son gecesi, X'in ilk altın mührü (bir gün geç).
# Sırayla: batı, kuzey, doğu kanadı. Halkaya gelince oyuncu durur, zaman akar (havadaki kitaplar düşer, figürler aydınlanır),
# anı konuşur; bitince gölgeler uyanır. Gölgeler dağılınca anı huzura kavuşur, sıradakine geçilir. Üçü bitince remembered:
# Ayna Tayfı başlar (planet_reflection.gd). Sözleri Claude yazdı; değiştirilebilir.
# planet_act3.gd mahzenle birlikte kurar; ortadaki sözlerden sonra (middle_reached) begin().

class_name PlanetMemories
extends Node3D

signal remembered

const QUEST := "act3-anilar"
const TOUCH := 3.1 # halkanın ortasına bu kadar yaklaşınca (m)
const WAKE_TIME := 1.8 # zaman akarken bakılan süre, konuşmadan önce (sn)
const LOOK_ASIDE := 0.6 # TPS kamerasının yana kayması (radyan)
const BLOCK := Vector2(1.35, 0.75) # figürlerin içinden geçilmesin (yarım genişlik, yarım derinlik)
const NOT_YET := "Bu anının ışığı sönük. Önce ötekine bakmalıyım."
const SHADES_TITLE := "Uyanan gölgeleri dağıt"
const SHADES_LINE := "Zaman yeniden akıyor… Gölgeler de uyandı."
const LINE_TIME := 5.0
# Gölgelerin yerleri: halkanın ortasından (sağ, salona doğru) m
const SHADE_SPOTS := [Vector2(-3.0, 4.6), Vector2(3.0, 4.6), Vector2(0, 7.0), Vector2(-3.0, -3.4), Vector2(3.0, -3.4), Vector2(0, -4.2)]
# Figürler: [model, (sağ, salona doğru) m, dönüş (derece), silikliği]; spark: X'in avucundaki ışık [renk, boy];
# shades: gölge sayısı [golem kazanıldıysa, kazanılmadıysa]
const SCENES := [
	{
		"title": "Batı kanadındaki anıya dokun",
		"figures": [["cocuk-ruhkiran", Vector2(-0.62, -0.1), 25.0, 0.0], ["cocuk-x", Vector2(0.62, 0.25), -55.0, 0.0]],
		"spark": [Color(0.75, 0.86, 1.0), 0.45],
		"shades": [4, 3],
		"talk": [
			["Çocuk X", "Beth, bu kuş kıpırdamıyor. Onu uyandırabilir misin?"],
			["Çocuk Ruh Kıran", "Uyandıramam. Ama gidişine eşlik edebiliriz. Elimi tut."],
			["Çocuk X", "Hayır… O zaman ben öğrenirim. Kimse gitmesin diye."],
			["Ruh Kıran", "Dokuz yaşındaydık. O gün bir oyun sanmıştım."],
		],
		"after": "Kuşu birlikte gömdük. O bütün gece mezarının başında bekledi.",
	},
	{
		"title": "Kuzey kanadındaki anıya dokun",
		"figures": [["anne", Vector2(0, -0.45), 0.0, 0.0], ["cocuk-ruhkiran", Vector2(-0.95, 0.4), 130.0, 0.0], ["cocuk-x", Vector2(0.95, 0.5), -140.0, 0.0]],
		"spark": [],
		"shades": [5, 3],
		"talk": [
			["Anne", "Gelin, ikiniz de. Bu gece canım çok yanıyor… ama korkmuyorum."],
			["Çocuk Ruh Kıran", "Vakti geldi, anne. Yolu ben göstereceğim."],
			["Çocuk X", "Henüz değil! Bir gün daha… Bana yalnızca bir gün ver!"],
			["Anne", "Birbirinizin elini bırakmayın."],
			["Ruh Kıran", "Bıraktık, anne. O gece bıraktık."],
		],
		"after": "Saat üçü on geçiyordu. O odadan çıktığını görmedim bile.",
	},
	{
		"title": "Doğu kanadındaki anıya dokun",
		"figures": [["cocuk-x", Vector2(0, 0.55), 0.0, 0.0], ["anne", Vector2(0, -0.6), 0.0, 0.62]],
		"spark": [Color(1.0, 0.72, 0.28), 0.6],
		"shades": [6, 4],
		"talk": [
			["Çocuk X", "Buldum, anne! Işığı altına bağladım. Artık hiç acımayacak."],
			["Çocuk X", "Anne…? Neden cevap vermiyorsun?"],
			["Çocuk X", "Bir gün. Yalnızca bir gün geç kaldım."],
			["Ruh Kıran", "Cenazeye bu yüzden gelmedin. Onu kurtaracak şeyi yapıyordun."],
		],
		"after": "İlk mühür onun içindi. Sonra bütün dünyayı o bir günün yerine koydun, kardeşim.",
	},
]
const LAST_LINE := "Seni yok etmeye gelmedim. Seni uyandırmaya geliyorum."

var world: Node3D # planet_world.gd
var vault: PlanetVault
var memories: Array[PlanetMemory] = []
var next := -1 # sıradaki anı; -1: henüz başlamadı
var already := 0 # kayıttan: önceden hatırlanmış anılar
var busy := false # konuşuluyor
var fighting := false
var shades: Array[PlanetEnemy] = []
var target := Node3D.new()
var warned := 0.0


func _ready() -> void:
	target.name = "Hedef"
	add_child(target)
	for i in SCENES.size():
		var memory := PlanetMemory.new()
		memory.name = "Ani%d" % (i + 1)
		add_child(memory)
		var ground := vault.on_floor(ring(i))
		memory.global_transform = Transform3D(PlanetMove.surface_basis(ground.normalized(), vault.place.origin - ground), ground)
		for figure: Array in SCENES[i]["figures"]:
			memory.add_figure(figure[0], figure[1], figure[2], figure[3])
			if figure[0] == "cocuk-x" and SCENES[i]["spark"]:
				memory.add_spark(figure[1], figure[2], SCENES[i]["spark"][0], SCENES[i]["spark"][1])
		memories.append(memory)
		var frame := memory.global_basis
		world.objects.add_block([ground, frame.x, frame.z, frame.y, BLOCK.x, BLOCK.y, PlanetObjects.LIBRARY_LOW])


## Üçü de hatırlanmış gibi (planet_world.gd start_act = 7)
func skip() -> void:
	next = SCENES.size()
	for i in memories.size():
		vault.drop_books(i)
		memories[i].set_life(1.0)
	QuestLog.active.start(QUEST, "Üç anıyı hatırla")
	QuestLog.active.finish(QUEST)
	show_next()


## i. kanadın halkası, mahzenin (x, z)'siyle
func ring(i: int) -> Vector2:
	return Vector2(vault.details["wings"][i][0], vault.details["wings"][i][1])


func begin() -> void:
	next = already
	QuestLog.active.start(QUEST, SCENES[next]["title"], SCENES.size())
	for i in already:
		vault.drop_books(i)
		memories[i].set_life(1.0)
		QuestLog.active.advance(QUEST)
	show_next()


func show_next() -> void:
	for i in memories.size():
		memories[i].shine = 1.0 if i == next else 0.0
	if next < memories.size():
		target.global_position = memories[next].global_position


## Her fizik karesinde, oyuncu mahzendeyken (planet_act3.gd)
func watch(delta: float) -> void:
	if next < 0 or busy:
		return
	var player: PlanetPlayer = world.player
	warned = maxf(0.0, warned - delta)
	world.get_node("Hikaye").set_target(target, not fighting and next < memories.size())
	if fighting:
		if shades.all(func(shade: Variant) -> bool: return not is_instance_valid(shade) or not shade.alive):
			settle()
		return
	if not player.alive or player.is_busy():
		return
	for i in range(next, memories.size()):
		if player.global_position.distance_to(memories[i].global_position) < TOUCH:
			if i == next:
				wake(i)
			elif warned <= 0.0:
				warned = 12.0
				world.hud.say(NOT_YET)
			return


## Zaman akar: kitaplar düşer, figürler aydınlanır, anı konuşur, gölgeler uyanır
func wake(i: int) -> void:
	busy = true
	world.get_node("Hikaye").set_target(target, false)
	var player: PlanetPlayer = world.player
	var party: PlanetActTwo = world.get_node("Perde2")
	party.control(false)
	player.set_walking(false)
	player.facing = PlanetMove.tangent(player.direction, memories[i].global_position - player.global_position)
	player.apply_transform()
	if world.camera.third_person: # omzunun yanından: figürler sırtının arkasında kalmasın
		create_tween().tween_property(world.camera, "ahead", player.facing.rotated(player.direction, LOOK_ASIDE), WAKE_TIME * 0.6).set_trans(Tween.TRANS_SINE)
	PlanetCamera.shake(0.35)
	vault.drop_books(i)
	create_tween().tween_method(memories[i].set_life, 0.0, 1.0, WAKE_TIME).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(WAKE_TIME).timeout
	get_tree().paused = true
	player.animation_player.process_mode = Node.PROCESS_MODE_ALWAYS
	await world.hud.talk(SCENES[i]["talk"])
	player.animation_player.process_mode = Node.PROCESS_MODE_INHERIT
	get_tree().paused = false
	party.control(true)
	shades.clear()
	for k in int(SCENES[i]["shades"][0 if world.has_golem else 1]):
		var memory := memories[i]
		var spot: Vector2 = SHADE_SPOTS[k]
		shades.append(PlanetShade.make(world, (memory.global_transform * Vector3(spot.x, 0, spot.y)).normalized()))
	QuestLog.active.retitle(QUEST, SHADES_TITLE)
	world.hud.say(SHADES_LINE)
	PlanetCamera.shake(0.5)
	fighting = true
	busy = false


## Gölgeler dağıldı: anı huzura kavuştu
func settle() -> void:
	fighting = false
	var done := next
	next += 1
	world.hud.say(SCENES[done]["after"])
	for i in (1 if world.has_golem else 2):
		world.drop_potion(world.player.direction)
	var last := next == memories.size()
	QuestLog.active.retitle(QUEST, "Üç anıyı hatırla" if last else SCENES[next]["title"])
	QuestLog.active.advance(QUEST)
	show_next()
	if last:
		await get_tree().create_timer(LINE_TIME).timeout
		world.hud.say(LAST_LINE)
		await get_tree().create_timer(LINE_TIME).timeout
		remembered.emit()
