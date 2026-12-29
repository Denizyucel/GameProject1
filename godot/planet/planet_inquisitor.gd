# Altın Engizisyoncu: Act II'nin boss'u, X'in inancını zorla yayan baş rahip (Hikaye.md). Boss'ların ortak kuralları
# (planet_boss.gd) + asası (planet_staff.gd) ve sırayla yaptığı iki büyü:
#   güneş sütunları: Ruh Kıran'ın bastığı yere art arda altın daireler; dolunca gökten ışık iner (yürümeye devam eden kurtulur),
#   yargı ışını: önünde uzun bir altın şerit; dolunca ışın geçer (yana çekilen kurtulur). İkinci evrede üç şerit, daha çok daire.
# İkinci evrede iki Kutsayan çağırır (second_phase; planet_inquisition.gd koyar): onlar ayaktayken mührü kırılmaz
# (planet_blesser.gd'nin bildiğimiz kuralı). Cüppesi bacak kemiklerine bağlı: yürüme ve ölüm dışında bacakları sabit.

class_name PlanetInquisitor
extends PlanetBoss

const STYLE := {"name": "Altın Engizisyoncu", "health": 300.0, "damage": 9.0, "size": 1.3, "chase": "walk",
	"chase_speed": 1.9, "attack_speed": 0.9, "cooldown": 1.1, "taunts": false}
const FILE := "res://assets/enemies/engizisyoncu.glb"
const CLIPS := [["pence", "res://assets/animations/sword/attack2.fbx"], ["sutun", "res://assets/animations/spell/spell12.fbx"],
	["isin", "res://assets/animations/spell/spell1.fbx"], ["cagri", "res://assets/animations/spell/spell11.fbx"]]
const RAISE := 0.5 # büyü animasyonlarının, kolun kalktığı anı (0..1)
const RAISE_TIME := 0.5 # o ana bu kadar sürede gelir (sn), büyü bitene kadar orada kalır
const GAP := [3.8, 3.4] # iki büyü arası, evrelere göre (sn)
const REACH := 15.0
const PILLARS := [3, 4]
const PILLAR_EVERY := 0.6 # sn
const PILLAR_FILL := 1.25
const PILLAR_RADIUS := 2.1 # m
const PILLAR_DAMAGE := 13.0
const PILLAR_HEIGHT := 16.0
const BEAMS := [[0.0], [0.0, 0.5, -0.5]] # evrelere göre ışınların açıları (radyan)
const BEAM_WARNING := 1.35
const BEAM_LENGTH := 15.0
const BEAM_WIDTH := 2.3
const BEAM_DAMAGE := 18.0
const BEAM_HEIGHT := 1.3 # m
const REST := 0.6 # büyüden sonra toparlanma: vuruş fırsatı
const CALL_TIME := 1.8
const OUT_SPEED := 1.5 # katedralden çıkarken (m/sn)

var staff := PlanetStaff.new()
var swing := 0.0 # asa: 0 dik tutulur, 1 elle birlikte savrulur
var cast := "" # sutun / isin / cagri; boşsa büyü yok
var cast_time := 0.0
var next_cast := "sutun"
var ability_left := 2.0
var dropped := 0 # bu büyüde kaç sütun başladı
var called := false
var pillars: Array = [] # {"at", "time", "ring", "fill"}
var beams: Array = [] # {"way", "edge", "fill"}
var way_out: Array[Vector3] = [] # katedralden çıkarken yürüdüğü noktalar


func _init() -> void:
	boss_style = STYLE
	golem_health = 680.0
	golem_claw = 16.0 # büyüleri de goleme değiyor


func _ready() -> void:
	super()
	$AltinIsik.position.y = 2.6
	staff.attach(skeleton)


func model_file() -> String:
	return FILE


func gold_tint() -> Color:
	return Color(1.12, 1.1, 1.02) # cüppesi fildişi


func animation_list() -> Array:
	return super().filter(func(spec: Array) -> bool: return spec[0] != "pence") + CLIPS.map(func(clip: Array) -> Array:
		return [clip[0], clip[1], "mixamo_com", false])


## Hazır animasyonlar bu iskelete uyarlanır; vuruş anı ondan sonra yeniden ölçülür
func prepare_shared_animations() -> void:
	super()
	for spec: Array in animation_list():
		if spec[0] in ["idle", "olum"] or CLIPS.any(func(clip: Array) -> bool: return clip[0] == spec[0]):
			var animation := shared_library.get_animation(spec[0])
			RigAnimations.match_rest(animation, spec[1], skeleton)
			if spec[0] != "olum":
				RigAnimations.freeze_legs(animation, skeleton)
	animation_player.add_animation_library("hareket", shared_library)
	claw_hit_moment = RigAnimations.fastest_hand_moment(animation_player, skeleton, "hareket/pence", 0.45)
	animation_player.remove_animation_library("hareket")


## Katedralin kapısında belir, noktalardan geçip dışarı yürü
func come_out(door: Vector3, stops: Array[Vector3]) -> void:
	place(door)
	home_direction = stops.back()
	way_out = stops
	face_now(stops[0] * planet.radius)
	for mesh: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		mesh.transparency = 1.0
		mesh.create_tween().tween_property(mesh, "transparency", 0.0, 1.2)


func is_out() -> bool:
	return way_out.is_empty()


func wait(delta: float) -> void:
	if way_out.is_empty():
		play(idle_animation)
		animation_player.speed_scale = 1.0
		if player:
			face(player.global_position - global_position, delta)
		return
	goal = way_out[0]
	move("walk", OUT_SPEED, delta)
	if goal == Vector3.ZERO: # vardı (ya da önü kapandı)
		way_out.pop_front()


func on_player_respawned() -> void:
	super()
	ability_left = 2.0
	next_cast = "sutun"
	called = false


func update_ability(delta: float) -> bool:
	update_pillars(delta) # daireler büyü bittikten sonra da dolar
	if cast != "":
		update_cast(delta)
		return true
	ability_left -= delta
	if ability_left > 0 or attack_time >= 0 or not is_foe_valid(foe):
		return false
	start_cast(next_cast)
	next_cast = "isin" if next_cast == "sutun" else "sutun"
	return true


func is_casting() -> bool:
	return cast != ""


func start_cast(what: String) -> void:
	cast = what
	cast_time = 0.0
	dropped = 0
	goal = Vector3.ZERO
	attack_time = -1.0
	current = ""
	play("hareket/" + what)
	animation_player.seek(0.0, true)
	animation_player.speed_scale = animation_player.current_animation_length * RAISE / RAISE_TIME
	if what == "isin":
		face_now(ability_target(REACH).global_position)
		for angle: float in BEAMS[phase]:
			var way := facing.rotated(direction, angle)
			beams.append({"way": way, "edge": make_strip(along(way, BEAM_LENGTH / 2.0), way, Vector2(BEAM_WIDTH, BEAM_LENGTH), 0.0, 1.0),
				"fill": make_strip(direction, way, Vector2(BEAM_WIDTH, 0.1), 0.6, 0.5)})


func along(way: Vector3, distance: float) -> Vector3:
	return (direction * planet.radius + way * distance).normalized()


func update_cast(delta: float) -> void:
	cast_time += delta
	if cast_time >= RAISE_TIME:
		animation_player.speed_scale = 0.04 # kolu havada
	var ends := RAISE_TIME
	match cast:
		"sutun":
			if dropped < PILLARS[phase] and cast_time >= RAISE_TIME + dropped * PILLAR_EVERY:
				dropped += 1
				var target := ability_target(REACH)
				if is_foe_valid(target):
					drop_pillar(target.global_position.normalized())
					face_now(target.global_position)
			ends += PILLARS[phase] * PILLAR_EVERY
		"isin":
			var grown := maxf(clampf(cast_time / BEAM_WARNING, 0.0, 1.0) * BEAM_LENGTH, 0.1)
			for beam: Dictionary in beams:
				beam["fill"].size.z = grown
				beam["fill"].global_position = ground(along(beam["way"], grown / 2.0))
			if cast_time >= BEAM_WARNING and not beams.is_empty():
				fire_beams()
			ends = BEAM_WARNING + REST
		"cagri":
			if not called and cast_time >= CALL_TIME * 0.5:
				called = true
				second_phase.emit()
			ends = CALL_TIME
	if cast_time >= ends:
		cast = ""
		ability_left = GAP[phase]
		current = ""
		animation_player.speed_scale = 1.0


func drop_pillar(at: Vector3) -> void:
	var fill := make_circle(at, PILLAR_RADIUS, 0.0, 0.5)
	fill.size = Vector3(0.1, DECAL_DEPTH, 0.1)
	pillars.append({"at": at, "time": 0.0, "ring": make_circle(at, PILLAR_RADIUS, 0.78, 1.0), "fill": fill})


func update_pillars(delta: float) -> void:
	for pillar: Dictionary in pillars.duplicate():
		pillar["time"] += delta
		var grown := maxf(clampf(pillar["time"] / PILLAR_FILL, 0.0, 1.0) * PILLAR_RADIUS * 2.0, 0.1)
		pillar["fill"].size = Vector3(grown, DECAL_DEPTH, grown)
		if pillar["time"] >= PILLAR_FILL:
			pillars.erase(pillar)
			hurt_circle(pillar["at"], PILLAR_RADIUS, PILLAR_DAMAGE)
			flash_out([pillar["ring"], pillar["fill"]])
			var at: Vector3 = pillar["at"]
			show_light(ground(at) + at * (PILLAR_HEIGHT / 2.0 - 0.3), at, PILLAR_RADIUS * 0.85, PILLAR_HEIGHT, 0.15)
			PlanetCamera.shake(0.4)


func fire_beams() -> void:
	var hurt := []
	for beam: Dictionary in beams:
		var way: Vector3 = beam["way"]
		var side := way.cross(direction)
		for victim: Node3D in victims():
			var to := victim.global_position - global_position
			if victim not in hurt and to.dot(way) > 0.0 and to.dot(way) < BEAM_LENGTH and absf(to.dot(side)) < BEAM_WIDTH / 2.0:
				hurt.append(victim) # üç şeridin kesiştiği yerde bir kez
		flash_out([beam["edge"], beam["fill"]])
		show_light(global_position + direction * BEAM_HEIGHT + way * (BEAM_LENGTH / 2.0 + 0.5), way, BEAM_WIDTH * 0.42, BEAM_LENGTH, 0.8)
	for victim: Node3D in hurt:
		victim.take_damage(BEAM_DAMAGE)
	beams.clear()
	PlanetCamera.shake(0.6)


func enter_second_phase() -> void:
	clear_warnings()
	style["cooldown"] = 0.8
	start_cast("cagri")


func clear_warnings() -> void:
	for beam: Dictionary in beams:
		beam["edge"].queue_free()
		beam["fill"].queue_free()
	beams.clear()


func end_ability() -> void:
	clear_warnings()
	for pillar: Dictionary in pillars:
		pillar["ring"].queue_free()
		pillar["fill"].queue_free()
	pillars.clear()
	cast = ""
	current = ""


## Asa: yürürken, beklerken ve büyüde dik; vururken elle birlikte. Büyüde güneşi parlar
func _process(delta: float) -> void:
	swing = move_toward(swing, 1.0 if attack_time >= 0 or not alive else 0.0, delta * 5.0)
	staff.follow(direction, facing, smoothstep(0.0, 1.0, swing))
	staff.shine(move_toward(staff.shining, 1.0 if cast != "" else 0.0, delta * 3.0))
