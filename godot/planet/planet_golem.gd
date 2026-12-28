# Küre gezegende kemik golemi: davranışı ve küreye uyan hareketi planet_minion.gd'den, canı ve hasarı eski golemden
# (minions/golem.gd setup). planet_world.gd çağırır (2 tuşu); aynı anda tek golem.
# Model assets/minion/kemik-golemi.glb (Meshy; boynuzlu, geniş omuzlu, 4.1 ölçekle dik dururken boynuzuyla 3.5 m; beklerken çömelir; içinde Walking ve
# Running).

class_name PlanetGolem
extends PlanetMinion

const GOLEM := preload("res://minions/golem.gd")
const MODEL_FILE := "res://assets/minion/kemik-golemi.glb"
const SURFACE := preload("res://planet/planet_golem.gdshader")
const SOUL_COLOR := Color(0.35, 0.68, 1.0) # göğüs kafesindeki ruh (özgür ruhun mavisi)
const SOUL_SIZE := 1.35 # parıltının çapı (m)
const SOUL_LIGHT := 0.6
const SOUL_RANGE := 2.4 # ışığın uzandığı yer (m)

# TPS'te kamerayla oyuncunun arasına girince saydamlaşır: oyuncuyu ve dövüşü kapatıyordu
const GHOST := 0.7 # silinen noktaların oranı
const GHOST_WIDTH := 1.5 # gövdesinin ortası bakış çizgisine bu kadar yakınsa (m) araya girmiştir
const GHOST_NEAR := 3.0 # kameraya bu kadar yakınsa nerede olursa olsun
const GHOST_SPEED := 7.0

var ghost := 0.0
var surfaces: Array[ShaderMaterial] = []
var soul: MeshInstance3D


func _init() -> void:
	GOLEM.setup(self)
	kind = "gezegen-golemi"
	# Eskisinden iri: kolu daha uzağa yetişir, efendisinden biraz daha uzakta durur
	slot_distance = 3.2
	attack_range = 2.5
	hit_reach = 3.5
	rise_depth = 4.0
	body_radius = 0.85


func _ready() -> void:
	super()
	add_to_group("golem")
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		surfaces.append(bone_surface(mesh.mesh.surface_get_material(0)))
		mesh.set_surface_override_material(0, surfaces.back())
	add_soul()


func bone_surface(from: BaseMaterial3D) -> ShaderMaterial:
	var surface := ShaderMaterial.new()
	surface.shader = SURFACE
	surface.set_shader_parameter("albedo_map", from.albedo_texture)
	surface.set_shader_parameter("normal_map", from.normal_texture)
	surface.set_shader_parameter("roughness_map", from.roughness_texture)
	return surface


## Göğüs kafesinin içindeki ruh: kaburgaların arasından görünen yumuşak mavi parıltı ve küçük bir ışık
func add_soul() -> void:
	var chest := BoneAttachment3D.new()
	skeleton.add_child(chest)
	chest.bone_name = "mixamorig_Spine1"
	var fade := Gradient.new()
	fade.set_color(0, SOUL_COLOR)
	fade.set_color(1, Color.BLACK)
	var glow := GradientTexture2D.new()
	glow.gradient = fade
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.albedo_texture = glow
	material.disable_fog = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * SOUL_SIZE
	quad.material = material
	soul = MeshInstance3D.new()
	soul.name = "Ruh"
	soul.mesh = quad
	soul.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chest.add_child(soul)
	var light := OmniLight3D.new()
	light.light_color = SOUL_COLOR
	light.light_energy = SOUL_LIGHT
	light.omni_range = SOUL_RANGE
	chest.add_child(light)


func _process(delta: float) -> void:
	super(delta)
	var want := GHOST if in_the_way() else 0.0
	if is_equal_approx(ghost, want):
		return
	ghost = move_toward(lerpf(ghost, want, 1.0 - exp(-GHOST_SPEED * delta)), want, 0.002)
	for surface in surfaces:
		surface.set_shader_parameter("ghost", ghost)
	soul.transparency = ghost


## TPS kamerasıyla oyuncunun arasında mı
func in_the_way() -> bool:
	var camera := PlanetCamera.active
	if camera == null or not camera.third_person or leader == null:
		return false
	var chest := global_position + direction * 1.6
	var eye := camera.global_position
	if eye.distance_to(chest) < GHOST_NEAR:
		return true
	var player_chest: Vector3 = leader.global_position + direction * 1.2
	var t := (chest - eye).dot(player_chest - eye) / (player_chest - eye).length_squared()
	return t > 0.0 and t < 0.95 and chest.distance_to(eye.lerp(player_chest, t)) < GHOST_WIDTH


## Silahsız: pençesiyle vurur
func attach_gear() -> void:
	pass


func on_hit_landed() -> void:
	PlanetCamera.shake(GOLEM.HIT_SHAKE)
