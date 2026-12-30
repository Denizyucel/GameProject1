# Ruh Kıran'ın kını ve kılıcı kınına koyup çekmesi (player.sheath). Kın sol kalçasında; model dosyası yok, kodla çizilir (scabbard).
# Kurallar (update): yola çıkınca kılıç elindeyse önce yürüyerek kınına koyar, kılıç yerine girince koşar (planet_gait.gd speed). DANGER m içinde canlı
# düşman varsa ya da az önce vurulduysa kendiliğinden çeker ve kılıç elinde koşar; son tehlikeden CALM sn sonra yola çıkarsa yine kınına koyar.
# Kılıç kınındayken vuruş gelirse beklemez: snap(true).
# SkeletonModifier3D: hazır hareketin (Mixamo "sheath sword 1" ve "draw sword 1"; assets/animations/sword/kin.scn) yalnızca belden yukarısı, bacaklar
# yürürken üstüne biner. Kılıç kına kayarak girsin diye son anda el kının çizgisine çekilir (IK: elin yeri belli, dirsek hesaplanır).
# İki kılıç var: eldeki (player.sword) ve kındaki; kabza yerine varınca biri gizlenir, öteki görünür. Sahneler player.sword.visible ile elindekini
# gizleyebilir; önce snap(true) çağırsınlar, kındaki görünmesin.

class_name PlanetSheath
extends SkeletonModifier3D

const DANGER := 9.0 # m
const CALM := 3.0 # sn
const LOOK := 0.2 # düşmanlara bu aralıkla bakılır (sn)
const FILE := "res://assets/animations/sword/kin.scn"
const PUT := "sheath sword 1"
const PULL := "draw sword 1"
# Zamanlar hareketin kendi saniyesiyle
const PUT_FROM := 0.3
const SEATED := 0.95 # kabza yerinde
const PUT_SPEED := 1.2
const REACH_FROM := 0.08 # çekerken: el kabzaya uzanır, SEATED'dan geriye PULL_TO'ya çeker
const GRIPPED := 0.47
const REACH_SPEED := 1.9
const PULL_TO := 0.5
const PULL_SPEED := 2.2
const EASE_IN := 0.13 # sn
const EASE_OUT := 0.25
const CUT_OUT := 0.1 # hareketin ortasında vuruş geldi: kol vuruşa bu sürede geçer
const ALIGN := [0.55, 0.8] # bu arada el kının çizgisine gelir
const SLIDE := [0.68, 0.94] # bu arada kılıç kına kayar
const SLIDE_LONG := 0.5 # m
# Kabzanın yeri ve namlunun yönü, model dinlenirken (x: solu, y: yukarı, z: önü; m)
const HILT := Vector3(0.235, 1.11, 0.13)
const BLADE := Vector3(0.14, -0.6, -0.78)
# At üstünde kın geriye ve dışa yatar, sağrının yanından sarkar
const RIDE_HILT := Vector3(0.25, 1.13, 0.14)
const RIDE_BLADE := Vector3(0.42, -0.42, -0.8)
# Kını kemere bağlayan iki deri şerit: [kının neresinden (kabzadan m), kemerin neresine (HILT gibi)]
const STRAPS := [[0.32, Vector3(0.175, 1.12, 0.02)], [0.535, Vector3(0.1, 1.11, -0.115)]]
const PARTS := {"Spine": 0.8, "Spine1": 0.8, "Spine2": 0.8, "Neck": 0.5, "Head": 0.4,
	"RightShoulder": 1.0, "RightArm": 1.0, "RightForeArm": 1.0, "RightHand": 1.0, "LeftShoulder": 0.85, "LeftArm": 0.85, "LeftForeArm": 0.85, "LeftHand": 0.85}
const LEATHER := Color(0.06, 0.048, 0.055)
const SILVER := Color(0.5, 0.51, 0.56)

var player: PlanetPlayer
var drawn := true # kılıç elinde (hareketin ortasında: kabza yerine varınca değişir)
var on_guard := false # sahne istedi: kılıç elinde kalsın
var guard := 0.0
var look_left := 0.0
var time := -1.0 # süren hareketin başından beri (sn); -1: hareket yok
var pulling := false
var over := 0.0 # hareket bitti, eller yürüyüşe dönüyor (sn)
var fade := EASE_OUT
var motions := {} # ad → {"clip", "bones": [{bone, track, weight}]}
var belt_sword: Node3D
var place: Node3D # kın ve kındaki kılıç
var straps: Array[MeshInstance3D] = []
var slot := Transform3D() # kabzanın yeri, kalça kemiğinin uzayında
var ride_slot := Transform3D()
var grip := Transform3D() # eldeki kabzanın yeri, el kemiğinin uzayında
var shown := {} # ellerin bıraktığı son duruş: kemik → dönüş


func _init(of: PlanetPlayer) -> void:
	name = "Kin"
	player = of
	active = false


## Kını tak, hareketleri hazırla (kılıç ele takıldıktan sonra)
func prepare() -> void:
	var skeleton := player.skeleton
	var unit := skeleton.global_basis.get_scale().x
	var hips := skeleton.find_bone(RigAnimations.HIPS_BONE)
	slot = hang(HILT / unit, BLADE)
	ride_slot = hang(RIDE_HILT / unit, RIDE_BLADE)
	var holder := BoneAttachment3D.new()
	holder.name = "KinYeri"
	holder.bone_name = RigAnimations.HIPS_BONE
	skeleton.add_child(holder)
	place = Node3D.new()
	place.transform = slot
	place.scale = Vector3.ONE / unit # kın metre olarak çizilir
	holder.add_child(place)
	place.add_child(scabbard())
	for strap: Array in STRAPS:
		var leather := strip()
		holder.add_child(leather)
		straps.append(leather)
	tie()
	if not is_instance_valid(player.sword):
		return
	grip = (player.sword.get_parent() as Node3D).transform
	grip = Transform3D(grip.basis.orthonormalized(), grip.origin)
	belt_sword = Weapon.prepare_sword((load(PlanetPlayer.SWORD_FILE) as PackedScene).instantiate(), 1.1, 0.89)
	belt_sword.visible = false
	place.add_child(belt_sword)
	if not ResourceLoader.exists(FILE): # Git dışında: kılıç hareketsiz yer değiştirir
		return
	for title: String in [PUT, PULL]:
		var clip := RigAnimations.take(FILE, title, player.animation_player, skeleton, false, true)
		var bones: Array[Dictionary] = []
		for track in clip.get_track_count():
			if clip.track_get_type(track) != Animation.TYPE_ROTATION_3D:
				continue
			var bone_name := String(clip.track_get_path(track)).get_slice(":", 1)
			var part := bone_name.trim_prefix("mixamorig_")
			if PARTS.has(part):
				bones.append({"bone": skeleton.find_bone(bone_name), "track": track, "weight": PARTS[part]})
		motions[title] = {"clip": clip, "bones": bones}


## Kabzanın yeri ve namlunun yönü (model dinlenirken) → kalça kemiğinin uzayı; keskin kenarı yukarı bakar
func hang(hilt: Vector3, blade: Vector3) -> Transform3D:
	var along := blade.normalized()
	var edge := (Vector3.UP - along * along.y).normalized()
	return player.skeleton.get_bone_global_rest(player.skeleton.find_bone(RigAnimations.HIPS_BONE)).orthonormalized().affine_inverse() \
		* Transform3D(Basis(along.cross(edge), along, edge), hilt)


func _process(_delta: float) -> void:
	if place and player.ride.rider.horse:
		var way := slot.interpolate_with(ride_slot, smoothstep(0.55, 0.9, player.ride.rider.progress))
		place.transform = Transform3D(way.basis.scaled(place.scale), way.origin)
		tie()
	elif place and place.position != slot.origin:
		place.transform = Transform3D(slot.basis.scaled(place.scale), slot.origin)
		tie()


## Şeritleri kınla kemerin arasına ger
func tie() -> void:
	var unit := player.skeleton.global_basis.get_scale().x
	for i in straps.size():
		var from := place.transform * Vector3(0, STRAPS[i][0], 0)
		var to := hang(STRAPS[i][1] / unit, BLADE).origin
		var along := (to - from).normalized()
		var flat := (place.basis.x.normalized() - along * along.dot(place.basis.x.normalized())).normalized()
		straps[i].transform = Transform3D(Basis(flat / unit, to - from, flat.cross(along) / unit), (from + to) / 2.0)


func in_hand() -> bool:
	return drawn


## Kılıcı kınına koyuyor, kabza daha yerine varmadı: bu sırada koşmaz
func sheathing() -> bool:
	return time >= 0.0 and not pulling and drawn


## Kılıç hemen elinde (true) ya da kınında (false) olsun
func snap(to_hand: bool) -> void:
	if time >= 0.0:
		fade = CUT_OUT
		over = 0.0
	time = -1.0
	if drawn != to_hand:
		swap(to_hand)


func swap(to_hand: bool) -> void:
	drawn = to_hand
	if is_instance_valid(player.sword):
		player.sword.visible = to_hand
	if is_instance_valid(belt_sword):
		belt_sword.visible = not to_hand


## Yürümeyi beklemeden kınına koysun (tehlike yoksa)
func put_away() -> void:
	if drawn and time < 0.0 and guard <= 0.0:
		begin(false)


func begin(pull: bool) -> void:
	if motions.is_empty():
		swap(pull)
		return
	pulling = pull
	time = 0.0
	over = 0.0
	active = true


## Tehlike: yakında canlı düşman var, birini kovalıyor ya da az önce vuruldu
func danger() -> bool:
	if on_guard or Time.get_ticks_msec() / 1000.0 - player.last_hurt_at < CALM:
		return true
	for enemy in player.get_tree().get_nodes_in_group("dusman"):
		if enemy.alive and enemy.visible and player.ground_distance(enemy.global_position) < DANGER:
			return true
	return false


## Her fizik karesinde. moving: yürüyor
func update(delta: float, moving: bool) -> void:
	look_left -= delta
	guard -= delta
	if look_left <= 0.0:
		look_left = LOOK
		if danger():
			guard = CALM
	if time >= 0.0:
		if player.is_busy(): # vuruş / büyü / takla araya girdi: hareketi bitmiş say
			snap(pulling)
		return
	if player.bowed or player.is_busy() or player.ride.mounted():
		return
	if guard > 0.0 and not drawn:
		begin(true)
	elif guard <= 0.0 and drawn and moving:
		begin(false)


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	if time < 0.0: # eller yürüyüşe dönüyor
		over += delta
		var kept := 1.0 - smoothstep(0.0, fade, over)
		for bone: int in shown:
			skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(shown[bone], kept))
		if over >= fade:
			shown.clear()
			active = false
		return
	time += delta
	var title := PUT
	var at := PUT_FROM + time * PUT_SPEED
	var finished := false
	if pulling:
		at = REACH_FROM + time * REACH_SPEED
		title = PULL
		if at >= GRIPPED: # kabzayı kavradı: koyma hareketi tersine oynar
			if not drawn:
				swap(true)
			title = PUT
			at = SEATED - (at - GRIPPED) / REACH_SPEED * PULL_SPEED
			finished = at <= PULL_TO
	elif at >= SEATED:
		at = SEATED
		swap(false)
		finished = true
	var motion: Dictionary = motions[title]
	var clip: Animation = motion["clip"]
	var enter := smoothstep(0.0, EASE_IN, time)
	for part: Dictionary in motion["bones"]:
		var goal := clip.rotation_track_interpolate(part["track"], at)
		skeleton.set_bone_pose_rotation(part["bone"], skeleton.get_bone_pose_rotation(part["bone"]).slerp(goal, float(part["weight"]) * enter))
	if title == PUT:
		guide(skeleton, smoothstep(ALIGN[0], ALIGN[1], at), SLIDE_LONG * (1.0 - smoothstep(SLIDE[0], SLIDE[1], at)))
	else:
		guide(skeleton, smoothstep(0.24, 0.44, at), 0.0)
	for part: Dictionary in motion["bones"]:
		shown[part["bone"]] = skeleton.get_bone_pose_rotation(part["bone"])
	if finished:
		time = -1.0
		over = 0.0
		fade = EASE_OUT


## Sağ eli kının çizgisine çek: kabza, kındaki yerinden geriye doğru out metre dışarıda
func guide(skeleton: Skeleton3D, how_far: float, out: float) -> void:
	if how_far <= 0.0:
		return
	var hips := skeleton.get_bone_global_pose(skeleton.find_bone(RigAnimations.HIPS_BONE)).orthonormalized()
	var hilt := hips * slot * Transform3D(Basis(), Vector3.DOWN * out / skeleton.global_basis.get_scale().x)
	var goal := hilt * grip.affine_inverse()
	var bone := skeleton.find_bone("mixamorig_RightHand")
	var hand := skeleton.get_bone_global_pose(bone).orthonormalized()
	var turn := hand.basis.get_rotation_quaternion().slerp(goal.basis.get_rotation_quaternion(), how_far)
	PlanetRider.limb(skeleton, ["RightArm", "RightForeArm", "RightHand"], hand.origin.lerp(goal.origin, how_far), Vector3.DOWN, Vector3.FORWARD, 0.0)
	var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(bone, (parent.inverse() * turn).normalized())


## Kın: kılıcın kabzasına göre (y: namlu boyunca, z: keskin kenar, x: yassı yüzü; m). Koyu deri, gümüş ağızlık, iki bilezik ve uçluk
static func scabbard() -> Node3D:
	var node := Node3D.new()
	node.name = "Kin"
	var leather := StandardMaterial3D.new()
	leather.albedo_color = LEATHER
	leather.roughness = 0.62
	var silver := StandardMaterial3D.new()
	silver.albedo_color = SILVER
	silver.metallic = 0.8
	silver.roughness = 0.42
	var body := [] # [y, yarı en (z), yarı kalınlık (x)]
	for i in 25: # deri şeritle sarılı: hafif boğumlar
		var t := i / 24.0
		var ridge := 0.0022 if i % 2 == 0 else 0.0
		body.append([lerpf(0.3, 0.98, t), lerpf(0.05, 0.034, t) + ridge, lerpf(0.0235, 0.016, t) + ridge])
	add_part(node, body, leather)
	add_part(node, [[0.274, 0.044, 0.018], [0.272, 0.06, 0.03], [0.285, 0.062, 0.032], [0.292, 0.054, 0.027], [0.345, 0.053, 0.0265], [0.352, 0.059, 0.031], [0.362, 0.059, 0.031], [0.368, 0.05, 0.024]], silver)
	for y: float in [0.52, 0.7]:
		add_part(node, [[y, 0.045, 0.02], [y + 0.004, 0.052, 0.027], [y + 0.018, 0.054, 0.029], [y + 0.032, 0.0515, 0.0265], [y + 0.036, 0.044, 0.02]], silver)
	add_part(node, [[0.87, 0.034, 0.016], [0.876, 0.044, 0.024], [0.888, 0.044, 0.024], [0.896, 0.039, 0.02], [0.985, 0.033, 0.0165], [1.015, 0.022, 0.012],
		[1.022, 0.028, 0.017], [1.034, 0.024, 0.015], [1.075, 0.003, 0.003]], silver)
	return node


## Kesitleri (yassı elips) uç uca birleştirip bir yüzey yap
static func add_part(node: Node3D, rings: Array, material: Material) -> void:
	const SIDES := 14
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: Array in rings:
		for side in SIDES:
			var angle := TAU * side / SIDES
			tool.set_smooth_group(0)
			tool.add_vertex(Vector3(cos(angle) * ring[2], ring[0], sin(angle) * ring[1]))
	for ring in rings.size() - 1:
		for side in SIDES:
			var a := ring * SIDES + side
			var b := ring * SIDES + (side + 1) % SIDES
			for index: int in [a, b, a + SIDES, b, b + SIDES, a + SIDES]:
				tool.add_index(index)
	tool.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.mesh = tool.commit()
	mesh.material_override = material
	node.add_child(mesh)


## 1 m boyunda deri şerit; boyunu ve yerini tie verir
static func strip() -> MeshInstance3D:
	var strap := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.006, 1.0, 0.024)
	var leather := StandardMaterial3D.new()
	leather.albedo_color = LEATHER * 1.3
	leather.roughness = 0.7
	box.material = leather
	strap.mesh = box
	return strap
