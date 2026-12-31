# Küre gezegen (kullanıcının "Neogotik Gezegen" editöründen): 1250 m yarıçaplı, sonbahar renkli.
# Arazi verisi tools/planet/build_planet.mjs ile üretilir (editörün koduyla birebir aynı) → planet_terrain.bin.
# Küp-küre: küpün 6 yüzü şişirilip küreye çevrilir; her yüz (G+1) x (G+1) köşelik ızgara (G = 384, köşeler ~5 m arayla).
# Her yüz 8 x 8 karoya bölünür (karo = ayrı mesh; ileride yakındakiler ayrıntılı, uzaktakiler kaba çizilecek).
# Zemin dokulu (gotik sonbahar; planet_ground_pbr.gdshader): her köşe kendi türünün ağırlığını taşır, türler arası yumuşak
# geçiş. Dokular (godot/textures, Git dışında) yoksa eski hali: köşe rengi + gürültü (planet_ground.gdshader).

class_name Planet
extends Node3D

# Dağ taşının rengi, türüne göre (tools/planet/mountains.mjs STYLES sırası; 0: dağ değil). Yalnızca kaya zemini boyar
const ROCKS: Array[Color] = [Color(0.86, 0.86, 0.86), Color(0.66, 0.69, 0.74), Color(0.5, 0.52, 0.58), Color(1.0, 0.96, 0.86),
	Color(0.95, 0.72, 0.54), Color(0.8, 0.82, 0.74), Color(0.72, 0.66, 0.6)] # sivri: gri, testere: koyu arduvaz, iğneler: kireçtaşı, masa: kızıl kumtaşı, kubbe: yosunlu, hilal: kahverengi
const ROCK := 11 # GROUND'daki sırası
const HIGHEST := 215.0 # en yüksek zirveden yüksek (m): fare ışını araziyi buradan aşağıda arar

const DATA_PATH := "res://planet/planet_terrain.bin"
const TILES := 8 # yüz başına karo (bir kenarda)
const SKIRT := 6.0 # karo kenarlarından aşağı sarkan perde (m): komşu karo farklı ayrıntıda çizilince arada boşluk görünmesin

# Zemin türleri: editördeki GT dizisiyle aynı sıra ve renkler
# [kısa ad, ad, renk, döşeme deseni (1 arnavut kaldırımı, 2 taş döşeme), yaprak beneği oranı] (editörün GT tablosu)
const GROUND := [
	["g", "Sonbahar çimeni", "#6b6834", 0, 0.25],
	["l", "Yaprak örtüsü", "#8a461c", 0, 0.9],
	["o", "Sonbahar ormanı", "#6e3c18", 0, 0.7],
	["k", "Kara orman", "#3c3125", 0, 0.35],
	["d", "Toprak yol", "#6a4f33", 0, 0.0],
	["c", "Arnavut kaldırımı", "#5c5852", 1, 0.0],
	["f", "Taş döşeme", "#888275", 2, 0.0],
	["m", "Bataklık", "#4a4430", 0, 0.15],
	["h", "Funda bozkırı", "#604756", 0, 0.1],
	["t", "Tarla", "#5c4028", 0, 0.0],
	["s", "Kum ve kıyı", "#a39070", 0, 0.0],
	["r", "Kaya", "#706c66", 0, 0.0],
]

# Zemin türlerinin dokuları (GROUND sırası; tools/textures/download_textures.mjs) ve bir tekrarlarının boyu (m)
const GROUND_TEXTURES := ["g_cimen", "l_yaprak", "o_orman", "k_kara_orman", "d_toprak_yol", "c_kaldirim",
	"f_tas_doseme", "m_bataklik", "h_funda", "t_tarla", "s_kum", "r_kaya"]
const GROUND_SCALE := [4.5, 4.5, 4.5, 4.0, 4.0, 3.0, 4.0, 5.0, 4.5, 5.0, 5.0, 7.0]
# Dokunun kendi büyük lekelerini silme oranı (tekrar baklava gibi görünmesin; taş döşemede taşların farkı kalsın)
const GROUND_FLATTEN := [0.35, 0.6, 0.6, 0.6, 0.6, 0.3, 0.3, 0.6, 0.6, 0.6, 1.0, 0.5]
# Dokunun ortalaması tür rengine ne kadar çekilir (dokulu zeminde)
const GROUND_TONE := {8: "#554846"} # dokuluda başka renk: fundada editörün moru zemini mor halıya çeviriyordu
const GROUND_TINT := [0.45, 0.45, 0.45, 0.4, 0.45, 0.45, 0.45, 0.5, 0.75, 0.5, 0.5, 0.45]
const GROUND_PATCHES := [1.0, 0.0, 0.0, 0.0, 0.35, 0.3, 0.3, 0.5, 0.6, 0.4, 0.0, 0.35] # üstüne düşmüş yaprak / toprak
const GROUND_MOSS := [0.0, 0.0, 0.0, 0.25, 0.1, 0.8, 0.7, 0.3, 0.0, 0.0, 0.0, 0.5] # aralardaki yosun
const TEXTURE_DIR := "res://textures/"
const TANGENT_SIGN := -1.0 # Godot'nun teğet uzayı kuralına göre (tools/planet_ground_test.gd denetler)

## Karoların ayrıntısı: 1 = her köşe (en ayrıntılı), 2 = bir atlayarak, 4, 8...
@export var step := 2
## Zemin dokulu mu (godot/textures varsa). Kapalıysa eski hali: köşe rengi + gürültü.
@export var use_textures := true
## Ayrıntı odağı (genelde oyuncu): yakınındaki karolar her köşeyle (NEAR_STEP) çizilir. Boşsa hepsi step ile kalır.
@export var focus: Node3D

const NEAR_STEP := 1
const NEAR_RANGE := 260.0 # odağa bundan yakın karolar ayrıntılı (m; karo ~250 m)
const LOD_EVERY := 0.4 # saniye
const REBUILDS_PER_FRAME := 2

static var active: Planet

var radius := 1250
var grid := 384
var heights: Array[PackedFloat32Array] = [] # yüz başına (G+1)^2 yükseklik (m, deniz seviyesi 0)
var types: Array[PackedByteArray] = [] # yüz başına zemin türü (GROUND sırası)
var rocks: Array[PackedByteArray] = [] # yüz başına dağın türü (ROCKS sırası)
var snow: Array[PackedByteArray] = [] # yüz başına kar (0..255)
var colors: Array[Color] = []
var ground_material: ShaderMaterial
var textured := false # zemin dokulu mu (dokular varsa)
var cell_m := 1.0 # küp yüzünde köşe aralığı (m): UV = köşe sırası x cell_m
var textures: Array[Texture2DArray] = [] # data_textures
var tiles: Array[Dictionary] = [] # {mesh, f, ti, tj, step, center (yön)}
var lod_left := 0.0
var spiral: PlanetSpiral # kulenin içindeyken merdivenin zemini (planet_climb.gd); yoksa null
var lod_queue: Array = [] # [karo, istenen adım]


func _enter_tree() -> void:
	active = self


func _exit_tree() -> void:
	if active == self:
		active = null


func _ready() -> void:
	if not load_data():
		return
	for g in GROUND:
		colors.append(Color.html(g[2]))
	cell_m = PI / 2 * radius / grid
	ground_material = make_textured_material() if use_textures else null
	textured = ground_material != null
	print("Gezegen dokuları: zemin %s, yapılar %s" % ["AÇIK" if textured else "KAPALI (eski renkli zemin)",
		PlanetMaterials.status()])
	if not textured:
		# Editörün zemini: köşe rengi + dünya konumuna göre gürültü, kaldırım / taş döşeme deseni, yaprak benekleri
		ground_material = ShaderMaterial.new()
		ground_material.shader = load("res://planet/planet_ground.gdshader")
	for f in 6:
		for tj in TILES:
			for ti in TILES:
				var mesh := MeshInstance3D.new()
				mesh.name = "Karo_%d_%d_%d" % [f, ti, tj]
				mesh.mesh = build_tile(f, ti, tj, step)
				mesh.material_override = ground_material
				add_child(mesh)
				var cells := grid / TILES
				tiles.append({"mesh": mesh, "f": f, "ti": ti, "tj": tj, "step": step,
					"center": vertex_dir(f, ti * cells + cells / 2, tj * cells + cells / 2)})
	add_child(make_sea())


func _process(delta: float) -> void:
	if focus == null or tiles.is_empty():
		return
	lod_left -= delta
	if lod_left <= 0:
		lod_left = LOD_EVERY
		lod_queue.clear()
		var here := focus.global_position
		for tile in tiles:
			var center: Vector3 = tile["center"] * radius
			var want := NEAR_STEP if center.distance_to(here) < NEAR_RANGE else step
			if want != tile["step"]:
				lod_queue.append([tile, want])
		lod_queue.sort_custom(func(a, b): return (a[0]["center"] * radius).distance_to(here) < (b[0]["center"] * radius).distance_to(here))
	for k in mini(REBUILDS_PER_FRAME, lod_queue.size()):
		var job: Array = lod_queue.pop_front()
		var tile: Dictionary = job[0]
		tile["step"] = job[1]
		(tile["mesh"] as MeshInstance3D).mesh = build_tile(tile["f"], tile["ti"], tile["tj"], job[1])


## Odağın çevresindeki karoları hemen ayrıntılı yap (açılışta ya da ışınlanınca)
func refine_now() -> void:
	lod_left = 0
	_process(0)
	while not lod_queue.is_empty():
		_process(0)


# --- Sorgular (editördeki gridPos / sampleH / sampleT) ---

## Yönün düştüğü küp yüzü
static func face_of(d: Vector3) -> int:
	var a := d.abs()
	if a.x >= a.y and a.x >= a.z:
		return 0 if d.x > 0 else 1
	if a.y >= a.z:
		return 2 if d.y > 0 else 3
	return 4 if d.z > 0 else 5


## Yönün f yüzündeki (a, b) koordinatı, [-1, 1]
static func face_coords(f: int, d: Vector3) -> Vector2:
	var ax: float
	var ta: float
	var tb: float
	match f:
		0: ax = d.x; ta = -d.z / ax; tb = d.y / ax
		1: ax = -d.x; ta = d.z / ax; tb = d.y / ax
		2: ax = d.y; ta = d.x / ax; tb = -d.z / ax
		3: ax = -d.y; ta = d.x / ax; tb = d.z / ax
		4: ax = d.z; ta = d.x / ax; tb = d.y / ax
		_: ax = -d.z; ta = -d.x / ax; tb = d.y / ax
	return Vector2(atan(ta) * 4 / PI, atan(tb) * 4 / PI)


## Yönün ızgaradaki yeri: (yüz, sütun, satır), sütun/satır kesirli
func grid_pos(d: Vector3) -> Vector3:
	var f := face_of(d)
	var c := face_coords(f, d)
	return Vector3(f, clampf((c.x + 1) * 0.5 * grid, 0, grid - 1e-4), clampf((c.y + 1) * 0.5 * grid, 0, grid - 1e-4))


## Bir yöndeki zemin yüksekliği (m, deniz seviyesi 0); dört köşe arasında ara değer
func height_at(direction: Vector3) -> float:
	if spiral:
		var unit := direction.normalized()
		if spiral.covers(unit):
			return spiral.height(unit)
	var g := grid_pos(direction.normalized())
	var f := int(g.x)
	var i := int(g.y)
	var j := int(g.z)
	var u := g.y - i
	var v := g.z - j
	var h := heights[f]
	var gw := grid + 1
	var o := j * gw + i
	return lerpf(lerpf(h[o], h[o + 1], u), lerpf(h[o + gw], h[o + gw + 1], u), v)


## Zeminin dikliği (yükselme / yatay), hangi yöne bakılırsa bakılsın en dik yönünde; merdivende ve döşemede 0
func steepness(direction: Vector3) -> float:
	var d := direction.normalized()
	if spiral and spiral.covers(d):
		return 0.0
	var side := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized() * (0.5 / radius)
	var ahead := d.cross(side)
	return Vector2(height_at(d + side) - height_at(d - side), height_at(d + ahead) - height_at(d - ahead)).length()


## Merdivende görünen basamak: (basamağın üstü yürünen eğimden ne kadar yukarıda, en çok ne kadar olabilir); başka yerde (0, 0)
func tread(direction: Vector3) -> Vector2:
	return spiral.tread(direction) if spiral and spiral.covers(direction) else Vector2.ZERO


## Bir yöndeki zemin türü (GROUND sırası)
func type_at(direction: Vector3) -> int:
	var g := grid_pos(direction.normalized())
	return types[int(g.x)][roundi(g.z) * (grid + 1) + roundi(g.y)]


## Yönün yüzeydeki noktası (dünya konumu)
func surface_point(direction: Vector3) -> Vector3:
	var d := direction.normalized()
	return d * (radius + height_at(d))


## Işının araziye ilk değdiği nokta; değmezse null. Önce en yüksek dağları kapsayan küreye kadar gider, sonra
## 2 m'lik adımlarla ilerler (nokta zeminin altına geçince son adımı ikiye bölerek daraltır). Deniz de zemin sayılır.
func raycast(origin: Vector3, ray: Vector3) -> Variant:
	ray = ray.normalized()
	var top := radius + HIGHEST
	var b := origin.dot(ray)
	var c := origin.length_squared() - top * top
	var disc := b * b - c
	if disc < 0:
		return null
	var t := maxf(-b - sqrt(disc), 0.0)
	var t_end := -b + sqrt(disc)
	var prev := t
	while t <= t_end:
		var p := origin + ray * t
		if p.length() <= radius + maxf(height_at(p), 0.0):
			var lo := prev
			var hi := t
			for k in 12:
				var mid := (lo + hi) * 0.5
				var q := origin + ray * mid
				if q.length() <= radius + maxf(height_at(q), 0.0):
					hi = mid
				else:
					lo = mid
			return origin + ray * hi
		prev = t
		t += 2.0
	return null


## Arazi verisi ekran kartı için: [zemin türleri, yükseklikler] (yüz başına bir katman). Küçük harita ve otlar okur.
func data_textures() -> Array[Texture2DArray]:
	if textures.is_empty():
		var side := grid + 1
		var kind_images: Array[Image] = []
		var height_images: Array[Image] = []
		for f in 6:
			kind_images.append(Image.create_from_data(side, side, false, Image.FORMAT_R8, types[f]))
			height_images.append(Image.create_from_data(side, side, false, Image.FORMAT_RF, heights[f].to_byte_array()))
		for images: Array[Image] in [kind_images, height_images]:
			var array := Texture2DArray.new()
			array.create_from_images(images)
			textures.append(array)
	return textures


func load_data() -> bool:
	var file := FileAccess.open(DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("Gezegen verisi yok: önce  node tools/planet/build_planet.mjs  çalıştır")
		return false
	if file.get_buffer(4).get_string_from_ascii() != "NGP1":
		push_error("Gezegen verisinin biçimi tanınmadı")
		return false
	file.get_32() # tohum
	radius = file.get_32()
	grid = file.get_32()
	file.get_32() # zemin türü sayısı
	var count := (grid + 1) * (grid + 1)
	for f in 6:
		heights.append(file.get_buffer(count * 4).to_float32_array())
		types.append(file.get_buffer(count))
	for list: Array[PackedByteArray] in [rocks, snow]: # eski bir dosyada yoksa hepsi 0
		for f in 6:
			var bytes := file.get_buffer(count)
			bytes.resize(count)
			list.append(bytes)
	return true


## Küp yüzündeki (a, b) ∈ [-1, 1] noktanın küre üstündeki yönü (editördeki cubeDir; eş-açılı eşleme)
static func cube_dir(f: int, a: float, b: float) -> Vector3:
	var ta := tan(a * PI / 4)
	var tb := tan(b * PI / 4)
	var v: Vector3
	match f:
		0: v = Vector3(1, tb, -ta)
		1: v = Vector3(-1, tb, ta)
		2: v = Vector3(ta, 1, -tb)
		3: v = Vector3(ta, -1, tb)
		4: v = Vector3(ta, tb, 1)
		_: v = Vector3(-ta, tb, -1)
	return v.normalized()


func vertex_dir(f: int, i: int, j: int) -> Vector3:
	return cube_dir(f, -1.0 + 2.0 * i / grid, -1.0 + 2.0 * j / grid)


## Dokulu zemin: 12 türün renk / normal / pürüzlülük haritaları üç doku dizisine. Dokular yoksa null.
## İçe aktarma ayarları (VRAM sıkıştırma + mipmap, .import dosyaları indirme betiğinden) sayesinde hepsi aynı biçimde
## gelir ve olduğu gibi diziye girer.
func make_textured_material() -> ShaderMaterial:
	var layers := {"color": [], "normal": [], "roughness": []}
	for key in GROUND_TEXTURES:
		for map in layers:
			var path: String = TEXTURE_DIR + key + "/" + map + ".jpg"
			if not ResourceLoader.exists(path):
				push_warning("Zemin dokusu yok (%s): renkli zemin kullanılıyor. İndirmek: node tools/textures/download_textures.mjs" % path)
				return null
			(layers[map] as Array).append((load(path) as Texture2D).get_image())
	var material := ShaderMaterial.new()
	material.shader = load("res://planet/planet_ground_pbr.gdshader")
	var uniforms := {"color": "albedo_layers", "normal": "normal_layers", "roughness": "rough_layers"}
	for map in layers:
		var images: Array[Image] = []
		images.assign(layers[map])
		if not same_format(images):
			# İçe aktarma ayarları farklı (ör. dokular editör açıkken indirilip varsayılan ayarla içe aktarıldı):
			# hepsini ortak biçime çevir (daha çok bellek). Düzeltmek: indirme betiğini yeniden çalıştır + --import.
			push_warning("Zemin dokularının biçimi farklı (%s): dönüştürülüyor. Düzeltmek: node tools/textures/download_textures.mjs, sonra godot --headless --path godot --import" % map)
			images = unify(images)
		var array := Texture2DArray.new()
		if array.create_from_images(images) != OK:
			push_warning("Zemin dokuları diziye konamadı (%s): renkli zemin kullanılıyor" % map)
			return null
		material.set_shader_parameter(uniforms[map], array)
	material.set_shader_parameter("scale", PackedFloat32Array(GROUND_SCALE))
	material.set_shader_parameter("flatten", PackedFloat32Array(GROUND_FLATTEN))
	var averages := PackedVector3Array()
	for key in GROUND_TEXTURES:
		var a := PlanetMaterials.average(key, load(TEXTURE_DIR + key + "/color.jpg"))
		averages.append(Vector3(a.r, a.g, a.b))
	material.set_shader_parameter("average", averages)
	material.set_shader_parameter("noise_cube", PlanetMaterials.noise_cube())
	material.set_shader_parameter("tint", PackedFloat32Array(GROUND_TINT))
	material.set_shader_parameter("patches", PackedFloat32Array(GROUND_PATCHES))
	material.set_shader_parameter("moss", PackedFloat32Array(GROUND_MOSS))
	var palette := PackedVector3Array()
	for i in GROUND.size():
		var c := Color.html(GROUND_TONE.get(i, GROUND[i][2])).srgb_to_linear()
		palette.append(Vector3(c.r, c.g, c.b))
	material.set_shader_parameter("palette", palette)
	return material


static func same_format(images: Array[Image]) -> bool:
	for img in images:
		if img.get_format() != images[0].get_format() or img.get_size() != images[0].get_size() \
				or img.has_mipmaps() != images[0].has_mipmaps():
			return false
	return true


## Hepsini 1024 x 1024, RGBA8, mipmap'li yap
static func unify(images: Array[Image]) -> Array[Image]:
	var out: Array[Image] = []
	for source in images:
		var img := source.duplicate() as Image
		if img.is_compressed():
			img.decompress()
		img.clear_mipmaps()
		img.convert(Image.FORMAT_RGBA8)
		if img.get_size() != Vector2i(1024, 1024):
			img.resize(1024, 1024, Image.INTERPOLATE_BILINEAR)
		img.generate_mipmaps()
		out.append(img)
	return out


func vertex_color(f: int, ix: int) -> Color:
	var h := heights[f][ix]
	var c: Color = Color.WHITE if textured else colors[types[f][ix]] # dokuluda yalnızca ton çarpanı
	# Köşeden köşeye hafif ton farkı (dokuluda yok: düzgün dokuda köşe ızgarası baklava gibi görünüyordu; orada
	# gölgelendiricinin geniş lekeli gürültüsü var)
	var v := 1.0 if textured else 0.9 + float((ix * 2654435761) % 4294967296 % 1000) / 1000.0 * 0.2
	c = Color(c.r * v, c.g * v, c.b * v)
	if textured: # kayanın rengi dağına göre; saydamlık = karsızlık (planet_ground_pbr.gdshader)
		if types[f][ix] == ROCK:
			c = ROCKS[rocks[f][ix]]
		c.a = 1.0 - snow[f][ix] / 255.0
	if h < 0: # su altı: derinleştikçe koyu yeşil-mavi
		c = c.lerp(Color(0.04, 0.07, 0.08), clampf(-h / 14.0, 0, 1))
	return c


func build_tile(f: int, ti: int, tj: int, s: int) -> ArrayMesh:
	var cells := grid / TILES
	var n := cells / s
	var w := n + 1
	var i0 := ti * cells
	var j0 := tj * cells
	var hf := heights[f]
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var vcolors := PackedColorArray()
	var patterns := PackedVector2Array() # x: döşeme deseni, y: yaprak beneği (eski renkli zemine UV2 ile gider)
	var uvs := PackedVector2Array() # metre cinsinden (dokulu zemin)
	var tangents := PackedFloat32Array() # 4'er sayı: teğet (UV'nin u yönü) + işaret
	# 12 tür ağırlığı, 4'erli üç dizi (paket diziler Array içinde kopyalanır: ayrı değişkenler)
	var w0 := PackedFloat32Array()
	var w1 := PackedFloat32Array()
	var w2 := PackedFloat32Array()
	var one_hot := PackedFloat32Array()
	one_hot.resize(12)
	var gw := grid + 1
	for b in w:
		for a in w:
			var i := i0 + a * s
			var j := j0 + b * s
			var ix := j * gw + i
			var dir := vertex_dir(f, i, j)
			positions.append(dir * (radius + hf[ix]))
			vcolors.append(vertex_color(f, ix))
			var type := types[f][ix]
			var ground: Array = GROUND[type]
			patterns.append(Vector2(ground[3], ground[4]))
			var nrm := surface_normal(f, i, j, s, dir)
			normals.append(nrm)
			uvs.append(Vector2(i, j) * cell_m)
			tangents.append_array(surface_tangent(f, i, j, s, nrm))
			one_hot.fill(0.0)
			one_hot[type] = 1.0
			w0.append_array(one_hot.slice(0, 4))
			w1.append_array(one_hot.slice(4, 8))
			w2.append_array(one_hot.slice(8, 12))
	# Godot'da ön yüz saat yönünde dizilen üçgendir; arka yüzde (çift yüzlü malzeme) normal ters çevrilir ve güneş
	# ışığı gelmez. Küpün bazı yüzlerinde köşe sırası ayna gibi ters: ilk üçgen dışarıdan saat yönünün tersindeyse çevir.
	var outward := (positions[1] - positions[0]).cross(positions[w] - positions[0]).dot(positions[0]) > 0
	var indices := PackedInt32Array()
	for b in n:
		for a in n:
			var v0 := b * w + a
			if outward:
				indices.append_array([v0, v0 + w, v0 + 1, v0 + 1, v0 + w, v0 + w + 1])
			else:
				indices.append_array([v0, v0 + 1, v0 + w, v0 + 1, v0 + w + 1, v0 + w])
	# Perde: dört kenarın köşelerinin SKIRT kadar aşağısı
	var edges := [[], [], [], []]
	for q in w:
		edges[0].append(q)
		edges[1].append(n * w + q)
		edges[2].append(q * w)
		edges[3].append(q * w + n)
	for edge in edges:
		var first := positions.size()
		for li in edge:
			positions.append(positions[li] - positions[li].normalized() * SKIRT)
			normals.append(normals[li])
			vcolors.append(vcolors[li])
			patterns.append(patterns[li])
			uvs.append(uvs[li])
			tangents.append_array(tangents.slice(li * 4, li * 4 + 4))
			w0.append_array(w0.slice(li * 4, li * 4 + 4))
			w1.append_array(w1.slice(li * 4, li * 4 + 4))
			w2.append_array(w2.slice(li * 4, li * 4 + 4))
		for q in edge.size() - 1:
			var s0: int = first + q
			indices.append_array([edge[q], edge[q + 1], s0, edge[q + 1], s0 + 1, s0])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = vcolors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = patterns
	arrays[Mesh.ARRAY_INDEX] = indices
	var flags := 0
	if textured:
		arrays[Mesh.ARRAY_TANGENT] = tangents
		arrays[Mesh.ARRAY_CUSTOM0] = w0
		arrays[Mesh.ARRAY_CUSTOM1] = w1
		arrays[Mesh.ARRAY_CUSTOM2] = w2
		flags = (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) \
			| (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) \
			| (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	return mesh


## Köşenin yüzey normali: komşu köşelerin (s adım ötedekiler) farkından; hep dışarı bakar
func surface_normal(f: int, i: int, j: int, s: int, dir: Vector3) -> Vector3:
	var ia := maxi(i - s, 0)
	var ib := mini(i + s, grid)
	var ja := maxi(j - s, 0)
	var jb := mini(j + s, grid)
	var du := point(f, ib, j) - point(f, ia, j)
	var dv := point(f, i, jb) - point(f, i, ja)
	var nrm := du.cross(dv).normalized()
	return -nrm if nrm.dot(dir) < 0 else nrm


## Köşenin teğeti (normal haritası için): UV'nin u yönü (i artarken) yüzeye yatırılmış + işaret (v yönü, j artarken,
## normal x teğet ile aynı tarafta mı). Küpün ayna gibi ters yüzlerinde işaret -1 çıkar.
func surface_tangent(f: int, i: int, j: int, s: int, nrm: Vector3) -> Array:
	var du := point(f, mini(i + s, grid), j) - point(f, maxi(i - s, 0), j)
	var dv := point(f, i, mini(j + s, grid)) - point(f, i, maxi(j - s, 0))
	var t := (du - nrm * nrm.dot(du)).normalized()
	var sign := TANGENT_SIGN if nrm.cross(t).dot(dv) > 0 else -TANGENT_SIGN
	return [t.x, t.y, t.z, sign]


func point(f: int, i: int, j: int) -> Vector3:
	return vertex_dir(f, i, j) * (radius + heights[f][j * (grid + 1) + i])


func make_sea() -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = radius - 0.25
	sphere.height = 2 * (radius - 0.25)
	sphere.radial_segments = 256
	sphere.rings = 128
	var material := ShaderMaterial.new()
	material.shader = preload("res://planet/planet_sea.gdshader")
	material.set_shader_parameter("heights", data_textures()[1])
	material.set_shader_parameter("grid", float(grid))
	material.set_shader_parameter("cell", cell_m)
	for map: Array in [["waves", "res://textures/su/dalga.png"], ["foam_net", "res://textures/su/kopuk.png"]]: # yoksa düz su
		if ResourceLoader.exists(map[1]):
			material.set_shader_parameter(map[0], load(map[1]))
	var sea := MeshInstance3D.new()
	sea.name = "Deniz"
	sea.mesh = sphere
	sea.material_override = material
	return sea


## Doğuş için düz bir kara noktası (yön): çimen ya da yaprak örtüsü, 4-20 m yükseklikte, çevresi 30 m içinde
## 3 m'den fazla inip çıkmayan, tercihen `near` yönüne en yakın olanı.
func find_spawn(near := Vector3(0, 0.6, 1)) -> Vector3:
	var best := Vector3.ZERO
	var best_score := -INF
	var gw := grid + 1
	for f in 6:
		for j in range(8, grid - 8, 6):
			for i in range(8, grid - 8, 6):
				var ix := j * gw + i
				var h := heights[f][ix]
				if h < 4 or h > 20 or not types[f][ix] in [0, 1]:
					continue
				var d := vertex_dir(f, i, j)
				var flat := true
				for o in [[-6, 0], [6, 0], [0, -6], [0, 6]]:
					if absf(heights[f][(j + o[1]) * gw + i + o[0]] - h) > 3:
						flat = false
						break
				var score := d.dot(near.normalized())
				if flat and score > best_score:
					best_score = score
					best = d
	return best if best != Vector3.ZERO else Vector3.UP
