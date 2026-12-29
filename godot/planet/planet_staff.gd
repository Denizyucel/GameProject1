# Altın Engizisyoncu'nun asası: kodla çizilir (model dosyası yok). Altın sap, ucunda ışınlı güneş ve ortasında kızıl taş.
# Boyu y ekseninde; tutulan yer (GRIP) ortada (0, 0, 0). attach(): sağ ele takar; follow(): her karede dik tutar, vururken
# elle birlikte savurur.

class_name PlanetStaff
extends Node3D

const LENGTH := 2.5 # m
const OUT := Vector2(0.1, 0.16) # dik dururken elden (sağa, öne) m: cüppenin içine girmesin
const LEAN := 0.12 # dışa eğim (radyan): güneşi tacına binmesin
const GRIP := 1.25 # yerden tutulan yere (m)
const SUN := 0.17 # güneşin yarıçapı
const RAYS := 12
const GOLD := Color(0.86, 0.58, 0.23)
const GLOW := Color(1.0, 0.76, 0.28)

var shining := 0.0
var light := OmniLight3D.new()
var gem_material := StandardMaterial3D.new()


func _init() -> void:
	name = "Asa"
	var gold := StandardMaterial3D.new()
	gold.albedo_color = GOLD
	gold.metallic = 0.9
	gold.roughness = 0.35
	gold.emission_enabled = true
	gold.emission = GOLD
	gold.emission_energy_multiplier = 0.12
	var top := LENGTH - GRIP
	add_part(rod(0.022, 0.016, LENGTH - SUN), gold, Vector3(0, top - SUN - (LENGTH - SUN) / 2.0, 0))
	for y: float in [-0.13, 0.13, top - SUN * 2.0, -GRIP + 0.05]:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.02
		ring.outer_radius = 0.042
		ring.rings = 16
		ring.ring_segments = 8
		add_part(ring, gold, Vector3(0, y, 0))
	var sun := TorusMesh.new()
	sun.inner_radius = SUN * 0.72
	sun.outer_radius = SUN
	sun.rings = 32
	sun.ring_segments = 8
	add_part(sun, gold, Vector3(0, top, 0), Vector3(PI / 2, 0, 0))
	for i in RAYS:
		var angle := TAU * i / RAYS
		var length := 0.2 if i % 2 == 0 else 0.11
		add_part(rod(0.017, 0.001, length), gold, Vector3(sin(angle), cos(angle), 0) * (SUN + length / 2.0 - 0.01) + Vector3(0, top, 0), Vector3(0, 0, -angle))
	gem_material.albedo_color = Color(0.3, 0.02, 0.02)
	gem_material.roughness = 0.15
	gem_material.emission_enabled = true
	gem_material.emission = Color(0.9, 0.12, 0.05)
	gem_material.emission_energy_multiplier = 0.6
	var ball := SphereMesh.new()
	ball.radius = 0.075
	ball.height = 0.15
	ball.radial_segments = 16
	ball.rings = 8
	add_part(ball, gem_material, Vector3(0, top, 0))
	light.light_color = GLOW
	light.light_energy = 0.0
	light.omni_range = 7.0
	light.position = Vector3(0, top, 0)
	add_child(light)


func rod(bottom: float, tip: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = tip
	mesh.height = height
	mesh.radial_segments = 8
	mesh.rings = 1
	return mesh


func add_part(mesh: Mesh, material: Material, at: Vector3, turn := Vector3.ZERO) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = at
	part.rotation = turn
	add_child(part)


## Sağ ele tak (iskelet sahnede olmalı)
func attach(skeleton: Skeleton3D) -> bool:
	return Weapon.attach_to_hand(skeleton, "Right", self)


## up: yerel yukarı, front: güneşin baktığı yön; swing 0: dik durur, 1: kılıç gibi elin yönünde
func follow(up: Vector3, front: Vector3, swing: float) -> void:
	var hand := (get_parent() as Node3D).global_basis.orthonormalized()
	var upright := hand.inverse() * PlanetMove.surface_basis(up.rotated(front, LEAN), front)
	basis = Basis(upright.get_rotation_quaternion().slerp(Quaternion.IDENTITY, swing))
	var aside := front.cross(up).normalized() * OUT.x + front * OUT.y # sağa ve öne
	global_position = (get_parent() as Node3D).global_position + aside * (1.0 - swing)


## Büyüde güneşi parlar; 0..1
func shine(amount: float) -> void:
	shining = amount
	light.light_energy = amount * 3.0
	gem_material.emission_energy_multiplier = 0.6 + amount * 5.0
