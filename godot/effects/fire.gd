# Ateş: hesaplanmış alevin filmini oynatan kartlar (planet/planet_flame.gdshader; film: tools/textures/make_fire.mjs), üstünde duman, savrulan
# kıvılcımlar (Kivilcim düğümü) ve titreyen turuncu ışık. Sahneye sönük gelir; ignite() çağrılınca büyüyerek tutuşur. Açılışta X'in kıvılcımları
# rafları tutuşturur (planet_library_whole.gd), oyunda Yanık Kütüphane'nin içinde yanar (planet_library.gd).
# Ölçüler boy 1 iken; yanan yer büyütülünce (scale) hepsi büyür. Yer, boy ve sayılar sahneye eklenmeden ÖNCE verilir.

extends Node3D

const FILM := "res://textures/ates/alev.png"
const SHADER := preload("res://planet/planet_flame.gdshader")
const LIGHT_ENERGY := 2.6 # ışığın ortalama parlaklığı
const FLICKER := 0.9 # titremenin genişliği
const IGNITE_TIME := 1.4

@onready var embers: GPUParticles3D = $Kivilcim
@onready var light: OmniLight3D = $Isik

var tall := 3 # ince uzun dil kartı
var wide := 3 # geniş yangın kartı
var plumes := 2 # duman kartı
var spread := Vector2(0.3, 0.3) # kartların saçıldığı alanın yarısı (x, z)
var height := 1.15 # en uzun dil (m, boy 1 iken)
var flames := MultiMeshInstance3D.new()
var smoke := MultiMeshInstance3D.new()
var burning := 0.0 # 0 = sönük, 1 = tam yanıyor
var power := 1.0 # ışığın gücü (açılış sahnesindeki büyük yangın daha parlak)
var time := randf() * 10.0 # her ateş farklı titresin
var light_at := Vector3.ZERO

static var looks: Array[ShaderMaterial] = [] # [alev, duman]: bütün ateşler paylaşır
static var card: ArrayMesh


func _ready() -> void:
	prepare()
	light.light_energy = 0.0
	light_at = light.position
	var spots: Array = [] # [yer, boy, geniş mi]
	for i in wide: # yangının gövdesi: alçak ve yan yana
		var across := (i + 0.5) / wide * 2.0 - 1.0
		spots.append([Vector3(across * spread.x + randf_range(-0.05, 0.05), 0, randf_range(-1, 1) * spread.y), Vector2(randf_range(0.8, 1.0), randf_range(0.62, 0.82)) * height, 1.0])
	for i in tall: # ondan yükselen diller; ortadakiler daha uzun
		var across := (i + 0.5) / tall * 2.0 - 1.0
		var size := height * randf_range(0.85, 1.05) * (1.0 - 0.25 * absf(across))
		spots.append([Vector3(across * spread.x * 0.8, 0, randf_range(-0.8, 0.8) * spread.y), Vector2(size * 0.85, size), 0.0])
	fill(flames, looks[0], spots)
	var clouds: Array = []
	for i in plumes:
		var size := height * randf_range(1.5, 1.9)
		clouds.append([Vector3(randf_range(-0.6, 0.6) * spread.x, height * 0.42, randf_range(-0.6, 0.6) * spread.y), Vector2(size * 0.95, size), 0.0])
	fill(smoke, looks[1], clouds)
	smoke.sorting_offset = -0.5 # alev dumanın önünde
	apply()


static func prepare() -> void:
	if not looks.is_empty():
		return
	for i in 2:
		var look := ShaderMaterial.new()
		look.shader = SHADER
		if ResourceLoader.exists(FILM):
			look.set_shader_parameter("film", load(FILM))
		if i == 1:
			look.set_shader_parameter("smoke", true)
			look.set_shader_parameter("speed", 13.0)
		looks.append(look)
	var arrays := [] # tabanı y = 0'da, 1 x 1 m
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), Vector3(0.5, 1, 0), Vector3(-0.5, 1, 0)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	card = ArrayMesh.new()
	card.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


func fill(node: MultiMeshInstance3D, look: ShaderMaterial, spots: Array) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = card
	many.instance_count = spots.size()
	for i in spots.size():
		var size: Vector2 = spots[i][1]
		many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(size.x, size.y, size.x)), spots[i][0]))
		many.set_instance_custom_data(i, Color(randf(), randf_range(0.85, 1.15), 1.0 if randf() < 0.5 else -1.0, spots[i][2]))
	many.custom_aabb = AABB(Vector3(-1.5, -0.2, -1.5) * height, Vector3(3.0, 3.2, 3.0) * height)
	node.multimesh = many
	node.material_override = look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func ignite() -> void:
	embers.emitting = true
	create_tween().tween_property(self, "burning", 1.0, IGNITE_TIME).set_trans(Tween.TRANS_SINE)


func apply() -> void:
	flames.visible = burning > 0.0
	smoke.visible = burning > 0.0
	flames.set_instance_shader_parameter("burning", burning)
	smoke.set_instance_shader_parameter("burning", smoothstep(0.4, 1.0, burning))


func _process(delta: float) -> void:
	if burning <= 0.0:
		return
	if burning < 1.0 or time < delta * 2.0:
		apply()
	time += delta
	# Farklı hızdaki dalgaların toplamı: düzensiz, canlı bir titreme; ışık da yerinde durmaz, gölgeli yerler oynar
	var flicker := sin(time * 13.0) * 0.35 + sin(time * 7.3 + 1.7) * 0.4 + sin(time * 23.0 + 0.6) * 0.25 * sin(time * 1.9)
	light.light_energy = (LIGHT_ENERGY + flicker * FLICKER) * burning * power
	light.position = light_at + Vector3(sin(time * 5.1), sin(time * 6.7 + 1.0), sin(time * 4.3 + 2.0)) * 0.05
