# Deneme parkurunun hedef kuklası: ölmez, saldırmaz. "dusman" grubunda olduğu için oyuncu, mızrak ve iskeletler ona düşman gibi
# vurur (hit); vurulunca darbenin yönüne yaylanıp sallanır, kıvılcım çıkar, canı biraz sonra yeniden dolar. Modeli kodla.

class_name PlanetDummy
extends Node3D

const STIFF := 90.0 # yayın sertliği
const DAMP := 5.0 # sallanmanın sönmesi
const KICK := 0.35 # 1 hasarın verdiği dönme hızı (radyan / sn)
const MAX_TILT := 0.6
const HEAL_AFTER := 2.0 # son vuruştan bu kadar sonra canı dolar (sn)
const WOOD := Color("#5b4632")
const STRAW := Color("#a98f5a")
const ROPE := Color("#3c2f24")
const MARK := Color("#8e2f22")

# Düşman barı, kalabalık ve iskeletler bu alanları okur (enemies/enemy.gd ile aynı adlar)
var style := {"name": "Hedef kuklası", "health": 100.0, "size": 1.0}
var health := 100.0
var alive := true
var hit_time := -100.0
var last_damage := 0.0
var body_radius := 0.4
var body_weight := INF # yerinden oynamaz

var direction := Vector3.UP
var facing := Vector3.FORWARD
var ground := 0.0 # merkezden uzaklık (m)
var body := Node3D.new()
var tilt := Vector2.ZERO # yana ve öne eğim (radyan)
var tilt_speed := Vector2.ZERO
var hits := 0


func _ready() -> void:
	add_to_group("dusman")
	add_child(body)
	part(cylinder(0.07, 0.09, 1.9), WOOD, Vector3(0, 0.95, 0))
	part(cylinder(0.05, 0.05, 1.25), WOOD, Vector3(0, 1.38, 0), Vector3(0, 0, PI / 2))
	part(cylinder(0.25, 0.2, 0.72), STRAW, Vector3(0, 1.16, 0))
	for y: float in [0.86, 1.16, 1.46]:
		part(cylinder(0.262 if y > 1.0 else 0.23, 0.262 if y > 1.0 else 0.23, 0.05), ROPE, Vector3(0, y, 0))
	for side: float in [-1.0, 1.0]:
		part(cylinder(0.09, 0.1, 0.3), STRAW, Vector3(side * 0.45, 1.38, 0), Vector3(0, 0, PI / 2))
	var head := SphereMesh.new()
	head.radius = 0.17
	head.height = 0.38
	part(head, STRAW, Vector3(0, 1.8, 0))
	part(cylinder(0.12, 0.12, 0.02), MARK, Vector3(0, 1.24, 0.25), Vector3(PI / 2, 0, 0)) # göğsündeki nişan
	apply_transform()


func cylinder(top: float, bottom: float, high: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = high
	mesh.radial_segments = 14
	mesh.rings = 1
	return mesh


func part(mesh: Mesh, color: Color, at: Vector3, turn := Vector3.ZERO) -> void:
	var node := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.95
	node.mesh = mesh
	node.material_override = material
	node.position = at
	node.rotation = turn
	body.add_child(node)


func apply_transform() -> void:
	global_position = direction * ground
	global_basis = PlanetMove.surface_basis(direction, facing)


func hit(from: Vector3, damage: float) -> void:
	hits += 1
	last_damage = damage
	hit_time = Time.get_ticks_msec() / 1000.0
	health = maxf(health - damage, style["health"] * 0.1)
	var away := PlanetMove.tangent(direction, global_position - from)
	tilt_speed += Vector2(away.dot(global_basis.x), away.dot(global_basis.z)) * damage * KICK
	var effect: HitSpark = HitSpark.SCENE.instantiate()
	effect.strength = clampf(damage / 12.0, 0.3, 1.0)
	PlanetMove.add_effect(get_parent(), effect, global_position + direction * HitSpark.CHEST - away * 0.3, direction, away)


func _process(delta: float) -> void:
	tilt_speed += (-tilt * STIFF - tilt_speed * DAMP) * delta
	tilt = (tilt + tilt_speed * delta).limit_length(MAX_TILT)
	body.rotation = Vector3(tilt.y, 0, -tilt.x)
	if Time.get_ticks_msec() / 1000.0 - hit_time > HEAL_AFTER:
		health = move_toward(health, style["health"], 80.0 * delta)
