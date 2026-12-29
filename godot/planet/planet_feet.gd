# Ayaklar zemine oturur: yürüme / vuruş / büyü hareketleri düz zemin için yapılmış; yokuşta ve merdivende ayak zeminin içine
# giriyor ya da havada kalıyordu. Burada animasyon oynadıktan sonra, çizimden önce (SkeletonModifier3D) her ayak altındaki
# görünen zemine taşınır, bacak ona göre bükülür (IK: ayağın yeri belli, diz ve kalçanın açısı hesaplanır), taban yokuşa yatar.
# Zemini Planet.height_at (yürünen yer) ve Planet.tread (basamağın onun ne kadar üstünde / altında olduğu) söyler.
# Düz zeminde hareket zemine girmiyorsa hiçbir şeye dokunmaz. İskeletin çocuğu olarak eklenir; who: planet ve direction'ı olan karakter.

class_name PlanetFeet
extends SkeletonModifier3D

const PARTS := ["UpLeg", "Leg", "Foot", "ToeBase"]
const LIFTED := 0.12 # ayak ucu bu kadar kalkınca havada sayılır: basamağın üst hizasından geçer (m)
const STEP_RATE := 30.0 # basamaktan basamağa geçiş, saniyede (büyük = keskin)
const BODY_RATE := 6.0 # gövdenin basamaklara uyması
const DROP_RATE := 18.0 # gövdenin aşağıdaki ayağa yetişmesi
const STRETCH := 0.97 # bacak en çok bu kadar açılır (1 = dümdüz)
const MOST := 0.45 # ayak en çok bu kadar kaydırılır (m): uçurum ya da duvar kenarında bacak uzamasın
const TILT_REACH := 0.15 # yokuşun eğimi bu kadar ileriye bakılarak ölçülür (m)
const SMALL := 0.002 # m

var who: Node3D
var hips := -1
var legs: Array[Dictionary] = []
var body := 0.0 # gövdenin basamaklar yüzünden yükselmesi (m)
var lift := 0.0 # iki ayak birden zemine giriyorsa gövdenin kalkması
var drop := 0.0 # aşağıdaki ayak yetişsin diye gövdenin alçalması


func _init(character: Node3D) -> void:
	name = "Ayaklar"
	who = character


func prepare(skeleton: Skeleton3D) -> bool:
	hips = skeleton.find_bone(RigAnimations.HIPS_BONE)
	for side: String in ["Left", "Right"]:
		var leg := {"step": 0.0}
		for part: String in PARTS:
			leg[part] = skeleton.find_bone("mixamorig_" + side + part)
			if leg[part] == -1:
				legs.clear()
				return false
		leg["rest"] = skeleton.get_bone_global_rest(leg["ToeBase"]).origin.y
		legs.append(leg)
	return hips != -1


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or who == null or who.planet == null:
		return
	if legs.is_empty() and not prepare(skeleton):
		active = false
		return
	var planet: Planet = who.planet
	var unit := skeleton.global_basis.get_scale().x # iskelet birimi → metre
	var frame := Transform3D(skeleton.global_basis.orthonormalized(), who.global_position)
	var base := maxf(planet.height_at(who.direction), 0.0)
	body = lerpf(body, planet.tread(who.direction).x, 1.0 - exp(-BODY_RATE * delta))
	var sunk := INF
	var moved := absf(body)
	for leg in legs:
		var poses: Array[Transform3D] = []
		for part: String in PARTS:
			poses.append(skeleton.get_bone_global_pose(leg[part]))
		var toe := poses[3].origin
		var high: float = (toe.y - leg["rest"]) * unit
		var under := frame * Vector3(toe.x * unit, 0, toe.z * unit)
		var at := under.normalized()
		var ground := planet.height_at(at)
		if ground < 0.0 and base > MOST: # merdivenin dışı
			ground = base
		ground = maxf(ground, 0.0)
		var tread := planet.tread(at)
		var airborne := smoothstep(0.0, LIFTED, high)
		leg["step"] = lerpf(leg["step"], lerpf(tread.x, tread.y, airborne), 1.0 - exp(-STEP_RATE * delta))
		var offset := clampf(ground - base + leg["step"], -MOST, MOST)
		# Taban yokuşa yatsın (basamağın üstü düzdür)
		var tilt := Quaternion.IDENTITY
		if tread.y == 0.0 and airborne < 1.0:
			var ahead := planet.height_at((under + frame.basis.z * TILT_REACH).normalized()) - ground
			var beside := planet.height_at((under + frame.basis.x * TILT_REACH).normalized()) - ground
			if absf(ahead) < TILT_REACH and absf(beside) < TILT_REACH:
				var normal := Vector3(-beside, TILT_REACH, -ahead).normalized()
				tilt = Quaternion.IDENTITY.slerp(Quaternion(Vector3.UP, normal), 1.0 - airborne)
		sunk = minf(sunk, maxf(-high, 0.0))
		# Yükselen zeminde havadaki ayak: hareket onu zaten yeterince kaldırıyorsa üstüne eklenmez (ayak kalçaya değiyor, diz dönüyordu)
		var height := high + offset if offset < 0.0 else maxf(offset + clampf(high, 0.0, LIFTED), high)
		var new_toe := toe + Vector3.UP * ((maxf(height, offset) - high) / unit)
		leg["poses"] = poses
		leg["tilt"] = tilt
		leg["ankle"] = new_toe + tilt * (poses[2].origin - toe)
		moved = maxf(moved, (leg["ankle"] as Vector3).distance_to(poses[2].origin) * unit)
	lift = lerpf(lift, sunk, 1.0 - exp(-DROP_RATE * delta))
	var raised := (body + lift) / unit
	var need := 0.0
	for leg in legs:
		var poses: Array[Transform3D] = leg["poses"]
		var hip := poses[0].origin
		var ankle: Vector3 = leg["ankle"]
		var length := hip.distance_to(poses[1].origin) + poses[1].origin.distance_to(poses[2].origin)
		var reach := maxf(length * STRETCH, hip.distance_to(poses[2].origin))
		var flat := Vector2(ankle.x - hip.x, ankle.z - hip.z).length()
		need = maxf(need, hip.y + raised - ankle.y - sqrt(maxf(reach * reach - flat * flat, 0.0)))
	drop = lerpf(drop, minf(need * unit, MOST), 1.0 - exp(-DROP_RATE * delta))
	if maxf(moved, absf(body + lift - drop)) < SMALL:
		return
	var shift := Vector3.UP * (raised - drop / unit)
	var middle := skeleton.get_bone_global_pose(hips)
	skeleton.set_bone_global_pose(hips, middle.translated(shift))
	for leg in legs:
		var poses: Array[Transform3D] = leg["poses"]
		var turns := RigAnimations.bend_leg(poses[0].translated(shift), poses[1].translated(shift), poses[2].translated(shift), leg["ankle"])
		turn_bone(skeleton, leg["UpLeg"], turns[0])
		turn_bone(skeleton, leg["Leg"], turns[1])
		turn_bone(skeleton, leg["Foot"], leg["tilt"] * poses[2].basis.get_rotation_quaternion())


## Kemiği iskelet uzayında verilen dönüşe getir; yeri ebeveyninden gelir
func turn_bone(skeleton: Skeleton3D, bone: int, turn: Quaternion) -> void:
	var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(bone, (parent.inverse() * turn).normalized())
