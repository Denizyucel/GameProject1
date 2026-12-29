# Altın uykudakiler (Act IV, tırmanış): Altın Kule'nin nişlerinde duran insanlar. X'in heykellerinden (planet_statue.gd) farkı:
# bunlar heykel değil, kutsanmış kasabalılar; kasabalıların kendi modeli altına döner, kaidesi yoktur (duvarın nişinde var).
# İskeletli olanlar Ruh Kıran yaklaşınca başlarını ağır ağır ona çevirir. Çocuk ve anne modelleri donmuş anılardan (iskeletsiz).

class_name PlanetGilded
extends PlanetStatue

const FOLK_HEIGHT := {"kadin": 1.7, "erkek": 0.95, "yasli": 0.95}

var kind := "erkek" # PlanetTownsfolk.MODELS ya da PlanetMemory.TALL
var pose := PlanetStatue.POSE
var pose_at := 0.5
var skin: StandardMaterial3D


func _ready() -> void:
	prepare_materials()
	skin = gold.duplicate()
	skin.normal_enabled = false
	skin.emission_enabled = true
	skin.emission = Color(0.55, 0.36, 0.13)
	skin.emission_energy_multiplier = 0.05
	skin.albedo_color = Color(0.93, 0.72, 0.4)
	skin.metallic = 0.55 # tam metal, içerinin tek renk ışığında düz turuncu bir siluet oluyordu
	skin.roughness = 0.42
	if PlanetMemory.TALL.has(kind):
		player = null
		var shape := MeshInstance3D.new()
		shape.mesh = PlanetMemory.shape(kind)
		shape.scale = Vector3.ONE * PlanetMemory.TALL[kind] / PlanetMemory.MODEL_TALL
		shape.position.y = PlanetMemory.TALL[kind] / 2.0
		shape.material_override = skin
		add_child(shape)
		return
	var folk: Array = PlanetTownsfolk.MODELS[kind]
	var figure := (load(folk[0]) as PackedScene).instantiate() as Node3D
	figure.scale = Vector3.ONE * folk[1]
	add_child(figure)
	skeleton = figure.find_child("Skeleton3D")
	strike_pose(figure.find_child("AnimationPlayer"))
	for mesh: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		var own := mesh.mesh.surface_get_material(0) as BaseMaterial3D
		if own and own.normal_texture:
			skin.normal_enabled = true
			skin.normal_texture = own.normal_texture
		mesh.material_override = skin
	head = skeleton.find_bone(HEAD)
	head_rest = skeleton.get_bone_pose_rotation(head)


func strike_pose(animation_player: AnimationPlayer) -> void:
	var animation := RigAnimations.take(pose, "mixamo_com", animation_player, skeleton, false)
	RigAnimations.remove_root_motion(animation)
	RigAnimations.match_rest(animation, pose, skeleton, kind == "kadin")
	RigAnimations.freeze_legs(animation, skeleton)
	var library := AnimationLibrary.new()
	library.add_animation("durus", animation)
	animation_player.add_animation_library("heykel", library)
	animation_player.play("heykel/durus")
	animation_player.seek(animation.length * pose_at, true)
	animation_player.pause()
	animation_player.active = false
