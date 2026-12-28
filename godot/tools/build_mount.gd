# Ata binme hareketini kurar: Meshy'nin iki hareketi (binme.fbx, inme.fbx; yazıyla tarif edilip üretildi) tek başına kullanılamıyordu: binişte üzengiye
# yanlış ayağını kaldırıyor, inişte havada kalıyordu. Buradan yalnızca iyi yerleri alınır ve tek harekette birleştirilir:
#   uzanıp ayağını kaldırması: binme.fbx'in başı, aynada (sol ayak olsun diye), ata dönük
#   üzengide durup bacağını sağrının üstünden aşırması ve oturması: inme.fbx'in başı, tersten
# Hareket yalnızca bedenin duruşunu verir; kalçanın, ellerin ve ayakların yeri ata göre planet_rider.gd'dedir. İnmek aynı hareketin tersidir.
# "sol": atın solundan binmek; "sag": aynadaki hali. +z atın başı. Zamanlar planet_rider.gd'deki yollarla aynı saatte (LENGTH).
# Çalıştırma (proje kökünden, ~2 sn):
#   godot --headless --path godot -s tools/build_mount.gd

extends SceneTree

const FROM := "../public/models/Characters/Necromencer/hareketler/%s.fbx"
const OUT := "res://assets/animations/necromancer/binis.scn"
const LENGTH := 2.3 # sn; planet_rider.gd CLOCK ile aynı
const FPS := 30.0
const REACH := [0.0, 1.0, 0.45, 1.7] # binme.fbx: [çıktıda başı, sonu, kaynakta başı, sonu]
const OVER := [0.95, 2.15, 1.75, 0.3] # inme.fbx, tersten
const BLEND := [0.95, 1.35] # birinden ötekine geçiş
const YAW := [[0.0, -88.0], [0.9, -80.0], [1.3, -52.0], [1.7, -26.0], [2.1, 0.0], [2.3, 0.0]] # kalçanın baktığı yön (derece; -90 ata dönük, 0 atın önüne)

var skeleton: Skeleton3D
var clips := {}


func _initialize() -> void:
	for title: String in ["binme", "inme"]:
		var document := FBXDocument.new()
		var state := FBXState.new()
		document.append_from_file(ProjectSettings.globalize_path("res://").path_join(FROM % title).simplify_path(), state)
		var scene := document.generate_scene(state)
		var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
		clips[title] = player.get_animation(Array(player.get_animation_list()).filter(func(each: String) -> bool: return each != "RESET")[0])
		if skeleton == null:
			skeleton = scene.find_children("*", "Skeleton3D", true, false)[0]
	var top := Node3D.new()
	top.name = "Hareketler"
	var bones := Skeleton3D.new()
	bones.name = "Skeleton3D"
	for bone in skeleton.get_bone_count():
		bones.add_bone(skeleton.get_bone_name(bone))
		bones.set_bone_parent(bone, skeleton.get_bone_parent(bone))
		bones.set_bone_rest(bone, skeleton.get_bone_rest(bone))
	bones.reset_bone_poses()
	top.add_child(bones)
	bones.owner = top
	var library := AnimationLibrary.new()
	library.add_animation("sol", compose(false))
	library.add_animation("sag", compose(true))
	var holder := AnimationPlayer.new()
	holder.name = "AnimationPlayer"
	top.add_child(holder)
	holder.owner = top
	holder.add_animation_library("", library)
	var packed := PackedScene.new()
	packed.pack(top)
	print("Yazıldı: ", OUT, " ", error_string(ResourceSaver.save(packed, OUT, ResourceSaver.FLAG_COMPRESS)))
	quit()


func compose(mirrored: bool) -> Animation:
	var animation := Animation.new()
	animation.length = LENGTH
	var tracks := {}
	for bone in skeleton.get_bone_count():
		if clips["binme"].find_track(track_path("binme", bone), Animation.TYPE_ROTATION_3D) != -1:
			tracks[bone] = animation.add_track(Animation.TYPE_ROTATION_3D)
			animation.track_set_path(tracks[bone], NodePath("Skeleton3D:" + skeleton.get_bone_name(bone)))
	var hips := skeleton.find_bone("mixamorig_Hips")
	var place := animation.add_track(Animation.TYPE_POSITION_3D)
	animation.track_set_path(place, NodePath("Skeleton3D:mixamorig_Hips"))
	animation.position_track_insert_key(place, 0.0, skeleton.get_bone_rest(hips).origin)
	for frame in roundi(LENGTH * FPS) + 1:
		var time := frame / FPS
		var reach := mirror(sample("binme", source_time(REACH, time)))
		var over := sample("inme", source_time(OVER, time))
		var mix := smoothstep(BLEND[0], BLEND[1], time)
		# İki duruş da aynı yöne çevrilip öyle karışır
		reach = turned_to(reach, hips, yaw_at(time))
		over = turned_to(over, hips, yaw_at(time))
		var pose: Array[Quaternion] = []
		for bone in reach.size():
			pose.append(reach[bone].slerp(over[bone], mix))
		if mirrored:
			pose = mirror(pose)
		for bone: int in tracks:
			var parent := skeleton.get_bone_parent(bone)
			animation.rotation_track_insert_key(tracks[bone], minf(time, LENGTH), ((pose[parent].inverse() if parent != -1 else Quaternion.IDENTITY) * pose[bone]).normalized())
	return animation


func source_time(part: Array, time: float) -> float:
	return remap(clampf(time, part[0], part[1]), part[0], part[1], part[2], part[3])


func yaw_at(time: float) -> float:
	for i in range(1, YAW.size()):
		if time <= YAW[i][0]:
			return deg_to_rad(lerpf(YAW[i - 1][1], YAW[i][1], smoothstep(YAW[i - 1][0], YAW[i][0], time)))
	return deg_to_rad(YAW[-1][1])


func track_path(clip: String, bone: int) -> NodePath:
	var animation: Animation = clips[clip]
	for track in animation.get_track_count():
		if animation.track_get_type(track) == Animation.TYPE_ROTATION_3D and String(animation.track_get_path(track)).get_slice(":", 1) == skeleton.get_bone_name(bone):
			return animation.track_get_path(track)
	return NodePath()


## Kemiklerin o andaki dönüşleri (iskeletin uzayında)
func sample(clip: String, time: float) -> Array[Quaternion]:
	var animation: Animation = clips[clip]
	var all: Array[Quaternion] = []
	for bone in skeleton.get_bone_count():
		var turn := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
		var track := animation.find_track(track_path(clip, bone), Animation.TYPE_ROTATION_3D)
		if track != -1:
			turn = animation.rotation_track_interpolate(track, time)
		var parent := skeleton.get_bone_parent(bone)
		all.append((all[parent] * turn if parent != -1 else turn).normalized())
	return all


## Aynadaki duruş: her kemik, karşısındakinin dinlenme halinden dönüşünün aynadakini alır
func mirror(pose: Array[Quaternion]) -> Array[Quaternion]:
	var all: Array[Quaternion] = []
	for bone in pose.size():
		var title := skeleton.get_bone_name(bone)
		var other := title.replace("Left", "*").replace("Right", "Left").replace("*", "Right")
		var from := skeleton.find_bone(other)
		var turn := pose[from] * skeleton.get_bone_global_rest(from).basis.get_rotation_quaternion().inverse()
		all.append((Quaternion(turn.x, -turn.y, -turn.z, turn.w) * skeleton.get_bone_global_rest(bone).basis.get_rotation_quaternion()).normalized())
	return all


## Bütün bedeni, kalça yaw yönüne bakacak kadar döndür
func turned_to(pose: Array[Quaternion], hips: int, yaw: float) -> Array[Quaternion]:
	var ahead := pose[hips] * skeleton.get_bone_global_rest(hips).basis.get_rotation_quaternion().inverse() * Vector3.BACK
	var turn := Quaternion(Vector3.UP, yaw - atan2(ahead.x, ahead.z))
	var all: Array[Quaternion] = []
	for each in pose:
		all.append(turn * each)
	return all
