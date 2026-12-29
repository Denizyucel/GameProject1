# X'in altın heykeli (Act II, Ravensgate): X'in kendi modeli (açılıştaki ve zirvedekiyle aynı: planet_tyrant.gd FILE) bir büyü duruşunda dondurulur ve altın bir
# malzemeyle kaplanır; kaidesi kodla. Ürkütücü yanı: oyuncu yaklaşınca başını ağır ağır ona çevirir (X onun gözlerinden bakıyor).
# Kullanımı: figure_height ver, place(yön, baktığı yer), sahneye ekle; engeli için PlanetObjects.blocks'a block() eklenir.

class_name PlanetStatue
extends Node3D

const MODEL_HEIGHT := 0.87 # modelin başının tepesi (m; hale ve pelerin hariç)
const GOLD := Color(0.86, 0.58, 0.23)
const HEAD := "mixamorig_Head"
## Duruşu: kolları göğe açık (Kutsayan'ın duası; X'e tapınmayı ondan öğrenmişler)
const POSE := "res://assets/animations/spell/spell11.fbx"
const POSE_AT := 0.5 # animasyonun neresinde (0..1)
const PLINTH := 0.42 # kaidenin yüksekliği, heykelin boyuna oranı
const PLINTH_WIDTH := 0.3 # kaidenin yarıçapı, boya oranı
const WATCH_RANGE := 16.0 # oyuncuya bundan yakınken bakar (m)
const TURN_LIMIT := 1.05 # başını en fazla bu kadar çevirir (radyan)
const TURN_SPEED := 0.55 # radyan / sn

static var gold: StandardMaterial3D # kaidedeki şerit
static var golds: Array[StandardMaterial3D] = [] # modelin yüzeyleri: aynı altın, her birinin kendi kabartması
static var stone: StandardMaterial3D

var figure_height := 3.4 # m (kaidesiz)
var planet: Planet
var player: Node3D
var direction := Vector3.UP
var facing := Vector3.FORWARD
var skeleton: Skeleton3D
var head := -1
var head_rest := Quaternion.IDENTITY # duruştaki açısı
var turned := 0.0 # başın şu anki dönüşü


func place(at: Vector3, toward: Vector3) -> void:
	direction = at.normalized()
	facing = PlanetMove.tangent(direction, toward)


func _ready() -> void:
	global_position = planet.surface_point(direction)
	global_basis = PlanetMove.surface_basis(direction, facing)
	prepare_materials()
	var figure := (load(PlanetTyrant.FILE) as PackedScene).instantiate() as Node3D
	figure.scale = Vector3.ONE * figure_height / MODEL_HEIGHT
	figure.position.y = figure_height * PLINTH
	add_child(figure)
	skeleton = figure.find_child("Skeleton3D")
	var animation_player: AnimationPlayer = figure.find_child("AnimationPlayer")
	strike_pose(animation_player)
	for mesh: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		mesh.lod_bias = 0.35 # X'in ayrıntılı başı uzaktaki heykelde görünmez: üçgenler erken azalsın
		for i in mesh.mesh.get_surface_count():
			if golds.size() <= i:
				var part: StandardMaterial3D = gold.duplicate()
				part.normal_enabled = true
				part.normal_texture = (mesh.mesh.surface_get_material(i) as BaseMaterial3D).normal_texture
				part.normal_scale = 1.3
				golds.append(part)
			mesh.set_surface_override_material(i, golds[i])
	head = skeleton.find_bone(HEAD)
	head_rest = skeleton.get_bone_pose_rotation(head)
	build_plinth()


## Animasyonun tek karesini al ve bırak
func strike_pose(animation_player: AnimationPlayer) -> void:
	var animation := RigAnimations.take(POSE, "mixamo_com", animation_player, skeleton, false)
	RigAnimations.remove_root_motion(animation)
	RigAnimations.match_rest(animation, POSE, skeleton)
	RigAnimations.freeze_legs(animation, skeleton) # pelerin bacaklara bağlı
	var library := AnimationLibrary.new()
	library.add_animation("durus", animation)
	animation_player.add_animation_library("heykel", library)
	animation_player.play("heykel/durus")
	animation_player.seek(animation.length * POSE_AT, true)
	animation_player.pause()
	animation_player.active = false


static func prepare_materials() -> void:
	if gold:
		return
	gold = StandardMaterial3D.new()
	gold.albedo_color = GOLD
	gold.metallic = 0.9 # tam metal, gri gökyüzünü yansıtıp kararıyordu
	gold.roughness = 0.4
	gold.cull_mode = BaseMaterial3D.CULL_DISABLED # pelerin tek yüzlü
	stone = StandardMaterial3D.new()
	stone.albedo_color = Color(1.25, 1.2, 1.1)
	stone.roughness = 0.75
	var path := "res://textures/heykel/"
	if ResourceLoader.exists(path + "color.jpg"):
		stone.albedo_texture = load(path + "color.jpg")
		stone.normal_enabled = true
		stone.normal_texture = load(path + "normal.jpg")
		stone.uv1_triplanar = true
		stone.uv1_scale = Vector3.ONE * 0.5


## Sekizgen, basamaklı kaide; üstünde altın bir şerit
func build_plinth() -> void:
	var high := figure_height * PLINTH
	var wide := figure_height * PLINTH_WIDTH
	var layers := [ # [alt, üst (yüksekliğe oran), yarıçapa oran, altın mı]
		[-0.35, 0.14, 1.0, false], [0.14, 0.24, 0.88, false], [0.24, 0.8, 0.72, false], [0.8, 0.86, 0.77, true], [0.86, 1.0, 0.86, false]]
	for layer: Array in layers:
		var mesh := CylinderMesh.new()
		mesh.radial_segments = 8
		mesh.rings = 0
		mesh.top_radius = wide * float(layer[2])
		mesh.bottom_radius = mesh.top_radius
		mesh.height = high * (float(layer[1]) - float(layer[0]))
		mesh.material = gold if layer[3] else stone
		var part := MeshInstance3D.new()
		part.mesh = mesh
		part.position.y = high * (float(layer[0]) + float(layer[1])) / 2.0
		part.rotation.y = PI / 8.0
		add_child(part)


## Yürümeyi durduran kutu (PlanetObjects.blocks biçiminde)
func block() -> Array:
	var half := figure_height * PLINTH_WIDTH * 0.9
	var frame := PlanetMove.surface_basis(direction, facing)
	return [planet.surface_point(direction), frame.x, frame.z, direction, half, half, "statue"]


func _process(delta: float) -> void:
	if player == null:
		return
	var way := player.global_position - global_position
	var want := 0.0
	if way.length() < WATCH_RANGE:
		var angle := facing.signed_angle_to(PlanetMove.tangent(direction, way), direction)
		if absf(angle) < 2.4: # arkasındakine bakamaz
			want = clampf(angle, -TURN_LIMIT, TURN_LIMIT)
	if is_equal_approx(turned, want):
		return
	turned = move_toward(turned, want, TURN_SPEED * delta)
	# Başı, gövdenin dikey ekseninde döndür (kemiğin kendi eksenleri eğri olabilir: üst kemiğin uzayına çevrilir)
	var up := skeleton.get_bone_global_pose(skeleton.get_bone_parent(head)).basis.orthonormalized().inverse() * Vector3.UP
	skeleton.set_bone_pose_rotation(head, Quaternion(up.normalized(), turned) * head_rest)
