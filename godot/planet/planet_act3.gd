# Act III: Unutulan Anılar (Hikaye.md). X'in sorusundan ("neden yaktığımı hiç merak ettin mi?") sonra Ruh Kıran, Ravensgate'in
# 230 m ötesindeki çocukluk evine, Sis Kulübesi'ne döner. Yaklaştıkça sis basar (planet_light.gd mist), evin çevresinde zaman
# durmuştur. Üç iz bulunur (salıncak, boy çizgileri, annelerinin mezarı); üçüncüden sonra yer sarsılır, evin altındaki kapı
# açılır: Hafıza Mahzeni'nin girişi. Eşyalar planet_home.gd'de. Kapağın ağzına gelince ekran kararır, mahzene inilir
# (planet_vault.gd; gezegenin başka bir köşesinde); merdivenine dönünce yine evin önüne çıkılır. İskeletler ve golem de geçer.
# Salonun ortasına varınca middle_reached: üç donmuş anı başlar (planet_memories.gd), sonra Ayna Tayfı (planet_reflection.gd).
# O yenilince mahzenden çıkılır: sis çekilmiştir, ufukta X'in kulesi yükselir (planet_tower.gd): Act IV'ün bağı.
# planet_world.gd "Perde3" diye ekler; Altın Engizisyoncu'nun olayı bitince (planet_inquisition.gd ended) begin().

class_name PlanetActThree
extends Node3D

signal middle_reached
signal tower_risen(tower: PlanetTower)

const FROM := "Ravensgate"
const HOUSE := "Sis Kulübesi"
const QUEST := "act3-ev"
const TITLE := "Çocukluk evine, Sis Kulübesi'ne dön"
const START_WAIT := 6.5 # X'in sorusundan sonra (sn)
const START_LINE := "Merak ettim. Her gece. Cevap da hep aynı yerde duruyor… evimizde."
const PATROL_AT := 0.4 # yolun burasında (0..1) sahipsiz kalmış bir devriye
const PATROL := 3
const MIST_FROM := 150.0 # sis eve bu kadar kala başlar (m)
const MIST_FULL := 50.0
const ACT_TITLE := ["Act III", "Unutulan Anılar"]
const ACT_COLOR := Color(0.72, 0.84, 1.0)
const TITLE_RANGE := 88.0
const BUILD_RANGE := 170.0 # evin çevresindekiler konur (m)
const ARRIVED := 19.0
const ARRIVAL_LINE := "Işıklar yanıyor. Oysa bu evde yıllardır kimse yaşamıyor."
const CLUE_QUEST := "act3-izler"
const CLUE_TITLE := "Evin çevresinde geçmişin izlerini ara"
const CLUE_LINES := {
	"salincak": "Salıncağımız… Havada asılı kalmış. Yapraklar da. Burada zaman durmuş.",
	"cizgiler": "Annem boyumuzu buraya çizerdi. İkimiz hep aynı boydaydık. Son çizgi, dokuz yaşımızdan.",
	"mezar": "Anne. Taşını ben diktim. Kardeşim o gün gelmedi… Nerede olduğunu hiç söylemedi.",
}
const HATCH_WAIT := 5.0 # son sözden sonra kapı açılır (sn)
const HATCH_QUEST := "act3-kapi"
const HATCH_TITLE := "Evin altında açılan kapıya bak"
const HATCH_LINE := "Evin altında bir kapı… Bizim hiç bodrumumuz olmadı."
const HATCH_RANGE := 2.2 # kapağın ağzına (m)
const VOICE_LINE := "«Beth… Sen de görüyor musun?»"
const VOICE_TIME := 4.5
const ANSWER_LINE := "Bu onun sesi. Çocukluk sesi."
const DOWN_QUEST := "act3-inis"
const DOWN_TITLE := "Evin altındaki basamaklardan in"
const DOWN_RANGE := 1.5 # kapağın ağzına bu kadar yaklaşınca inilir (m)
const UP_RANGE := 0.9 # mahzenin merdivenine
const FADE := 0.9
const VAULT_TITLE := ["Evin altında", "Hafıza Mahzeni"]
const VAULT_QUEST := "act3-mahzen"
const VAULT_QUEST_TITLE := "Mahzenin ortasına ilerle"
const ENTER_LINE := "Bu kadar kitap… Hepsi havada asılı. Burada da zaman durmuş."
const MIDDLE_RANGE := 5.5
const CLOCK_LINE := "Saat üçü on geçe durmuş. Annemin öldüğü saat."
const CHILD_LINE := "«Buradayım, Beth. Hiç gitmedim.»"
const WINGS_LINE := "Üç kanat, üç ışık. Her birinde bir anı donmuş."

var world: Node3D # planet_world.gd
var story: PlanetStory
var home: PlanetHome
var running := false
var patrol_placed := false
var titled := false
var vault: PlanetVault
var memories: PlanetMemories
var reflection: PlanetReflection
var tower: PlanetTower
var remembered_before := 0 # kayıttan: mahzene inmeden önce hatırlanmış anı sayısı
var inside := false # mahzende mi
var moving := false # iniyor / çıkıyor
var target := Node3D.new() # evin yeri: küçük harita gösterir


func _ready() -> void:
	target.name = "Hedef"
	add_child(target)
	target.global_position = world.planet.surface_point(story.places[HOUSE])


func begin() -> void:
	if running:
		return
	await get_tree().create_timer(START_WAIT).timeout
	running = true
	QuestLog.active.start(QUEST, TITLE)
	world.hud.say(START_LINE)


func _physics_process(delta: float) -> void:
	if not running or moving:
		return
	var player: PlanetPlayer = world.player
	if inside:
		look_in_vault()
		memories.watch(delta)
		reflection.watch()
		return
	var left: float = player.direction.distance_to(story.places[HOUSE]) * world.planet.radius
	world.light.mist = 0.0 if reflection and reflection.over else 1.0 - smoothstep(MIST_FULL, MIST_FROM, left)
	if not patrol_placed:
		patrol_placed = true
		story.place_group(story.route_spot(FROM, HOUSE, PATROL_AT, Vector2.ZERO), PATROL)
	if home == null and left < BUILD_RANGE:
		build_home()
	if not titled and left < TITLE_RANGE:
		titled = true
		PlanetActTwo.show_title(world.hud, ACT_TITLE, ACT_COLOR)
	var walking := QuestLog.active.is_open(QUEST)
	story.set_target(target, walking)
	if walking:
		QuestLog.active.retitle(QUEST, TITLE + story.way_to(story.places[HOUSE]))
		if left < ARRIVED and home:
			arrive()
	elif home:
		look_around()


func build_home() -> void:
	home = PlanetHome.new()
	home.name = "Ev"
	home.world = world
	home.house = story.places[HOUSE]
	add_child(home)
	if not home.found_house:
		home.queue_free() # yapılar henüz kurulmadı: sonra yeniden dene
		home = null


func arrive() -> void:
	QuestLog.active.retitle(QUEST, TITLE)
	QuestLog.active.finish(QUEST)
	world.player.spawn_direction = world.player.direction
	world.hud.say(ARRIVAL_LINE)
	world.camera.face_ahead(home.place.basis.x) # izlerin üçü de evin bu yanından görünür
	QuestLog.active.start(CLUE_QUEST, CLUE_TITLE, CLUE_LINES.size())


func look_around() -> void:
	var player: PlanetPlayer = world.player
	if QuestLog.active.is_open(CLUE_QUEST):
		for clue: PlanetHome.Clue in home.clues:
			story.set_target(clue, not clue.found)
			if not clue.found and player.alive and clue.global_position.distance_to(player.global_position) < clue.reach:
				clue.found = true
				story.set_target(clue, false)
				world.hud.say(CLUE_LINES[clue.key])
				QuestLog.active.advance(CLUE_QUEST)
				if QuestLog.active.is_done(CLUE_QUEST):
					open_hatch()
	elif QuestLog.active.is_open(HATCH_QUEST) and home.hatch_mouth().distance_to(player.global_position) < HATCH_RANGE:
		QuestLog.active.finish(HATCH_QUEST)
		story.set_target(home.hatch, false)
		world.hud.whisper(VOICE_LINE, VOICE_TIME)
		await get_tree().create_timer(VOICE_TIME).timeout
		world.hud.say(ANSWER_LINE)
		QuestLog.active.start(DOWN_QUEST, DOWN_TITLE)
	elif QuestLog.active.is_open(DOWN_QUEST) or QuestLog.active.is_done(DOWN_QUEST):
		story.set_target(home.hatch, QuestLog.active.is_open(DOWN_QUEST))
		if player.alive and not player.is_busy() and home.hatch_mouth().distance_to(player.global_position) < DOWN_RANGE:
			if player.ride.mounted():
				player.ride.send_away() # merdivenden atla inilmez
			else:
				go_down()


func open_hatch() -> void:
	world.player.spawn_direction = world.player.direction
	await get_tree().create_timer(HATCH_WAIT).timeout
	home.open_hatch()
	await get_tree().create_timer(1.6).timeout
	world.hud.say(HATCH_LINE)
	QuestLog.active.start(HATCH_QUEST, HATCH_TITLE)
	story.set_target(home.hatch, true)


## Mahzene in. İlk inişte mahzen karanlıkta kurulur
func go_down() -> void:
	var first := QuestLog.active.is_open(DOWN_QUEST)
	QuestLog.active.finish(DOWN_QUEST)
	story.set_target(home.hatch, false)
	await cross(enter_vault)
	if first:
		PlanetActTwo.show_title(world.hud, VAULT_TITLE, ACT_COLOR)
		QuestLog.active.start(VAULT_QUEST, VAULT_QUEST_TITLE)
		await get_tree().create_timer(4.5).timeout
		if not QuestLog.active.is_done(VAULT_QUEST):
			world.hud.say(ENTER_LINE)


func enter_vault() -> void:
	if vault == null:
		vault = PlanetVault.new()
		vault.name = "Mahzen"
		vault.world = world
		add_child(vault)
		memories = PlanetMemories.new()
		memories.name = "Anilar"
		memories.world = world
		memories.vault = vault
		memories.already = remembered_before
		add_child(memories)
		middle_reached.connect(memories.begin)
		reflection = PlanetReflection.new()
		reflection.name = "Ayna"
		reflection.world = world
		reflection.vault = vault
		add_child(reflection)
		memories.remembered.connect(reflection.begin)
	inside = true
	world.light.vault = true
	show_outside(false)
	world.hud.get_node("Harita").cave = true
	world.stand(vault.spot("entry"), -vault.place.basis.z)


## Kaç anı hatırlandı (kayıt için)
func remembered_count() -> int:
	return maxi(memories.next, memories.already) if memories else remembered_before


func go_up() -> void:
	var first_time := reflection.over and tower == null
	reflection.forget_target()
	story.set_target(vault.center, false)
	story.set_target(memories.target, false)
	await cross(func() -> void:
		inside = false
		world.light.vault = false
		show_outside(true)
		world.hud.get_node("Harita").cave = false
		world.light.mist = 0.0 if reflection.over else 1.0
		if first_time:
			add_tower()
		var away := home.hatch.global_basis.z # evden uzağa
		world.stand((home.hatch_mouth() + away * 3.0).normalized(), away))
	if first_time:
		reflection.finish_leaving()
		await tower.reveal()
		tower_risen.emit(tower)


func add_tower() -> void:
	tower = PlanetTower.new()
	tower.name = "Kule"
	tower.world = world
	add_child(tower)


## Ekran kararır, change oyuncuyu taşır, iskeletler yanına gelir, ekran açılır
func cross(change: Callable) -> void:
	moving = true
	var party: PlanetActTwo = world.get_node("Perde2")
	party.control(false)
	world.player.set_walking(false)
	await world.hud.fade(1.0, FADE)
	change.call()
	world.camera.face_now(world.player.facing)
	party.land_minions()
	for i in 3: # ışık ve sis yeni yere göre kurulsun
		await get_tree().process_frame
	party.control(true)
	moving = false
	world.hud.fade(0.0, FADE)


## Mahzendeyken dışarısı (orman, evler, ot) zaten görünmüyor: çizilmesin (kare başına ~1.5 ms). Engelleri durur
func show_outside(on: bool) -> void:
	for title in ["Dekor", "Yapilar", "Otlar"]:
		(world.get_node(title) as Node3D).visible = on


func look_in_vault() -> void:
	var player: PlanetPlayer = world.player
	var here := player.global_position
	var open := QuestLog.active.is_open(VAULT_QUEST)
	story.set_target(vault.center, open)
	if open and here.distance_to(vault.center.global_position) < MIDDLE_RANGE:
		QuestLog.active.finish(VAULT_QUEST)
		reach_middle()
	elif not reflection.fighting() and player.alive and not player.is_busy() and here.distance_to(vault.on_floor(Vector2(vault.details["exit"][0], vault.details["exit"][1]))) < UP_RANGE:
		go_up()


func reach_middle() -> void:
	world.hud.say(CLOCK_LINE)
	await get_tree().create_timer(5.0).timeout
	world.hud.whisper(CHILD_LINE, VOICE_TIME)
	await get_tree().create_timer(VOICE_TIME).timeout
	world.hud.say(WINGS_LINE)
	middle_reached.emit()


## İzler bulunmuş, kapak açık, önünde (planet_world.gd start_act = 6)
func skip_to_hatch() -> void:
	running = true
	patrol_placed = true
	titled = true
	world.stand(story.places[HOUSE], -PlanetMove.tangent(story.places[HOUSE], story.places[FROM] - story.places[HOUSE]))
	build_home()
	for quest: Array in [[QUEST, TITLE], [CLUE_QUEST, CLUE_TITLE], [HATCH_QUEST, HATCH_TITLE]]:
		QuestLog.active.start(quest[0], quest[1])
		QuestLog.active.finish(quest[0])
	for clue in home.clues:
		clue.found = true
	home.open_at_once()
	var away := home.hatch.global_basis.z
	world.stand((home.hatch_mouth() + away * 4.0).normalized(), -away)
	world.camera.face_now(-away)
	QuestLog.active.start(DOWN_QUEST, DOWN_TITLE)


## Üç anı da hatırlanmış, mahzenin girişinde: Ayna Tayfı'nın önü (planet_world.gd start_act = 7)
func skip_to_mirror() -> void:
	skip_to_hatch()
	enter_vault()
	world.camera.face_now(world.player.facing)
	QuestLog.active.finish(DOWN_QUEST)
	QuestLog.active.start(VAULT_QUEST, VAULT_QUEST_TITLE)
	QuestLog.active.finish(VAULT_QUEST)
	memories.skip()
	reflection.begin()


## Act III bitmiş, kule kurulmuş (planet_act4.gd skip_to_start, start_act = 8). Mahzene inilmez: Ayna Tayfı yenilmiş
func skip_to_end() -> void:
	for quest: Array in [[QUEST, TITLE], [CLUE_QUEST, CLUE_TITLE], [HATCH_QUEST, HATCH_TITLE], [PlanetReflection.LEAVE_QUEST, PlanetReflection.LEAVE_TITLE]]:
		QuestLog.active.start(quest[0], quest[1])
		QuestLog.active.finish(quest[0])
	add_tower()
