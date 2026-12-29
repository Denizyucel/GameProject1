# Diz çökme (Işık Tiranı bitkin düşünce, planet_tyrant.gd): animasyondan sonra iki bacağı büker ve kalçayı dizler yere değecek
# kadar indirir; hazır bir diz çökme animasyonu yoktu. SkeletonModifier3D: Godot'nun animasyonla çizim arasında kemiklere
# dokunmak için verdiği düğüm. amount (0..1) istenen, current yumuşayan duruş; bacakların dinlenme hali üstüne kurulur.

class_name PlanetKneel
extends SkeletonModifier3D

const SMOOTH := 4.5
const THIGH := 0.12 # uylukların öne eğimi (radyan)
const SHIN := 1.5 # baldırların geriye yatışı: neredeyse yere yatık
const FOOT := 0.75 # ayak ucu geriye uzanır
const BOW := {"mixamorig_Spine": 0.14, "mixamorig_Spine1": 0.12, "mixamorig_Spine2": 0.1, "mixamorig_Neck": 0.16, "mixamorig_Head": 0.2}

var lean := THIGH # uyluğun eğimi; ~1.3: topuklarının üstüne oturur (veda sahnesi, planet_broken_seal.gd)
var bow := 1.0 # belin ve başın öne eğilmesi
var amount := 0.0
var current := 0.0


func _process(delta: float) -> void:
	current = lerpf(current, amount, 1.0 - exp(-SMOOTH * delta))
	active = current > 0.004


func _process_modification() -> void:
	var skeleton := get_skeleton()
	var hips := skeleton.find_bone(RigAnimations.HIPS_BONE)
	var knee := skeleton.find_bone("mixamorig_LeftLeg")
	var top := skeleton.find_bone("mixamorig_LeftUpLeg")
	if hips == -1 or knee == -1 or top == -1:
		return
	# Diz bu kadar yukarıdaydı: uyluk eğilince kısalan boyla birlikte kalça o kadar iner
	var knee_high := skeleton.get_bone_global_rest(knee).origin.y
	var thigh := skeleton.get_bone_global_rest(top).origin.y - knee_high
	var drop := knee_high * 0.86 + thigh * (1.0 - cos(lean))
	var pose := skeleton.get_bone_global_pose(hips)
	pose.origin.y -= drop * current
	skeleton.set_bone_global_pose(hips, pose)
	for side: String in ["Left", "Right"]:
		turn(skeleton, "mixamorig_%sUpLeg" % side, -lean)
		turn(skeleton, "mixamorig_%sLeg" % side, lean + SHIN)
		turn(skeleton, "mixamorig_%sFoot" % side, FOOT)
	for bone_name: String in BOW:
		turn(skeleton, bone_name, BOW[bone_name] * bow)


## Kemiği karakterin sağ ekseni etrafında çevir (artı: öne eğilir; bacakta geriye bükülür)
func turn(skeleton: Skeleton3D, bone_name: String, angle: float) -> void:
	var bone := skeleton.find_bone(bone_name)
	if bone == -1:
		return
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(Vector3.RIGHT, angle * current) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
