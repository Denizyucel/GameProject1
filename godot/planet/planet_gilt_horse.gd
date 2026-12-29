# OYUNDA KULLANILMIYOR (kullanıcı kararı, 2026-12-29: at baştan hazır; planet_waiting_horse.gd). Akışı yazan betik ve denemesi Git geçmişinde: planet_horse_quest.gd.
# Altın at (Act I; planet_horse_quest.gd): Yüzbaşı'nın koşarken altına dönmüş atı. Kıpırdamaz, karşılık vermez. "dusman" grubunda: oyuncunun
# kılıcı, mızrağı ve düşman barı onu da tanır (bystander: iskeletler ona vurmaz). Vuruldukça kabuğu çatlar; canı bitince kabuk parça parça
# dökülür, içinden iki şey çıkar: yarım kalan koşusunu bitirip göğe yükselen ruhu (run_free) ve kararmış bedeni (donduğu duruşta, freed sinyaliyle).
# Kabuk ve ruhun modeli tools/planet/gilt_horse.mjs'te köz atından üretilir.

class_name PlanetGiltHorse
extends Node3D

signal freed

const SHELL := preload("res://assets/horse/altin-kabuk.glb")
const SOUL := preload("res://assets/horse/at-ruhu.glb")
const BONES := preload("res://assets/horse/koz-at.glb") # ruhun hareketleri buradan
const SHELL_LOOK := preload("res://planet/planet_gilt_shell.gdshader")
const SOUL_LOOK := preload("res://planet/planet_soul_horse.gdshader")
const POSE := ["dortnal", 0.56] # gilt_horse.mjs POSE ile aynı
const HEALTH := 40.0
const FLASH_TIME := 0.3
const SHELL_TIME := 5.0 # kırılınca bu kadar sonra parçalardan iz kalmaz (sn)
const RUN_TIME := 5.2 # ruhun koşusu (sn)
const RUN_SPEED := [2.0, 9.0] # m/sn: ilk adımları, sonra
const SOUL_COLOR := Color(0.27, 0.6, 1.0) # özgür ruhun mavisi
const RUN_CLIMB := 0.75 # yükselişi (m/sn²)
const GLOW := Color(1.0, 0.76, 0.38)
const SPARKS := 70
const SOUL_LIGHT := 1.6

# Düşman barı, kalabalık ve oyuncu bu alanları okur (enemies/enemy.gd ile aynı adlar)
var style := {"name": "Altın At", "health": HEALTH, "size": 1.0}
var health := HEALTH
var alive := true
var chasing := false
var bystander := true
var hit_time := -100.0
var last_damage := 0.0
var body_radius := 0.7
var body_weight := INF

var planet: Planet
var direction := Vector3.UP
var facing := Vector3.FORWARD
var shell: MeshInstance3D
var look := ShaderMaterial.new()
var light := OmniLight3D.new()
var soul: Node3D
var soul_look := ShaderMaterial.new()
var soul_light := OmniLight3D.new()
var soul_time := -1.0
var broken := -1.0


func _ready() -> void:
	add_to_group("dusman")
	look.shader = SHELL_LOOK
	look.set_shader_parameter("noise", PlanetMaterials.noise_cube())
	soul_look.shader = SOUL_LOOK
	soul_look.set_shader_parameter("noise", PlanetMaterials.noise_cube())
	var body := SHELL.instantiate()
	shell = body.find_children("*", "MeshInstance3D", true, false)[0]
	shell.material_override = look
	shell.extra_cull_margin = 5.0 # parçalar gövdenin dışına savrulur
	body.position.y = -PlanetHorse.FLOOR
	add_child(body)
	light.light_color = GLOW
	light.light_energy = 0.8
	light.omni_range = 4.0
	add_child(light)
	light.position.y = 2.6
	build_soul()
	apply_transform()


## Ruh: atın ışıktan hâli, onun hareketleriyle. Kırılana kadar görünmez
func build_soul() -> void:
	soul = Node3D.new()
	soul.visible = false
	add_child(soul)
	var bones := BONES.instantiate()
	bones.scale = Vector3.ONE * PlanetHorse.SCALE
	bones.position.y = -PlanetHorse.FLOOR
	soul.add_child(bones)
	var skeleton: Skeleton3D = bones.find_children("*", "Skeleton3D", true, false)[0]
	for mesh: MeshInstance3D in bones.find_children("*", "MeshInstance3D", true, false):
		mesh.queue_free()
	var flesh := SOUL.instantiate()
	var mesh: MeshInstance3D = flesh.find_children("*", "MeshInstance3D", true, false)[0]
	mesh.get_parent().remove_child(mesh)
	mesh.owner = null
	flesh.free()
	mesh.material_override = soul_look
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.extra_cull_margin = 3.0
	skeleton.add_child(mesh)
	mesh.skeleton = NodePath("..")
	soul.add_child(make_sparks())
	soul_light.light_color = SOUL_COLOR
	soul_light.light_energy = 0.0
	soul_light.omni_range = 7.0
	soul_light.position.y = 1.0
	soul.add_child(soul_light)
	var player := soul_player()
	player.get_animation(POSE[0]).loop_mode = Animation.LOOP_LINEAR
	hold_pose(player)


func soul_player() -> AnimationPlayer:
	return soul.find_children("*", "AnimationPlayer", true, false)[0]


## Donduğu an
static func hold_pose(player: AnimationPlayer) -> void:
	player.play(POSE[0])
	player.seek(player.current_animation_length * POSE[1], true)
	player.pause()


## Koşarken ardında kalan ışık noktaları
func make_sparks() -> GPUParticles3D:
	var sparks := GPUParticles3D.new()
	sparks.name = "Izler"
	sparks.amount = SPARKS
	sparks.lifetime = 1.3
	sparks.emitting = false
	sparks.position = Vector3(0, 1.2, -0.2)
	sparks.visibility_aabb = AABB(Vector3.ONE * -25.0, Vector3.ONE * 50.0)
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var way := ParticleProcessMaterial.new()
	way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	way.emission_box_extents = Vector3(0.25, 0.7, 1.1)
	way.gravity = Vector3.ZERO
	way.initial_velocity_min = 0.0
	way.initial_velocity_max = 0.35
	way.spread = 180.0
	way.scale_min = 0.4
	way.scale_max = 1.0
	var fade := Curve.new()
	fade.add_point(Vector2(0, 0.2))
	fade.add_point(Vector2(0.15, 1.0))
	fade.add_point(Vector2(1, 0.0))
	var over := CurveTexture.new()
	over.curve = fade
	way.scale_curve = over
	sparks.process_material = way
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.11
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	glow.billboard_keep_scale = true
	glow.albedo_color = SOUL_COLOR
	glow.albedo_texture = PlanetHome.soft_spot()
	glow.disable_fog = true
	quad.material = glow
	sparks.draw_pass_1 = quad
	return sparks


func apply_transform() -> void:
	global_position = direction * (planet.radius + maxf(planet.height_at(direction), 0.0))
	# Köz atı gibi (planet_horse.gd slope) burnu yokuşa göre eğik: içindeki bedenle üst üste gelsin, ayağının altındaki altın yere otursun
	var step := facing * PlanetHorse.LENGTH
	var from := direction * planet.radius
	var tilt := atan2(planet.height_at((from + step).normalized()) - planet.height_at((from - step).normalized()), PlanetHorse.LENGTH * 2.0)
	global_basis = PlanetMove.surface_basis(direction, facing) * Basis(Vector3.RIGHT, -tilt)


func hit(from: Vector3, damage: float) -> void:
	if not alive:
		return
	last_damage = damage
	hit_time = Time.get_ticks_msec() / 1000.0
	health = maxf(health - damage, 0.0)
	var away := PlanetMove.tangent(direction, global_position - from)
	var spark: HitSpark = HitSpark.SCENE.instantiate()
	spark.strength = clampf(damage / 12.0, 0.3, 1.0)
	PlanetMove.add_effect(get_parent(), spark, global_position + direction * HitSpark.CHEST - away * 0.35, direction, away)
	# Çatlaklar vurulan yandan yayılır (kabuğun ölçüsünde: ortasına göre m)
	var side := to_local(from)
	look.set_shader_parameter("blow", Vector3(clampf(side.x, -0.25, 0.25), 0.25, clampf(side.z, -0.7, 0.9)))
	look.set_shader_parameter("crack", 1.0 - health / HEALTH)
	if health <= 0.0:
		shatter()


func shatter() -> void:
	alive = false
	remove_from_group("dusman")
	broken = 0.0
	light.visible = false
	freed.emit()


## Ruhu bir an, görünmeden çiz (planet_horse_quest.gd warm_up)
func warm(on: bool) -> void:
	soul.visible = on
	soul_look.set_shader_parameter("show", 0.0)
	soul_light.light_energy = 0.0


## Ruhu donduğu yerden koşmaya başlar, yükselir ve dağılır
func run_free() -> void:
	soul.visible = true
	soul_time = 0.0
	(soul.get_node("Izler") as GPUParticles3D).emitting = true
	soul_player().play()


func _process(delta: float) -> void:
	look.set_shader_parameter("flash", maxf(1.0 - (Time.get_ticks_msec() / 1000.0 - hit_time) / FLASH_TIME, 0.0))
	if broken >= 0.0:
		broken += delta
		look.set_shader_parameter("broken", broken)
		shell.visible = broken < SHELL_TIME
	if soul_time >= 0.0:
		update_soul(delta)
	if broken > SHELL_TIME and (soul_time < 0.0 or soul_time > RUN_TIME + 1.5):
		queue_free()


func update_soul(delta: float) -> void:
	soul_time += delta
	var speed := lerpf(RUN_SPEED[0], RUN_SPEED[1], smoothstep(0.2, 2.2, soul_time))
	soul.position += Vector3(0, RUN_CLIMB * soul_time * delta, speed * delta)
	soul.rotation.x = -atan2(RUN_CLIMB * soul_time, speed)
	var player := soul_player()
	player.speed_scale = clampf(speed / PlanetHorse.GAITS[-1][1], 0.45, 1.0)
	soul_look.set_shader_parameter("show", smoothstep(0.0, 0.35, soul_time))
	soul_light.light_energy = SOUL_LIGHT * smoothstep(0.0, 0.5, soul_time) * (1.0 - smoothstep(RUN_TIME * 0.4, RUN_TIME * 0.9, soul_time))
	soul_look.set_shader_parameter("melt", smoothstep(RUN_TIME * 0.4, RUN_TIME, soul_time))
	if soul_time > RUN_TIME * 0.85:
		(soul.get_node("Izler") as GPUParticles3D).emitting = false
