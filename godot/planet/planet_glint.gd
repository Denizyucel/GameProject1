# Darbe geliyor işareti: düşmanın pençesinde bir an parlayan altın yıldız. Parladığında F'ye basan darbeyi karşılar (planet_combat.gd).
# Düşmanın sağ elini (kurtta başını; planet_enemy.gd glint_bone) izler, kendini siler. Kullanımı: PlanetGlint.show_on(düşman)

class_name PlanetGlint
extends MeshInstance3D

const SURFACE := preload("res://planet/planet_glint.gdshader")
const LASTS := 0.34
const SIZE := 0.75 # m

static var shape: QuadMesh

var enemy: Node3D
var bone := -1
var time := 0.0


static func show_on(who: Node3D) -> void:
	var glint := PlanetGlint.new()
	glint.enemy = who
	glint.bone = (who.skeleton as Skeleton3D).find_bone(who.glint_bone())
	who.get_parent().add_child(glint)


func _init() -> void:
	if shape == null:
		shape = QuadMesh.new()
		shape.size = Vector2.ONE * SIZE
		shape.material = ShaderMaterial.new()
		shape.material.shader = SURFACE
	mesh = shape
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	follow()


func _process(delta: float) -> void:
	time += delta
	if time >= LASTS or not is_instance_valid(enemy) or not enemy.alive:
		queue_free()
		return
	follow()


func follow() -> void:
	set_instance_shader_parameter("time", time / LASTS)
	if bone != -1 and is_inside_tree() and is_instance_valid(enemy):
		var skeleton: Skeleton3D = enemy.skeleton
		global_position = skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
