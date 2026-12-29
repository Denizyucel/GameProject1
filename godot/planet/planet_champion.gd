# Altın Şampiyon ve kemik golemi (yan görev zinciri, Act I). planet_world.gd "Sampiyon" düğümü olarak ekler. Akış:
#   1. Sisli Orman'da yolun kenarında Altın Şampiyon (enemies/enemy.gd champion). Yaklaşınca görev açılır.
#   2. Mührü kırılınca altın anahtar düşer (items/golden_key.gd); alınınca görev rün halkasını gösterir.
#   3. Sessizlik Manastırı'nın önünde altın mühürle kapatılmış rün halkası (planet_rune_circle.gd). Anahtarla gelince Ruh Kıran
#      büyü yapar, mühür kırılır, kemik golemi kalkar ve 2 tuşuyla çağırma hakkı kazanılır (planet_world.gd).
# Halkaya anahtarsız gelinirse Ruh Kıran bunu söyler ve şampiyonun görevi (haritadaki yeriyle) açılır.
# Eski haritadaki gotik bina, kapı ve X'in mektubu burada yok (mektup Yanık Kütüphane'de: planet_letter.gd).

class_name PlanetChampion
extends Node3D

const GOLDEN_KEY := preload("res://items/golden_key.gd")
const FOREST := ["Coldharbour", "Sessizlik Manastırı"]
const CHAMPION_AT := 0.33 # yolun neresinde
const CHAMPION_SIDE := Vector2(9, 0) # yolun sağına (m): isteyen uzağından geçebilir
const CIRCLE_SIDE := Vector2(-14, -4) # manastırın ortasından (sağ, ileri): izometrik kameradan yana, mezarların arasındaki boşluk
const PLACE_RANGE := 140.0
const NOTICE := 14.0
const CIRCLE_REACH := 2.4
const AWAY := 6.0 # halkadan bu kadar uzaklaşıp yeniden gelince sözünü yineler
const KEY_DISTANCE := 1.4
const RITE_MOMENT := 0.5 # golem büyünün bu anında kalkar
const TARGET_GROUP := "gorev_hedefi"

const CHAMPION_QUEST := "sampiyon"
const CHAMPION_TITLE := "Altın Şampiyon'un mührünü kır"
const SEEN_LINE := "Bu ötekilerden farklı. Altın onu daha sıkı sarmış."
const DOWN_LINE := "Mührünün içinde bir şey vardı… bir anahtar."
const CIRCLE_QUEST := "golem"
const CIRCLE_TITLE := "Altın anahtarı rün halkasına götür"
const KEY_LINE := "X'in altını. Sessizlik Manastırı'nda kilitlediği bir şey var."
const LOCKED_LINE := "X bu halkayı altın bir mühürle kapatmış. Anahtarı ormandaki o iri olanda."
const RITE_LINE := "Halkanın altında kemikler var… X onları buraya bağlamış. Çözeyim."
const GOLEM_LINE := "Yüzlerce kemik, tek beden. Kimse onları zorlamadı; kendileri kalktı."
const GOLEM_HINT := "Yeni büyü: Kemik Golemi (2 tuşu)"

var world: Node3D # planet_world.gd
var story: PlanetStory
var champion: PlanetEnemy
var champion_placed := false
var champion_spot := Node3D.new() # şampiyon henüz konmamışken haritada gösterilecek yeri
var circle := PlanetRuneCircle.new()
var has_key := false
var rite_done := false
var near_circle := false


func _ready() -> void:
	add_child(champion_spot)
	champion_spot.position = world.planet.surface_point(story.route_spot(FOREST[0], FOREST[1], CHAMPION_AT, CHAMPION_SIDE))
	var up := story.route_spot(FOREST[0], FOREST[1], 1.0, CIRCLE_SIDE)
	circle.name = "RunHalkasi"
	circle.basis = PlanetMove.surface_basis(up, Vector3.FORWARD)
	circle.position = world.planet.surface_point(up)
	add_child(circle)


func _process(_delta: float) -> void:
	var player: PlanetPlayer = world.player
	if not champion_placed and near(champion_spot, PLACE_RANGE):
		place_champion()
	if champion_alive() and player.alive and near(champion, NOTICE) and not world.quests.quests.has(CHAMPION_QUEST):
		world.quests.start(CHAMPION_QUEST, CHAMPION_TITLE)
		world.hud.say(SEEN_LINE)
	var hunting: bool = world.quests.is_open(CHAMPION_QUEST)
	story.set_target(champion_spot, hunting and not champion_placed)
	if champion_alive():
		story.set_target(champion, hunting)
	story.set_target(circle, has_key and not rite_done)
	watch_circle(player)


func place_champion() -> void:
	champion_placed = true
	champion = world.add_enemy(champion_spot.global_position.normalized(), world.ENEMY_SCENE, func(enemy: PlanetEnemy) -> void:
		enemy.champion = true
		enemy.name = "AltinSampiyon")
	champion.seal_broken.connect(on_champion_down)


func on_champion_down(_enemy: Node3D) -> void:
	story.set_target(champion, false)
	world.quests.start(CHAMPION_QUEST, CHAMPION_TITLE) # yaklaşmadan mızrakla kırıldıysa da açılıp bitsin
	world.quests.finish(CHAMPION_QUEST)
	world.hud.say(DOWN_LINE)
	var from := champion.direction
	var aside := PlanetMove.tangent(from, world.player.global_position - champion.global_position) * KEY_DISTANCE
	var landing: Vector3 = world.free_spot((from * world.planet.radius + aside).normalized())
	var key: GoldenKey = GOLDEN_KEY.new()
	key.basis = PlanetMove.surface_basis(landing, aside)
	world.add_child(key)
	key.drop(world.planet.surface_point(from) + from * 0.8, world.planet.surface_point(landing))
	key.picked.connect(on_key)


func on_key() -> void:
	has_key = true
	world.quests.start(CIRCLE_QUEST, CIRCLE_TITLE)
	world.hud.say(KEY_LINE)


func watch_circle(player: PlanetPlayer) -> void:
	if near_circle and not near(circle, AWAY):
		near_circle = false
	if rite_done or near_circle or story.talking or not player.alive or player.is_busy() or not near(circle, CIRCLE_REACH):
		return
	if player.ride.mounted():
		player.ride.get_off()
		return
	near_circle = true
	if has_key:
		open_circle(player)
		return
	world.hud.say(LOCKED_LINE)
	world.quests.start(CHAMPION_QUEST, CHAMPION_TITLE)


func open_circle(player: PlanetPlayer) -> void:
	rite_done = true
	world.hud.say(RITE_LINE)
	var duration := player.start_cast(circle.global_position)
	if duration > 0:
		await get_tree().create_timer(duration * RITE_MOMENT).timeout
	circle.open()
	world.has_golem = true
	world.spawn_golem(circle.global_position.normalized())
	world.quests.finish(CIRCLE_QUEST)
	world.hud.say(GOLEM_LINE)
	world.hud.whisper(GOLEM_HINT)


## Kayıt için (planet_save.gd): şampiyonun mührü kırıldı mı, halka açıldı mı
func progress() -> Dictionary:
	return {"down": world.quests.is_done(CHAMPION_QUEST), "rite": rite_done}


func restore(saved: Dictionary) -> void:
	champion_placed = saved.get("down", false)
	rite_done = saved.get("rite", false)
	has_key = champion_placed # anahtar yerde kalmış olsa da onundur: yeniden düşmez
	if rite_done:
		circle.stand_open()
		world.has_golem = true # büyünün ortasında çıkıldıysa da
		if world.quests.is_open(CIRCLE_QUEST):
			world.quests.finish(CIRCLE_QUEST)
	elif has_key:
		world.quests.start(CIRCLE_QUEST, CIRCLE_TITLE)


func champion_alive() -> bool:
	return is_instance_valid(champion) and champion.alive


func near(what: Node3D, distance: float) -> bool:
	return what.global_position.distance_to(world.player.global_position) < distance
