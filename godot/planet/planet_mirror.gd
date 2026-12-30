# Ayna Tayfı: Act III'ün boss'u, Ruh Kıran'ın aynadaki hali (Hikaye.md: "Ben de mi canavarım?"). Boss'ların ortak kuralları
# (planet_boss.gd) + oyuncunun kendi büyüleri: aynı model, aynı kılıç vuruşları, aynı mızrak (camdan: planet_mirror_spear.gd).
# Kılıcı onunkinin aynısı (planet_combat.gd): üç vuruşluk zincir (SWINGS; her darbeden önce parlar, F ile karşılanır), uzaktakinin
# üstüne sıçrama (iniş yeri yerde mavi daire; F tutmaz, kaçılır) ve karşılama: oyuncunun hafif vuruşunu tutar, hemen ağır karşılık verir
# (GUARD_EVERY). Tepeden indirme ve sıçrama karşılanmaz.
# Mızrak: yerde ince mavi bir çizgi belirir (AIM sn), sonra uçar; yana adım atan kurtulur. Oyuncu mızrak atınca o da
# karşılık verir. İkinci evrede yansıma iskeletlerini çağırır (second_phase; planet_reflection.gd koyar), üç mızrak birden atar
# ve ara ara aynadan geçer: dağılıp salonun ortasına göre oyuncunun tam karşısında belirir. Mührü yok: sonunda cam gibi dağılır.
# Görünüşü planet_memory.gdshader (skin_mix: yüzü ve giysisi seçilsin).

class_name PlanetMirror
extends PlanetBoss

const STYLE := {"name": "Ayna Tayfı", "health": 200.0, "damage": 5.0, "size": 1.04, "chase": "run",
	"chase_speed": 2.7, "attack_speed": 1.1, "cooldown": 1.2, "taunts": false}
const FILE := "res://assets/character/necromancer-kadin.glb"
const IDLE := "res://assets/character/idle.fbx"
const SPELL := "res://assets/animations/spell/spell%d.fbx"
const SWORD_FILE := "res://assets/weapons/sword.glb"
const SPEAR := preload("res://planet/planet_mirror_spear.tscn")
const SHADER := preload("res://planet/planet_memory.gdshader")
const BLUE := Color(0.5, 0.76, 1.0)
const SWINGS := [ # zincirin vuruşları (planet_combat.gd CHAIN sırasıyla). golem: golem_claw'ın payı, arc: rakip ne kadar önünde olmalı (kosinüs). Hızları oyuncununkinden az: önce parıltısı görünsün
	{"speed": 0.74, "damage": 2.5, "golem": 0.35, "arc": 0.1},
	{"speed": 0.74, "damage": 2.5, "golem": 0.35, "arc": 0.1},
	{"speed": 0.85, "damage": 7.0, "golem": 0.9, "arc": 0.75},
]
const SWING_SIDE := 0.6 # hedefin yanındakilere düşen hasar payı
const CHAIN_REACH := 3.0 # rakip bundan uzağa kaçtıysa zincir biter (m)
const TRACK := 5.0 # vuruş başlarken rakibe dönme sıkılığı; parıltısı çıkınca (GLINT_BEFORE) yönü sabit: yana kaçan kurtulur
const LEAP_SPEED := 1.0
const LEAP_EVERY := [8.0, 6.0] # evrelere göre (sn)
const LEAP_RADIUS := 2.0
const LEAP_DAMAGE := 10.0
const GUARD_EVERY := [7.0, 5.0]
const GUARD_SEES := 0.36 # oyuncunun darbesine bu kadar kala kılıcını kaldırır (sn)
const GUARD_HOLD := 0.16 # karşıladıktan bu kadar sonra karşılık verir
const TRAIL := [Color(0.92, 0.97, 1.0), Color(0.2, 0.5, 1.0)]
const AIM := 0.85 # mızraktan önce uyarı (sn)
const AIM_TRACK := 0.3 # bu süre boyunca çizgi rakibi izler, sonra sabit
const AIM_REST := 0.45 # fırlattıktan sonra toparlanma
const AIM_REACH := 14.0
const AIM_WIDTH := 1.1
const FANS := [[0.0], [0.0, 0.42, -0.42]] # evrelere göre mızrakların açıları (radyan)
const SPEAR_EVERY := [4.6, 4.0]
const SPEAR_HEIGHT := 1.3
const ANSWER := 0.3 # oyuncu mızrak atınca bu kadar sonra o da nişan alır (sn)
const ANSWER_GAP := 2.2 # iki karşılık arası en az
const CALL_TIME := 1.9
const STEP_AFTER := 2 # ikinci evrede bu kadar mızraktan sonra aynadan geçer
const STEP_TIME := 0.4 # dağılma ve belirme, ayrı ayrı (sn)
const SEEN := [6.5, 9.5] # dövüşten önce: ortaya bu kadar yaklaşınca tam görünür / bundan uzakta görünmez (m)
const STEP_NEAR := 3.0 # geçtiği yer oyuncuya en az bu kadar uzak (m)
const FADE_AWAY := 3.0 # ölünce dağılması (sn)

signal guarded # oyuncunun vuruşunu karşıladı

static var moves := {} # oyuncunun hareketleri, bu iskelete uydurulmuş (PlanetCombat.load_moves)
static var release := 0.4 # mızrağın elden çıktığı an

var hall := Vector3.ZERO # salonun ortası (yön): aynanın ekseni
var copying := false # dövüşten önce: ortanın öte yanında oyuncunun hareketini aynen yapar
var meshes: Array[MeshInstance3D] = []
var trail: PlanetSwordTrail
var move_now := {} # süren kılıç hareketi (zincir, sıçrama, karşılama)
var move_time := 0.0 # klibindeki saniye
var move_speed := 1.0
var link := 0
var lunge := 0.0
var leap_left := 4.0
var guard_left := 3.0
var leap_at := Vector3.ZERO # sıçramanın ineceği yer (yön)
var circle: Decal
var cast := "" # mizrak / cagri / gecis / sicrama / karsilama; boşsa büyü yok
var cast_time := 0.0
var cast_done := false # bu büyünün işi yapıldı (mızrak uçtu, iskeletler çağrıldı, yeri değişti)
var spear_left := 2.5
var since_answer := 0.0
var was_throwing := false
var thrown := 0
var strips: Array = [] # {"angle", "decal"}


func _init() -> void:
	boss_style = STYLE
	golem_health = 540.0
	golem_claw = 12.0
	fit_animations = true # oyuncunun modeli
	run_stride = PlanetGait.RUN_STRIDE / float(STYLE["size"]) # adımı oyuncununkiyle aynı: konuşmadan önce onun hareketini aynen yapıyor
	run_lift = 1.0
	sealed = false
	warning_color = BLUE
	body_radius = 0.4
	body_weight = 4.0


func _ready() -> void:
	var sword := Weapon.prepare_sword((load(SWORD_FILE) as PackedScene).instantiate(), 1.1, 0.89)
	if Weapon.attach_to_hand(skeleton, "Right", sword):
		trail = PlanetSwordTrail.new(skeleton, sword)
		trail.tint(TRAIL[0], TRAIL[1])
	else:
		sword.free()
	var skins := {} # beden, kapüşon ve yüzün dokuları ayrı: her parça kendi dokusuyla cam olur
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin:
			var list: Array[Texture2D] = []
			for k in mesh.mesh.get_surface_count():
				list.append((mesh.get_active_material(k) as BaseMaterial3D).albedo_texture)
			skins[mesh] = list
	super()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if skins.has(mesh):
			for k in skins[mesh].size():
				mesh.set_surface_override_material(k, make_glass(skins[mesh][k]))
		else:
			mesh.material_override = make_glass(null)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # yansımanın gölgesi yok
		meshes.append(mesh)
	$AltinIsik.light_color = BLUE
	if trail:
		add_child(trail)


static func make_glass(skin: Texture2D) -> ShaderMaterial:
	var glass := ShaderMaterial.new()
	glass.shader = SHADER
	glass.set_shader_parameter("body", Color(0.3, 0.42, 0.6))
	glass.set_shader_parameter("rim", Color(0.55, 0.8, 1.0))
	glass.set_shader_parameter("rim_power", 2.4)
	glass.set_shader_parameter("rim_glow", 1.1)
	glass.set_shader_parameter("veins", 0.55)
	glass.set_shader_parameter("life", 0.35)
	glass.set_shader_parameter("noise_scale", 0.9)
	glass.set_shader_parameter("noise", PlanetMaterials.noise_cube())
	if skin:
		glass.set_shader_parameter("skin", skin)
		glass.set_shader_parameter("skin_mix", 0.85)
	return glass


func model_file() -> String:
	return FILE


func animation_list() -> Array:
	var list := super().filter(func(spec: Array) -> bool: return spec[0] not in ["pence", "gosteri", "olum"]).map(func(spec: Array) -> Array:
		if spec[0] == "run" and ResourceLoader.exists(PlanetGait.RUN_FILE):
			return ["run", PlanetGait.RUN_FILE, PlanetGait.RUN_NAME, true]
		return [spec[0], IDLE, spec[2], true] if (spec[0] as String).begins_with("idle") else spec)
	list += [["pence", PlanetPlayer.ATTACK_FILES[0], "mixamo_com", false], ["olum", IDLE, "mixamo_com", true],
		["mizrak", SPELL % 1, "mixamo_com", false], ["cagri", SPELL % 11, "mixamo_com", false]]
	if ResourceLoader.exists(PlanetPlayer.MOTIONS_FILE):
		list.append(["takla", PlanetPlayer.MOTIONS_FILE, "takla", false]) # oyuncu takla atınca yansıması da atar
	return list


func prepare_shared_animations() -> void:
	super()
	animation_player.add_animation_library("hareket", shared_library)
	if animation_player.has_animation("hareket/takla"):
		RigAnimations.take_travel(shared_library.get_animation("takla"), skeleton)
		RigAnimations.keep_grounded(shared_library.get_animation("takla"), animation_player, skeleton, "hareket/takla", true)
	moves = PlanetCombat.load_moves(shared_library, animation_player, skeleton)
	release = RigAnimations.fastest_hand_moment(animation_player, skeleton, "hareket/mizrak", 0.4)
	animation_player.remove_animation_library("hareket")


func set_fade(amount: float) -> void:
	for mesh in meshes:
		mesh.set_instance_shader_parameter("fade", amount)
	$AltinIsik.light_energy = 1.2 * (1.0 - amount)


## Dövüşten önce: oyuncunun yansıması. O yürüyünce yürür, durunca durur; ortaya yaklaştıkça belirir
func wait(delta: float) -> void:
	if not copying:
		super(delta)
		face(player.global_position - global_position, delta)
		return
	direction = opposite()
	facing = player.facing.rotated(hall, PI)
	apply_transform()
	set_fade(smoothstep(SEEN[0], SEEN[1], player.direction.distance_to(hall) * planet.radius))
	var clip: String = player.attack.get("clip", "")
	if trail:
		trail.on = player.combat.trail != null and player.combat.trail.on
	if clip != "" and animation_player.has_animation(clip): # kılıcını savurunca o da savurur
		if current != clip:
			play_move(clip, 1.0)
	elif player.roll_time >= 0:
		play("hareket/takla")
	else:
		var gait := "run" if player.gait.pace > PlanetGait.RUN_OVER else "walk"
		play("hareket/" + gait if player.walking else idle_animation)
		if player.walking:
			animation_player.speed_scale = player.gait.pace / (float(clip_speeds[gait]) * float(style["size"]))
			return
	animation_player.speed_scale = player.animation_player.speed_scale


## Oyuncunun salonun ortasına göre tam karşısı
func opposite() -> Vector3:
	return player.direction.rotated(hall, PI).normalized()


func update_flash() -> void:
	super()
	flash_material.albedo_color = Color(0.75, 0.9, 1.0, flash_material.albedo_color.a)


func play_move(clip: String, speed: float) -> void:
	current = clip
	animation_player.play(clip, PlanetCombat.BLEND)
	animation_player.seek(0.0, true)
	animation_player.speed_scale = speed


# --- Kılıç: oyuncunun zinciri ---

func start_attack() -> void:
	swing(0)


func swing(index: int) -> void:
	var chain: Array[Dictionary] = moves["chain"]
	link = mini(index, chain.size() - 1)
	attack_time = 0.0
	attack_has_hit = false
	start_move(chain[link], SWINGS[mini(link, SWINGS.size() - 1)]["speed"], foe.global_position)


## Bir hareketi başlat; hedefe kalan mesafeyi atılma kapatır
func start_move(move: Dictionary, speed: float, toward: Vector3) -> void:
	move_now = move
	move_time = move["from"]
	move_speed = speed
	face_now(toward)
	var step := RigAnimations.root_at(move["way"], float(move["hit"]) - float(move["from"]))
	lunge = clampf(ground_distance(toward) - step.y - float(move["stand"]), 0.0, move["lunge"]) if move.has("lunge") else 0.0
	play_move(move["clip"], speed)


## Hareketi ilerlet, bedeni taşı; darbe anı bu karede geçildiyse true
func advance(delta: float) -> bool:
	var before := move_time
	move_time += delta * move_speed
	PlanetCombat.carry(self, move_now, before, move_time, lunge)
	apply_transform()
	var hit: float = move_now["hit"]
	if trail:
		trail.on = move_time > hit - 0.24 and move_time < hit + 0.1
		trail.strength = 1.0 if int(move_now.get("force", 0)) >= 3 else 0.75
	return before < hit and move_time >= hit


func update_attack(delta: float) -> void:
	attack_time += delta
	var left := (float(move_now["hit"]) - move_time) / move_speed
	warn(left, delta)
	if left > GLINT_BEFORE and is_foe_valid(foe) and ground_distance(foe.global_position) > 0.3:
		PlanetCombat.turn_to(self, foe, TRACK * delta)
	if advance(delta):
		attack_has_hit = true
		land_swing()
		if attack_time < 0:
			return # karşılandı
	var chain: Array[Dictionary] = moves["chain"]
	if move_time >= float(move_now["free"]) and link < mini(SWINGS.size(), chain.size()) - 1 and is_foe_valid(foe) and ground_distance(foe.global_position) <= CHAIN_REACH:
		swing(link + 1)
	elif move_time >= float(move_now["to"]):
		stop_move()
		cooldown = style["cooldown"]


## Darbe: önündeki herkes; rakibi tam, yanındakiler SWING_SIDE kadar
func land_swing() -> void:
	var kind: Dictionary = SWINGS[mini(link, SWINGS.size() - 1)]
	var heavy: bool = link == SWINGS.size() - 1
	if heavy:
		PlanetBlows.dust(global_position + facing * 1.2, 6, 0.9)
	for one: Node3D in victims():
		if ground_distance(one.global_position) > HIT_REACH or facing.dot(PlanetMove.tangent(direction, one.global_position - global_position)) < float(kind["arc"]):
			continue
		var damage: float = golem_claw * float(kind["golem"]) if one.is_in_group("golem") else float(kind["damage"])
		if one != foe:
			damage *= SWING_SIDE
		if one.has_method("take_blow"):
			one.take_blow(damage, self)
		else:
			one.take_damage(damage)


## Vuruşun ortasında yediği darbe yönünü çevirmesin (enemy.gd saldırana döndürüyor): goleme savururken yanındaki oyuncuya kaymasın
func hit(from: Vector3, damage: float) -> bool:
	var before := facing
	var busy := attack_time >= 0
	var dead := super(from, damage)
	if busy and attack_time >= 0 and not dead:
		facing = before
		apply_transform()
	return dead


## Hareket bitti ya da kesildi
func stop_move() -> void:
	attack_time = -1.0
	move_now = {}
	current = ""
	animation_player.speed_scale = 1.0
	if trail:
		trail.on = false


func parried(by: Vector3) -> void:
	super(by)
	stop_move()
	guard_left = maxf(guard_left, PARRIED_TIME + 0.6) # açık kaldı: karşılığı yesin


# --- Karşılama ---

## Oyuncu hafif bir vuruşa başladı ve darbesi inmek üzere: kılıcını kaldırsın mı
func sees_strike() -> bool:
	var combat := player.combat as PlanetCombat
	if guard_left > 0.0 or (moves["parry"] as Dictionary).is_empty() or not combat.active() or combat.landed or combat.victim != self:
		return false
	return int(player.attack.get("force", 3)) < 3 and (float(player.attack["hit"]) - combat.time) / combat.speed <= GUARD_SEES


## Kılıç darbesi: kılıcı kalkıksa hafif olanı tutar
func take_strike(from: Vector3, damage: float, power: int) -> bool:
	if cast != "karsilama" or cast_done or power >= 3 or not fighting:
		return super(from, damage, power)
	cast_done = true
	cast_time = 0.0
	PlanetCombat.clash(self, player)
	player.combat.blocked()
	guarded.emit()
	return false


# --- Büyüler ve sıçrama ---

func update_ability(delta: float) -> bool:
	since_answer += delta
	var throwing: bool = not player.spear.is_empty()
	if throwing and not was_throwing and since_answer > ANSWER_GAP: # oyuncu mızrak attı: aynadaki de atar
		since_answer = 0.0
		spear_left = minf(spear_left, ANSWER)
	was_throwing = throwing
	if cast != "":
		update_cast(delta)
		return true
	spear_left -= delta
	leap_left -= delta
	guard_left -= delta
	if attack_time >= 0 or not is_foe_valid(foe):
		return false
	if sees_strike():
		start_cast("karsilama")
		return true
	if can_leap():
		start_cast("sicrama")
		return true
	if spear_left > 0:
		return false
	if phase == 1 and thrown >= STEP_AFTER and player.alive:
		start_cast("gecis")
	else:
		start_cast("mizrak")
	return true


func is_casting() -> bool:
	return cast != ""


func can_leap() -> bool:
	var target := ability_target(PlanetCombat.LEAP_RANGE[1])
	if leap_left > 0.0 or (moves["leap"] as Dictionary).is_empty() or not is_foe_valid(target):
		return false
	var distance := ground_distance(target.global_position)
	return distance >= PlanetCombat.LEAP_RANGE[0] and distance <= PlanetCombat.LEAP_RANGE[1] \
		and PlanetMove.clear_way(planet, objects, decor, direction, target.global_position.normalized())


func start_cast(what: String) -> void:
	stop_move()
	cast = what
	cast_time = 0.0
	cast_done = false
	goal = Vector3.ZERO
	match what:
		"gecis":
			play(idle_animation)
			return
		"karsilama":
			foe = player # karşılığı da ona
			start_move(moves["parry"], moves["parry"]["speed"], player.global_position)
			return
		"sicrama":
			leap_at = ability_target(PlanetCombat.LEAP_RANGE[1]).global_position.normalized()
			circle = make_circle(leap_at, LEAP_RADIUS, 0.0, 0.5)
			circle.emission_energy = 0.1 # inişe doğru parlar
			circle.create_tween().tween_property(circle, "emission_energy", 0.8, (float(PlanetCombat.LEAP["hit"]) - float(PlanetCombat.LEAP["from"])) / LEAP_SPEED - 0.05)
			start_move(moves["leap"], LEAP_SPEED, leap_at * global_position.length())
			return
	play("hareket/" + what)
	animation_player.seek(0.0, true)
	animation_player.speed_scale = animation_player.current_animation_length * (release / AIM if what == "mizrak" else 1.0 / CALL_TIME)
	if what == "mizrak":
		face_now(ability_target(AIM_REACH).global_position)
		for angle: float in FANS[phase]:
			var way := facing.rotated(direction, angle)
			strips.append({"angle": angle, "decal": make_strip(along(way), way, Vector2(AIM_WIDTH, AIM_REACH), 0.35, 0.7)})


func along(way: Vector3) -> Vector3:
	return (direction * planet.radius + way * (AIM_REACH / 2.0 + 0.5)).normalized()


func update_cast(delta: float) -> void:
	cast_time += delta
	var ends := CALL_TIME
	match cast:
		"karsilama":
			advance(delta)
			ends = GUARD_HOLD if cast_done else (float(move_now["to"]) - float(move_now["from"])) / move_speed
			face(player.global_position - global_position, delta)
		"sicrama":
			ends = (float(move_now["to"]) - float(move_now["from"])) / move_speed
			if advance(delta):
				cast_done = true
				land_leap()
		"mizrak":
			ends = AIM + AIM_REST
			if cast_time < AIM_TRACK:
				track()
			if cast_time >= AIM and not cast_done:
				cast_done = true
				throw_spears()
		"cagri":
			if cast_time >= CALL_TIME * 0.5 and not cast_done:
				cast_done = true
				second_phase.emit()
		"gecis":
			ends = STEP_TIME * 2.0
			set_fade(clampf(1.0 - absf(cast_time - STEP_TIME) / STEP_TIME, 0.0, 1.0))
			if cast_time >= STEP_TIME and not cast_done:
				cast_done = true
				cross_over()
	if cast_time >= ends:
		var was := cast
		cast = ""
		stop_move()
		match was:
			"gecis":
				set_fade(0.0)
				thrown = 0
				spear_left = 0.2 # karşına geçer geçmez nişan alır
			"sicrama":
				leap_left = LEAP_EVERY[phase]
				spear_left = maxf(spear_left, 0.8)
			"karsilama":
				guard_left = GUARD_EVERY[phase]
				if cast_done and player.alive:
					swing(SWINGS.size() - 1) # tepeden: karşılığını veriyor
			_:
				spear_left = SPEAR_EVERY[phase]


func land_leap() -> void:
	flash_out([circle])
	circle = null
	PlanetBlows.dust(global_position + facing * 0.9, 14, 1.9)
	PlanetCamera.shake(0.5)
	hurt_circle(leap_at, LEAP_RADIUS, LEAP_DAMAGE)


## Nişan: çizgiler rakibi izler
func track() -> void:
	var target := ability_target(AIM_REACH)
	if not is_foe_valid(target):
		return
	face_now(target.global_position)
	for strip: Dictionary in strips:
		var way := facing.rotated(direction, strip["angle"])
		var decal: Decal = strip["decal"]
		decal.global_basis = PlanetMove.surface_basis(along(way), way)
		decal.global_position = ground(along(way))


func throw_spears() -> void:
	thrown += 1
	var hurt: Array[Node3D] = [] # üç mızrağın ortak listesi: dibindeyken üçü birden vurmasın
	for strip: Dictionary in strips:
		var way := facing.rotated(direction, strip["angle"])
		var projectile: PlanetMirrorSpear = SPEAR.instantiate()
		projectile.planet = planet
		projectile.objects = objects
		projectile.decor = decor
		get_parent().add_child(projectile)
		projectile.already_hit = hurt
		projectile.launch_on((direction * planet.radius + way * 0.6).normalized(), way, SPEAR_HEIGHT)
	flash_out(strips.map(func(strip: Dictionary) -> Decal: return strip["decal"]))
	strips.clear()


## Aynadan geç: salonun ortasına göre oyuncunun simetriği. Oyuncu ortadaysa sırtının STEP_NEAR arkası
func cross_over() -> void:
	var at := opposite()
	if at.distance_to(player.direction) * planet.radius < STEP_NEAR:
		at = (player.direction * planet.radius - player.facing * STEP_NEAR).normalized()
	if PlanetMove.open_at(planet, objects, decor, at):
		direction = at
	face_now(player.global_position)
	foe = null


func enter_second_phase() -> void:
	clear_marks()
	set_fade(0.0)
	style["cooldown"] = 0.9
	thrown = 0
	start_cast("cagri")


## Yerdeki uyarıları sil
func clear_marks() -> void:
	for strip: Dictionary in strips:
		(strip["decal"] as Decal).queue_free()
	strips.clear()
	if circle:
		circle.queue_free()
		circle = null


func end_ability() -> void:
	clear_marks()
	stop_move()
	cast = ""
	thrown = 0
	spear_left = 2.5
	leap_left = 4.0
	guard_left = 3.0
	set_fade(0.0)


## Yıkılmaz: durur ve cam tozu gibi dağılır
func die() -> void:
	super()
	animation_player.speed_scale = 0.25
	var tween := create_tween()
	tween.tween_method(set_fade, 0.0, 1.0, FADE_AWAY).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(queue_free)


func update_death(_delta: float) -> void:
	pass
