# Köz atı oyunun başından beri Ruh Kıran'ın: Yanık Kütüphane'nin yıkık arka duvarının köşesinde, doğuşun yanında binilmeye hazır bekler (X tuşu ya da
# tık; planet_ride.gd). Ruh Kıran onu tanır, ipucu çıkar. Bir kez binilince (done) buradaki iş biter; binmeden uzaklaşan için at toprağa döner, X ile
# yanına gelir. planet_world.gd "BekleyenAt" düğümü olarak ekler. Sözü Claude yazdı.

class_name PlanetWaitingHorse
extends Node

const AT := Vector2(-5.5, -13.8) # kütüphanenin planında (m; +z kapı): doğuşun (0, -15) yanı. İki kamerada da ilk görüntüde, görev yazısının altına girmez
const HEADING := Vector2(1, 0.4) # baktığı yön (aynı planda)
const SEE := 10.0 # Ruh Kıran onu tanır (m)
const SEE_AFTER := 4.5 # oyunun ilk sözü (PlanetStory.FIRST_WORDS) bitsin (sn)
const HINT_TIME := 5.0

const SEEN_LINE := "Yüzbaşı'nın atı bu. Ateşten geçmiş, yine de beklemiş."
const MOUNT_HINT := "Ata bin: X tuşu ya da tık"
const RIDE_HINT := "Shift: depar · X: atı gönder, çağır · Boşluk: in"

var world: Node3D # planet_world.gd
var story: PlanetStory
var horse: PlanetHorse
var told := false
var done := false # bir kez binildi (kayıtta "horse")
var see_left := SEE_AFTER


func _process(delta: float) -> void:
	if done or world.has_node("Acilis"): # açılış sahnesinde (o gece) at yok; sahne bitip ekran karanlıkken konur
		return
	if horse == null:
		give()
		stand_by()
	var player: PlanetPlayer = world.player
	if player.ride.riding():
		done = true
		world.hud.whisper(RIDE_HINT, HINT_TIME)
		return
	see_left -= delta
	if told or see_left > 0.0 or not player.alive or story.talking or player.ride.threatened():
		return
	if horse.buried: # binmeden uzaklaştı ya da kayıt yolun ortasından yüklendi
		told = true
		world.hud.whisper(world.HORSE_HINT, HINT_TIME)
	elif horse.global_position.distance_to(player.global_position) < SEE:
		told = true
		world.hud.say(SEEN_LINE)
		if player.ride.state == PlanetRide.FOOT:
			world.hud.whisper(MOUNT_HINT, HINT_TIME)


func give() -> void:
	horse = world.make_horse()
	world.give_horse(horse)


## Kütüphanenin köşesinde ayakta (topraktan kalkmadan: baştan beri orada)
func stand_by() -> void:
	var library: PlanetLibrary = story.get_node("Kutuphane")
	var up := library.on_floor(Vector3(AT.x, 0, AT.y)).normalized()
	horse.rise(up, library.place.basis * Vector3(HEADING.x, 0, HEADING.y))
	horse.out = 1.0
	horse.update_burial(0.0)
	world.player.ride.fresh = true # ilk X göndermez, bindirir


## Kayıttan (daha önce binilmiş) ya da ileriki bir bölümden: at toprakta, X'i bekler
func skip() -> void:
	done = true
	if horse == null:
		give()
	else:
		horse.sink(true)
