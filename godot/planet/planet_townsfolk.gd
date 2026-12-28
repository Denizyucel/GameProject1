# Nettlecombe'un sağ kalanları (taşlanma sahnesi, planet_stoning.gd): kapılarının önünden sokağın kenarına yürür, Ruh Kıran'a
# döner ve taş atar. Köylüden (planet_villager.gd) farkı: yürür (step_out), taş atar (throw_at), giysisinin tonu ve boyu
# kişiden kişiye değişir. Üç model: kadın (woman1), erkek (kasabali-erkek), yaşlı (kasabali-yasli).

class_name PlanetTownsfolk
extends PlanetVillager

const MODELS := {
	"kadin": ["res://assets/npc/woman1.glb", 1.08],
	"erkek": ["res://assets/npc/kasabali-erkek.glb", 1.93],
	"yasli": ["res://assets/npc/kasabali-yasli.glb", 1.86],
}
const THROWS := ["res://assets/animations/spell/spell1.fbx", "res://assets/animations/spell/spell2.fbx", "res://assets/animations/spell/spell3.fbx"]
const THROW_SPEED := 1.5
const WALK_SPEED := 1.4 # m / sn
const CALM := 0.55 # kadının kol hareketi bu kadar kısılır (0..1)
const WATCH := 40.0 # Ruh Kıran'a bu kadar uzaktan bakar (m)
const TONES := [Color(1, 1, 1), Color(1.06, 0.98, 0.9), Color(0.86, 0.92, 1.0), Color(1.1, 1.0, 0.86), Color(0.84, 0.82, 0.82)]

static var libraries := {} # model türü → [animasyonlar, atış anları, yürüme hızı]: aynı türden herkes paylaşır

var kind := "erkek"
var tone := 0
var spot := Vector3.ZERO # sokağın kenarındaki yeri; ZERO: yerinde
var throwing := {} # süren atış: {name, at (oranı), aim (Callable), done}
var stones := 0


func _init() -> void:
	watches = true


func _enter_tree() -> void:
	if not has_node("Model"):
		var body: Node3D = (load(MODELS[kind][0]) as PackedScene).instantiate()
		body.name = "Model"
		body.scale = Vector3.ONE * MODELS[kind][1]
		add_child(body)
	super()


func _ready() -> void:
	add_to_group("koylu")
	if not libraries.has(kind):
		build_library()
	animation_player.add_animation_library("koylu", libraries[kind][0])
	animation_player.play("koylu/idle")
	animation_player.seek(randf() * 2.0)
	dye(TONES[tone % TONES.size()] * (0.82 if kind == "yasli" else 1.0)) # ak saçı güneşte patlamasın


func build_library() -> void:
	var library := AnimationLibrary.new()
	var idle := RigAnimations.take(idle_file, idle_name, animation_player, skeleton)
	fit(idle, idle_file)
	library.add_animation("idle", idle)
	var walk := RigAnimations.take(MODELS[kind][0], "Walking", animation_player, skeleton)
	RigAnimations.remove_root_motion(walk)
	library.add_animation("walk", walk)
	for i in THROWS.size():
		var move := RigAnimations.take(THROWS[i], "mixamo_com", animation_player, skeleton, false)
		fit(move, THROWS[i])
		RigAnimations.remove_root_motion(move)
		library.add_animation("at%d" % i, move)
	animation_player.add_animation_library("olcu", library)
	var moments := []
	for i in THROWS.size():
		moments.append(RigAnimations.fastest_hand_moment(animation_player, skeleton, "olcu/at%d" % i, 0.4))
	var pace := RigAnimations.stride_speed(animation_player, skeleton, "olcu/walk")
	animation_player.remove_animation_library("olcu")
	libraries[kind] = [library, moments, pace]


## Animasyonu bu türün iskeletine uyarla
func fit(animation: Animation, file: String) -> void:
	RigAnimations.match_rest(animation, file, skeleton, kind == "kadin")
	if kind == "kadin": # eteği bacaklara bağlı
		RigAnimations.freeze_legs(animation, skeleton)
		calm_arms(animation)


## Kadının kolları yarıya kadar kalkar: modelinde eteğe bitişik durdukları için yukarı kalkınca kolunun kumaşı uzuyordu
func calm_arms(animation: Animation) -> void:
	for track in animation.get_track_count():
		var bone_name := String(animation.track_get_path(track)).get_slice(":", 1)
		if animation.track_get_type(track) != Animation.TYPE_ROTATION_3D or not bone_name.contains("Arm"):
			continue
		var rest := skeleton.get_bone_rest(skeleton.find_bone(bone_name)).basis.get_rotation_quaternion()
		for key in animation.track_get_key_count(track):
			animation.track_set_key_value(track, key, (animation.track_get_key_value(track, key) as Quaternion).slerp(rest, CALM))


## Giysinin tonu: malzemenin kopyası hafifçe boyanır
func dye(color: Color) -> void:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
			if material:
				var copy := material.duplicate() as BaseMaterial3D
				copy.albedo_color = color
				mesh.set_surface_override_material(surface, copy)


## Sokağın kenarındaki yerine yürü
func step_out(to: Vector3) -> void:
	spot = to


## Taş at: elin en hızlı anında aim() çağrılır (taşı o fırlatır)
func throw_at(aim: Callable) -> void:
	if spot != Vector3.ZERO or not throwing.is_empty():
		return
	var i := randi() % THROWS.size()
	throwing = {"name": "koylu/at%d" % i, "at": libraries[kind][1][i], "aim": aim, "done": false}
	animation_player.play(throwing["name"], 0.15)
	animation_player.speed_scale = THROW_SPEED


## Sağ elinin dünyadaki yeri
func hand() -> Vector3:
	var bone := skeleton.find_bone("mixamorig_RightHand")
	return skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin if bone != -1 else global_position + direction * 1.6


func _process(delta: float) -> void:
	if spot != Vector3.ZERO:
		walk(delta)
		return
	if not throwing.is_empty():
		update_throw()
	var player := get_tree().get_first_node_in_group("oyuncu") as Node3D
	if not watches:
		turn(home_facing, TURN_SPEED * 0.4 * delta)
	elif player and player.global_position.distance_to(global_position) < WATCH:
		turn(player.global_position - global_position, TURN_SPEED * delta)


func walk(delta: float) -> void:
	var left := direction.distance_to(spot) * planet.radius
	if left < 0.1:
		spot = Vector3.ZERO
		animation_player.play("koylu/idle", 0.3)
		animation_player.speed_scale = 1.0
		return
	turn(spot - direction, TURN_SPEED * 2.0 * delta)
	direction = direction.slerp(spot, minf(1.0, WALK_SPEED * delta / left))
	apply_transform()
	animation_player.play("koylu/walk", 0.2)
	animation_player.speed_scale = WALK_SPEED / maxf(libraries[kind][2], 0.1)


func update_throw() -> void:
	var length := animation_player.get_animation(throwing["name"]).length
	var at := animation_player.current_animation_position / length if animation_player.is_playing() and animation_player.current_animation == throwing["name"] else 1.0
	if not throwing["done"] and at >= throwing["at"]:
		throwing["done"] = true
		stones += 1
		(throwing["aim"] as Callable).call()
	if at >= 0.98:
		throwing = {}
		animation_player.play("koylu/idle", 0.3)
		animation_player.speed_scale = 1.0
