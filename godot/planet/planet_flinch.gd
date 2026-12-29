# Vurulunca sarsılma: hazır hareketin (vurulma) ilk karesine göre farkı, o an oynayan hareketin üstüne eklenir (SkeletonModifier3D:
# animasyondan sonra, çizimden önce kemiklere dokunan düğüm). Böylece koşarken, vururken ya da büyü yaparken de sarsılır;
# yürüyüş kesilmez, kontrol oyuncuda kalır. Yalnızca bel, boyun, baş ve kollar oynar. İskeletin çocuğu olarak eklenir.

class_name PlanetFlinch
extends SkeletonModifier3D

const SPEED := 1.5 # hareketin oynama hızı
const SMOOTH := 22.0 # üst üste vurulunca yeni sarsılmaya geçiş (saniyede; büyük = sert)
const FULL_DAMAGE := 12.0 # bu kadar hasarda tam sarsılır
const LEAST := 0.45 # hafif vuruşta bile bu kadarı
const PARTS := {"Spine": 1.0, "Spine1": 1.0, "Spine2": 1.0, "Neck": 1.0, "Head": 1.0,
	"LeftShoulder": 0.6, "RightShoulder": 0.6, "LeftArm": 0.6, "RightArm": 0.4, "LeftForeArm": 0.5, "RightForeArm": 0.25}

var animation: Animation
var bones: Array[Dictionary] = [] # {bone, track, first (ilk karenin dönüşünün tersi), weight, now (şu anki ek dönüş)}
var time := -1.0 # -1: sarsılmıyor
var strength := 1.0


func _init(motion: Animation, skeleton: Skeleton3D) -> void:
	name = "Sarsilma"
	animation = motion
	active = false
	for track in animation.get_track_count():
		if animation.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue
		var title := String(animation.track_get_path(track)).get_slice(":", 1)
		var part := title.trim_prefix("mixamorig_")
		if PARTS.has(part):
			bones.append({"bone": skeleton.find_bone(title), "track": track, "weight": PARTS[part],
				"first": animation.rotation_track_interpolate(track, 0.0).inverse(), "now": Quaternion.IDENTITY})


## busy: vururken / büyü yaparken yarısı kadar (kılıcın yolu bozulmasın)
func start(damage: float, busy: bool) -> void:
	strength = clampf(damage / FULL_DAMAGE, LEAST, 1.0) * (0.5 if busy else 1.0)
	time = 0.0
	active = true


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or time < 0.0:
		return
	time += delta * SPEED
	var fade := 1.0 - smoothstep(animation.length * 0.6, animation.length, time)
	var most := 0.0
	for part in bones:
		var turn: Quaternion = part["first"] * animation.rotation_track_interpolate(part["track"], minf(time, animation.length))
		var goal := Quaternion.IDENTITY.slerp(turn.normalized(), part["weight"] * strength * fade)
		part["now"] = (part["now"] as Quaternion).slerp(goal, 1.0 - exp(-SMOOTH * delta))
		most = maxf(most, (part["now"] as Quaternion).get_angle())
		skeleton.set_bone_pose_rotation(part["bone"], (skeleton.get_bone_pose_rotation(part["bone"]) * part["now"]).normalized())
	if time >= animation.length and most < 0.01:
		time = -1.0
		active = false
