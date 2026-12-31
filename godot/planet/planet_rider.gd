# Ruh Kıran'ın ata binişi ve eyerdeki duruşu. SkeletonModifier3D: animasyondan sonra, çizimden önce kemiklere dokunan düğüm.
# Binerken bedenin duruşu hazır hareketten gelir (binis.scn; tools/build_mount.gd iki Meshy hareketinden birleştirir), kalçanın, ayakların ve ellerin yeri
# buradaki yollardan: sol ayak üzengiye, eller eyere, kendini çeker, sağ bacağı sağrının üstünden aşar, oturur. Eyerdeyken duruş bütünüyle kodla: kalça
# eyerde, bacaklar iki yanda, sol el dizginde, sağ elinde kılıç. Kol ve bacaklar IK ile bükülür (elin / ayağın yeri belli, dirsek ve dizin açısı hesaplanır).
# Yerler eyere göre, metre: x atın solu, y yukarı, z ileri; sağdan binince aynası. progress 0 (yerde) → 1 (eyerde): inmek aynı yolun tersidir;
# planet_ride.gd ilerletir.

class_name PlanetRider
extends SkeletonModifier3D

const HIP_UP := 0.18 # kalça kemiğinin eyerin çukurundan yüksekliği
const HIP_BACK := 0.0
const FOLLOW_TILT := 0.55 # gövde atın eğiminin bu kadarına uyar: gerisini binici dengeler
const LEAN := 0.3 # dörtnalda öne eğilme (radyan)
const DASH_LEAN := 0.92 # deparda: atın boynuna doğru
const DASH_HIPS := Vector3(0, 0.1, -0.02) # deparda eyerden kalkar, ağırlığı üzengide (m)
const DASH_HANDS := Vector3(0, -0.05, 0.2) # dizgini atın uzanan boynuna doğru verir (m)
const SIT := -0.06 # dururken: hafifçe geriye, dik
const STIRRUP := Vector3(0.35, -0.67, 0.2) # ayak bileği (sol; sağ için x eksi)
const KNEE := Vector3(0.9, 0.2, 1.0) # dizin baktığı yön
const HEEL := -0.18 # ayak ucu yukarı (radyan)
const REINS := Vector3(0.1, 0.36, 0.3) # dizgini tutan sol el
const SWORD_HAND := Vector3(-0.33, 0.24, 0.26) # kılıcı tutan sağ el: uyluğunun üstünde
const FREE_HAND := Vector3(-0.09, 0.35, 0.27) # kılıç kınındayken sağ el de dizginde
const BLADE := Vector3(-0.1, 1.0, -0.16) # namlu omzunun yanından yukarı bakar
const ELBOW := {"Left": Vector3(0.5, -0.5, -0.7), "Right": Vector3(-0.6, -0.2, -0.9)}
# --- Binme: [sn, yer]; saat 0 → CLOCK (tools/build_mount.gd LENGTH ile aynı). NEAR: üzengiye basan ayak, FAR: sağrının üstünden aşan ayak
const CLOCK := 2.3
const STAND := 1.0 # yerde dururken kalça eyerin bu kadar yanında (planet_ride.gd BESIDE), bu kadar gerisinde
const STAND_BACK := 0.1
const ANKLE := 0.13 # yere basan ayağın bilek kemiği yerden bu kadar yüksek
const RAISE := [0.5, 0.45] # hazır hareket bedeni eyere fazla kapatıyordu: sırtı ve başı bu kadar geri kalkar (radyan)
const TUG := 0.035 # kendini çekerken atın gövdesi ona doğru bu kadar yatar (radyan)
const TURN_IN := 0.42 # ata dönmesi (sn)
const SETTLE := 0.5 # yerdeki duruşundan binme hareketine geçiş (sn). AnimationPlayer'ın kendi geçişi 0,1 sn'de bitiyor, eller savruluyordu
const HIPS := [[0.8, Vector3(0.84, -0.04, -0.06)], [0.98, Vector3(0.78, -0.13, -0.05)]] # y: ayaktaki yüksekliğine göre; sıçramadan önce çöker
const HIPS_UP := [[1.24, Vector3(0.58, -0.12, -0.05)], [1.42, Vector3(0.43, 0.27, -0.04)], [1.64, Vector3(0.31, 0.36, -0.02)], [1.86, Vector3(0.11, 0.33, 0.0)], [2.08, Vector3(0.0, 0.2, 0.0)]]
const NEAR_GROUND := [[0.2, Vector3(1.02, 0.0, 0.03)]]
const NEAR := [[0.42, Vector3(0.94, -1.2, 0.08)], [0.6, Vector3(0.7, -0.72, 0.17)], [0.75, Vector3(0.42, -0.6, 0.2)]]
const FAR_GROUND := [[0.2, Vector3(1.0, 0.0, -0.2)], [1.04, Vector3(1.0, 0.0, -0.2)]]
const FAR := [[1.22, Vector3(0.93, -1.1, -0.36)], [1.42, Vector3(0.64, -0.42, -0.52)], [1.6, Vector3(0.38, 0.12, -0.78)], [1.76, Vector3(0.05, 0.44, -0.82)], [1.92, Vector3(-0.32, 0.26, -0.58)], [2.06, Vector3(-0.46, -0.22, -0.08)]]
const FRONT_HAND := [[0.0, Vector3(0.14, 0.24, 0.32)], [1.95, Vector3(0.1, 0.26, 0.32)]] # eyerin önüne tutunur
const BACK_HAND := [[0.0, Vector3(0.19, 0.17, -0.3)], [1.34, Vector3(0.17, 0.18, -0.3)], [1.62, Vector3(0.0, 0.36, 0.2)], [1.95, Vector3(-0.08, 0.34, 0.27)]] # arkasına; bacak aşarken öne geçer
const GRIP := [[0.15, 0.6], [0.3, 0.72]] # ön ve arka elin uzanması (sn)
# Eteğin dört parçası (kemik zincirleri) nereye serilir: her kemiğin yönü. Ön parça sol uyluğun üstünden aşar, arka parça sağrıya yatar,
# yan parçalar bacağın dışından sarkar
const SKIRT := [
	[["Bone_013", "Bone_012", "Bone_011", "Bone_010"], [Vector3(0.75, 0.0, 0.7), Vector3(0.85, -0.4, 0.3), Vector3(0.25, -1.0, 0.0)]],
	[["Bone_018", "Bone_017", "Bone_016", "Bone_015", "Bone_014"], [Vector3(0, 0.1, -1.0), Vector3(0, -0.3, -1.0), Vector3(0, -0.45, -1.0), Vector3(0, -0.6, -1.0)]],
	[["Bone_028", "Bone_027", "Bone_026", "Bone_025", "Bone_024"], [Vector3(1.0, -0.35, -0.3), Vector3(0.75, -0.9, -0.3), Vector3(0.1, -1.0, -0.25), Vector3(0.0, -1.0, -0.3)]],
	[["Bone_023", "Bone_022", "Bone_021", "Bone_020", "Bone_019"], [Vector3(-1.0, -0.35, -0.3), Vector3(-0.75, -0.9, -0.3), Vector3(-0.1, -1.0, -0.25), Vector3(0.0, -1.0, -0.3)]],
]
const FLUTTER := 0.32 # dörtnalda eteğin dalgalanması (radyan)

var horse: PlanetHorse
var progress := 0.0
var side := 1.0 # hangi yanından biniyor: 1 solu, -1 sağı
var turn_from := 0.0 # yerdeyken baktığı yön, atın önüne göre (radyan): binmeye oradan başlar, inince oraya bakar
var standing: Array[Quaternion] = [] # binmeye başladığı andaki duruş (kemiklerin dönüşü)
var lean := 0.0
var wind := 0.0 # eteğin dalgası: hızla hızlanır
var blade := Vector3.ZERO # namlunun yönü, sağ el kemiğinin uzayında (bir kez ölçülür)


func _init() -> void:
	name = "Binici"


func _process(delta: float) -> void:
	active = horse != null
	if horse:
		wind += delta * (2.0 + horse.speed * 1.3)
		var time := progress * CLOCK
		horse.pull = -side * TUG * smoothstep(0.85, 1.25, time) * (1.0 - smoothstep(1.5, 2.1, time))
		lean = lerpf(lean, lerpf(lerpf(SIT, LEAN, smoothstep(3.0, PlanetHorse.FULL_SPEED, horse.speed)), DASH_LEAN, horse.dash), 1.0 - exp(-4.0 * delta))


## Şu anki duruşu saklar: binme hareketi buradan başlar
func remember() -> void:
	var skeleton := get_skeleton()
	standing.clear()
	for bone in skeleton.get_bone_count():
		standing.append(skeleton.get_bone_pose_rotation(bone))


## Eyerin dünyadaki yeri ve biniciye göre eğimi
func seat() -> Transform3D:
	var saddle := horse.saddle()
	var upright := PlanetMove.surface_basis(horse.direction, horse.facing)
	return Transform3D(Basis(upright.get_rotation_quaternion().slerp(saddle.basis.get_rotation_quaternion(), FOLLOW_TILT)), saddle.origin)


func _process_modification() -> void:
	var skeleton := get_skeleton()
	if skeleton == null or horse == null:
		return
	var time := progress * CLOCK
	var armed: bool = horse.rider == null or horse.rider.sheath.in_hand()
	if time < SETTLE:
		for bone in standing.size():
			skeleton.set_bone_pose_rotation(bone, standing[bone].slerp(skeleton.get_bone_pose_rotation(bone), smoothstep(0.0, SETTLE, time)))
	else:
		standing.clear() # inerken kullanılmaz
	var body := skeleton.global_transform
	var to_bones := body.affine_inverse()
	var seated := seat()
	var into := to_bones * seated # eyerin uzayından iskeletinkine
	var out := into.affine_inverse()
	var sit := smoothstep(1.8, 2.26, time) # hareketten eyerdeki duruşa geçiş
	var upright := smoothstep(0.9, 1.6, time) # yerin dikinden atın eğimine
	# Kalça: durduğu yerden, eyerin yanına, üstüne
	var hips := pose(skeleton, "Hips")
	var floor := (out * (to_bones * floor_near(seated))).y
	var stand := Vector3(STAND * side, (out * hips.origin).y, -STAND_BACK)
	var way := [[0.0, stand]]
	for key: Array in HIPS:
		way.append([key[0], key[1] * Vector3(side, 1, 1) + Vector3(0, stand.y, 0)])
	add_keys(way, HIPS_UP)
	way.append([CLOCK, Vector3(0, HIP_UP, HIP_BACK) + DASH_HIPS * horse.dash])
	var at := (out * hips.origin).lerp(along(way, time), smoothstep(0.0, 0.45, time))
	var turn := Quaternion.IDENTITY.slerp((body.basis.orthonormalized().inverse() * seated.basis).get_rotation_quaternion(), upright)
	var ahead := Basis(turn) * Vector3.RIGHT
	hips.basis = Basis(turn) * Basis(Vector3.UP, turn_from * (1.0 - smoothstep(0.0, TURN_IN, time))) * Basis(Vector3.RIGHT, lean * 0.4 * sit) * hips.basis
	hips.origin = into * at
	skeleton.set_bone_global_pose(skeleton.find_bone("mixamorig_Hips"), hips)
	var raise := smoothstep(0.3, 0.8, time) * (1.0 - smoothstep(1.75, 2.15, time))
	var across := (hips.basis.orthonormalized() * skeleton.get_bone_global_rest(skeleton.find_bone("mixamorig_Hips")).basis.orthonormalized().inverse() * Vector3.RIGHT).normalized()
	for bone: String in ["Spine", "Spine1", "Spine2"]:
		var spine := pose(skeleton, bone)
		spine.basis = Basis(across, -RAISE[0] / 3.0 * raise) * Basis(ahead, lean * 0.25 * sit) * spine.basis
		skeleton.set_bone_global_pose(skeleton.find_bone("mixamorig_" + bone), spine)
	var head := pose(skeleton, "Head") # öne eğilince de ileri baksın
	head.basis = Basis(across, -RAISE[1] * raise) * Basis(ahead, -lean * 0.7 * sit) * head.basis
	skeleton.set_bone_global_pose(skeleton.find_bone("mixamorig_Head"), head)
	for name: String in ["Left", "Right"]:
		var x := 1.0 if name == "Left" else -1.0
		var near := x == side
		var mirror := Vector3(x, 1, 1)
		var foot := pose(skeleton, name + "Foot")
		way = []
		for key: Array in (NEAR_GROUND if near else FAR_GROUND):
			way.append([key[0], key[1] * Vector3(side, 0, 1) + Vector3(0, floor + ANKLE, 0)])
		add_keys(way, NEAR if near else FAR)
		way.append([0.86 if near else 2.2, STIRRUP * mirror])
		var ankle := (out * foot.origin).lerp(along(way, time), smoothstep(0.0, 0.2, time))
		limb(skeleton, [name + "UpLeg", name + "Leg", name + "Foot"], into * ankle, into.basis * (KNEE * mirror), Vector3.BACK, sit)
		var sole := pose(skeleton, name + "Foot")
		sole.basis = Basis(ahead, HEEL * sit) * foot.basis
		skeleton.set_bone_global_pose(skeleton.find_bone("mixamorig_%sFoot" % name), sole)
		way = []
		add_keys(way, FRONT_HAND if near else BACK_HAND)
		way.append([2.24, (REINS if x > 0 else SWORD_HAND if armed else FREE_HAND) + DASH_HANDS * horse.dash])
		var grip: Array = GRIP[0 if near else 1]
		var hand := pose(skeleton, name + "Hand").origin
		limb(skeleton, [name + "Arm", name + "ForeArm", name + "Hand"], hand.lerp(into * along(way, time), smoothstep(grip[0], grip[1], time)), into.basis * (ELBOW[name] as Vector3), Vector3.FORWARD, sit)
	if armed:
		hold_sword(skeleton, into.basis, smoothstep(0.15, 0.6, time))
	drape(skeleton, into.basis, smoothstep(1.45, 2.2, time))


## Binilen yandaki zeminin noktası (dünyada)
func floor_near(seated: Transform3D) -> Vector3:
	var at := (seated.origin + seated.basis.x * STAND * side).normalized()
	return at * (horse.planet.radius + horse.ground(at))


## Yolun time anındaki noktası; keys: [[sn, yer], ...], aralarında yumuşak eğri
func along(keys: Array, time: float) -> Vector3:
	if time <= keys[0][0]:
		return keys[0][1]
	for i in range(1, keys.size()):
		if time > keys[i][0]:
			continue
		var a: Array = keys[i - 1]
		var b: Array = keys[i]
		var before: Array = keys[maxi(i - 2, 0)]
		var after: Array = keys[mini(i + 1, keys.size() - 1)]
		var span: float = b[0] - a[0]
		var leave: Vector3 = (b[1] - before[1]) / maxf(b[0] - before[0], 0.001) if i >= 2 else Vector3.ZERO
		var reach: Vector3 = (after[1] - a[1]) / maxf(after[0] - a[0], 0.001) if i < keys.size() - 1 else Vector3.ZERO
		var u: float = (time - a[0]) / span
		return a[1] * (2 * u * u * u - 3 * u * u + 1) + leave * span * (u * u * u - 2 * u * u + u) + b[1] * (3 * u * u - 2 * u * u * u) + reach * span * (u * u * u - u * u)
	return keys[-1][1]


func add_keys(to: Array, keys: Array) -> void:
	for key: Array in keys:
		to.append([key[0], key[1] * Vector3(side, 1, 1)])


## Sağ bileği çevir: namlu yukarı baksın
func hold_sword(skeleton: Skeleton3D, into: Basis, how_far: float) -> void:
	if blade == Vector3.ZERO:
		var sword: Node3D = horse.rider.sword if horse.rider else null
		if not is_instance_valid(sword):
			return
		blade = Weapon.blade_way(sword)
	var hand := pose(skeleton, "RightHand")
	var now := (hand.basis.orthonormalized() * blade).normalized()
	hand.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(now, (into * BLADE).normalized()), how_far)) * hand.basis
	skeleton.set_bone_global_pose(skeleton.find_bone("mixamorig_RightHand"), hand)


## Etek: her kemik, çocuğu istenen yöne bakacak biçimde döner; koşarken dalgalanır (uca doğru gecikerek)
func drape(skeleton: Skeleton3D, into: Basis, how_far: float) -> void:
	var gust := FLUTTER * smoothstep(1.0, PlanetHorse.FULL_SPEED, horse.speed)
	for chain: Array in SKIRT:
		var bones: Array = chain[0]
		for i in bones.size() - 1:
			var bone := skeleton.find_bone(bones[i])
			if bone == -1:
				break
			var now := skeleton.get_bone_global_pose(bone)
			var hangs := (skeleton.get_bone_global_pose(skeleton.find_bone(bones[i + 1])).origin - now.origin).normalized()
			var wanted := (into * (chain[1][i] as Vector3)).normalized()
			wanted = wanted.rotated(into.x.normalized(), gust * (0.35 + 0.35 * i) * (0.4 + sin(wind - i * 0.9)))
			now.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(hangs, wanted), how_far)) * now.basis
			skeleton.set_bone_global_pose(bone, now)


static func pose(skeleton: Skeleton3D, bone: String) -> Transform3D:
	return skeleton.get_bone_global_pose(skeleton.find_bone("mixamorig_" + bone))


## Üç kemikli uzvu (uyluk, baldır, ayak) ucu target'a varacak biçimde bük. Eklem, o anki duruşta baktığı yönden (posed 0) pole yönüne (posed 1) çıkar.
## was: dinlenme halinde eklemin baktığı yön (diz öne, dirsek arkaya). Hepsi iskeletin uzayında
static func limb(skeleton: Skeleton3D, bones: Array, target: Vector3, pole: Vector3, was: Vector3, posed: float) -> void:
	var upper := pose(skeleton, bones[0])
	var lower := pose(skeleton, bones[1])
	var end := pose(skeleton, bones[2])
	var faces := func(now: Transform3D, bone: String) -> Vector3:
		return now.basis.orthonormalized() * (skeleton.get_bone_global_rest(skeleton.find_bone("mixamorig_" + bone)).basis.orthonormalized().inverse() * was)
	var upper_was: Vector3 = faces.call(upper, bones[0])
	var lower_was: Vector3 = faces.call(lower, bones[1])
	var a := upper.origin.distance_to(lower.origin)
	var b := lower.origin.distance_to(end.origin)
	var way := (target - upper.origin).normalized()
	var reach := clampf(upper.origin.distance_to(target), absf(a - b) * 1.01, (a + b) * 0.998)
	var natural := Quaternion((end.origin - upper.origin).normalized(), way) * upper_was
	var aim := natural.lerp(pole.normalized(), posed)
	var out := (aim - way * aim.dot(way)).normalized()
	var middle := (a * a + reach * reach - b * b) / (2.0 * reach)
	var joint := upper.origin + way * middle + out * sqrt(maxf(a * a - middle * middle, 0.0))
	var tip := upper.origin + way * reach
	var hinge := way.cross(out)
	upper.basis = Basis(turned(lower.origin - upper.origin, upper_was, joint - upper.origin, hinge)) * upper.basis
	lower.basis = Basis(turned(end.origin - lower.origin, lower_was, tip - joint, hinge)) * lower.basis
	lower.origin = joint
	skeleton.set_bone_global_pose(skeleton.find_bone("mixamorig_" + bones[0]), upper)
	skeleton.set_bone_global_pose(skeleton.find_bone("mixamorig_" + bones[1]), lower)


## old yönündeki (eklemi was'a bakan) kemiği new yönüne, menteşesi hinge olacak biçimde çeviren dönüş
static func turned(old: Vector3, was: Vector3, new: Vector3, hinge: Vector3) -> Quaternion:
	var make := func(along: Vector3, across: Vector3) -> Quaternion:
		return Basis(across, along, across.cross(along)).get_rotation_quaternion()
	var old_way := old.normalized()
	return make.call(new.normalized(), hinge) * (make.call(old_way, old_way.cross(was).normalized()) as Quaternion).inverse()
