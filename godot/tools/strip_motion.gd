# Meshy'nin hareket dosyaları (.fbx) içinde modelin kendisi ve dokuları da gelir (~25 MB). Buradan yalnızca iskelet ve hareketler
# alınır, hepsi tek küçük sahneye (.scn) yazılır; oyun RigAnimations.take ile onu okur. Bütün dosyalar aynı iskeletten olmalı.
# Hareketin adı dosyanın adı olur. Çalıştırma (proje kökünden):
#   godot --headless --path godot -s tools/strip_motion.gd -- res://assets/animations/necromancer/hareketler.scn \
#     public/models/Characters/Necromencer/hareketler/olum.fbx public/models/Characters/Necromencer/hareketler/vurulma.fbx
# İçinde model de olan tek bir hareket dosyasının hafif kopyası (RigAnimations.take .fbx'in yanında aynı adlı .scn varsa onu okur;
# "ad=": hareketin adı .fbx'teki gibi kalsın):
#   godot --headless --path godot -s tools/strip_motion.gd -- res://assets/character/idle.scn godot/assets/character/idle.fbx ad=mixamo_com

extends SceneTree


func _initialize() -> void:
	var files := PackedStringArray()
	var title := "" # boşsa dosyanın adı
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("ad="):
			title = arg.trim_prefix("ad=")
		else:
			files.append(arg)
	var out := files[0]
	var library := AnimationLibrary.new()
	var top := Node3D.new()
	top.name = "Hareketler"
	var bones: Skeleton3D
	for file in files.slice(1):
		var path := file if file.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join("..").path_join(file).simplify_path()
		var document := FBXDocument.new()
		var state := FBXState.new()
		if document.append_from_file(path, state) != OK:
			push_error("Okunamadı: " + path)
			quit(1)
			return
		var scene := document.generate_scene(state)
		var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
		var skeleton: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
		if bones == null:
			bones = Skeleton3D.new()
			bones.name = "Skeleton3D"
			for bone in skeleton.get_bone_count():
				bones.add_bone(skeleton.get_bone_name(bone))
				bones.set_bone_parent(bone, skeleton.get_bone_parent(bone))
				bones.set_bone_rest(bone, skeleton.get_bone_rest(bone))
			bones.reset_bone_poses()
			top.add_child(bones)
			bones.owner = top
		var names := Array(player.get_animation_list()).filter(func(each: String) -> bool: return each != "RESET")
		var animation: Animation = player.get_animation(names[0]).duplicate(true)
		for track in range(animation.get_track_count() - 1, -1, -1):
			var bone := String(animation.track_get_path(track)).get_slice(":", 1)
			if bones.find_bone(bone) == -1 or animation.track_get_type(track) == Animation.TYPE_SCALE_3D:
				animation.remove_track(track)
			else:
				animation.track_set_path(track, NodePath("Skeleton3D:" + bone))
		library.add_animation(title if title else file.get_file().get_basename(), animation)
		print("%s: %s, %.2f sn, %d iz, %d kemik" % [file.get_file(), names[0], animation.length, animation.get_track_count(), bones.get_bone_count()])
		scene.free()
	var holder := AnimationPlayer.new()
	holder.name = "AnimationPlayer"
	top.add_child(holder)
	holder.owner = top
	holder.add_animation_library("", library)
	var packed := PackedScene.new()
	packed.pack(top)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out.get_base_dir()))
	print("Yazıldı: ", out, " ", error_string(ResourceSaver.save(packed, out, ResourceSaver.FLAG_COMPRESS)))
	top.free()
	quit()
