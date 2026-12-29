# Kırılan Mühür: X, Act IV boss'unun ikinci evresi (Hikaye.md: "gücünü yitirir, vicdan azabıyla ağlayan bir insana döner").
# Işık Tiranı'nı (planet_tyrant.gd) genişletir: aynı beden, ama halesi yok, kılıcı kısa ve titrek, yaldızı çatlak, ağlıyor.
# Artık o değil, göğsündeki çatlak ana mühür dövüşüyor. İki taşma, sırayla:
#   halka: iki yerinde boşluk olan ışık halkası genişler; boşluktan geçen kurtulur. Kademeyle 1 / 2 / 3 halka art arda.
#   yaş: gökten altın damlalar; oyuncunun ayağının altına düşer, yürümeyi sürdüren kurtulur.
# Canı üçte ikiye ve üçte bire inince diz çöker, geçmişi duyar (remembered), sonra mühür onu yeniden ayağa kaldırır. Canı
# bitince ölmez: mührü açıkta, dizlerinin üstünde bekler (spent). Son darbe kılıçla ve yakından vurulur (struck): veda sahnesi
# planet_broken_seal.gd'de.

class_name PlanetBroken
extends PlanetTyrant

signal remembered(stage: int)
signal spent
signal struck

const BROKEN_STYLE := {"name": "Kırılan Mühür", "health": 230.0, "damage": 5.0, "size": 1.12, "chase": "walk",
	"chase_speed": 1.7, "attack_speed": 0.95, "cooldown": 1.7, "taunts": false}
const RING_SHADER := preload("res://planet/planet_seal_ring.gdshader")
const REST := [2.4, 2.0, 1.7] # iki taşma arası, kademelere göre (sn)
const REMEMBER := 3.4
const WEAK := 1.0 # son darbeden önce en az bu kadar bekler (sn): zincirlenen vuruş kendiliğinden bitirmesin
const FINAL_REACH := 2.8
# Halka
const RINGS := [1, 2, 3]
const RING_CHARGE := 1.0 # boşlukları görünsün diye önce dibinde bekler
const RING_EVERY := 1.25
const RING_SPEED := 4.2 # m / sn; oyuncu 3
const RING_START := 1.1
const RING_HIGH := 1.15
const RING_GAP := 0.56 # boşluğun yarı açısı (radyan)
const RING_ASIDE := 1.7 # boşluğun kenarı oyuncudan bu kadar yanda (m)
const RING_DAMAGE := 12.0
# Yaş
const DROPS := [4, 6, 8]
const DROP_EVERY := 0.5
const DROP_WARNING := 1.0
const DROP_RADIUS := 1.35
const DROP_DAMAGE := 9.0
const DROP_STRAY := 6.0 # her damlayla bir tane de rastgele yere, bu uzaklığa kadar

var rings: Array = [] # {"nodes", "gap", "age", "hurt"}
var rings_left := 0
var ring_wait := 0.0
var drops: Array = [] # {"at", "decals", "age"}
var drops_left := 0
var drop_wait := 0.0
var seal_glow := MeshInstance3D.new() # göğsündeki çatlak mühür
var seal_material := StandardMaterial3D.new()
var seal_light := OmniLight3D.new()
var finished := false
var head := BoneAttachment3D.new() # diz çökmüş haliyle başın yeri (veda kamerası için)


func _init() -> void:
	super()
	boss_style = BROKEN_STYLE
	golem_health = BROKEN_STYLE["health"]
	golem_claw = BROKEN_STYLE["damage"]


func _ready() -> void:
	super()
	hide_halo()
	set_face({"gilt": 0.34, "eyes": 0.45, "tears": 0.0, "cracks": 1.0})
	next_cast = "halka"
	blade.scale *= Vector3.ONE * 0.62 # kırık
	$AltinIsik.light_energy = 0.7
	add_seal()
	head.bone_name = "mixamorig_Head"
	skeleton.add_child(head)


## Göğsündeki güneş madalyonunun üstünde ışık
func add_seal() -> void:
	var chest := BoneAttachment3D.new()
	chest.bone_name = "mixamorig_Spine2"
	skeleton.add_child(chest)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.62
	seal_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	seal_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	seal_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	seal_material.albedo_texture = PlanetHome.soft_spot()
	seal_material.albedo_color = GOLD
	seal_material.disable_fog = true
	quad.material = seal_material
	seal_glow.mesh = quad
	seal_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chest.add_child(seal_glow)
	var rest := skeleton.get_bone_global_rest(skeleton.find_bone("mixamorig_Spine2"))
	seal_glow.transform = rest.affine_inverse() * Transform3D(Basis.from_scale(Vector3.ONE / skeleton.global_basis.get_scale().x), Vector3(0, 0.625, 0.115))
	seal_light.light_color = GOLD
	seal_light.omni_range = 4.0
	seal_light.light_energy = 1.4
	seal_glow.add_child(seal_light)


func wait(_delta: float) -> void:
	play(idle_animation)
	animation_player.speed_scale = 0.7


func hit(from: Vector3, damage: float) -> bool:
	if not alive or not fighting:
		return false
	if cast == "son":
		hit_time = now()
		last_damage = 0.0
		if cast_time < WEAK or global_position.distance_to(from) > FINAL_REACH:
			spark(from, 4.0)
			return false
		alive = false
		finished = true
		fighting = false
		remove_from_group("dusman")
		struck.emit()
		return true
	hit_time = now()
	angry_until = now() + ANGER_TIME
	spark(from, damage)
	var gate: float = float(style["health"]) * GATES[stage] if stage < GATES.size() else 0.0
	var passed := health - damage <= gate
	if passed:
		damage = health - maxf(gate, 1.0) - (1.0 if cast == "hatira" else 0.0) # diz çökmüşken bir sonraki eşiği geçmez
	last_damage = damage
	health -= damage
	if passed and cast != "hatira":
		if stage < GATES.size():
			remember()
		else:
			give_up()
	return false


func on_player_respawned() -> void:
	super()
	if alive:
		next_cast = "halka"
		set_face({"tears": 0.0})


func remember() -> void:
	clear_warnings()
	stage += 1
	rings_left = 0
	drops_left = 0
	cast = "hatira"
	cast_time = 0.0
	goal = Vector3.ZERO
	attack_time = -1.0
	kneel.amount = 1.0
	current = ""
	play(idle_animation)
	animation_player.speed_scale = 0.6
	fade_face("tears", 0.5 * stage, 2.0)
	fade_face("gilt", 0.34 - 0.05 * stage, 2.0)
	remembered.emit(stage)


func give_up() -> void:
	clear_warnings()
	rings_left = 0
	drops_left = 0
	cast = "son"
	cast_time = 0.0
	goal = Vector3.ZERO
	attack_time = -1.0
	kneel.amount = 1.0
	current = ""
	play(idle_animation)
	animation_player.speed_scale = 0.5
	blade.visible = false
	fade_face("tears", 1.0, 1.5)
	spent.emit()


func update_ability(delta: float) -> bool:
	update_rings(delta)
	update_drops(delta)
	if cast != "":
		cast_time += delta
		match cast:
			"halka":
				hold_pose()
				ring_wait -= delta
				if rings_left > 0 and ring_wait <= 0.0:
					add_ring()
				elif rings_left == 0 and ring_wait <= -0.6:
					finish()
			"yas":
				hold_pose()
				drop_wait -= delta
				if drops_left > 0 and drop_wait <= 0.0:
					add_drop()
				elif drops_left == 0 and drop_wait <= -0.4:
					finish()
			"hatira":
				if cast_time >= REMEMBER - 0.5:
					kneel.amount = 0.0
				if cast_time >= REMEMBER:
					start("halka") # mühür onu ayağa kaldırır
					next_cast = "yas"
		return true
	ability_left -= delta
	if ability_left > 0 or attack_time >= 0 or not is_foe_valid(foe):
		return false
	start(next_cast)
	next_cast = "yas" if next_cast == "halka" else "halka"
	return true


func start(what: String) -> void:
	cast = what
	cast_time = 0.0
	goal = Vector3.ZERO
	attack_time = -1.0
	match what:
		"halka":
			strike_pose("kalkan")
			rings_left = RINGS[stage]
			ring_wait = 0.0
		"yas":
			strike_pose("kafes")
			drops_left = DROPS[stage]
			drop_wait = 0.0


func finish() -> void:
	super()
	ability_left = REST[stage]


# ---- Halka ----

func add_ring() -> void:
	rings_left -= 1
	ring_wait = RING_EVERY
	var to := roof.flat(player.direction) - roof.flat(direction)
	var aside := RING_GAP + minf(RING_ASIDE / maxf(to.length(), 1.0), 0.7)
	var gap := atan2(to.x, to.y) + aside * (1.0 if randf() < 0.5 else -1.0)
	var nodes: Array[MeshInstance3D] = []
	for flat_ring: bool in [false, true]:
		var node := MeshInstance3D.new()
		var material := ShaderMaterial.new()
		material.shader = RING_SHADER
		material.set_shader_parameter("flat_ring", 1.0 if flat_ring else 0.0)
		if flat_ring:
			var plane := PlaneMesh.new()
			plane.size = Vector2(2, 2)
			node.mesh = plane
		else:
			var tube := CylinderMesh.new()
			tube.top_radius = 1.0
			tube.bottom_radius = 1.0
			tube.height = 1.0
			tube.radial_segments = 96
			tube.rings = 1
			tube.cap_top = false
			tube.cap_bottom = false
			node.mesh = tube
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		get_parent().add_child(node)
		node.set_instance_shader_parameter("gap", gap)
		node.set_instance_shader_parameter("gap_half", RING_GAP)
		nodes.append(node)
	rings.append({"nodes": nodes, "gap": gap, "age": 0.0, "hurt": [], "from": roof.flat(direction)})
	lay_ring(rings.back())


static func ring_radius(age: float) -> float:
	return RING_START + maxf(age - RING_CHARGE, 0.0) * RING_SPEED


func lay_ring(ring: Dictionary) -> void:
	var age: float = ring["age"]
	var radius := ring_radius(age)
	var far := roof.walk.y * 1.7
	var strength := smoothstep(0.0, RING_CHARGE, age) * (1.0 - smoothstep(far * 0.6, far, radius))
	var frame := Basis(roof.x, roof.at, roof.z)
	for i in 2:
		var node: MeshInstance3D = ring["nodes"][i]
		node.global_transform = Transform3D(frame.scaled_local(Vector3(radius, RING_HIGH if i == 0 else 1.0, radius)),
			roof.world_point(ring["from"], RING_HIGH / 2.0 if i == 0 else 0.05))
		node.set_instance_shader_parameter("strength", strength)


## Halkanın içinden geçtiği yer (0..PI/2 radyan): boşluğun ortasına açı
static func off_gap(ring: Dictionary, at: Vector2) -> float:
	var to: Vector2 = at - ring["from"]
	return absf(fposmod(atan2(to.x, to.y) - float(ring["gap"]) + PI / 2.0, PI) - PI / 2.0)


func update_rings(delta: float) -> void:
	for ring: Dictionary in rings.duplicate():
		var before := ring_radius(ring["age"])
		ring["age"] += delta
		var radius := ring_radius(ring["age"])
		lay_ring(ring)
		if radius > before:
			for victim: Node3D in victims():
				var at := roof.flat(victim.global_position.normalized())
				var away: float = (at - ring["from"]).length()
				if victim not in ring["hurt"] and away > before - 0.15 and away <= radius + 0.15:
					ring["hurt"].append(victim)
					if off_gap(ring, at) > RING_GAP:
						victim.take_damage(RING_DAMAGE)
		if radius > roof.walk.y * 1.7:
			drop_ring(ring)


func drop_ring(ring: Dictionary) -> void:
	for node: Node in ring["nodes"]:
		node.queue_free()
	rings.erase(ring)


# ---- Altın yaş ----

func add_drop() -> void:
	drops_left -= 1
	drop_wait = DROP_EVERY
	var under := roof.flat(player.direction)
	var stray := under + Vector2.from_angle(randf() * TAU) * randf_range(DROP_RADIUS * 2.4, DROP_STRAY)
	for at: Vector2 in [under, stray]:
		if at.length() > roof.walk.y:
			continue
		var way := roof.way(at)
		drops.append({"at": way, "age": 0.0, "decals": [make_circle(way, DROP_RADIUS, 0.8, 1.0), make_circle(way, 0.1, 0.0, 0.8)]})


func update_drops(delta: float) -> void:
	for drop: Dictionary in drops.duplicate():
		drop["age"] += delta
		var t := clampf(float(drop["age"]) / DROP_WARNING, 0.0, 1.0)
		var fill: Decal = drop["decals"][1]
		fill.size.x = maxf(DROP_RADIUS * 2.0 * t, 0.1)
		fill.size.z = fill.size.x
		if t >= 1.0:
			drops.erase(drop)
			var at: Vector3 = drop["at"]
			flash_out(drop["decals"])
			show_light(ground(at) + at * 5.0, at, 0.32, 10.0, 0.4)
			hurt_circle(at, DROP_RADIUS, DROP_DAMAGE)


# ---- Toparlama ----

func clear_warnings() -> void:
	super()
	for ring: Dictionary in rings.duplicate():
		drop_ring(ring)
	for drop: Dictionary in drops:
		flash_out(drop["decals"])
	drops.clear()
	rings_left = 0
	drops_left = 0


func _process(delta: float) -> void:
	if finished:
		return # veda sahnesi yönetir
	super(delta)
	var pulse := 0.5 + 0.5 * sin(now() * (3.0 if cast != "son" else 1.6))
	var held := 1.0 if cast in ["halka", "yas"] else 0.0
	seal_material.albedo_color = GOLD * (0.55 + 0.35 * pulse + held * 0.6)
	seal_light.light_energy = 1.0 + pulse + held * 1.6
	if blade.visible: # sönmek üzere olan bir mum gibi
		blade.visible = fposmod(now() * 7.3, 5.0) > 0.35
	elif cast != "son":
		blade.visible = true
