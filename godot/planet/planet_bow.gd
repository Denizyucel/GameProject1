# Başı eğik duruş (taşlanma sahnesi): karakterin animasyonu oynadıktan sonra bel, boyun ve başını öne eğer. SkeletonModifier3D:
# Godot'nun, animasyondan sonra ve çizimden önce kemiklere dokunmak için verdiği düğüm; animasyonun kendisi değişmez.
# amount (0..1) istenen duruş, yumuşakça uygulanır; flinch(): taş değince bir an daha çok büzülür. İskeletin çocuğu olarak eklenir.

class_name PlanetBow
extends SkeletonModifier3D

const SMOOTH := 2.5
const FLINCH_FADE := 3.0 # saniyede sönen irkilme
const BONES := {"mixamorig_Spine1": 0.12, "mixamorig_Spine2": 0.12, "mixamorig_Neck": 0.28, "mixamorig_Head": 0.34} # öne eğilme (radyan)
const FLINCH := 0.3 # irkilmede hepsine paylaşılan ek eğilme (radyan)

var amount := 0.0
var current := 0.0
var shiver := 0.0


func flinch() -> void:
	shiver = 1.0


func _process(delta: float) -> void:
	current = lerpf(current, amount, 1.0 - exp(-SMOOTH * delta))
	shiver = maxf(shiver - FLINCH_FADE * delta, 0.0)
	active = current > 0.005 or shiver > 0.0


func _process_modification() -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	for bone_name: String in BONES:
		var bone := skeleton.find_bone(bone_name)
		if bone == -1:
			continue
		var angle: float = BONES[bone_name] * current + FLINCH / BONES.size() * sin(shiver * PI)
		# Karakterin kendi sağ ekseni (x) etrafında: model +z'ye baktığı için artı açı öne eğer
		var pose := skeleton.get_bone_global_pose(bone)
		pose.basis = Basis(Vector3.RIGHT, angle) * pose.basis
		skeleton.set_bone_global_pose(bone, pose)
