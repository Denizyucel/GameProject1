# Kayıkçıyı her kıyıdan çağırmak ve kayığı sürmek (B tuşu; kullanıcı istedi). Yüzbaşı'nın mührü kırılınca açılır; hikâyedeki ilk geçişi planet_act2.gd
# oynatır, kayık (planet_boat.gd) ikisinde de aynı. planet_world.gd "Kayik" düğümü olarak ekler; oyuncu onu player.sail'den tanır.
# Akış: B → en yakın yanaşılır kıyı bulunur (shores_near), Beth suyun kenarına yürür, çağırır, kayık yükselip yanaşır, biner, açılır → sürer → kıyıya tık,
# B ya da Boşluk: yanaşır, iner, kayık suya gömülür.
# Sürerken: denize tık oraya, basılı tutmak farenin peşinden, WASD ekrana göre (at gibi), Shift hızlı. Sığ suya girmez, kıyı boyunca kayar.
# Denizdeyken oyuncunun kendi adımı durur (hold); yeri kayığın kıçıdır. İskeletler ve golem toprağa çekilir, inince yanında kalkar.

class_name PlanetSail
extends Node

const KEY := KEY_B
const SPEED := 10.0 # m/sn (at yolda 8, yolun dışında 6)
const DASH := 14.0 # Shift basılıyken
const SPEED_UP := 4.0 # m/sn²
const SPEED_DOWN := 6.0
const TURN := 1.1 # en hızlı dönüş (radyan/sn)
const TURN_EASE := 3.0 # dönüşün yumuşaklığı
const SLIDE := [0.35, -0.35, 0.8, -0.8, 1.3, -1.3] # önü sığsa denenen sapmalar (radyan)
const PUSH := 1.6 # burnu kıyıdayken istenen yöne yavaşça itilir (m/sn)
const NAV := -0.75 # zemin bundan alçaksa kayık yüzer (gövdenin altı -0,62)
const HULL := [Vector2.ZERO, Vector2(0, 2.7), Vector2(0, -2.6), Vector2(1, 0.9), Vector2(-1, 0.9), Vector2(1, -0.9), Vector2(-1, -0.9)] # (yan, ön) m
const CALL_REACH := 40.0 # kıyı bu kadar yakınsa çağrılır (m)
const LAND_REACH := 45.0 # B ile en çok bu kadar uzaktaki kıyıya yanaşır
const CLICK_REACH := 25.0 # karada tıklanan yere bu kadar yakın kıyı aranır
const RAYS := 32
const LAND_IN := 1.2 # inilen yer su çizgisinin bu kadar içinde (m)
const SHALLOW := 16.0 # su çizgisinden bu kadar ötede hâlâ sığsa oraya yanaşılmaz (m); arayı Beth suda yürür
const RUN := 14.0 # kıyının açığı en çok bu kadar yoklanır; kayık buradan yükselir (m)
const RUN_LEAST := 8.0
const COME_TIME := 4.5
const WALK_LIMIT := 12.0 # suyun kenarına bu sürede varamazsa vazgeçer (sn)
const ARRIVE := 2.5
const SETTLE := 9.0 # yanaşacağı yere bu kadar kalınca yan dönerek yerine kayar (m)
const STUCK := 3.0 # bu kadar süre ilerleyemezse vazgeçer (sn)
const CLICK_HOLD := 0.25
const HINT := "Denize tık: oraya sür · Kıyıya tık ya da B: in"
const LEARN_HINT := "B: kayıkçıyı istediğin kıyıdan çağır"
const LOCKED_LINE := "Kayıkçının zamanı değil. Önce Son Işık Feneri'ne varmalıyım."
const NO_SEA_LINE := "Beni duyması için su kenarında olmalıyım."
const NO_ROOM_LINE := "Su burada çok sığ, kayık yanaşamaz."
const FAR_LINE := "Kıyı uzak. Biraz daha yaklaşmalıyız."

enum { FOOT, WALK, CALL, DRIVE, LAND, ASHORE }

var world: Node3D # planet_world.gd
var act: PlanetActTwo
var boat: PlanetBoat
var planet: Planet
var player: PlanetPlayer
var state := FOOT
var run_id := 0 # yarıda kesilen çağrının / inişin gerisi çalışmasın
var shore := {} # çağrılan ya da yanaşılan kıyı (berth_at)
var speed := 0.0
var turning := 0.0 # radyan/sn
var path := PackedVector3Array()
var target := Vector3.ZERO
var walk_left := 0.0
var stuck := 0.0
var pressed := false
var press_time := 0.0
var press_at := Vector2.ZERO
var holding := false
var replan := 0.0
var hinted := false
var pather: PlanetPath
var sea := PlanetSeaPath.new()


func _ready() -> void:
	act = world.get_node("Perde2")
	boat = act.boat
	planet = world.planet
	player = world.player
	player.sail = self
	sea.planet = planet


## Kayıkta ya da binerken / inerken (yürüyen oyuncunun kuralları geçerli değil)
func aboard() -> bool:
	return state >= CALL


## Denizde, sürüyor
func driving() -> bool:
	return state == DRIVE or state == LAND


func unlocked() -> bool:
	return QuestLog.active.is_done(PlanetStory.CAPTAIN_QUEST)


# ---- Kıyı bulmak ----

func height(at: Vector3) -> float:
	return planet.height_at(at)


func moved(from: Vector3, by: Vector3) -> Vector3:
	return (from * planet.radius + by).normalized()


## Gövdenin altındaki en sığ yer yüzülebilir sınırın ne kadar üstünde (m); 0: her yanı derin. Yapıya değiyorsa INF
func shallow(at: Vector3, bow: Vector3) -> float:
	var ahead := PlanetMove.tangent(at, bow)
	var side := ahead.cross(at)
	var most := 0.0
	for spot: Vector2 in HULL:
		var p := moved(at, side * spot.x + ahead * spot.y)
		most = maxf(most, height(p) - NAV)
		if world.objects.nearby and world.objects.blocked(p):
			return INF
	return most


## from'un çevresinde yanaşılabilen kıyılar, en yakını önce. from karada da denizde de olabilir
func shores_near(from: Vector3, reach: float) -> Array:
	var on_land := height(from) >= PlanetMove.SEA_LEVEL
	var east := PlanetMove.tangent(from, Vector3.UP)
	var found := []
	for k in RAYS:
		var way := east.rotated(from, TAU * k / RAYS)
		var s := 0.0
		while s < reach:
			s += 0.5
			if (height(moved(from, way * s)) >= PlanetMove.SEA_LEVEL) != on_land:
				var line := moved(from, way * s)
				var spot := berth_at(line, PlanetMove.tangent(line, way if on_land else -way))
				if spot:
					spot["cost"] = s + spot["far"] * 2.0 # suda az yürünsün
					found.append(spot)
				break
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["cost"] < b["cost"])
	return found


## Su çizgisinin bu noktasına kayık yanaşır mı: planet_act2.gd shores'un biçimi + far (su çizgisinden derine), run (açığı, m). Yanaşamazsa boş
func berth_at(line: Vector3, out: Vector3) -> Dictionary:
	var land := moved(line, -out * LAND_IN)
	if height(land) < PlanetMove.SEA_LEVEL or planet.steepness(land) > PlanetMove.CLIFF or world.objects.blocked_far(land) or world.decor.blocked_far(land) or world.no_ride_line(land):
		return {}
	var far := 0.5
	while height(moved(line, out * far)) > NAV:
		far += 0.5
		if far > SHALLOW:
			return {}
	far += 1.0 # gövdenin yarı eni
	var at := moved(line, out * far)
	for turn: float in [1.0, -1.0]:
		var along := out.cross(land) * turn
		var berth := moved(at, -along * PlanetBoat.DECK.z)
		if shallow(berth, along) > 0.0:
			continue
		var run := 0.0
		while run < RUN and shallow(moved(berth, out * (run + 1.0)), out) <= 0.0:
			run += 1.0
		if run >= RUN_LEAST:
			return {"land": land, "sea": at, "out": out, "berth": berth, "along": along, "far": far, "run": run}
	return {}


## Yürüyerek varılabilen ilk kıyı
func reachable(spots: Array) -> Dictionary:
	if pather == null:
		pather = PlanetPath.new(planet)
	for i in mini(spots.size(), 4):
		var land: Vector3 = spots[i]["land"]
		if PlanetMove.clear_way(planet, world.objects, world.decor, player.direction, land):
			return spots[i]
		var way := pather.find(player.direction, land, world.objects, world.decor)
		if way and metres(way[-1], land) < 2.0:
			return spots[i]
	return {}


func metres(a: Vector3, b: Vector3) -> float:
	return a.distance_to(b) * planet.radius


# ---- Tuş ve fare ----

func _unhandled_input(event: InputEvent) -> void:
	if act.sailing or not player.alive:
		return
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		if key.physical_keycode == KEY and state == FOOT:
			call_boat()
		elif key.physical_keycode in [KEY, KEY_SPACE] and state == DRIVE:
			get_viewport().set_input_as_handled()
			land_near(boat.direction, LAND_REACH)
		return
	var button := event as InputEventMouseButton
	if not driving() or button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	get_viewport().set_input_as_handled()
	if button.pressed:
		pressed = true
		press_time = 0.0
		press_at = button.position
		holding = false
		return
	if pressed and not holding and not player.camera_dragged():
		click(button.position)
	pressed = false
	holding = false


func click(screen_point: Vector2) -> void:
	var hit: Variant = player.ground_under(screen_point)
	if hit == null:
		return
	player.follow_with_camera()
	var at := (hit as Vector3).normalized()
	if height(at) >= PlanetMove.SEA_LEVEL:
		land_near(at, CLICK_REACH)
	else:
		state = DRIVE
		steer_to(at)
	PlanetClickRing.spawn(world, at * (planet.radius + maxf(height(at), PlanetBoat.SEA)))


func steer_to(at: Vector3) -> void:
	target = at
	stuck = 0.0
	path = sea.find(boat.direction, at)


# ---- Çağırmak ve binmek ----

func call_boat() -> void:
	if player.bowed or world.alone or player.is_busy() or (world.get_node("Hikaye") as PlanetStory).talking or not player.is_physics_processing():
		return
	if not unlocked():
		world.hud.say(LOCKED_LINE)
		return
	if planet.spiral or world.no_ride_line(player.direction):
		world.hud.say(NO_SEA_LINE)
		return
	if player.ride.threatened():
		world.hud.say(PlanetRide.DANGER_LINE)
		return
	var spots := shores_near(player.direction, CALL_REACH)
	shore = reachable(spots)
	if shore.is_empty():
		world.hud.say(NO_ROOM_LINE if spots or near_water() else NO_SEA_LINE)
		return
	state = WALK
	walk_left = WALK_LIMIT
	player.attack_target = null
	player.holding = false
	if player.ride.mounted():
		player.ride.send_away() # at kayığa binmez
	else:
		player.go_to(shore["land"])


func near_water() -> bool:
	var east := PlanetMove.tangent(player.direction, Vector3.UP)
	for k in 16:
		if height(moved(player.direction, east.rotated(player.direction, TAU * k / 16) * 12.0)) < PlanetMove.SEA_LEVEL:
			return true
	return false


## Suyun kenarına yürürken: varınca çağır; oyuncu başka bir şey isterse vazgeç
func update_walk(delta: float) -> void:
	if act.sailing: # hikâyenin kıyısındaydı: kayığı o çağırdı
		state = FOOT
		return
	walk_left -= delta
	if player.ride.mounted(): # daha iniyor
		return
	var left := metres(player.direction, shore["land"])
	if left < 1.2:
		board()
		return
	if player.keyboard_direction() != Vector3.ZERO or player.attack_target or player.is_busy() or walk_left < 0.0 or player.bowed:
		state = FOOT
	elif player.target == Vector3.ZERO: # attan yeni indi ya da yol erken bitti
		if left < 2.5:
			board()
		else:
			player.go_to(shore["land"])
	elif metres(player.target, shore["land"]) > 2.5: # başka yere tıkladı
		state = FOOT


func board() -> void:
	state = CALL
	run_id += 1
	var id := run_id
	hold(true)
	player.sheath.put_away()
	await act.call_ferryman(shore, minf(shore["run"], RUN), COME_TIME)
	if id != run_id:
		return
	for minion: PlanetMinion in player.ride.followers():
		minion.rest()
	await step_between(shore["land"], false)
	if id != run_id:
		return
	boat.watch = null
	act.ride()
	var out: Vector3 = shore["out"]
	var gone := boat.glide(out, minf(shore["run"], 9.0), 3.0, Tween.EASE_IN, out)
	state = ASHORE # kıyıdan açılıyor: henüz sürülmez
	await gone
	if id != run_id:
		return
	speed = 4.0
	turning = 0.0
	path.clear()
	target = Vector3.ZERO
	pressed = false
	holding = false
	state = DRIVE
	if not hinted:
		hinted = true
		world.hud.whisper(HINT, 6.0)


## Kıyı ile kayığın kıçı arasında: sığ suda dibe basarak yürür, son adımda kayığa çıkar (from_boat: iner)
func step_between(land: Vector3, from_boat: bool) -> void:
	var start := player.direction if not from_boat else land
	var way := func(t: float) -> Vector3:
		var along := t if not from_boat else 1.0 - t # 0 karada, 1 kayıkta
		var deck := boat.deck()
		var at := start.slerp(deck.normalized(), along)
		var left := metres(at, deck.normalized())
		var ground := planet.radius + maxf(height(at), -0.6)
		return at * lerpf(ground, deck.length(), 1.0 - smoothstep(0.5, 1.4, left))
	player.set_walking(true)
	await act.hop(way, 0.12)
	player.set_walking(false)


# ---- Sürmek ----

func _physics_process(delta: float) -> void:
	if state == WALK:
		update_walk(delta)
	if not aboard():
		return
	player.regenerate(delta)
	player.sheath.update(delta, false)
	if state == ASHORE and boat.watch == null:
		act.ride()
	if not driving():
		return
	if pressed and not holding:
		press_time += delta
		if player.camera_dragged() or not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			pressed = false
		elif press_time > CLICK_HOLD:
			holding = true
			replan = 0.0
			state = DRIVE
	var want := player.keyboard_direction()
	if want != Vector3.ZERO:
		state = DRIVE
		target = Vector3.ZERO
		path.clear()
		holding = false
	elif holding:
		replan -= delta
		if replan <= 0.0:
			replan = 0.2
			var hit: Variant = player.ground_under(get_viewport().get_mouse_position())
			if hit != null:
				target = (hit as Vector3).normalized()
				path = PackedVector3Array([target])
	var limit := DASH if Input.is_key_pressed(KEY_SHIFT) else SPEED
	if want == Vector3.ZERO:
		want = along_path()
		if want != Vector3.ZERO and path.size() == 1 and not holding: # hedefe yaklaşınca yavaşla, çevresinde daire çizme
			var left := metres(boat.direction, path[0])
			limit = minf(limit, maxf(sqrt(2.0 * SPEED_DOWN * maxf(left - ARRIVE, 0.0)) * 0.8, 1.5))
			limit = minf(limit, maxf(TURN * left / maxf(2.0 * absf(sin(boat.facing.angle_to(want) * 0.5)), 0.05), 1.5))
	if state == LAND and metres(boat.direction, shore["berth"]) < SETTLE and (target == Vector3.ZERO or straight(shore["berth"]) or metres(boat.direction, shore["berth"]) < 5.0):
		settle()
		return
	var before := boat.direction
	drive(want, limit, delta)
	act.ride()
	if want == Vector3.ZERO or state != LAND and want != Vector3.ZERO and target == Vector3.ZERO:
		stuck = 0.0
		if state == LAND: # yolu bitti ama kıyıya varamadı
			give_up()
		return
	stuck = stuck + delta if metres(before, boat.direction) < 0.4 * delta and absf(turning) < 0.15 else 0.0
	if stuck > STUCK:
		give_up()


func give_up() -> void:
	stuck = 0.0
	target = Vector3.ZERO
	path.clear()
	if state == LAND:
		state = DRIVE
		world.hud.say(NO_ROOM_LINE)


## Yolun sıradaki köşesine yön; bittiyse ZERO. Hedef yolun sonundan uzaksa (ızgara oraya yetmedi) oradan yeniden arar
func along_path() -> Vector3:
	while path and metres(boat.direction, path[0]) < (ARRIVE if path.size() == 1 else 4.0):
		path.remove_at(0)
		if path.is_empty() and not holding and metres(boat.direction, target) > PlanetSeaPath.REACH * 0.3:
			path = sea.find(boat.direction, target)
			if path and metres(boat.direction, path[-1]) < 6.0: # daha öteye geçit yok
				path.clear()
	if path.is_empty():
		target = Vector3.ZERO
		return Vector3.ZERO
	return PlanetMove.tangent(boat.direction, path[0] - boat.direction)


## Kayığın bir karelik hareketi: want'a doğru döner, burnunun gösterdiği yöne gider; sığlıkta kıyı boyunca kayar
func drive(want: Vector3, limit: float, delta: float) -> void:
	var at := boat.direction
	var bow := boat.facing
	var angle := bow.signed_angle_to(want, at) if want != Vector3.ZERO else 0.0
	turning = lerpf(turning, clampf(angle * 2.5, -TURN, TURN), 1.0 - exp(-TURN_EASE * delta))
	var wanted := limit * maxf(cos(angle), 0.18) if want != Vector3.ZERO else 0.0
	speed = move_toward(speed, wanted, (SPEED_UP if wanted > speed else SPEED_DOWN) * delta)
	var now := shallow(at, bow)
	var turned := PlanetMove.tangent(at, bow.rotated(at, turning * delta))
	if turning != 0.0 and shallow(at, turned) > now + 0.001:
		turned = bow
	var next := moved(at, turned * speed * delta)
	if shallow(next, turned) > now:
		next = at
		for off: float in SLIDE:
			var side := moved(at, turned.rotated(at, off) * speed * 0.6 * delta)
			if speed > 0.1 and shallow(side, turned) <= now:
				next = side
				break
		if next == at and want != Vector3.ZERO: # burnu kıyıda: istenen yöne itil
			var push := moved(at, want * PUSH * delta)
			if shallow(push, turned) <= now:
				next = push
		speed = minf(speed, maxf(metres(at, next) / delta, 0.6))
	boat.direction = next
	boat.facing = PlanetMove.tangent(next, turned)
	boat.lean = lerpf(boat.lean, turning * clampf(speed / SPEED, 0.0, 1.2) * 0.07, 1.0 - exp(-3.0 * delta))
	boat.apply_transform()


## Buradan oraya dümdüz, hep derin su mu
func straight(to: Vector3) -> bool:
	return sea.clear(boat.direction, to)


# ---- İnmek ----

func land_near(at: Vector3, reach: float) -> void:
	var spots := shores_near(at, reach)
	for i in mini(spots.size(), 6):
		var spot: Dictionary = spots[i]
		var way := sea.find(boat.direction, spot["berth"])
		if way and metres(way[-1], spot["berth"]) < SETTLE - 1.0 or metres(boat.direction, spot["berth"]) < SETTLE:
			if spot["along"].dot(boat.facing) < 0.0: # öteki yanıyla da yanaşabiliyorsa dönmesin
				var other: Vector3 = -spot["along"]
				var berth := moved(spot["sea"], -other * PlanetBoat.DECK.z)
				if shallow(berth, other) <= 0.0:
					spot["along"] = other
					spot["berth"] = berth
			shore = spot
			state = LAND
			target = spot["berth"]
			path = way
			stuck = 0.0
			return
	world.hud.say(FAR_LINE if spots.is_empty() else NO_ROOM_LINE)


## Son metreler: yerine kayarken yan döner; sonra Beth iner, kayık açılıp suya gömülür
func settle() -> void:
	state = ASHORE
	run_id += 1
	var id := run_id
	var here := shore
	var from := boat.direction
	var bow := boat.facing
	var angle := PlanetMove.tangent(from, bow).signed_angle_to(PlanetMove.tangent(from, here["along"]), from)
	var time := clampf(maxf(metres(from, here["berth"]) / 2.2, absf(angle) / 0.7), 1.0, 4.5)
	boat.stop()
	var tween := boat.new_tween()
	tween.tween_method(func(t: float) -> void:
		boat.direction = from.slerp(here["berth"], t)
		boat.facing = PlanetMove.tangent(boat.direction, bow.rotated(from, angle * smoothstep(0.0, 1.0, t)))
		boat.lean *= 0.95
		boat.apply_transform(), 0.0, 1.0, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tween.finished
	if id != run_id:
		return
	boat.watch = player
	speed = 0.0
	await step_between(here["land"], true)
	if id != run_id:
		return
	state = FOOT
	hold(false)
	player.place(here["land"])
	player.facing = PlanetMove.tangent(here["land"], -here["out"])
	player.apply_transform()
	player.ride.wake_followers()
	for minion: PlanetMinion in player.ride.followers(): # yanındaki yeri suya denk gelebilir
		minion.place(world.free_spot(minion.slot_direction()), player.global_position)
	act.send_off(here["out"], here["run"])
	act.landed()


## Beklemeden çık (ölüm, ışınlanma, ara sahne): kayık suya gömülür
func leave_now() -> void:
	if state == WALK:
		state = FOOT
	if not aboard():
		return
	state = FOOT
	run_id += 1
	hold(false)
	player.ride.wake_followers()
	boat.watch = null
	boat.stop()
	act.send_off(boat.facing, 4.0)


## Denizdeyken oyuncunun ve dünyanın tuşları susar (1, 2, X, kılıç); yalnızca buradakiler çalışır
func hold(on: bool) -> void:
	player.target = Vector3.ZERO
	player.path.clear()
	player.attack_target = null
	player.holding = false
	player.pressed_ground = false
	player.end_roll()
	player.set_walking(false)
	player.set_physics_process(not on)
	player.set_process_unhandled_input(not on)
	world.set_process_unhandled_input(not on)
