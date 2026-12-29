# Işık Tiranı: X, Act IV boss'unun birinci evresi (Hikaye.md: altın ışık, kalkanlar, dünyayı kurtardığını haykırır). Boss'ların
# ortak kuralları (planet_boss.gd) + ışıktan bir kılıç ve üç büyü:
#   atılım: önünde altın bir şerit; dolunca ışık hızıyla içinden geçer (yana çekilen kurtulur). Kademe arttıkça art arda.
#   ışık kafesi: döşeme şerit şerit yanar: önce bir sıra şerit, onlar patlarken aradakiler (bir şerit yana adım at, geri dön).
#   kalkan: canı üçte ikiye ve üçte bire inince ortaya süzülür, ışıktan bir küreye girer. Küreyi üç kandil besler
#     (planet_lantern.gd); bu sırada çevresinde güneş ışınları saat ibresi gibi döner. Kandiller kırılınca düşer, diz çöker ve
#     STAGGER sn savunmasız kalır. Kalkandayken hasar almaz.
# Canı bitince ölmez: mührü çatlar, halesi dağılır, diz çöker; yerine ikinci evre geçer (planet_broken.gd). Yeri ve sözleri:
# planet_summit.gd. Modeli tools/planet/x_head.mjs yapar; yüzeyleri SURFACES, yüzündeki altın yaldız planet_x_face.gdshader.
# Yalnız dövüşülür: golem yok. Pelerini bacaklara bağlı: yürüme ve koşma dışında bacakları sabit.

class_name PlanetTyrant
extends PlanetBoss

signal shielded(stage: int) # kalkana girdi (1, 2)
signal lantern_broken(left: int, at: Vector3)
signal shield_broken
signal shield_struck # kalkandayken vuruldu

const STYLE := {"name": "Işık Tiranı", "health": 300.0, "damage": 6.0, "size": 1.12, "chase": "walk",
	"chase_speed": 2.3, "attack_speed": 1.15, "cooldown": 1.0, "taunts": false}
const FILE := "res://assets/enemies/isik-tirani.glb"
const IDLE := "res://assets/character/idle.fbx"
const CLIPS := [["pence", "res://assets/animations/sword/attack2.fbx"], ["atilim", "res://assets/animations/sword/attack4.fbx"],
	["kafes", "res://assets/animations/spell/spell12.fbx"], ["kalkan", "res://assets/animations/spell/spell11.fbx"]]
const GATES := [0.667, 0.334] # canı bu oranlara inince kalkan
const GAP := [2.6, 2.2, 1.9] # iki büyü arası, kademelere göre (sn)
const REACH := 15.0
const STRIP_PAD := 0.12
const RAISE := 0.5 # büyü animasyonlarının, kolun kalktığı anı
const RAISE_TIME := 0.45
# Atılım
const DASHES := [1, 2, 3]
const DASH_WARNING := [0.95, 0.75] # ilki, sonrakiler (sn)
const DASH_TRACK := 0.3 # bu süre rakibi izler
const DASH_LENGTH := 11.0
const DASH_WIDTH := 1.9
const DASH_TIME := 0.24
const DASH_DAMAGE := 15.0
const DASH_REST := 0.75
# Işık kafesi
const CAGES := [2, 3, 4] # kaç sıra
const LANE := 3.0 # şeridin eni; aralarında bir şerit boşluk (m)
const CAGE_WARNING := [1.35, 1.15] # ilk sıra, sonrakiler
const CAGE_DAMAGE := 13.0
const CAGE_REST := 0.6
# Kalkan
const GLIDE := 0.8 # ortaya süzülmesi (sn)
const HOVER := 1.5 # havada asılı durduğu yükseklik (m)
const LANTERNS := 3
const LANTERN_AT := 11.2 # ortadan (m)
const RAYS := [2, 3] # birinci ve ikinci kalkanda
const RAY_SPEED := [0.2, 0.23] # radyan / sn: kenarda 3 m/sn'den yavaş, yürüyen kaçar
const RAY_WARNING := 1.6 # ışınlar yerde çizgi olarak belirir, sonra yanar
const RAY_FROM := 1.6
const RAY_WIDTH := 1.0
const RAY_DAMAGE := 6.0
const RAY_EVERY := 0.6 # içinde kalan bu aralıkla yanar (sn)
const STAGGER := 4.2
const SHIELD_SHADER := preload("res://planet/planet_shield.gdshader")
const BLADE := "res://assets/weapons/sword.glb"

const SURFACES := {"armour": 0, "cape": 1, "face": 2, "halo": 3}
const FACE_SHADER := preload("res://planet/planet_x_face.gdshader")

var skin: MeshInstance3D # bedeni
var armour: StandardMaterial3D
var face_material := ShaderMaterial.new()
var roof: PlanetRoof
var stage := 0 # geçilen kalkan sayısı
var cast := "" # atilim / kafes / kalkan / bitkin; boşsa büyü yok
var cast_time := 0.0
var ability_left := 1.6
var next_cast := "atilim"
var hover := 0.0
var kneel := PlanetKneel.new()
var blade: Node3D
var dashes := 0 # bu büyüde yapılan atılımlar
var dash_warning := 1.0
var dash_done := false
var dash_from := Vector3.ZERO
var dash_to := Vector3.ZERO
var dash_hurt := []
var dash_strip: Array = [] # [kenar, dolgu]
var cages: Array = [] # {"axis", "shift", "decals", "time", "warning"}
var cage_count := 0
var cage_way := Vector2.RIGHT
var cage_shift := 0.0
var glide_from := Vector3.ZERO
var lanterns: Array[PlanetLantern] = []
var shield := MeshInstance3D.new()
var shield_up := false
var shield_on := 0.0
var shield_struck_at := -10.0
var rays: Array = [] # {"beam", "strip"}
var ray_angle := 0.0
var ray_burn := {} # kurban → bir daha ne zaman yanar


func _init() -> void:
	boss_style = STYLE
	golem_health = STYLE["health"]
	golem_claw = STYLE["damage"]
	body_radius = 0.5


func _ready() -> void:
	super()
	soul_rises = false # ölmüyor: mührü yalnızca çatlar
	skeleton.add_child(kneel)
	dress()
	$AltinIsik.position.y = 2.2
	$AltinIsik.light_energy = 1.8
	$AltinIsik.omni_range = 7.0
	blade = Weapon.prepare_sword((load(BLADE) as PackedScene).instantiate(), 1.35, 0.89)
	var fire := StandardMaterial3D.new()
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.albedo_color = Color(1.0, 0.86, 0.55)
	fire.disable_fog = true
	var halo := StandardMaterial3D.new() # çevresinde ince bir ışık
	halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo.albedo_color = Color(0.55, 0.32, 0.08)
	halo.disable_fog = true
	halo.grow = true
	halo.grow_amount = 0.035
	fire.next_pass = halo
	for mesh: MeshInstance3D in blade.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = fire
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	take_blade()
	var ball := SphereMesh.new()
	ball.radius = 1.75
	ball.height = 3.5
	ball.radial_segments = 40
	ball.rings = 20
	shield.mesh = ball
	var glass := ShaderMaterial.new()
	glass.shader = SHIELD_SHADER
	shield.material_override = glass
	shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shield.visible = false
	add_child(shield)


## Zırhın altını kendine ait (sönebilsin), pelerin de aynı ışımayla, yüzü yaldızlı
func dress() -> void:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin and mesh.mesh.get_surface_count() == SURFACES.size():
			skin = mesh
	armour = golds[model_file()].duplicate()
	skin.set_surface_override_material(SURFACES["armour"], armour)
	skin.set_surface_override_material(SURFACES["halo"], armour)
	var cape: StandardMaterial3D = skin.mesh.surface_get_material(SURFACES["cape"]).duplicate()
	cape.emission_enabled = true
	cape.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	cape.emission = Color(0.9, 0.62, 0.28)
	cape.emission_texture = cape.albedo_texture
	cape.emission_energy_multiplier = 0.1
	skin.set_surface_override_material(SURFACES["cape"], cape)
	var own: BaseMaterial3D = skin.mesh.surface_get_material(SURFACES["face"])
	face_material.shader = FACE_SHADER
	face_material.set_shader_parameter("skin", own.albedo_texture)
	face_material.set_shader_parameter("bumps", own.normal_texture)
	face_material.set_shader_parameter("metal", own.metallic_texture)
	face_material.set_shader_parameter("noise", PlanetMaterials.noise_cube())
	set_face({"gilt": 0.42, "eyes": 1.0, "tears": 0.0, "cracks": 0.0})
	skin.set_surface_override_material(SURFACES["face"], face_material)


func set_face(looks: Dictionary) -> void:
	for key: String in looks:
		face_material.set_shader_parameter(key, looks[key])


## Yüzün bir değerini zamanla değiştir (yaldız dökülür, gözleri söner...)
func fade_face(key: String, to: float, time: float) -> void:
	create_tween().tween_method(func(value: float) -> void: face_material.set_shader_parameter(key, value),
		float(face_material.get_shader_parameter(key)), to, time)


func hide_halo() -> void:
	var none := StandardMaterial3D.new()
	none.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	none.albedo_color = Color.TRANSPARENT
	skin.set_surface_override_material(SURFACES["halo"], none)


## Hale altın kıymıklara dağılır
func shatter_halo() -> void:
	hide_halo()
	var shards := GPUParticles3D.new()
	shards.amount = 70
	shards.lifetime = 1.6
	shards.one_shot = true
	shards.explosiveness = 1.0
	shards.local_coords = true
	var fly := ParticleProcessMaterial.new()
	fly.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	fly.emission_ring_axis = Vector3.BACK
	fly.emission_ring_radius = 0.45
	fly.emission_ring_inner_radius = 0.36
	fly.emission_ring_height = 0.05
	fly.direction = Vector3.UP
	fly.spread = 180.0
	fly.initial_velocity_min = 0.6
	fly.initial_velocity_max = 2.6
	fly.gravity = Vector3(0, -5.0, 0)
	fly.angular_velocity_min = -400.0
	fly.angular_velocity_max = 400.0
	fly.particle_flag_rotate_y = false
	fly.scale_min = 0.5
	fly.scale_max = 1.4
	shards.process_material = fly
	var prism := PrismMesh.new()
	prism.size = Vector3(0.05, 0.19, 0.03)
	prism.material = armour
	shards.draw_pass_1 = prism
	add_child(shards)
	shards.position = Vector3(0, 1.85, -0.15)
	shards.restart()
	shards.finished.connect(shards.queue_free)


## Bu modelde parmak kemikleri yok (Weapon.attach_to_hand onlara bakar): kollar yana açık dinlenirken baş parmak öne bakar,
## kılıç da öne. grow_amount modelin kendi biriminde (kılıç ~1.9 birim).
func take_blade() -> void:
	var bone := skeleton.find_bone("mixamorig_RightHand")
	var rest := skeleton.get_bone_global_rest(bone)
	var fingers := skeleton.get_bone_global_rest(skeleton.find_bone("mixamorig_RightHandMiddle4")).origin
	var hand := BoneAttachment3D.new()
	hand.name = "RightElSilahi"
	hand.bone_name = "mixamorig_RightHand"
	skeleton.add_child(hand)
	var pivot := Node3D.new()
	var held := Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), rest.origin.lerp(fingers, 0.5))
	pivot.transform = rest.affine_inverse() * held
	pivot.scale = Vector3.ONE / skeleton.global_basis.get_scale().x
	hand.add_child(pivot)
	pivot.add_child(blade)


func model_file() -> String:
	return FILE


func gold_tint() -> Color:
	return Color(1.4, 1.34, 1.2)


func animation_list() -> Array:
	return super().filter(func(spec: Array) -> bool: return spec[0] not in ["pence", "idle2", "idle3", "gosteri"]) \
		+ CLIPS.map(func(clip: Array) -> Array: return [clip[0], clip[1], "mixamo_com", false]) \
		+ [["idle2", IDLE, "mixamo_com", true], ["idle3", IDLE, "mixamo_com", true]]


func prepare_shared_animations() -> void:
	super()
	for spec: Array in animation_list():
		if spec[0] in ["walk", "run"]:
			continue
		var animation := shared_library.get_animation(spec[0])
		RigAnimations.match_rest(animation, spec[1], skeleton)
		if spec[0] != "olum":
			RigAnimations.freeze_legs(animation, skeleton)
	animation_player.add_animation_library("hareket", shared_library)
	claw_hit_moment = RigAnimations.fastest_hand_moment(animation_player, skeleton, "hareket/pence", 0.45)
	animation_player.remove_animation_library("hareket")


func is_casting() -> bool:
	return cast != ""


## Uyarılar döşemenin düzleminde: kenarı dışına taşan şeridin ortası da
func ground(at: Vector3) -> Vector3:
	return at * (roof.base / at.dot(roof.at))


func hit(from: Vector3, damage: float) -> bool:
	if not alive or not fighting:
		return false
	if shield_up:
		shield_struck_at = now()
		hit_time = now()
		last_damage = 0.0
		spark(from, 4.0)
		shield_struck.emit()
		return false
	if stage < GATES.size():
		var gate: float = float(style["health"]) * GATES[stage]
		if health - damage <= gate and cast != "kalkan":
			damage = maxf(health - gate, 0.0)
			super(from, damage)
			start_shield()
			return false
	return super(from, damage)


func on_player_respawned() -> void:
	super()
	if alive:
		stage = 0
		ability_left = 1.6
		next_cast = "atilim"


func update_ability(delta: float) -> bool:
	if cast != "":
		cast_time += delta
		match cast:
			"atilim": update_dash()
			"kafes": update_cage(delta)
			"kalkan": update_shield(delta)
			"bitkin":
				if cast_time >= STAGGER - 0.5:
					kneel.amount = 0.0
				if cast_time >= STAGGER:
					finish()
		return true
	ability_left -= delta
	if ability_left > 0 or attack_time >= 0 or not is_foe_valid(foe):
		return false
	start(next_cast)
	next_cast = "kafes" if next_cast == "atilim" else "atilim"
	return true


func start(what: String) -> void:
	cast = what
	cast_time = 0.0
	goal = Vector3.ZERO
	attack_time = -1.0
	match what:
		"atilim":
			dashes = 0
			aim_dash()
		"kafes":
			strike_pose("kafes")
			var there := roof.flat(foe.global_position.normalized())
			cage_way = (there - roof.flat(direction)).normalized()
			if cage_way == Vector2.ZERO:
				cage_way = Vector2.RIGHT
			cage_count = 0
			cage_shift = there.dot(cage_way.orthogonal()) # ilk sıranın bir şeridi rakibin üstünde
			add_cage()


## Büyünün animasyonu, kol kalkana kadar hızla, sonra orada kalır
func strike_pose(what: String, time := RAISE_TIME) -> void:
	current = ""
	play("hareket/" + what)
	animation_player.seek(0.0, true)
	animation_player.speed_scale = animation_player.current_animation_length * RAISE / time


func hold_pose(after := RAISE_TIME) -> void:
	if cast_time >= after:
		animation_player.speed_scale = 0.04


func finish() -> void:
	cast = ""
	current = ""
	animation_player.speed_scale = 1.0
	ability_left = GAP[stage]


# ---- Atılım ----

func aim_dash() -> void:
	cast_time = 0.0
	dash_done = false
	dash_warning = DASH_WARNING[mini(dashes, 1)]
	dash_hurt.clear()
	dash_to = Vector3.ZERO
	face_now(foe.global_position)
	strike_pose("atilim", dash_warning)
	animation_player.speed_scale *= 0.6 / RAISE # kılıç geride beklesin
	dash_strip = [make_strip(direction, facing, Vector2(DASH_WIDTH, DASH_LENGTH), 0.0, 1.0), make_strip(direction, facing, Vector2(DASH_WIDTH, 0.1), 0.6, 0.5)]
	lay_dash()


## Bu yönde döşemenin kenarına kadar en çok ne kadar gidebilir
func dash_reach() -> float:
	var length := DASH_LENGTH
	while length > 1.0 and roof.distance((direction * planet.radius + facing * length).normalized()) > roof.walk.y - 0.6:
		length -= 0.5
	return length


func lay_dash() -> void:
	var length := dash_reach()
	var grown := maxf(length * clampf(cast_time / dash_warning, 0.0, 1.0), 0.1)
	for i in 2:
		var decal: Decal = dash_strip[i]
		var size: float = [length, grown][i]
		var at := (direction * planet.radius + facing * size / 2.0).normalized()
		decal.size.z = size
		decal.global_basis = PlanetMove.surface_basis(at, facing)
		decal.global_position = ground(at)


func update_dash() -> void:
	var warning := dash_warning
	if cast_time < warning:
		if cast_time < DASH_TRACK and is_foe_valid(foe):
			face_now(foe.global_position)
		lay_dash()
		return
	if dash_to == Vector3.ZERO:
		var length := dash_reach()
		dash_from = direction
		dash_to = (direction * planet.radius + facing * length).normalized()
		flash_out(dash_strip)
		dash_strip.clear()
		var middle := (dash_from + dash_to).normalized()
		show_light(ground(middle) + middle * 1.0, facing, 0.5, length, 0.6)
		animation_player.speed_scale = 1.6
		PlanetCamera.shake(0.45)
	var t := clampf((cast_time - warning) / DASH_TIME, 0.0, 1.0)
	direction = dash_from.slerp(dash_to, t)
	apply_transform()
	cut_along(t)
	if t < 1.0:
		return
	if not dash_done:
		dash_done = true
		dashes += 1
		if dashes < DASHES[stage] and is_foe_valid(foe):
			aim_dash()
			return
	if cast_time >= warning + DASH_TIME + DASH_REST:
		finish()


## Geçtiği yerde olanları keser (her atılımda bir kez)
func cut_along(t: float) -> void:
	var from := ground(dash_from)
	var way := ground(dash_to) - from
	var length := way.length()
	way /= maxf(length, 0.01)
	for victim: Node3D in victims():
		var to := victim.global_position - from
		var ahead := to.dot(way)
		if victim not in dash_hurt and ahead > -0.4 and ahead < length * t + 0.5 and (to - way * ahead).length() < DASH_WIDTH / 2.0 + 0.1:
			dash_hurt.append(victim)
			victim.take_damage(DASH_DAMAGE)


# ---- Işık kafesi ----

func add_cage() -> void:
	var side := cage_way.orthogonal()
	var decals: Array = []
	for i in range(-5, 6):
		var off := cage_shift + i * LANE * 2.0
		var half := sqrt(maxf(roof.walk.y * roof.walk.y - off * off, 0.0))
		if half < 2.0:
			continue
		var at := roof.way(side * off)
		var way := roof.x * cage_way.x + roof.z * cage_way.y
		decals.append(make_strip(at, way, Vector2(LANE, half * 2.0), 0.35, 0.85))
	cages.append({"way": cage_way, "shift": cage_shift, "decals": decals, "time": 0.0, "warning": CAGE_WARNING[mini(cage_count, 1)]})
	cage_count += 1


func update_cage(delta: float) -> void:
	hold_pose()
	for cage: Dictionary in cages.duplicate():
		cage["time"] += delta
		var t := clampf(float(cage["time"]) / float(cage["warning"]), 0.0, 1.0)
		for decal: Decal in cage["decals"]:
			decal.emission_energy = 0.45 + 0.9 * t * t
		if t >= 1.0:
			cages.erase(cage)
			fire_cage(cage)
			if cage_count < CAGES[stage]:
				if cage_count % 2 == 0: # üçüncü ve dördüncü sıra dik yönde, yine rakibin üstünden başlayarak
					cage_way = cage_way.orthogonal()
					cage_shift = roof.flat(ability_target(99.0).global_position.normalized()).dot(cage_way.orthogonal())
				else:
					cage_shift += LANE
				add_cage()
			else:
				cast_time = 100.0
	if cages.is_empty() and cast_time >= 100.0 + CAGE_REST:
		finish()


static func in_lane(at: Vector2, way: Vector2, shift: float) -> bool:
	return absf(fposmod(at.dot(way.orthogonal()) - shift + LANE, LANE * 2.0) - LANE) < LANE / 2.0


func fire_cage(cage: Dictionary) -> void:
	for victim: Node3D in victims():
		if in_lane(roof.flat(victim.global_position.normalized()), cage["way"], cage["shift"]):
			victim.take_damage(CAGE_DAMAGE)
	for decal: Decal in cage["decals"]:
		var beam := make_light(decal.global_position + decal.global_basis.y * 0.3, decal.global_basis.z, LANE * 0.42, decal.size.z, 0.96)
		var tween := beam.create_tween()
		tween.tween_method(func(value: float) -> void: beam.set_instance_shader_parameter("strength", value), 0.5, 0.0, 0.5)
		tween.tween_callback(beam.queue_free)
	flash_out(cage["decals"])
	PlanetCamera.shake(0.45)


# ---- Kalkan ----

func start_shield() -> void:
	clear_warnings()
	stage += 1
	cast = "kalkan"
	cast_time = 0.0
	goal = Vector3.ZERO
	attack_time = -1.0
	shield_up = true
	glide_from = direction
	strike_pose("kalkan", GLIDE)
	shield.visible = true
	shielded.emit(stage)


func update_shield(delta: float) -> void:
	hold_pose(GLIDE)
	var t := smoothstep(0.0, GLIDE, cast_time)
	direction = glide_from.slerp(roof.at, t).normalized()
	hover = HOVER * t
	if player:
		face(player.global_position - global_position, delta)
	if lanterns.is_empty() and t >= 1.0:
		raise_lanterns()
		add_rays()
	if not rays.is_empty():
		turn_rays(delta)


func raise_lanterns() -> void:
	var away := roof.flat(player.direction)
	var first := atan2(away.x, away.y) + PI / LANTERNS # oyuncuya en yakın ikisi iki yanında
	for i in LANTERNS:
		var angle := first + TAU * i / LANTERNS
		var lantern := PlanetLantern.new()
		lantern.planet = planet
		lantern.up = roof.at
		lantern.direction = roof.way(Vector2(sin(angle), cos(angle)) * LANTERN_AT)
		lantern.facing = PlanetMove.tangent(lantern.direction, roof.world_point(Vector2.ZERO))
		lantern.feeds = roof.world_point(Vector2.ZERO, HOVER + 1.5)
		get_parent().add_child(lantern)
		lantern.broken.connect(on_lantern_broken)
		lanterns.append(lantern)


func on_lantern_broken(lantern: PlanetLantern) -> void:
	var left := 0
	for one: Variant in lanterns: # kırılmış olanlar silinmiş olabilir
		if is_instance_valid(one) and one.alive:
			left += 1
	shield_struck_at = now()
	lantern_broken.emit(left, lantern.direction)
	if left == 0:
		fall()


## Son kandil de kırıldı: kalkan dağılır, X yere düşer
func fall() -> void:
	clear_rays()
	lanterns.clear()
	shield_up = false
	cast = "bitkin"
	cast_time = 0.0
	kneel.amount = 1.0
	current = ""
	play(idle_animation)
	animation_player.speed_scale = 0.6
	PlanetCamera.shake(0.9)
	shield_broken.emit()


func add_rays() -> void:
	var count: int = RAYS[stage - 1]
	var away := roof.flat(player.direction)
	ray_angle = atan2(away.x, away.y) + PI / count # oyuncudan en uzakta başlar
	ray_burn.clear()
	for i in count:
		var length := roof.walk.y - RAY_FROM
		var beam := make_light(roof.world_point(Vector2.ZERO), facing, 0.42, length, 0.97)
		beam.set_instance_shader_parameter("strength", 0.0)
		rays.append({"beam": beam, "strip": make_strip(roof.at, facing, Vector2(RAY_WIDTH, length), 0.5, 0.9), "time": 0.0})


func turn_rays(delta: float) -> void:
	var time: float = rays[0]["time"] + delta
	var lit := smoothstep(RAY_WARNING - 0.2, RAY_WARNING, time)
	ray_angle += float(RAY_SPEED[stage - 1]) * delta * smoothstep(RAY_WARNING, RAY_WARNING + 1.0, time)
	var length := roof.walk.y - RAY_FROM
	for i in rays.size():
		var ray: Dictionary = rays[i]
		ray["time"] = time
		var angle := ray_angle + TAU * i / rays.size()
		var out := Vector2(sin(angle), cos(angle))
		var way := roof.x * out.x + roof.z * out.y
		var middle := out * (RAY_FROM + length / 2.0)
		aim_light(ray["beam"], roof.world_point(middle, 0.55), way)
		(ray["beam"] as MeshInstance3D).set_instance_shader_parameter("strength", lit * (0.85 + 0.1 * sin(time * 9.0)))
		var strip: Decal = ray["strip"]
		strip.global_transform = Transform3D(PlanetMove.surface_basis(roof.at, way), roof.world_point(middle))
		strip.emission_energy = 0.5 + 0.7 * lit
	if lit < 1.0:
		return
	for victim: Node3D in victims():
		if in_ray(roof.flat(victim.global_position.normalized()), RAY_WIDTH / 2.0) and time >= float(ray_burn.get(victim, 0.0)):
			ray_burn[victim] = time + RAY_EVERY
			victim.take_damage(RAY_DAMAGE)


func in_ray(at: Vector2, half: float) -> bool:
	for i in rays.size():
		var angle := ray_angle + TAU * i / rays.size()
		var out := Vector2(sin(angle), cos(angle))
		if at.dot(out) > RAY_FROM - 0.3 and absf(at.dot(out.orthogonal())) < half:
			return true
	return false


## Şeridin dokusunda iki yanda boş pay: izometrikte Decal'ın kenarında kare kare boşluklar kalıyordu
func make_strip(at: Vector3, way: Vector3, size: Vector2, inner: float, strength: float) -> Decal:
	var stops := [0.0]
	for stop: float in [0.0, 0.04, 0.16, 0.84, 0.96, 1.0]:
		stops.append(STRIP_PAD + stop * (1.0 - STRIP_PAD * 2.0))
	stops.append(1.0)
	var decal := make_decal(at, way, Vector2(size.x / (1.0 - STRIP_PAD * 2.0), size.y), null, null)
	for emits: bool in [false, true]:
		var empty := Color.BLACK if emits else Color(warning_color, 0.0)
		var inside := empty.lerp(warning_color, inner * strength)
		var edge := empty.lerp(warning_color, strength)
		var texture := gradient_texture(stops, [empty, empty, edge, inside, inside, edge, empty, empty], 128)
		if emits:
			decal.texture_emission = texture
		else:
			decal.texture_albedo = texture
	return decal


# ---- Toparlama ----

func clear_warnings() -> void:
	for decal: Decal in dash_strip:
		decal.queue_free()
	dash_strip.clear()
	for cage: Dictionary in cages:
		for decal: Decal in cage["decals"]:
			decal.queue_free()
	cages.clear()


func clear_rays() -> void:
	for ray: Dictionary in rays:
		var beam: MeshInstance3D = ray["beam"]
		var tween := beam.create_tween()
		tween.tween_method(func(value: float) -> void: beam.set_instance_shader_parameter("strength", value), 0.8, 0.0, 0.5)
		tween.tween_callback(beam.queue_free)
		flash_out([ray["strip"]])
	rays.clear()


func end_ability() -> void:
	clear_warnings()
	clear_rays()
	for lantern: Variant in lanterns:
		if is_instance_valid(lantern) and lantern.alive:
			lantern.put_out()
	lanterns.clear()
	shield_up = false
	cast = ""
	current = ""
	kneel.amount = 0.0
	animation_player.speed_scale = 1.0


## Ölmez: ışıktan kılıcı söner, göğsündeki mühür çatlar, diz çöker ve öyle kalır
func die() -> void:
	super()
	current = ""
	play(idle_animation)
	animation_player.speed_scale = 0.5
	kneel.amount = 1.0
	blade.visible = false
	shatter_halo()
	fade_face("cracks", 1.0, 1.2)
	fade_face("eyes", 0.45, 2.5)


func update_death(_delta: float) -> void:
	pass


func update_flash() -> void:
	super()
	if not alive:
		flash_material.albedo_color.a = 0.0


func _process(delta: float) -> void:
	super(delta)
	if not shield_up:
		hover = move_toward(hover, 0.0, delta * 6.0)
	model.position.y = hover + (0.08 * sin(now() * 1.8) if shield_up else 0.0)
	shield_on = move_toward(shield_on, 1.0 if shield_up else 0.0, delta * (1.6 if shield_up else 4.0))
	shield.visible = shield_on > 0.01
	shield.position.y = 1.25 + model.position.y
	shield.scale = Vector3.ONE * (1.0 if shield_up else 1.0 + (1.0 - shield_on) * 0.9) # kırılınca açılarak dağılır
	shield.set_instance_shader_parameter("strength", shield_on)
	shield.set_instance_shader_parameter("struck", clampf(1.0 - (now() - shield_struck_at) / 0.35, 0.0, 1.0))
