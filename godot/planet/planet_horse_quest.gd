# Altın atın mührü (yan görev, Act I): Coldharbour'dan çıkan orman yolunda Yüzbaşı'nın atı, koşarken altına dönmüş duruyor. Ruh Kıran mührünü
# kırar: ruhu yarım kalan koşusunu bitirip göğe yükselir, geride kararmış bedeni kalır. Az sonra çatlaklarında köz yanar, kimse çağırmadan
# doğrulup Ruh Kıran'ın yanına gelir: köz atı artık onundur (X tuşu; planet_ride.gd). planet_world.gd "AltinAt" düğümü olarak ekler. Sözleri Claude yazdı.

class_name PlanetHorseQuest
extends Node3D

const FROM := "Coldharbour"
const TO := "Sessizlik Manastırı"
const AT := 0.165 # yolun neresinde (tools/planet/forest.mjs CLEARINGS'teki açıklık da burada)
const ROAD_REACH := 12.0 # patika rotanın bu kadar sağına soluna kıvrılabilir (m)
const PLACE_RANGE := 140.0
const NOTICE := 32.0 # görev açılır, haritada yeri belirir (m): köyden yolu izlemeden çıkan da görsün
const SEE := 17.0 # Ruh Kıran onu tanır (m)
const WARM_FRAMES := 4
const FREED_AT := 0.9 # kırılmadan bu kadar sonra ilk söz (sn)
const DARK := 4.4 # kararmış bedeni kırılmadan sonra bu kadar durur, sonra közü yanar (sn)
const KINDLE := 2.2 # közün yanması (sn)
const FLARE := 2.4 # ilk yanışta bu kadar harlanır
const COME := 2.3 # Ruh Kıran'ın bu kadar yanına gelir (m)
const COME_SPEED := 1.7
const COME_TIME := 7.0 # bu sürede gelemezse olduğu yerde bekler (sn)

const QUEST := "at"
const TITLE := "Altın atın mührünü kır"
const SEEN_LINE := "Yüzbaşı'nın atı bu. Koşarken altına dönmüş."
const FREED_LINE := "Koş. Yarım kalan yolunu bitir."
const RISEN_LINE := "Ruhun gitti… Ama sen kaldın."
const MOUNT_HINT := "Ata bin: X tuşu ya da tık"
const RIDE_HINT := "X: atı gönder, geri çağır · Boşluk: in"

var world: Node3D # planet_world.gd
var story: PlanetStory
var statue: PlanetGiltHorse
var horse: PlanetHorse # kabuğun içindeki beden: heykelle birlikte kurulur (~17 ms; kırılırken kurulursa görüntü takılıyor)
var spot := Node3D.new() # at henüz konmamışken haritada gösterilecek yeri
var facing := Vector3.FORWARD
var seen := false
var done := false # mührü kırıldı


func _ready() -> void:
	add_child(spot)
	var at := road_middle()
	spot.position = world.planet.surface_point(at)
	facing = PlanetMove.tangent(at, story.places[TO] * world.planet.radius - spot.position)


## Patikanın ortası (rota düz, patika kıvrılır)
func road_middle() -> Vector3:
	var sum := 0.0
	var count := 0
	var side := -ROAD_REACH
	while side <= ROAD_REACH:
		if world.planet.type_at(story.route_spot(FROM, TO, AT, Vector2(side, 0))) in PlanetRide.ROAD_TYPES:
			sum += side
			count += 1
		side += 0.5
	return story.route_spot(FROM, TO, AT, Vector2(sum / maxi(count, 1), 0))


func _process(_delta: float) -> void:
	if done:
		return
	var player: PlanetPlayer = world.player
	if statue == null:
		if near(PLACE_RANGE):
			place()
		return
	if player.alive and not story.talking and not player.ride.threatened():
		if near(NOTICE) and not world.quests.quests.has(QUEST):
			world.quests.start(QUEST, TITLE)
		if near(SEE) and not seen:
			seen = true
			world.hud.say(SEEN_LINE)
	story.set_target(statue, world.quests.is_open(QUEST))


func near(distance: float) -> bool:
	return spot.global_position.distance_to(world.player.global_position) < distance


func place() -> void:
	statue = PlanetGiltHorse.new()
	statue.name = "AltinAt"
	statue.planet = world.planet
	statue.direction = spot.global_position.normalized()
	statue.facing = facing
	world.add_child(statue)
	statue.freed.connect(on_freed)
	horse = world.make_horse()
	warm_up()


## Ruh ve beden bir an, uzaktayken çizilir: ekran kartı onları kırılma anında hazırlamasın
func warm_up() -> void:
	horse.rise(statue.direction, statue.facing)
	horse.hold()
	statue.warm(true)
	for i in WARM_FRAMES:
		await get_tree().process_frame
	if not done:
		horse.sink(true)
		statue.warm(false)


func on_freed() -> void:
	done = true
	story.set_target(statue, false)
	world.quests.start(QUEST, TITLE) # yaklaşmadan mızrakla kırıldıysa da açılıp bitsin
	world.quests.finish(QUEST)
	var effect: Node3D = world.SEAL_BREAK.instantiate()
	effect.with_soul = false # ruhu atın kendisi
	PlanetMove.add_effect(world, effect, statue.global_position, statue.direction)
	PlanetCamera.shake(0.7)
	# Kabuğun içinden kararmış bedeni çıkar, donduğu duruşta; ruhu koşup gider
	horse.heat = 0.0
	horse.rise(statue.direction, statue.facing)
	horse.hold()
	statue.run_free()
	await wait(FREED_AT)
	world.hud.say(FREED_LINE)
	await wait(DARK - FREED_AT)
	while not is_calm():
		await wait(0.3)
	var kindle := create_tween()
	kindle.tween_property(horse, "heat", FLARE, KINDLE).set_trans(Tween.TRANS_SINE)
	kindle.tween_property(horse, "heat", 1.0, 1.2)
	await wait(KINDLE * 0.7)
	horse.wake()
	await wait(PlanetHorse.WAKE_BLEND)
	world.hud.say(RISEN_LINE)
	world.give_horse(horse)
	world.player.ride.fresh = true
	await come()
	world.hud.whisper(MOUNT_HINT, 5.0)
	while not world.player.ride.riding():
		await wait(0.3)
	world.hud.whisper(RIDE_HINT, 5.0)


## At kendiliğinden Ruh Kıran'ın yanına yürür; o ata yönelirse ya da çok uzaktaysa beklemez
func come() -> void:
	var left := COME_TIME
	while left > 0.0 and world.player.ride.state == PlanetRide.FOOT and not horse.buried:
		var way: Vector3 = world.player.global_position - horse.global_position
		if way.length() < COME:
			return
		horse.want = PlanetMove.tangent(horse.direction, way)
		horse.want_speed = COME_SPEED
		await get_tree().physics_frame
		left -= get_physics_process_delta_time()


func is_calm() -> bool:
	var player: PlanetPlayer = world.player
	return player.alive and not player.is_busy() and not story.talking and not player.ride.threatened()


func wait(time: float) -> Signal:
	return get_tree().create_timer(time, false).timeout


## Kayıttan (planet_save.gd) ya da ileriki bir bölümden: mühür kırılmış, at onun
func skip() -> void:
	done = true
	if world.player.ride.horse == null:
		world.give_horse()
	if world.quests.is_open(QUEST):
		world.quests.finish(QUEST)
