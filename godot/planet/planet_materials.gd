# Gezegenin yapı ve doğa modellerine dokulu (PBR) malzeme takar (gotik sonbahar; dokular godot/textures,
# tools/textures/download_textures.mjs). Modeller (planet/buildings, planet/decor) editörün kendi küçük çizilmiş
# dokularıyla gelir; malzeme adları editörün MATS anahtarları. PlanetDecor.load_mesh her modeli yüklerken apply çağırır:
# adı tabloda olan yüzeyin malzemesi, aynı adın ortak dokulu malzemesiyle değişir (önbellekte tek kopya).
# UV'ler editörün autoUV'sinden: metre / ts (malzemenin eski doku boyu). Dokunun tekrar boyu gerçek boyuyla (SIZE, m;
# Poly Haven'ın verdiği ölçü): uv1_scale = ts / boy. Renk ikiye ayrılır: ton (renk yönü) editörün renginden TINT
# oranında (kırmızı tuğlalı ev ile sarı tuğlalı ev ayrı kalsın); parlaklık büyük ölçüde dokunun kendisinden (editörün
# paleti açık, dokular koyu: tam çekince katedral bembeyaz oluyordu): oranın BRIGHT üssü, BRIGHT_MIN-MAX arası.
# Dokular yoksa hiçbir şey değişmez.

class_name PlanetMaterials

const TEXTURE_DIR := "res://textures/"
const TINT := 0.6
const BRIGHT := 0.35
const BRIGHT_MIN := 0.7
const BRIGHT_MAX := 1.4

# Dokunun bir tekrarının gerçek boyu (m): [yatay, dikey]
const SIZE := {
	"tugla": [1.05, 1.05], "tas_duvar": [2.5, 2.5], "arduvaz": [1.5, 1.5], "siva": [1.8, 1.8], "tahta": [1.8, 1.8],
	"kapi": [1.9, 1.9], "demir": [1.0, 1.0], "heykel": [1.89, 1.89], "kabuk": [1.0, 2.0], "kaya": [3.0, 3.0],
}

# Doku başına ek parlaklık çarpanı (gotik hava: açık gri dokuları koyulaştır)
const GAIN := {"tas_duvar": 0.75, "arduvaz": 0.65}

# Editör malzemesi → [doku, ts (editördeki doku boyu, m), editörün rengi]
# (planet_assets.mjs MATS ve VIC paleti; yalnızca kullanılanlar)
const MAP := {
	"brick": ["tugla", 1.0, "#b8705a"], "brickY": ["tugla", 1.0, "#cdb58c"], "brickD": ["tugla", 1.0, "#7a5144"],
	"stone": ["tas_duvar", 1.8, "#c2b8a8"], "stoneD": ["tas_duvar", 1.8, "#77716a"], "graveS": ["tas_duvar", 1.1, "#9c988e"],
	"slate": ["arduvaz", 1.1, "#8a92a2"], "slateD": ["arduvaz", 1.1, "#666b78"],
	"trim": ["siva", 1.0, "#dccfb8"], "trimD": ["tahta", 1.0, "#2b2b2c"], "trimG": ["tahta", 1.0, "#2e4636"],
	"wood": ["tahta", 1.0, "#5a3f2c"], "door": ["kapi", 1.0, "#5e211d"], "doorG": ["kapi", 1.0, "#223a2c"],
	"iron": ["demir", 1.0, "#1d1d20"], "statue": ["heykel", 1.0, "#cfccc2"],
	"bark": ["kabuk", 1.0, "#4c3a2c"], "rock": ["kaya", 1.0, "#7d786f"], "rockS": ["kaya", 1.3, "#8a857c"],
	# Viktorya yapıları (konak, sıra ev, kır evi, kilise, şapel): duvar (taş ya da tuğla), pervaz (taş), çatı
	"vSt0": ["tas_duvar", 2.2, "#8d8a90"], "vSt1": ["tas_duvar", 2.2, "#a8977f"], "vSt2": ["tas_duvar", 2.2, "#6f6d73"],
	"vSt3": ["tugla", 1.4, "#9a5a48"], "vSt4": ["tugla", 1.4, "#b39b76"], "vSt5": ["tas_duvar", 2.2, "#7f8072"],
	"vSt6": ["tas_duvar", 2.2, "#5f5c62"],
	"vTr0": ["heykel", 2.2, "#a39f9f"], "vTr1": ["heykel", 2.2, "#bfb099"], "vTr2": ["heykel", 2.2, "#8a8688"],
	"vTr3": ["heykel", 2.2, "#bdb2a0"], "vTr4": ["heykel", 2.2, "#d3c7b0"], "vTr5": ["heykel", 2.2, "#9c9a8e"],
	"vTr6": ["heykel", 2.2, "#7a7678"],
	"vRf0": ["arduvaz", 1.2, "#626674"], "vRf1": ["arduvaz", 1.2, "#55505a"], "vRf2": ["arduvaz", 1.2, "#4a4e5a"],
}

static var cache := {} # malzeme adı → StandardMaterial3D
static var averages := {} # doku → ortalama renk (doğrusal)
static var available := -1 # dokular var mı (-1: bakılmadı)
static var missing: Array[String] = [] # rengi bulunamayan dokular
static var enabled := true # kapatılırsa editörün dokuları kalır (karşılaştırma için; modeller yüklenmeden önce)


## Mesh'in tablodaki yüzeylerine dokulu malzeme takar (mesh paylaşılır: bir kez yeterli)
static func apply(mesh: Mesh) -> void:
	if mesh == null or not enabled or not has_textures():
		return
	for i in mesh.get_surface_count():
		var old := mesh.surface_get_material(i)
		if old == null or not MAP.has(old.resource_name):
			continue
		mesh.surface_set_material(i, material_for(old.resource_name, old))


## En az bir yapı dokusu var mı. Eksik olanların malzemesi editörünkü kalır (missing), ötekiler yine dokulu.
static func has_textures() -> bool:
	if available == -1:
		for key in SIZE:
			if not ResourceLoader.exists(TEXTURE_DIR + key + "/color.jpg"):
				missing.append(key)
		available = 0 if missing.size() == SIZE.size() else 1
		if not missing.is_empty():
			push_warning("Yapı dokuları eksik (%s): o malzemeler editörün dokularıyla kalıyor. İndirmek: node tools/textures/download_textures.mjs" % ", ".join(missing))
	return available == 1


## Output'taki durum satırı için: "AÇIK", "AÇIK (eksik: demir)" ya da "KAPALI (...)"
static func status() -> String:
	if not enabled:
		return "KAPALI (kapatıldı)"
	if not has_textures():
		return "KAPALI (dokular yok: godot/textures)"
	return "AÇIK" if missing.is_empty() else "AÇIK (eksik: %s)" % ", ".join(missing)


static func material_for(name: String, old: Material) -> Material:
	if cache.has(name):
		return cache[name]
	var entry: Array = MAP[name]
	var key: String = entry[0]
	if key in missing:
		cache[name] = old # bu doku yok: editörün malzemesi kalır
		return old
	var ts: float = entry[1]
	var dir := TEXTURE_DIR + key + "/"
	var color_tex := load(dir + "color.jpg") as Texture2D
	var m := StandardMaterial3D.new()
	m.resource_name = name
	m.albedo_texture = color_tex
	var target := Color.html(entry[2]).srgb_to_linear()
	var avg := average(key, color_tex)
	var lt := luminance(target)
	var la := luminance(avg)
	var hue := Color(target.r / lt / maxf(avg.r / la, 0.01), target.g / lt / maxf(avg.g / la, 0.01),
		target.b / lt / maxf(avg.b / la, 0.01))
	var bright := clampf(pow(lt / la, BRIGHT), BRIGHT_MIN, BRIGHT_MAX) * float(GAIN.get(key, 1.0))
	m.albedo_color = Color(lerpf(1.0, hue.r, TINT) * bright, lerpf(1.0, hue.g, TINT) * bright, lerpf(1.0, hue.b, TINT) * bright)
	m.normal_enabled = true
	m.normal_texture = load(dir + "normal.jpg")
	m.roughness_texture = load(dir + "roughness.jpg")
	m.roughness = 1.0
	if ResourceLoader.exists(dir + "ao.jpg"):
		m.ao_enabled = true
		m.ao_texture = load(dir + "ao.jpg")
	var size: Array = SIZE[key]
	m.uv1_scale = Vector3(ts / size[0], ts / size[1], 1)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if old is BaseMaterial3D:
		m.metallic = (old as BaseMaterial3D).metallic
		m.cull_mode = (old as BaseMaterial3D).cull_mode
	cache[name] = m
	return m


static func luminance(c: Color) -> float:
	return maxf(0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b, 0.001)


## Dokunun ortalama rengi (doğrusal): yarıya yarıya 4 x 4'e küçültülmüş kopyasından
static func average(key: String, tex: Texture2D) -> Color:
	if averages.has(key):
		return averages[key]
	var img := tex.get_image().duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGB8)
	while img.get_width() > 4 and img.get_height() > 4:
		img.shrink_x2() # her adımda 2 x 2 pikselin ortalaması: sonunda gerçek ortalama
	img.resize(4, 4, Image.INTERPOLATE_BILINEAR)
	var sum := Color(0, 0, 0)
	for y in 4:
		for x in 4:
			var c := img.get_pixel(x, y).srgb_to_linear()
			sum += Color(c.r, c.g, c.b) / 16.0
	averages[key] = sum
	return sum
