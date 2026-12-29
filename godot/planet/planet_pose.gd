# Ara sahne duruşu (planet_broken_seal.gd): animasyondan sonra seçilen kemikleri çevirir. turns: [kemik (mixamorig_ olmadan), eksen,
# açı (radyan)]; eksenler karakterin kendisine göre (x: sol yanı, y: yukarı, z: baktığı yön). amount (0..1) istenen duruş.
# near: [kemik, çocuğu, dayanak kemik, uzaklık (m; x: sol yanı, y: yukarı, z: ileri)]: hedef, dayanağın o anki yerine göre (yüzünü örten eller).
# aims: [kemik, çocuğu, dünya noktası]: kemiği, çocuğu o noktaya bakacak biçimde çevirir (kılıcı saplayan kollar).

class_name PlanetPose
extends SkeletonModifier3D

const SMOOTH := 3.0

var turns: Array = []
var aims: Array = []
var near: Array = []
var amount := 0.0
var current := 0.0


func _process(delta: float) -> void:
	current = lerpf(current, amount, 1.0 - exp(-SMOOTH * delta))
	active = current > 0.004


func _process_modification() -> void:
	var skeleton := get_skeleton()
	for turn: Array in turns:
		var bone := skeleton.find_bone("mixamorig_" + turn[0])
		if bone == -1:
			continue
		var pose := skeleton.get_bone_global_pose(bone)
		pose.basis = Basis(turn[1], turn[2] * current) * pose.basis
		skeleton.set_bone_global_pose(bone, pose)
	for aim: Array in aims:
		turn_to(skeleton, aim[0], aim[1], skeleton.global_transform.affine_inverse() * (aim[2] as Vector3))
	for aim: Array in near:
		var base := skeleton.get_bone_global_pose(skeleton.find_bone("mixamorig_" + aim[2])).origin
		turn_to(skeleton, aim[0], aim[1], base + (aim[3] as Vector3) / skeleton.global_basis.get_scale().x)


## Kemiği, çocuğu point'e (iskeletin uzayında) bakacak biçimde çevir
func turn_to(skeleton: Skeleton3D, bone_name: String, child_name: String, point: Vector3) -> void:
	var bone := skeleton.find_bone("mixamorig_" + bone_name)
	var child := skeleton.find_bone("mixamorig_" + child_name)
	var pose := skeleton.get_bone_global_pose(bone)
	var from := (skeleton.get_bone_global_pose(child).origin - pose.origin).normalized()
	var to := (point - pose.origin).normalized()
	pose.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(from, to), current)) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
