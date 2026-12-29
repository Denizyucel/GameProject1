# Işık kandili: Işık Tiranı'nın kalkanını besler (planet_tyrant.gd). Döşemeden yükselir, içinde tutulan ruhların ışığı ona akar.
# Düşman değildir ama onlar gibi vurulur ("dusman" grubu; oyuncunun kılıcı, mızrağı ve can barı aynı alanları okur). Kırılınca
# altını dağılır, ruhlar mavi ışıkla yükselir. Kaldırılması: put_out (oyuncu ölünce, kırılmadan).

class_name PlanetLantern
extends Node3D

signal broken(lantern: PlanetLantern)

const HEALTH := 20.0 # iki kılıç vuruşu
const RISE_TIME := 0.7
const FLASH := 0.25
const GLOW := Color(1.0, 0.82, 0.48)
const CHAIN_SHADER := preload("res://planet/planet_chain.gdshader")

var planet: Planet
var direction := Vector3.UP
var facing := Vector3.FORWARD
var up := Vector3.UP
var feeds := Vector3.ZERO # ışığının aktığı yer (dünya)
var light_high := 1.75
var alive := true
var sealed := true
var chasing := false
var health := HEALTH
var style := {"name": "Işık Kandili", "health": HEALTH, "size": 1.0}
var hit_time := -10.0
var last_damage := 0.0
var body_radius := 0.6 # itişmede yerinden oynamaz (planet_crowd.gd)
var body_weight := INF
var body := Node3D.new()
var core := MeshInstance3D.new()
var core_material := StandardMaterial3D.new()
var lamp := OmniLight3D.new()
var chain := MeshInstance3D.new()


func _ready() -> void:
	add_to_group("dusman")
	apply_transform()
	add_child(body)
	var stand := MeshInstance3D.new()
	stand.mesh = PlanetDecor.load_mesh(PlanetTower.DIR + "zirve_kandil.glb")
	PlanetClimb.paint(stand.mesh)
	body.add_child(stand)
	var ball := SphereMesh.new()
	ball.radius = 0.27
	ball.height = 0.54
	ball.radial_segments = 20
	ball.rings = 10
	core_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_material.albedo_color = GLOW
	core_material.disable_fog = true
	core.mesh = ball
	core.material_override = core_material
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core.position.y = light_high
	body.add_child(core)
	lamp.light_color = GLOW
	lamp.light_energy = 0.0
	lamp.omni_range = 6.0
	lamp.position.y = light_high + 0.3
	body.add_child(lamp)
	add_chain()
	body.position.y = -2.6
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(body, "position:y", 0.0, RISE_TIME)
	tween.tween_property(lamp, "light_energy", 2.2, RISE_TIME)
	tween.tween_method(func(value: float) -> void: chain.set_instance_shader_parameter("strength", value), 0.0, 1.6, RISE_TIME).set_delay(0.3)


func add_chain() -> void:
	var mesh := QuadMesh.new()
	mesh.subdivide_depth = 28
	var material := ShaderMaterial.new()
	material.shader = CHAIN_SHADER
	material.set_shader_parameter("width", 0.36)
	material.set_shader_parameter("link", 0.42)
	material.set_shader_parameter("sag", 0.5)
	mesh.material = material
	chain.mesh = mesh
	chain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chain.extra_cull_margin = 3.0
	add_child(chain)
	var from := global_position + up * (light_high + 0.35)
	var way := feeds - from
	var side := way.cross(up).normalized()
	chain.global_transform = Transform3D(Basis(side, way, side.cross(way).normalized()), (from + feeds) / 2.0)
	chain.set_instance_shader_parameter("strength", 0.0)


func apply_transform() -> void:
	global_transform = Transform3D(PlanetMove.surface_basis(up, facing), planet.surface_point(direction))


func now() -> float:
	return Time.get_ticks_msec() / 1000.0


func hit(from: Vector3, damage: float) -> bool:
	if not alive:
		return false
	health -= damage
	last_damage = damage
	hit_time = now()
	var effect: HitSpark = HitSpark.SCENE.instantiate()
	effect.strength = 0.9
	var away := PlanetMove.tangent(up, global_position - from)
	PlanetMove.add_effect(get_parent(), effect, global_position + up * light_high - away * 0.2, up, away)
	if health > 0.0:
		return false
	alive = false
	remove_from_group("dusman")
	broken.emit(self)
	put_out(0.5)
	return true


func put_out(time := 0.8) -> void:
	alive = false
	remove_from_group("dusman")
	core.visible = false
	var tween := create_tween().set_parallel()
	tween.tween_method(func(value: float) -> void: chain.set_instance_shader_parameter("strength", value), 4.0 if health <= 0.0 else 1.0, 0.0, time)
	tween.tween_property(lamp, "light_energy", 0.0, time)
	tween.tween_property(body, "position:y", -2.6, time + 0.6).set_delay(0.4).set_trans(Tween.TRANS_SINE)
	tween.chain().tween_callback(queue_free)


func _process(_delta: float) -> void:
	if alive:
		var struck := clampf(1.0 - (now() - hit_time) / FLASH, 0.0, 1.0)
		core.scale = Vector3.ONE * ((0.6 + 0.4 * health / HEALTH) * (1.0 + 0.06 * sin(now() * 5.0)) + struck * 0.35)
		core_material.albedo_color = GLOW.lerp(Color.WHITE, struck)
