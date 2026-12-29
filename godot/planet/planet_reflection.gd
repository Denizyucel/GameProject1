# Act III'ün sonu: Hafıza Mahzeni'nin salonunda Ayna Tayfı (planet_mirror.gd). Üç anı bitince (planet_memories.gd remembered)
# görev "Salonun ortasına dön" açılır. Ortaya yürürken karşıdan biri aynı adımlarla gelir: Ruh Kıran'ın yansıması. Ortada
# buluşunca konuşurlar, dövüş başlar. İkinci evrede yansıma iskeletleri kalkar. Sonunda yansıma cam gibi dağılır, salonda zaman
# yeniden akar (kitaplar düşer) ve mahzenden çıkma görevi açılır; dışarıda kule (planet_tower.gd). Sözler burada (Claude yazdı).
# planet_act3.gd mahzenle birlikte kurar; boss o karanlıkta hazırlanır (animasyonları ölçmek kareyi takıyor).

class_name PlanetReflection
extends Node3D

const BOSS := preload("res://planet/planet_mirror.tscn")
const MINION := preload("res://planet/planet_mirror_minion.tscn")
const QUEST := "act3-ayna"
const MIDDLE_TITLE := "Salonun ortasına dön"
const FIGHT_TITLE := "Ayna Tayfı'nı yen"
const LEAVE_QUEST := "act3-cikis"
const LEAVE_TITLE := "Mahzenden çık"
const START_WAIT := 1.5
const START_LINE := "Biri daha var burada. Adımları… benimkiyle aynı."
const MEET := 5.0 # aralarında bu kadar kalınca konuşurlar (m)
const HOME := Vector2(0, -5.0) # oyuncu ölünce burada bekler, salonun (x, z)'si
const SPIRIT := "Ayna Tayfı"
const TALK := [
	[SPIRIT, "Sonunda kendi yüzüne bakabildin."],
	[PlanetStory.HERO, "Sen ben değilsin. Bu mahzenin bir oyunusun."],
	[SPIRIT, "Öyle mi? Derindeki isimleri say öyleyse. Hepsi ayaktaydı… sen dokunana kadar."],
	[PlanetStory.HERO, "Ayakta değillerdi. Bekliyorlardı."],
	[SPIRIT, "Annen de mi? O gece «vakti geldi» diyen sendin. Kardeşin yalvarırken."],
	[PlanetStory.HERO, "Ben de mi canavarım?"],
	[SPIRIT, "Kılıcını kaldır. Cevabı birlikte bulalım."],
]
const PHASE_LINE := "Ayna Tayfı: «Senin ordun varsa, benim de var!»"
const GUARD_LINE := "Ayna Tayfı: «Bu vuruşu tanıyorum.»" # kılıcını ilk karşılayışında
const COUNT := [3, 2] # yansıma iskeleti: golem kazanıldıysa, kazanılmadıysa
const ALONE_HEALTH := 10.0 # golemi olmayan oyuncuya yansımalar tek kılıç darbesinde dağılır
const MINION_DISTANCE := 3.2 # Ayna Tayfı'ndan (m)
const SOUL_WORDS := "Canavarlar bu soruyu hiç sormaz."
const SOUL_TIME := 4.5
const END_LINE := "Belki. Ama sormayı bıraktığım gün… işte o gün, sen haklı çıkarsın."
const CLOCK_LINE := "Saat yeniden işliyor. Kardeşim beni bekliyor."

var world: Node3D # planet_world.gd
var vault: PlanetVault
var boss: PlanetMirror
var minions: Array[PlanetEnemy] = []
var running := false
var meeting := false
var over := false
var potion_given := false # bu denemede
var guard_said := false


func _ready() -> void:
	boss = world.add_enemy(vault.spot_at(HOME), BOSS)
	boss.player = world.player
	boss.hall = vault.place.basis.y
	boss.remove_from_group("dusman")
	boss.visible = false
	boss.process_mode = Node.PROCESS_MODE_DISABLED
	boss.second_phase.connect(on_second_phase)
	boss.guarded.connect(on_guarded)
	boss.seal_broken.connect(on_broken)
	world.player.respawned.connect(on_respawned)
	var sample: PlanetEnemy = world.add_enemy(vault.spot_at(HOME), MINION) # animasyonları şimdi hazırlansın: ikinci evrede kare takılıyordu
	sample.remove_from_group("dusman")
	sample.queue_free()


func begin() -> void:
	await get_tree().create_timer(START_WAIT).timeout
	running = true
	QuestLog.active.start(QUEST, MIDDLE_TITLE)
	world.hud.say(START_LINE)
	boss.copying = true
	boss.set_fade(1.0)
	boss.visible = true
	boss.process_mode = Node.PROCESS_MODE_INHERIT


func fighting() -> bool:
	return meeting or (boss_alive() and boss.fighting)


func boss_alive() -> bool:
	return is_instance_valid(boss) and boss.alive


## Her fizik karesinde, oyuncu mahzendeyken (planet_act3.gd)
func watch() -> void:
	if not running:
		return
	var story: PlanetStory = world.get_node("Hikaye")
	if over:
		return
	boss.golem_won = world.has_golem
	if fighting():
		return
	story.set_target(vault.center, true)
	var player: PlanetPlayer = world.player
	if player.alive and not player.is_busy() and player.direction.distance_to(boss.hall) * world.planet.radius < MEET / 2.0:
		meet()


func forget_target() -> void:
	(world.get_node("Hikaye") as PlanetStory).set_target(vault.center, false)


func meet() -> void:
	meeting = true
	forget_target()
	QuestLog.active.retitle(QUEST, FIGHT_TITLE)
	var player: PlanetPlayer = world.player
	player.spawn_direction = vault.spot_at(-HOME)
	boss.copying = false
	boss.home_direction = vault.spot_at(HOME)
	boss.animation_player.speed_scale = 1.0
	boss.play(boss.idle_animation)
	await (world.get_node("Hikaye") as PlanetStory).converse(boss, TALK)
	boss.add_to_group("dusman")
	boss.begin()
	(world.get_node("Hikaye") as PlanetStory).set_target(boss, true)
	meeting = false


func on_guarded() -> void:
	if not guard_said:
		guard_said = true
		world.hud.say(GUARD_LINE)


func on_second_phase() -> void:
	world.hud.say(PHASE_LINE)
	var count: int = COUNT[0 if world.has_golem else 1]
	var away := PlanetMove.tangent(boss.direction, boss.global_position - world.player.global_position)
	for i in count:
		var turn := (i - (count - 1) / 2.0) * 1.1
		var at: Vector3 = (boss.direction * world.planet.radius + away.rotated(boss.direction, turn) * MINION_DISTANCE).normalized()
		var minion: PlanetEnemy = world.add_enemy(at, MINION, weaken)
		minion.seal_broken.connect(on_minion_broken)
		minions.append(minion)


func weaken(minion: PlanetEnemy) -> void:
	if not world.has_golem:
		minion.custom_style = minion.custom_style.duplicate()
		minion.custom_style["health"] = ALONE_HEALTH


## İlk dağılan yansımadan hep can iksiri düşer: dövüşün ikinci yarısına nefes
func on_minion_broken(minion: Node3D) -> void:
	if boss_alive() and not potion_given:
		potion_given = true
		world.drop_potion(minion.global_position.normalized())


func on_respawned() -> void:
	if not boss_alive():
		return
	clear_minions()
	potion_given = false


func clear_minions() -> void:
	for minion in minions:
		if is_instance_valid(minion) and minion.alive:
			minion.queue_free()
	minions.clear()


func on_broken(_enemy: Node3D) -> void:
	over = true
	(world.get_node("Hikaye") as PlanetStory).set_target(boss, false)
	QuestLog.active.finish(QUEST)
	world.hud.whisper(SOUL_WORDS, SOUL_TIME)
	for minion in minions.duplicate():
		if is_instance_valid(minion) and minion.alive:
			minion.hit(minion.global_position + minion.facing, 9999.0)
	await get_tree().create_timer(SOUL_TIME).timeout
	world.hud.say(END_LINE)
	vault.drop_hall_books()
	PlanetCamera.shake(0.4)
	await get_tree().create_timer(5.0).timeout
	if QuestLog.active.is_done(LEAVE_QUEST):
		return # çoktan çıktı
	world.hud.say(CLOCK_LINE)
	QuestLog.active.start(LEAVE_QUEST, LEAVE_TITLE)


func finish_leaving() -> void:
	QuestLog.active.start(LEAVE_QUEST, LEAVE_TITLE)
	QuestLog.active.finish(LEAVE_QUEST)
