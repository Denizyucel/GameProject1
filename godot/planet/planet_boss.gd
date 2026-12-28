# Boss'ların ortak kuralları (Yüzbaşı: planet_captain.gd, Altın Engizisyoncu: planet_inquisitor.gd). Altın Ölümsüz'ün
# (planet_enemy.gd) davranışı + şunlar: dövüş begin() ile başlar (konuşmadan sonra; ondan önce hasar almaz), vurulunca
# şaşırmaz, canı yarıya inince ikinci evre (enter_second_phase, second_phase sinyali), oyuncu ölünce canı dolar ve evine döner.
# Kemik golemi kazanıldıysa (golem_won) canı golem_health olur, önce goleme saldırır ve onu ağır pençeler (golem_claw).
# Kendi büyüsü olan: update_ability (true: şu an büyüde, yürümez ve pençelemez) ve end_ability.
# Yere altın uyarı çizenler için: make_circle, make_strip (Decal: üstüne düştüğü yüzeyi boyar, engebeye uyar), flash_out;
# ışık silindirleri için make_light (kalıcı), show_light (parlayıp söner).

class_name PlanetBoss
extends PlanetEnemy

signal second_phase

const SWORD_SHARE := 0.56 # oyuncunun kılıç zincirinden aldığı hasarın payı
const DECAL_DEPTH := 3.0 # uyarının zemine yansıtma derinliği (engebe için, m)
const GOLD := Color(1.0, 0.76, 0.28)
const BEAM_SHADER := preload("res://planet/planet_sunbeam.gdshader")

var warning_color := GOLD # yere çizilen uyarılar
var boss_style := {} # alt sınıf _init'te verir
var golem_health := 0.0
var golem_claw := 0.0
var body_radius := 0.65 # itişmedeki dairesi (planet_crowd.gd): golemle toplamı pençe menzilini (1.6) aşmamalı
var body_weight := 12.0 # iskeletler ve golem onu sürükleyemez
var fighting := false
## Oyuncu kemik golemini kazandı mı; dövüşün ortasında da verilebilir (canının oranı korunur)
var golem_won := false:
	set(won):
		if won == golem_won:
			return
		golem_won = won
		var full := golem_health if won else float(boss_style["health"])
		health *= full / float(style["health"])
		style["health"] = full
var phase := 0


func _ready() -> void:
	custom_style = boss_style.duplicate()
	soul_rises = true
	own_animations = true
	super._ready()
	idle_animation = "hareket/idle"
	var light := OmniLight3D.new()
	light.name = "AltinIsik"
	light.light_color = GOLD
	light.light_energy = 1.2
	light.omni_range = 6.0
	light.position.y = 1.8
	add_child(light)


func begin() -> void:
	fighting = true
	player = get_tree().get_first_node_in_group("oyuncu")
	if not player.respawned.is_connected(on_player_respawned):
		player.respawned.connect(on_player_respawned)


## Oyuncu öldü ve kalktı: dövüş baştan
func on_player_respawned() -> void:
	if not alive:
		return
	var full: float = style["health"]
	phase = 0
	style = boss_style.duplicate()
	style["health"] = full
	health = full
	end_ability()
	place(home_direction)


func _physics_process(delta: float) -> void:
	if not alive:
		super._physics_process(delta)
		return
	if not fighting:
		update_flash()
		wait(delta)
		return
	if global_position.distance_to(player.global_position) < GIVE_UP_RANGE:
		angry_until = now() + 1.0 # dövüş başladıysa 5 m'de değil 12 m'de görür
	if (stun_time <= 0.0 or is_casting()) and update_ability(delta):
		update_flash()
		return
	super._physics_process(delta)


## Dövüşten önce
func wait(_delta: float) -> void:
	play(idle_animation)


func update_ability(_delta: float) -> bool:
	return false


func end_ability() -> void:
	pass


func enter_second_phase() -> void:
	pass


func pick_foe() -> Node3D:
	for golem: Node3D in get_tree().get_nodes_in_group("golem"):
		if golem_won and is_foe_valid(golem) and ground_distance(golem.global_position) <= GIVE_UP_RANGE:
			return golem
	return super()


func update_attack(delta: float) -> void:
	style["damage"] = golem_claw if foe_is_golem() else boss_style["damage"]
	super(delta)


func foe_is_golem() -> bool:
	return is_foe_valid(foe) and foe.is_in_group("golem")


## Büyünün hedefi: golemle dövüşürken de Ruh Kıran'ı hedefler ki kenarda durup izlemesin
func ability_target(reach: float) -> Node3D:
	if foe_is_golem() and player.alive and ground_distance(player.global_position) <= reach:
		return player
	return foe


## Vurulunca şaşırmaz; canı yarıya inince ikinci evre
func hit(from: Vector3, damage: float) -> bool:
	if not fighting:
		return false # konuşmadan önce uzaktan mızrakla öldürülmesin
	var facing_before := facing
	var open := stun_time # vuruşu karşılandıysa açık kalır (planet_enemy.gd parried)
	var dead := super.hit(from, damage)
	stun_time = open
	if is_casting():
		facing = facing_before
	if not dead and phase == 0 and health <= float(style["health"]) * 0.5:
		phase = 1
		enter_second_phase()
	return dead


## Kılıç boss'un zırhını o kadar kolay kesmez: zincir eski tek tek vuruşlardan hızlı, dövüşün uzunluğu değişmesin
func take_strike(from: Vector3, damage: float, power: int) -> bool:
	return super(from, damage * SWORD_SHARE, power)


## Sendelemez, yere serilmez: darbede yalnızca sarsılır
func reacts() -> bool:
	return false


func hardens() -> bool:
	return false


func is_casting() -> bool:
	return false


func die() -> void:
	end_ability()
	create_tween().tween_property($AltinIsik, "light_energy", 0.0, 1.0)
	super.die()


## Ruh Kıran ve iskeletleri: büyülerin vurabildikleri
func victims() -> Array:
	return (get_tree().get_nodes_in_group("iskelet") + [player]).filter(func(one: Node3D) -> bool: return one.alive)


func hurt_circle(at: Vector3, radius: float, damage: float) -> void:
	for victim: Node3D in victims():
		if victim.global_position.normalized().distance_to(at) * planet.radius <= radius:
			victim.take_damage(damage)


## Yere yansıtılan altın daire. from: içi boş kısmın oranı
func make_circle(at: Vector3, radius: float, from: float, strength: float) -> Decal:
	var inner := 0.0 if from > 0.0 else 0.5
	return make_decal(at, facing, Vector2(radius, radius) * 2.0,
		ring_texture(from, Color(warning_color, inner * strength), Color(warning_color, strength), Color(warning_color, 0.0)),
		# Işıma saydamlığa bakmaz: boş yerleri siyah olmalı, yoksa bütün kare parlar
		ring_texture(from, Color.BLACK.lerp(warning_color, inner * strength), Color.BLACK.lerp(warning_color, strength), Color.BLACK))


## Yere yansıtılan altın şerit: ortası at, way yönünde uzanır. size: (en, boy)
func make_strip(at: Vector3, way: Vector3, size: Vector2, inner: float, strength: float) -> Decal:
	return make_decal(at, way, size, strip_texture(Color(warning_color, inner * strength), Color(warning_color, strength), Color(warning_color, 0.0)),
		strip_texture(Color.BLACK.lerp(warning_color, inner * strength), Color.BLACK.lerp(warning_color, strength), Color.BLACK))


func make_decal(at: Vector3, way: Vector3, size: Vector2, albedo: Texture2D, emission: Texture2D) -> Decal:
	var decal := Decal.new()
	decal.texture_albedo = albedo
	decal.texture_emission = emission
	decal.emission_energy = 0.9
	decal.normal_fade = 0.5 # yalnızca zemin: duvarlara tırmanmasın
	decal.size = Vector3(size.x, DECAL_DEPTH, size.y)
	get_parent().add_child(decal)
	decal.global_basis = PlanetMove.surface_basis(at, way)
	decal.global_position = ground(at)
	return decal


func ground(at: Vector3) -> Vector3:
	return at * (planet.radius + maxf(planet.height_at(at), 0.0))


## Uyarı doldu: bir an parlayıp söner
func flash_out(decals: Array) -> void:
	for decal: Decal in decals:
		decal.emission_energy = 3.0
		var tween := decal.create_tween().set_parallel()
		tween.tween_property(decal, "emission_energy", 0.0, 0.45)
		tween.tween_property(decal, "modulate:a", 0.0, 0.45)
		tween.chain().tween_callback(decal.queue_free)


## Işık silindiri; axis: boyunun yönü, fade_from: boyunca buradan sonra söner (0..1)
func make_light(at: Vector3, axis: Vector3, radius: float, length: float, fade_from: float) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.cap_top = false
	mesh.cap_bottom = false
	mesh.radial_segments = 24
	mesh.rings = 1
	var material := ShaderMaterial.new()
	material.shader = BEAM_SHADER
	material.set_shader_parameter("height", length)
	material.set_shader_parameter("fade_from", fade_from)
	var beam := MeshInstance3D.new()
	beam.mesh = mesh
	beam.material_override = material
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(beam)
	aim_light(beam, at, axis)
	return beam


func aim_light(beam: Node3D, at: Vector3, axis: Vector3) -> void:
	var side := axis.cross(direction if absf(axis.dot(direction)) < 0.9 else facing).normalized()
	beam.global_transform = Transform3D(Basis(side, axis, side.cross(axis)), at)


## Bir an parlayıp incelerek sönen ışık silindiri
func show_light(at: Vector3, axis: Vector3, radius: float, length: float, fade_from: float) -> void:
	var beam := make_light(at, axis, radius, length, fade_from)
	var glow := OmniLight3D.new()
	glow.light_color = GOLD
	glow.light_energy = 3.0
	glow.omni_range = 8.0
	beam.add_child(glow)
	glow.global_position = at if absf(axis.dot(direction)) < 0.9 else at - axis * (length / 2.0 - 1.5)
	var tween := beam.create_tween().set_parallel()
	tween.tween_method(func(value: float) -> void: beam.set_instance_shader_parameter("strength", value), 0.8, 0.0, 0.55) # fazlası TPS'te ekranı bembeyaz yapıyordu
	tween.tween_property(glow, "light_energy", 0.0, 0.55)
	tween.chain().tween_callback(beam.queue_free)


static func ring_texture(from: float, inside: Color, edge: Color, outside: Color) -> GradientTexture2D:
	var texture := gradient_texture([0.0, maxf(from, 0.01), 0.94, 0.99], [inside, inside, edge, outside], 256)
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


## Eni boyunca: saydam, parlak kenar, iç, parlak kenar, saydam
static func strip_texture(inside: Color, edge: Color, outside: Color) -> GradientTexture2D:
	return gradient_texture([0.0, 0.04, 0.16, 0.84, 0.96, 1.0], [outside, edge, inside, inside, edge, outside], 128)


static func gradient_texture(offsets: Array, colors: Array, size: int) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array(offsets)
	gradient.colors = PackedColorArray(colors)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = size
	texture.height = size
	return texture
