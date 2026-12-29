# X (Michael), Ruh Kıran'ın ikizi, daha insanken: açılış sahnesinde (planet_opening.gd) mühürleri çalan genç adam. Zirvedeki Işık
# Tiranı'yla AYNI model (planet_tyrant.gd FILE): zırhı koyu çelik, pelerini lacivert, yüzü çıplak, halesi yok. gild() mühürlerin
# altınını göğsünden bütün bedenine yayar; sonunda Işık Tiranı'nın ta kendisidir. (Vedada altın yine dökülür, altından bu yüz çıkar.)
# Yeri: frame (yapının çerçevesi) içinde (x, z) m; zemini planet'ten.

class_name PlanetX
extends Node3D

const SCALE := 2.104 * 1.05 # 2.1 m
const ANKLE := 0.19 # diz çökmüşken bileğinin yerden yüksekliği (m)
const GILDING := preload("res://planet/planet_x_gilding.gdshader")
const STEEL := Color(0.62, 0.66, 0.74)
const CLOTH := Color(0.1, 0.2, 0.24)
const HALO_LATE := 1.5 # hale, altın bu kadar daha yayılınca belirmeye başlar (m)
## Yüzü: insan hali; altın tamamken Işık Tiranı'nınki (planet_tyrant.gd dress)
const HUMAN_FACE := {"gilt": 0.0, "eyes": 0.0, "tears": 0.0, "cracks": 0.0}
const GOLD_FACE := {"gilt": 0.42, "eyes": 1.0, "tears": 0.0, "cracks": 0.0}
const AURA := 1.6
const FULL := 3.4 # altın bu kadar yayılınca (m) bütün beden, pelerinin ucu ve hale altındır
# [ad, dosya, dosyadaki ad, bacaklar sabit mi (pelerin bacaklara bağlı)]; "guc" ve "donus" Meshy'de X'in kendi iskeletinde üretildi, olduğu gibi oynar
const OWN := "res://assets/animations/x/hareketler.scn" # tools/strip_motion.gd ile; asılları public/models/Characters/X/hareketler
const CLIPS := [["bekle", "res://assets/character/idle.fbx", "mixamo_com", true], ["yuru", PlanetTyrant.FILE, "Walking", false],
	["uzan", "res://assets/animations/spell/spell4.fbx", "mixamo_com", true], ["cek", "res://assets/animations/spell/spell11.fbx", "mixamo_com", true],
	["guc", OWN, "guc-alma", false], ["donus", OWN, "donusum", false]]

var planet: Planet
var frame := Transform3D.IDENTITY # yapının çerçevesi: +y yukarı
var spot := Vector2.ZERO # frame'de (x, z)
var facing := Vector2(0, -1) # frame'de baktığı yön
var skeleton: Skeleton3D
var animation_player: AnimationPlayer
var head: BoneAttachment3D
var bow := PlanetPose.new() # başını eğmek için
var gilded: Array[ShaderMaterial] = [] # zırh, pelerin, hale
var face := ShaderMaterial.new()
var reach := -1.0
var heat := 0.0
var walk_stride := 1.0 # yürüme animasyonunun hızı (m/sn)
var walk_goal := Vector2.INF
var walk_speed := 0.0
var skin: MeshInstance3D
var cape: PlanetCape # pelerini: gerçek kumaş
var aura := OmniLight3D.new() # altına dönünce kendi ışığı: yüzü ve zırhı karanlıkta okunsun


func _ready() -> void:
	var model := (load(PlanetTyrant.FILE) as PackedScene).instantiate() as Node3D
	model.scale = Vector3.ONE * SCALE
	add_child(model)
	skeleton = model.find_child("Skeleton3D")
	animation_player = model.find_child("AnimationPlayer")
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin and mesh.mesh.get_surface_count() == PlanetTyrant.SURFACES.size():
			skin = mesh
	dress()
	var library := AnimationLibrary.new()
	for clip: Array in CLIPS:
		var animation := RigAnimations.take(clip[1], clip[2], animation_player, skeleton, clip[0] in ["bekle", "yuru"])
		if clip[1] != OWN: # mühürler çarpınca gerçekten geriye savrulur
			RigAnimations.remove_root_motion(animation)
		if String(clip[1]).get_extension() == "fbx":
			RigAnimations.match_rest(animation, clip[1], skeleton)
		if clip[1] == OWN: # dizleri ve elleri yere değsin
			var trial := AnimationLibrary.new()
			trial.add_animation("t", animation)
			animation_player.add_animation_library("deneme", trial)
			RigAnimations.keep_grounded(animation, animation_player, skeleton, "deneme/t", true)
			lower_shins(animation, "deneme/t")
			animation_player.remove_animation_library("deneme")
		if clip[3]:
			RigAnimations.freeze_legs(animation, skeleton)
		library.add_animation(clip[0], animation)
	animation_player.add_animation_library("x", library)
	walk_stride = RigAnimations.stride_speed(animation_player, skeleton, "x/yuru")
	play("bekle", 0.0)
	skeleton.add_child(bow)
	head = BoneAttachment3D.new()
	head.bone_name = "mixamorig_Head"
	skeleton.add_child(head)
	aura.light_color = Color(1.0, 0.8, 0.52)
	aura.omni_range = 4.5
	aura.position = Vector3(0.5, 2.0, 1.5)
	aura.light_energy = 0.0
	add_child(aura)
	cape = PlanetCape.new(skin, PlanetTyrant.SURFACES["cape"], gilded[1])
	add_child(cape) # en son: kemikler yerine geçince hesaplansın
	apply()
	hang_cape()


func dress() -> void:
	var gold := PlanetEnemy.GOLD_GLOW
	for part: String in ["armour", "cape", "halo"]:
		var own: BaseMaterial3D = skin.mesh.surface_get_material(PlanetTyrant.SURFACES[part])
		var material := ShaderMaterial.new()
		material.shader = GILDING
		material.set_shader_parameter("skin", own.albedo_texture)
		material.set_shader_parameter("bumps", own.normal_texture)
		material.set_shader_parameter("metal", own.metallic_texture)
		material.set_shader_parameter("noise", PlanetMaterials.noise_cube())
		material.set_shader_parameter("halo", part == "halo")
		if part == "cape":
			material.set_shader_parameter("tint", Vector3(own.albedo_color.r, own.albedo_color.g, own.albedo_color.b))
			material.set_shader_parameter("glow_tint", Vector3(0.9, 0.62, 0.28))
			material.set_shader_parameter("glow", 0.1)
			material.set_shader_parameter("plain", CLOTH)
			material.set_shader_parameter("plain_metal", 0.0)
			material.set_shader_parameter("plain_light", 1.2)
			material.set_shader_parameter("cloak", 1.0)
		else:
			material.set_shader_parameter("glow", gold)
			material.set_shader_parameter("plain", STEEL)
			material.set_shader_parameter("later", HALO_LATE if part == "halo" else 0.0)
		skin.set_surface_override_material(PlanetTyrant.SURFACES[part], material)
		gilded.append(material)
	var bare: BaseMaterial3D = skin.mesh.surface_get_material(PlanetTyrant.SURFACES["face"])
	face.shader = PlanetTyrant.FACE_SHADER
	face.set_shader_parameter("skin", bare.albedo_texture)
	face.set_shader_parameter("bumps", bare.normal_texture)
	face.set_shader_parameter("metal", bare.metallic_texture)
	face.set_shader_parameter("noise", PlanetMaterials.noise_cube())
	skin.set_surface_override_material(PlanetTyrant.SURFACES["face"], face)
	set_gold(-1.0)


## Altın göğsünden bu kadar yayıldı (m; eksi: hiç). Yüzüne boynu altınken tırmanır
func set_gold(far: float) -> void:
	reach = far
	for material in gilded:
		material.set_shader_parameter("reach", far)
	var up := smoothstep(0.7, 2.6, far)
	aura.light_energy = AURA * smoothstep(0.0, 2.2, far)
	for key: String in GOLD_FACE:
		face.set_shader_parameter(key, lerpf(HUMAN_FACE[key], GOLD_FACE[key], up))


## Yeni dökülen altının koru (0: soğudu)
func set_heat(value: float) -> void:
	heat = value
	for material in gilded:
		material.set_shader_parameter("heat", value)


func warm(value: float, seconds: float) -> void:
	create_tween().tween_method(set_heat, heat, value, seconds)


## Altın, şimdiki yerinden far'a kadar yayılır
func gild(far: float, seconds: float, trans := Tween.TRANS_SINE, easing := Tween.EASE_IN_OUT) -> void:
	create_tween().tween_method(set_gold, maxf(reach, 0.0), far, seconds).set_trans(trans).set_ease(easing)


func play(animation: String, blend := 0.35, speed := 1.0) -> void:
	animation_player.play("x/" + animation, blend)
	animation_player.speed_scale = speed


## Oynayan hareketin hızı yavaşça değişir (ağır çekim)
func pace(speed: float, seconds: float) -> void:
	create_tween().tween_property(animation_player, "speed_scale", speed, seconds)


func place(at: Vector2, toward: Vector2) -> void:
	spot = at
	facing = (toward - at).normalized()
	walk_goal = Vector2.INF
	apply()
	hang_cape.call_deferred() # ardından gelen play / seek de otursun


func walk(to: Vector2, speed: float) -> void:
	walk_goal = to
	walk_speed = speed
	play("yuru", 0.35, speed / walk_stride)


func _process(delta: float) -> void:
	if walk_goal != Vector2.INF:
		var left := walk_goal - spot
		var step := walk_speed * delta
		if left.length() <= step:
			spot = walk_goal
			walk_goal = Vector2.INF
			play("bekle", 0.45)
		else:
			facing = Vector2.from_angle(rotate_toward(facing.angle(), left.angle(), 2.5 * delta))
			spot += left.normalized() * step
	apply()
	cape.floor_y = (frame.affine_inverse() * global_position).y
	cape.rate = animation_player.speed_scale if animation_player.current_animation in ["x/guc", "x/donus"] else 1.0 # ağır çekimde kumaş da ağır


func apply() -> void:
	if planet == null or not is_inside_tree():
		return
	var up := (frame * Vector3(spot.x, 0, spot.y)).normalized()
	global_transform = Transform3D(PlanetMove.surface_basis(up, frame.basis * Vector3(facing.x, 0, facing.y)), up * (planet.radius + planet.height_at(up)))
	var chest := chest_place()
	var hips := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("mixamorig_Hips")).origin
	var kneeling := knelt((hips - global_position).dot(up))
	aura.position.y = lerpf(2.0, 0.45, kneeling) # yerdeyken yüzünü aşağıdan aydınlatsın
	for material in gilded:
		material.set_shader_parameter("chest", chest)
		material.set_shader_parameter("drape", kneeling)
		material.set_shader_parameter("hips", hips)
		material.set_shader_parameter("back", -global_basis.z)
		material.set_shader_parameter("ground", global_position.length())


## Pelerin yeni yerine asılsın (bir yerden bir yere atlayınca)
func hang_cape() -> void:
	if planet and is_inside_tree() and cape:
		cape.space = Transform3D(frame.basis, frame.origin)
		cape.floor_y = (frame.affine_inverse() * global_position).y
		cape.reset()


## Pelerini arkaya savuran rüzgâr (m/sn²), seconds sonra diner
func gust(force: float, seconds: float) -> void:
	cape.wind = Vector3(-facing.x, 0.35, -facing.y) * force
	create_tween().tween_property(cape, "wind", Vector3.ZERO, seconds).set_trans(Tween.TRANS_CUBIC)


## Göğsünün dünyadaki yeri (eğilince, diz çökünce de)
func chest_place() -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("mixamorig_Spine2")).origin + global_basis.y * 0.06


## Kalçasının yüksekliğine göre ne kadar diz çökmüş (0 ayakta, 1 yerde); ayakta kalçası 1.05 m'de
static func knelt(hips_height: float) -> float:
	return 1.0 - smoothstep(0.72, 0.98, hips_height)


## Hazır harekette diz çökünce baldırları havaya kalkıyordu: diz yerdeyken bileğini yere yaklaştırır (ayak parmakları yerde)
func lower_shins(animation: Animation, animation_name: String) -> void:
	var hips := skeleton.find_bone("mixamorig_Hips")
	animation_player.play(animation_name)
	for side: String in ["Left", "Right"]:
		var shin := skeleton.find_bone("mixamorig_" + side + "Leg")
		var foot := skeleton.find_bone("mixamorig_" + side + "Foot")
		var track := -1
		for i in animation.get_track_count():
			if animation.track_get_type(i) == Animation.TYPE_ROTATION_3D and String(animation.track_get_path(i)).ends_with(":mixamorig_" + side + "Leg"):
				track = i
		var turned: Array[Quaternion] = []
		for key in animation.track_get_key_count(track):
			animation_player.seek(animation.track_get_key_time(track, key), true)
			var pose := skeleton.get_bone_global_pose(shin)
			var ankle := skeleton.get_bone_global_pose(foot).origin
			var way := ankle - pose.origin
			var amount := knelt(skeleton.get_bone_global_pose(hips).origin.y * SCALE)
			var drop := clampf((ANKLE / SCALE - pose.origin.y) / way.length(), -1.0, 1.0)
			var turn := Quaternion.IDENTITY
			if way.normalized().y > drop and amount > 0.0: # bileği fazla yukarıda
				var flat := Vector3(way.x, 0, way.z)
				if flat.length() < way.length() * 0.3 or flat.z > 0.0: # baldırı dik: arkaya yatır
					flat = Vector3(flat.x, 0, -way.length() * 0.5)
				var down := (flat.normalized() * sqrt(1.0 - drop * drop) + Vector3.UP * drop).normalized()
				turn = Quaternion.IDENTITY.slerp(Quaternion(way.normalized(), down), amount)
			var above := skeleton.get_bone_global_pose(skeleton.get_bone_parent(shin)).basis.get_rotation_quaternion()
			turned.append((above.inverse() * turn * pose.basis.get_rotation_quaternion()).normalized())
		for key in turned.size():
			animation.track_set_key_value(track, key, turned[key])
	animation_player.stop()
