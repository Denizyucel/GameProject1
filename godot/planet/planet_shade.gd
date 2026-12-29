# Uyanan gölge (Act III, Hafıza Mahzeni): bir anıya dokununca zamanla birlikte uyanan düşman. Bütün davranışı planet_enemy.gd;
# farkı görünüşü (planet_memory.gdshader: koyu, kenarları mavi ışıyan, ayakları sise karışan bir gövde) ve sonu: altın mührü ve
# kemikleri yok, bu yüzden altın kırılma yerine mavi ruh yükselir ve ceset kalmaz. Yerden değil, havadan belirir.
# Modeli eski haritanın pençeli şövalyesi (enemy1.glb); gezegendeki öteki düşmanlarla karışmaz.
# Kullanımı: PlanetShade.make(world, yer).

class_name PlanetShade
extends PlanetEnemy

const FILE := "res://assets/enemies/enemy1.glb"
const SHADER := preload("res://planet/planet_memory.gdshader")
const STYLE := {"name": "Uyanan Gölge", "health": 34.0, "damage": 7.0, "size": 1.05, "chase": "run", "chase_speed": 2.6,
	"attack_speed": 1.1, "cooldown": 0.9, "taunts": false}
const APPEAR := 1.3 # belirme süresi (sn); bu sırada kıpırdamaz
const HUNT_TIME := 40.0 # uyandığında bu kadar süre kızgın: 12 m'den de kovalar (sn)
const HIT_COLOR := Color(0.6, 0.82, 1.0)

static var smoke: ShaderMaterial

var meshes: Array[MeshInstance3D] = []


static func make(world: Node3D, at: Vector3) -> PlanetShade:
	return world.add_enemy(at, load("res://planet/planet_shade.tscn"))


func _init() -> void:
	own_animations = true
	sealed = false
	custom_style = STYLE


func model_file() -> String:
	return FILE


func _ready() -> void:
	super()
	var look := make_look()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = look
		meshes.append(mesh)
	stun_time = APPEAR
	angry_until = now() + HUNT_TIME
	set_fade(1.0)
	create_tween().tween_method(set_fade, 1.0, 0.0, APPEAR)


func make_look() -> ShaderMaterial:
	if smoke == null:
		smoke = ShaderMaterial.new()
		smoke.shader = SHADER
		smoke.set_shader_parameter("body", Color(0.02, 0.03, 0.055))
		smoke.set_shader_parameter("rim", Color(0.34, 0.6, 1.0))
		smoke.set_shader_parameter("rim_power", 2.6)
		smoke.set_shader_parameter("rim_glow", 1.5)
		smoke.set_shader_parameter("veins", 0.8)
		smoke.set_shader_parameter("mist", 0.75)
		smoke.set_shader_parameter("noise", PlanetMaterials.noise_cube())
	return smoke


func set_fade(amount: float) -> void:
	for mesh in meshes:
		mesh.set_instance_shader_parameter("fade", amount)


func update_flash() -> void:
	super()
	flash_material.albedo_color = Color(HIT_COLOR, flash_material.albedo_color.a)


## Ölünce devrilirken dağılır
func die() -> void:
	super()
	create_tween().tween_method(set_fade, 0.0, 1.0, landing_moment / DEATH_SPEED)
