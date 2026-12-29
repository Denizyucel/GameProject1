# Ata binmek, sürmek, inmek. PlanetPlayer'ın çocuğu; at planet_horse.gd, eyerdeki duruş planet_rider.gd.
# X tuşu açma kapama düğmesi gibi: at ortada yoksa oyuncunun yanında topraktan kalkar, Ruh Kıran biner; at ortadaysa (üstünde ya da yanında) toprağa döner.
# Baştan oyuncunun: Yanık Kütüphane'nin yanında bekler (planet_waiting_horse.gd). Bazı yerlere giremez (planet_world.gd no_ride_line): sınırında iner.
# At üstünde Boşluk, saldırı ya da büyü: iner, at bekler; bekleyen ata tıklayınca yeniden biner.
# Dövüş başlayınca (yakında kovalayan düşman, alınan hasar) kendiliğinden iner, at toprağa gömülür.
# Sürerken: tık ve WASD yürüyüşteki gibi; yolda dörtnal, yolun dışında yürüyüş hızı, dik yokuşta yavaş. İskeletler ve golem ata yetişemez:
# binince toprağa çekilirler, inince yanında yeniden kalkarlar.
# Sürerken oyuncunun yeri (direction) atınkidir, düğümü yerde kalır; yalnızca gövdesi eyerde çizilir.

class_name PlanetRide
extends Node

const MOTION := "res://assets/animations/necromancer/binis.scn" # tools/build_mount.gd yazar; yoksa biniş yalnızca kodla
const MOUNT_TIME := 1.95 # sn
const DISMOUNT_TIME := 1.5
const HURRY := 1.6 # dövüş için inerken bu kadar kat hızlı
const LAND_PACE := [0.7, 0.75, 1.35] # yere inişin yavaşlaması: [hızın oranı, hareketin bu saniyeleri arasında]
const LOOK_AFTER := 1.2 # inince ata doğru bu kadar dönük kalır (radyan)
const BESIDE := 1.0 # binerken atın ortasına uzaklığı (m; itişme daha fazla yaklaştırmaz)
const BESIDE_REACH := 0.45 # bu kadar yaklaşınca binmeye başlar
const BESIDE_BACK := 0.1 # eyerin biraz gerisi
const WALK_LIMIT := 5.0 # ata bu sürede varamazsa vazgeçer (sn; uzaktaki ata yol payı eklenir)
const PICK := [1.0, 1.25, 0.75] # tıklanan at: gövdesi ortadan öne ve arkaya, yerden yüksekliği, çevresindeki pay (m)
const RISE_AT := 2.4 # çağrılınca oyuncunun bu kadar yanında kalkar (m)
const LEFT_BEHIND := 42.0 # inilen at bundan uzakta kalınca toprağa döner (m)
const ROAD_SPEED := 8.0 # m/sn
const OFF_ROAD_SPEED := 3.0 # yolun dışında: yürümekten hızlı değil
const STEEP := [0.2, 0.5, 0.4] # yokuş: [yavaşlamaya başladığı, en yavaş olduğu eğim (radyan), orada hızın oranı]
const ROAD_TYPES := [4, 5, 6] # planet.gd GROUND: toprak yol, arnavut kaldırımı, taş döşeme
const ROAD_SIDE := 5.0 # yolun kenarında bu kadar pay (m): düz giden at kıvrılan yolun kenarına taşar
const OFF_ROAD_WAIT := 0.6 # yoldan bu kadar süre ayrı kalınca yavaşlar (sn)
const ROAD_NEAR := 9.0 # at yoldan en çok bu kadar uzakta çağrılır (m)
const DANGER := 13.0 # kovalayan bir düşman bu kadar yakındaysa dövüş başlamıştır (m)
const CHECK_EVERY := 0.15 # sn
const CORNER := 1.6 # yolun köşesine bu kadar yaklaşınca sıradakine döner (m; hızla büyür)
const ARRIVE := 1.2
const DANGER_LINE := "Önce dövüş bitsin."
const ROAD_LINE := "At yoldan uzağa gelmiyor."

enum { FOOT, WALK, MOUNT, RIDE, DISMOUNT }

var player: PlanetPlayer
var world: Node3D # planet_world.gd
var horse: PlanetHorse # oyuncunun atı; deneme alanında null
var state := FOOT
var rider := PlanetRider.new()
var want_off := false # inmek istiyor: at durunca iner
var walk_time := 0.0 # ata yürümeye kalan süre
var check_left := 0.0
var on_road := true
var road_left := 0.0 # yoldan çıkalı kalan süre
var leaving := false # inince at toprağa dönecek
var hurry := false # dövüş için iniyor: çabuk
var fresh := false # oyunun başında, binilmeyi bekliyor: ilk X göndermez, bindirir


func _init(of: PlanetPlayer) -> void:
	name = "Binis"
	player = of


## Bindi ya da biniyor / iniyor (yürüyen oyuncunun kuralları geçerli değil)
func mounted() -> bool:
	return state >= MOUNT


## At üstünde, dizginler elinde
func riding() -> bool:
	return state == RIDE


## X tuşu: at yoksa gelsin, varsa gitsin
func toggle() -> void:
	if horse == null or not player.alive or player.bowed:
		return
	if fresh and not horse.buried:
		if state == FOOT and not player.is_busy() and approach():
			walk_to_side()
	elif not horse.buried:
		send_away()
	elif not player.is_busy():
		var refused: String = world.no_ride_line(player.direction)
		if refused:
			world.hud.say(refused)
		elif not threatened() and not road_at(player.direction, ROAD_NEAR):
			world.hud.say(ROAD_LINE)
		elif approach():
			raise_beside()
			walk_to_side()


## At toprağa döner; üstündeyse Ruh Kıran önce iner
func send_away() -> void:
	leaving = true
	if state == WALK:
		player.target = Vector3.ZERO
		player.path.clear()
	if not get_off():
		horse.sink()


## Bekleyen ata tıklandı: yanına yürü ve bin. Döndürür: tık atın üstünde miydi
func click(screen_point: Vector2) -> bool:
	if horse == null or horse.buried or mounted() or not under(screen_point):
		return false
	if approach():
		walk_to_side()
	return true


## Ata binmeye niyetlen (yanına yürümeye hazırlan); dövüş varsa olmaz
func approach() -> bool:
	if threatened():
		world.hud.say(DANGER_LINE)
		return false
	player.attack_target = null
	player.holding = false
	state = WALK
	walk_time = WALK_LIMIT
	return true


## Ekrandaki nokta atın gövdesinin üstünde mi
func under(screen_point: Vector2) -> bool:
	var camera := player.get_viewport().get_camera_3d()
	var middle := horse.global_position + horse.direction * PICK[1]
	if camera.is_position_behind(middle):
		return false
	var front := camera.unproject_position(middle + horse.facing * PICK[0])
	var back := camera.unproject_position(middle - horse.facing * PICK[0])
	var reach := (camera.unproject_position(middle + camera.global_basis.x * PICK[2]) - camera.unproject_position(middle)).length()
	return Geometry2D.get_closest_point_to_segment(screen_point, front, back).distance_to(screen_point) <= reach


## At oyuncunun yanındaki (önce sağındaki) boş bir yerde, onunla aynı yöne bakarak topraktan kalkar
func raise_beside() -> void:
	var up := player.direction
	var right := player.facing.cross(up)
	var spot := Vector3.ZERO
	for way: Vector3 in [right, -right, player.facing, -player.facing]: # sağında: ata solundan binilir
		var at := (up * player.planet.radius + way * RISE_AT).normalized()
		if horse.fits(at, player.facing):
			spot = at
			break
	if spot == Vector3.ZERO:
		spot = world.free_spot((up * player.planet.radius - right * RISE_AT).normalized())
	horse.rise(spot, player.facing)


## Atın hangi yanından (1 solu, -1 sağı): boş ve oyuncuya yakın olan
func near_side(of: Vector3) -> float:
	var left := -horse.facing.cross(horse.direction)
	var nearer := 1.0 if left.dot(of * player.planet.radius - horse.global_position) >= 0.0 else -1.0
	for side: float in [nearer, -nearer]:
		if PlanetMove.open_at(player.planet, player.objects, player.decor, beside(side)):
			return side
	return nearer


## Atın yanında, binilen / inilen yer (yön)
func beside(side: float) -> Vector3:
	var left := -horse.facing.cross(horse.direction)
	return (horse.direction * player.planet.radius + left * side * BESIDE - horse.facing * BESIDE_BACK).normalized()


func walk_to_side() -> void:
	rider.side = near_side(player.direction)
	player.go_to(beside(rider.side))
	walk_time += player.direction.distance_to(horse.direction) * player.planet.radius / 2.0


## At üstündeyse inmeye başlat (at durunca, biniyorsa oturunca iner). Döndürür: at üstünde miydi
func get_off() -> bool:
	if state == WALK:
		state = FOOT
	if not mounted():
		return false
	want_off = state != DISMOUNT
	player.target = Vector3.ZERO
	player.path.clear()
	player.holding = false
	return true


## Beklemeden in (ışınlanma, ölüm, ara sahne): at toprağa gömülür
func leave_now() -> void:
	if state == FOOT:
		return
	var was := mounted()
	state = FOOT
	want_off = false
	if not was:
		return
	rider.horse = null
	rider.progress = 0.0
	player.animation_player.play("hareket/idle", 0.0)
	player.animation_player.speed_scale = 1.0
	horse.rider = null
	horse.sink(true)
	player.feet.active = true
	wake_followers()


## Kovalayan bir düşman yakında mı
func threatened() -> bool:
	for enemy: Node3D in get_tree().get_nodes_in_group("dusman"):
		if enemy.alive and enemy.get("chasing") and enemy.global_position.distance_to(player.global_position) < DANGER:
			return true
	return false


## at'in side m çevresinde yol var mı. Döşenmiş yerlerin (Planet.spiral) hepsi yoldur
func road_at(at: Vector3, side: float) -> bool:
	var planet := player.planet
	if planet.spiral and planet.spiral.covers(at):
		return true
	if planet.type_at(at) in ROAD_TYPES or (world.has_node("Hikaye") and world.get_node("Hikaye").on_ash_road(at)):
		return true
	var east := PlanetMove.tangent(at, Vector3.UP)
	for ring in ceili(side / 3.0):
		var reach := side * (ring + 1) / ceili(side / 3.0)
		for k in 8:
			if planet.type_at((at * planet.radius + east.rotated(at, k * TAU / 8) * reach).normalized()) in ROAD_TYPES:
				return true
	return false


## Oyuncunun fizik karesinde çağrılır. true: bu karede oyuncu yürümez, işi burada
func update(delta: float) -> bool:
	if horse == null:
		return false
	match state:
		FOOT:
			check_left -= delta
			if horse.buried:
				return false
			if horse.direction.distance_to(player.direction) * player.planet.radius > LEFT_BEHIND:
				horse.sink(true)
			elif check_left <= 0.0:
				check_left = CHECK_EVERY
				if threatened(): # yanında dövüş başladı
					horse.sink()
			return false
		WALK:
			return update_walk(delta)
		MOUNT:
			rider.progress = minf(rider.progress + delta / MOUNT_TIME, 1.0)
			play_motion(1.0 / MOUNT_TIME)
			if rider.progress >= 1.0:
				state = RIDE
				follow_horse()
		RIDE:
			update_ride(delta)
		DISMOUNT:
			var pace := (HURRY if hurry else 1.0) / DISMOUNT_TIME
			var time := rider.progress * PlanetRider.CLOCK
			pace *= lerpf(1.0, LAND_PACE[0], smoothstep(LAND_PACE[1] - 0.2, LAND_PACE[1], time) - smoothstep(LAND_PACE[2], LAND_PACE[2] + 0.2, time))
			rider.progress = maxf(rider.progress - delta * pace, 0.0)
			play_motion(-pace)
			if rider.progress <= 0.0:
				state = FOOT
				rider.horse = null
				horse.rider = null
				player.feet.active = true
				player.animation_player.speed_scale = 1.0
				player.facing = horse.facing.rotated(horse.direction, rider.turn_from)
				player.apply_transform()
				if leaving:
					horse.sink()
	return true


func update_walk(delta: float) -> bool:
	walk_time -= delta
	if player.is_busy() or player.attack_target or player.keyboard_direction() != Vector3.ZERO or walk_time < 0.0:
		state = FOOT # oyuncu başka bir şey istedi
		return false
	var left := player.direction.distance_to(beside(rider.side)) * player.planet.radius
	if player.target == Vector3.ZERO and left > BESIDE_REACH * 2.0:
		state = FOOT
		return false
	if left > BESIDE_REACH and player.target != Vector3.ZERO:
		return false # yürüyor
	if horse.rising():
		player.target = Vector3.ZERO
		player.path.clear()
		player.set_walking(false)
		return true
	mount()
	return true


## Binme hareketini rider.progress ile birlikte oynat (pace: saniyede progress); yerde ve eyerde bekleme duruşu
func play_motion(pace: float) -> void:
	var time := rider.progress * PlanetRider.CLOCK
	var moves := player.animation_player
	var title := "hareket/binis_sol" if rider.side > 0 else "hareket/binis_sag"
	var riding_it := moves.current_animation == title
	var rate := absf(pace) * PlanetRider.CLOCK
	if not moves.has_animation(title):
		return
	if (pace > 0 and time > 1.95) or (pace < 0 and time < 0.3):
		if riding_it:
			moves.play("hareket/idle", 0.3 / rate)
			moves.speed_scale = 1.0
	else:
		if not riding_it:
			moves.play(title, 0.0 if pace > 0 else 0.25, signf(pace), pace < 0) # inerken sondan geriye. seek çağırma: yumuşak geçişi iptal ediyor, eller zıplıyordu
		moves.speed_scale = rate


func mount() -> void:
	state = MOUNT
	want_off = false
	hurry = false
	# Baktığı yönden ata döner; düğümü hemen atın yönünü alır, aradaki farkı rider kapatır
	var from := horse.facing.signed_angle_to(PlanetMove.tangent(horse.direction, player.facing), horse.direction)
	rider.turn_from = -PI / 2 * rider.side + wrapf(from + PI / 2 * rider.side, -PI, PI)
	player.facing = horse.facing
	player.apply_transform()
	leaving = false
	fresh = false
	road_left = OFF_ROAD_WAIT
	player.target = Vector3.ZERO
	player.path.clear()
	player.holding = false
	player.set_walking(false)
	player.feet.active = false
	horse.rider = player
	rider.horse = horse
	rider.active = true # beklemeden: düğüm bu karede döndü, duruş bir kare geç kalırsa eller zıplıyor
	rider.progress = 0.0
	rider.remember()
	for minion: PlanetMinion in followers():
		minion.rest()


func followers() -> Array:
	var all: Array = world.minions.duplicate()
	if is_instance_valid(world.golem):
		all.append(world.golem)
	return all


func wake_followers() -> void:
	for minion: PlanetMinion in followers():
		if minion.resting:
			minion.wake()


func follow_horse() -> void:
	player.direction = horse.direction
	player.facing = horse.facing
	player.apply_transform()


func update_ride(delta: float) -> void:
	follow_horse()
	check_left -= delta
	if check_left <= 0.0:
		check_left = CHECK_EVERY
		road_left = OFF_ROAD_WAIT if road_at(horse.direction, ROAD_SIDE) else road_left - CHECK_EVERY
		on_road = road_left > 0.0
		var refused: String = world.no_ride_line(horse.direction)
		if refused and not want_off:
			world.hud.say(refused)
		if refused or threatened():
			leaving = true
			hurry = refused == ""
			get_off()
	if player.attack_target:
		hurry = true
		get_off()
	if want_off:
		horse.braking = true
		if horse.speed < 0.2:
			dismount()
		return
	var keys := player.keyboard_direction()
	player.plan_timer -= delta
	if keys != Vector3.ZERO:
		player.target = Vector3.ZERO
		player.path.clear()
		player.holding = false
	elif player.holding:
		player.follow_mouse(delta)
	var limit := (ROAD_SPEED if on_road else OFF_ROAD_SPEED) * lerpf(1.0, STEEP[2], smoothstep(STEEP[0], STEEP[1], absf(horse.tilt)))
	var heading := keys
	if heading == Vector3.ZERO:
		heading = player.along_path(CORNER + horse.speed * 0.25, ARRIVE)
		if heading != Vector3.ZERO: # hedefe yaklaşınca yavaşla; dönemeyeceği kadar yakındaki noktanın çevresinde daire çizme
			var left := horse.direction.distance_to(player.path[0]) * player.planet.radius
			if player.path.size() == 1:
				limit = minf(limit, maxf(sqrt(2.0 * PlanetHorse.SPEED_DOWN * maxf(left - ARRIVE, 0.0)) * 0.9, 1.2))
			var turn := absf(sin(clampf(horse.facing.angle_to(heading), 0.0, PI / 2)))
			limit = minf(limit, maxf(PlanetHorse.TURN[1] * left / maxf(2.0 * turn, 0.05), 1.2))
	horse.want = heading
	horse.want_speed = limit


func dismount() -> void:
	state = DISMOUNT
	want_off = false
	rider.side = near_side(player.direction) if PlanetMove.open_at(player.planet, player.objects, player.decor, beside(1.0)) == false else 1.0
	player.direction = beside(rider.side)
	player.facing = horse.facing
	player.apply_transform()
	rider.turn_from = -LOOK_AFTER * rider.side
	wake_followers()
