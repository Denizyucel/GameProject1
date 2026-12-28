# Hareket ölçer: bir karakterin animasyonunu sayıyla değerlendirir (deneme parkuru: planet_course.gd ve
# tools/planet_course_test.gd). Her karede sample() çağrılır.
# - kayma (slide): yere basan ayağın ucu yerde ne hızla kayıyor (m/sn). İyi bir yürüyüşte 0'a yakındır.
# - ayak (gap): basan ayak görünen zeminden ne kadar yukarıda (+) ya da içinde (-) (cm); bekleme duruşu 0 sayılır.
# - sıçrama (pop): bir el / ayak tek bir karede, önceki ve sonraki kareye göre ne kadar fazla yer değiştirdi (cm). Bir
#   hareketten ötekine geçişteki "atlama" budur. Kare süresine bağlı: ancak sabit kare hızında (--fixed-fps 60) karşılaştırılır.

class_name MotionMeter
extends RefCounted

const TOES := ["mixamorig_LeftToeBase", "mixamorig_RightToeBase"]
const JOINTS := ["mixamorig_LeftHand", "mixamorig_RightHand", "mixamorig_LeftForeArm", "mixamorig_RightForeArm",
	"mixamorig_LeftFoot", "mixamorig_RightFoot", "mixamorig_LeftLeg", "mixamorig_RightLeg", "mixamorig_Head"]
const PLANTED := 0.05 # ayak ucu dinlenmedekinden en çok bu kadar yukarıdaysa basıyor sayılır (m)

var skeleton: Skeleton3D
var above: Callable # dünya noktası → görünen zeminden yüksekliği (m)
var drawn := {} # kemik → dünyadaki yeri, son çizimde
var local := {} # kemik → iskeletin içindeki yeri
var toes: Array[int] = []
var joints: Array[int] = []
var rest := 0.0 # beklerken ayak ucu kemiğinin zeminden yüksekliği
var last_toes: Array[Vector3] = []
var last_joints: Array[Vector3] = []
var last_steps: Array[float] = [] # eklem başına son iki karenin yer değiştirmesi: önceki
var older_steps: Array[float] = []
var last_clip := ""

# Bir bölümün toplamları (reset ile sıfırlanır)
var slide_sum := 0.0
var planted_time := 0.0
var gap_low := INF
var gap_sum := 0.0
var pop := 0.0
var pop_joint := ""
var pop_clip := ""

# Panel için yumuşatılmış anlık değerler
var slide_now := 0.0
var gap_now := 0.0


func _init(of: Skeleton3D, height_above: Callable) -> void:
	skeleton = of
	above = height_above
	for bone: String in TOES:
		toes.append(skeleton.find_bone(bone))
	for bone: String in JOINTS:
		joints.append(skeleton.find_bone(bone))
	skeleton.skeleton_updated.connect(remember)


## Karakter beklerken bir kez: ayak ucunun olağan yüksekliği
func calibrate() -> void:
	rest = INF
	for toe in toes:
		rest = minf(rest, above.call(at(toe)))


func reset() -> void:
	slide_sum = 0.0
	planted_time = 0.0
	gap_low = INF
	gap_sum = 0.0
	pop = 0.0
	pop_joint = ""
	pop_clip = ""


## Kemiğin dünyadaki yeri: çizilen haliyle (ayak oturtma gibi düzeltmelerden sonra; Godot bunu yalnızca skeleton_updated anında gösterir)
func at(bone: int) -> Vector3:
	return drawn.get(bone, skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin)


func remember() -> void:
	for bone in toes + joints:
		drawn[bone] = skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
		local[bone] = skeleton.get_bone_global_pose(bone).origin


func sample(delta: float, up: Vector3, clip: String) -> void:
	if delta <= 0.0:
		return
	var now_toes: Array[Vector3] = []
	for toe in toes:
		now_toes.append(at(toe))
	if last_toes.size() == toes.size():
		var low := 0 if above.call(now_toes[0]) < above.call(now_toes[1]) else 1
		var gap: float = above.call(now_toes[low]) - rest
		var by := now_toes[low] - last_toes[low]
		if gap < PLANTED and by.length() < 1.0: # 1 m: ışınlanma
			var slide := (by - up * by.dot(up)).length() / delta
			slide_sum += slide * delta
			gap_sum += gap * delta
			planted_time += delta
			gap_low = minf(gap_low, gap)
			slide_now = lerpf(slide_now, slide, 1.0 - exp(-4.0 * delta))
			gap_now = lerpf(gap_now, gap, 1.0 - exp(-4.0 * delta))
	last_toes = now_toes
	var now_joints: Array[Vector3] = []
	var steps: Array[float] = []
	for i in joints.size():
		var p: Vector3 = local.get(joints[i], Vector3.ZERO) * skeleton.global_basis.get_scale().x
		now_joints.append(p)
		if last_joints.size() == joints.size():
			steps.append(p.distance_to(last_joints[i]))
	if older_steps.size() == joints.size() and last_steps.size() == joints.size():
		for i in joints.size():
			var jump := last_steps[i] - maxf(older_steps[i], steps[i])
			if jump > pop:
				pop = jump
				pop_joint = JOINTS[i].trim_prefix("mixamorig_")
				pop_clip = last_clip
	last_joints = now_joints
	older_steps = last_steps
	last_steps = steps
	last_clip = clip


## Bölümün ortalama ayak kayması (m/sn)
func slide() -> float:
	return slide_sum / planted_time if planted_time > 0.0 else 0.0


func gap() -> float:
	return gap_sum / planted_time if planted_time > 0.0 else 0.0
