# Köz atının toynaklarından savrulan kıvılcımlar: toynak yere her vurduğunda birkaç köz saçılır; dörtnalda çok, tırısta az, yürürken hiç; deparda en çok.
# Tek MultiMesh: her kopya bir kıvılcım, uçuşu ekran kartında hesaplanır (planet_embers.gdshader). Burada yalnızca vuruş anı bulunur ve o vuruşun
# kıvılcımları yazılır (en eskilerin üstüne). Atın çocuğu (planet_horse.gd) ama yerinde durur: at uzaklaşınca arkasında sönerler.

class_name PlanetEmbers
extends MultiMeshInstance3D

const SURFACE := preload("res://planet/planet_embers.gdshader")
const HOOVES := ["frontToe.L", "frontToe.R", "rearToe.L", "rearToe.R"]
const COUNT := 260 # aynı anda en çok
const SPEEDS := [3.2, 8.0] # bu hızda başlar, bu hızda en çok (m/sn)
const MOST := 15 # dörtnalda bir vuruşta
const DASH_MOST := 24 # deparda
const LIFT := [0.05, 0.02] # toynak bu kadar kalkmışsa havada, bu kadar inince yere vurdu (m)
const UP := [0.9, 3.9] # yukarı, yana, arkaya fırlama (m/sn)
const SIDE := 2.3
const BACK := [0.0, 2.4]
const CARRY := 0.45 # atın hızının bu kadarı onlara da geçer
const LIFE := [0.45, 1.15] # sn

var horse: PlanetHorse
var look := ShaderMaterial.new()
var bones: Array[int] = []
var floors: Array[float] = [] # yere basan toynağın kemik yüksekliği (iskeletin uzayında)
var raised: Array[bool] = []
var now := 1.0
var next := 0


func _init(of: PlanetHorse) -> void:
	name = "Kivilcimlar"
	horse = of
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	look.shader = SURFACE
	var shape := QuadMesh.new()
	shape.size = Vector2.ONE
	shape.material = look
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = shape
	multimesh.instance_count = COUNT
	for i in COUNT:
		multimesh.set_instance_transform(i, Transform3D(Vector3.RIGHT, Vector3.UP, Vector3.ZERO, Vector3.ZERO))


func _ready() -> void:
	global_transform = Transform3D.IDENTITY
	custom_aabb = AABB(-Vector3.ONE * 3000.0, Vector3.ONE * 6000.0) # at göründüğü sürece çizilir (sönük kıvılcım boş üçgendir): ilk vuruşta takılmasın
	for title: String in HOOVES:
		var bone := horse.skeleton.find_bone(title)
		bones.append(bone if bone != -1 else horse.skeleton.find_bone(title.replace(".", "_")))
		floors.append(horse.skeleton.get_bone_global_rest(bones[-1]).origin.y)
		raised.append(false)


func _process(delta: float) -> void:
	now += delta
	look.set_shader_parameter("now", now)
	if horse.speed < SPEEDS[0] or horse.buried:
		return
	for i in bones.size():
		var hoof := horse.skeleton.get_bone_global_pose(bones[i]).origin
		var high := (hoof.y - floors[i]) * PlanetHorse.SCALE
		if high > LIFT[0]:
			raised[i] = true
		elif raised[i] and high < LIFT[1]:
			raised[i] = false
			strike(horse.skeleton.global_transform * Vector3(hoof.x, PlanetHorse.FLOOR / PlanetHorse.SCALE + 0.008, hoof.z))


## Toynak at noktasına (dünyada) vurdu
func strike(at: Vector3) -> void:
	var up := horse.direction
	var ahead := horse.facing
	var side := ahead.cross(up)
	for i in ceili(lerpf(MOST, DASH_MOST, horse.dash) * smoothstep(SPEEDS[0], SPEEDS[1], horse.speed) * randf_range(0.6, 1.0)):
		var throw := up * randf_range(UP[0], UP[1]) + side * randf_range(-SIDE, SIDE) + ahead * (horse.speed * CARRY - randf_range(BACK[0], BACK[1]))
		multimesh.set_instance_transform(next, Transform3D(throw, up, Vector3(now, randf_range(LIFE[0], LIFE[1]), randf_range(0.6, 1.4)), at + side * randf_range(-0.06, 0.06)))
		next = (next + 1) % COUNT
