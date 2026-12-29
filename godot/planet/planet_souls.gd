# Göğe çıkan tek tek ruhlar (epilog): nöbeti biten her iskeletten mavi bir ışık, dönerek yükselir, arkasında iz bırakır. Hepsi
# tek MultiMesh; her ruhun yolu zamandan hesaplanır (iz = aynı yolun az öncesi). Yeterince yükselince söner ve gone sinyali.

class_name PlanetSouls
extends MultiMeshInstance3D

signal gone

const MOST := 48
const TRAIL := 12 # ruhun izindeki ışık sayısı
const STEP := 0.055 # izin iki ışığı arası (sn)
const LIFE := 9.0 # sn

var up := Vector3.UP
var souls: Array = [] # [çıktığı yer, geçen süre, evre]


func _ready() -> void:
	top_level = true
	var quad := QuadMesh.new()
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	glow.billboard_keep_scale = true
	glow.albedo_texture = PlanetHome.soft_spot()
	glow.vertex_color_use_as_albedo = true
	glow.disable_fog = true
	quad.material = glow
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = quad
	multimesh.instance_count = MOST * TRAIL
	multimesh.visible_instance_count = 0
	custom_aabb = AABB(Vector3.ONE * -400.0, Vector3.ONE * 800.0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func add(at: Vector3) -> void:
	if souls.size() < MOST:
		souls.append([at, 0.0, randf() * TAU])


func way(soul: Array, time: float) -> Vector3:
	var high := 0.7 + 0.8 * time + 0.95 * time * time
	var turn: float = soul[2] + time * 2.4
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	return (soul[0] as Vector3) - global_position + up * high + side.rotated(up, turn) * 0.42 * smoothstep(0.0, 1.0, time)


func _process(delta: float) -> void:
	var shown := 0
	for soul: Array in souls.duplicate():
		soul[1] += delta
		if soul[1] > LIFE:
			souls.erase(soul)
			gone.emit()
			continue
		for i in TRAIL:
			var time: float = soul[1] - i * STEP
			if time < 0.0:
				break
			var fade: float = (1.0 - i / float(TRAIL)) * smoothstep(0.0, 0.5, time) * (1.0 - smoothstep(LIFE - 2.0, LIFE, soul[1]))
			var size: float = (0.5 if i == 0 else 0.26 * (1.0 - 0.6 * i / TRAIL)) * (1.0 + 0.16 * soul[1])
			multimesh.set_instance_transform(shown, Transform3D(Basis.from_scale(Vector3.ONE * size), way(soul, time)))
			multimesh.set_instance_color(shown, Color(0.5, 0.76, 1.0) * fade * (1.5 if i == 0 else 0.7))
			shown += 1
	multimesh.visible_instance_count = shown
