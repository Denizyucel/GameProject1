# Ayna Tayfı'nın mızrağı: oyuncunun kemik mızrağının yansıması (planet_spear.gd: aynı uçuş, aynı kırılma), ama camdan, mavi
# ve biraz yavaş; oyuncuyu ve iskeletlerini deler. planet_mirror.gd fırlatır.

class_name PlanetMirrorSpear
extends PlanetSpear

const FLIGHT := 12.0 # m/sn; oyuncununki 16
const HURT := 11.0
const GLASS := Color(0.55, 0.8, 1.0)


func _ready() -> void:
	flight_speed = FLIGHT
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.2, 0.3, 0.42)
	glass.roughness = 0.15
	glass.emission_enabled = true
	glass.emission = GLASS
	glass.emission_energy_multiplier = 1.4
	spear.material_override = glass
	light.light_color = GLASS
	var ramp := GradientTexture1D.new()
	ramp.gradient = Gradient.new()
	ramp.gradient.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	ramp.gradient.colors = PackedColorArray([Color(0.85, 0.95, 1.0), Color(GLASS, 0.7), Color(0.1, 0.25, 0.6, 0.0)])
	var material := trail.process_material.duplicate() as ParticleProcessMaterial
	material.color_ramp = ramp
	trail.process_material = material


func targets() -> Array:
	return (get_tree().get_nodes_in_group("iskelet") + get_tree().get_nodes_in_group("oyuncu")).filter(func(one: Node3D) -> bool: return one.alive)


func pierce(victim: Node3D) -> void:
	victim.take_damage(HURT)
