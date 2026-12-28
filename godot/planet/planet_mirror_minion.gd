# Yansıma iskeleti: Ayna Tayfı'nın ikinci evrede çağırdığı ordu. Uyanan gölgenin (planet_shade.gd) kuralları, oyuncunun
# iskeletlerinin modeli ve kılıcıyla; camdan. Mührü ve cesedi yok, dağılır. Kullanımı: world.add_enemy(yer, SCENE).

class_name PlanetMirrorMinion
extends PlanetShade

const BONES := "res://assets/minion/skeleton.fbx"
const RUNNER := "res://assets/animations/sword/kosu.scn" # yürüme / koşma, oyuncunun iskeletlerindeki gibi (minions/minion.gd MOTIONS)
const SWORD_FILE := "res://assets/weapons/sword2.glb"
const REFLECTION := {"name": "Yansıma", "health": 20.0, "damage": 3.0, "size": 1.0, "chase": "run", "chase_speed": 2.8,
	"attack_speed": 1.2, "cooldown": 1.3, "taunts": false}

static var glass: ShaderMaterial


func _init() -> void:
	super() # gölgenin ayarları (kendi animasyonları, mühürsüz): kendiliğinden çağrılmıyor
	custom_style = REFLECTION


func model_file() -> String:
	return BONES


func animation_list() -> Array:
	return super().filter(func(spec: Array) -> bool: return spec[0] not in ["pence", "gosteri"]).map(func(spec: Array) -> Array:
		if spec[0] in ["walk", "run"]:
			return [spec[0], RUNNER, "walk" if spec[0] == "walk" else "sword and shield run", spec[3]]
		return [spec[0], PlanetMirror.IDLE, spec[2], true] if (spec[0] as String).begins_with("idle") else spec) \
			+ [["pence", PlanetPlayer.ATTACK_FILES[1], "mixamo_com", false]]


func _ready() -> void:
	LightMesh.swap(model, "iskelet.res")
	var sword := Weapon.prepare_sword((load(SWORD_FILE) as PackedScene).instantiate(), 1.0, 0.89)
	if not Weapon.attach_to_hand(skeleton, "Right", sword):
		sword.free()
	super()
	for mesh in meshes:
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func make_look() -> ShaderMaterial:
	if glass == null:
		glass = PlanetMirror.make_glass(null)
	return glass


## Sayıları Ayna Tayfı'nın dövüşüne göre (planet_reflection.gd)
func hardens() -> bool:
	return false
