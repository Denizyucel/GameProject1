# Kılıcın havada bıraktığı iz: savrulurken bıçağın son geçtiği yerler arasına gerilen ince bir şerit (kemik beyazından köz kırmızısına söner).
# Her iskelet güncellenişinde kabzanın ve ucun yeri saklanır; kareler arası eğriyle doldurulur ki hızlı savuruşta köşeli durmasın.
# planet_combat.gd açar kapar (on); Ayna Tayfı'nda planet_mirror.gd (mavi, tint). Kullanımı: PlanetSwordTrail.new(iskelet, kılıç).

class_name PlanetSwordTrail
extends MeshInstance3D

const SURFACE := preload("res://planet/planet_sword_trail.gdshader")
const LASTS := 0.13 # izin ömrü (sn, oyun saati)
const NEAR := 0.3 # izin bıçağın neresinden başladığı ve bittiği (kabzadan m)
const TIP := 0.99
const FILL := 5 # iki kare arasına eklenen ara dilim

var on := false
var strength := 1.0 # ağır vuruşta daha belirgin
var rig: Skeleton3D
var pivot: Node3D
var points: Array[Dictionary] = [] # {time, near, tip}
var clock := 0.0
var blank := false
var ribbon := ImmediateMesh.new()
var look := ShaderMaterial.new()


func _init(skeleton: Skeleton3D, sword: Node3D) -> void:
	name = "KilicIzi"
	rig = skeleton
	pivot = sword.get_parent()
	top_level = true
	mesh = ribbon
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	look.shader = SURFACE
	material_override = look


func _ready() -> void:
	global_transform = Transform3D.IDENTITY
	rig.skeleton_updated.connect(sample)


func tint(fresh: Color, old: Color) -> void:
	look.set_shader_parameter("fresh_color", fresh)
	look.set_shader_parameter("old_color", old)


func _process(delta: float) -> void:
	clock += delta


## Kılıcın ucunun şu an gittiği yön (dünya); iz yoksa sıfır
func sweep() -> Vector3:
	return (points[-1]["tip"] - points[-2]["tip"] as Vector3).normalized() if points.size() > 1 else Vector3.ZERO


func sample() -> void:
	var at := pivot.global_position
	global_position = at # şerit kılıcın yanında çizilir: dünyanın ortasından 1250 m uzakta sayılar titremesin
	if on:
		var blade := pivot.global_basis.y.normalized()
		var here := {"time": clock, "near": at + blade * NEAR, "tip": at + blade * TIP}
		if points.is_empty() or clock > points[-1]["time"]:
			points.append(here)
		else:
			points[-1] = here
	while not points.is_empty() and clock - float(points[0]["time"]) > LASTS:
		points.remove_at(0)
	draw(at)


## İz yokken de görünmeyen bir şerit durur: malzeme açılışta derlensin, ilk vuruşta takılmasın
func rest() -> void:
	blank = true
	ribbon.clear_surfaces()
	ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 3:
		ribbon.surface_set_uv(Vector2.ZERO)
		ribbon.surface_add_vertex(Vector3.ZERO)
	ribbon.surface_end()


func draw(from: Vector3) -> void:
	if points.size() < 2:
		if not blank:
			rest()
		return
	blank = false
	ribbon.clear_surfaces()
	look.set_shader_parameter("strength", strength)
	ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in points.size() - 1:
		var a: Dictionary = points[maxi(i - 1, 0)]
		var b: Dictionary = points[i]
		var c: Dictionary = points[i + 1]
		var d: Dictionary = points[mini(i + 2, points.size() - 1)]
		for k in FILL + (1 if i == points.size() - 2 else 0):
			var t := float(k) / FILL
			var fresh := 1.0 - clampf((clock - lerpf(b["time"], c["time"], t)) / LASTS, 0.0, 1.0)
			for end: String in ["near", "tip"]:
				ribbon.surface_set_uv(Vector2(fresh, 1.0 if end == "tip" else 0.0))
				ribbon.surface_add_vertex((b[end] as Vector3).cubic_interpolate(c[end], a[end], d[end], t) - from)
	ribbon.surface_end()
