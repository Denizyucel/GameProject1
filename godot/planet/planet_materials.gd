# Gezegenin yapı ve doğa modellerine dokulu (PBR) malzeme takar (gotik sonbahar; dokular godot/textures,
# tools/textures/download_textures.mjs). Modeller (planet/buildings, planet/decor) editörün kendi küçük çizilmiş
# dokularıyla gelir; malzeme adları editörün MATS anahtarları. PlanetDecor.load_mesh her modeli yüklerken apply çağırır:
# adı tabloda olan yüzeyin malzemesi, aynı adın ortak dokulu malzemesiyle değişir (önbellekte tek kopya).
# UV'ler editörün autoUV'sinden: metre / ts (malzemenin eski doku boyu). Dokunun tekrar boyu gerçek boyuyla (SIZE, m;
# Poly Haven'ın verdiği ölçü): uv1_scale = ts / boy. Renk ikiye ayrılır: ton (renk yönü) editörün renginden TINT
# oranında (kırmızı tuğlalı ev ile sarı tuğlalı ev ayrı kalsın); parlaklık büyük ölçüde dokunun kendisinden (editörün
# paleti açık, dokular koyu: tam çekince katedral bembeyaz oluyordu): oranın BRIGHT üssü, BRIGHT_MIN-MAX arası.
# Kaplamayı planet_surface.gdshader çizer: dokunun üstüne kir, yosun, is izi ve geniş lekeler (WEAR). Yaprak kartları
# (LEAVES) planet_leaves.gdshader, ağaçların sürgünleri (SPRAYS) planet_sprays.gdshader, porsuk / çalı gövdeleri (CORES) planet_hedge.gdshader.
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
const GAIN := {"tas_duvar": 0.8, "arduvaz": 0.55, "kabuk": 1.35, "tugla": 0.95, "siva": 0.8, "kapi": 0.8, "tahta": 0.85}
# Editörün rengini soldurma (0: olduğu gibi, 1: gri): tuğla çok kırmızı, taş ve pervazlar mora kaçıyordu
const DULL := {"tugla": 0.45, "tas_duvar": 0.45, "heykel": 0.5, "arduvaz": 0.35, "kapi": 0.3, "kabuk": 0.25}

# Tekrarı kırma (planet_surface.gdshader): [yöntem, dokudaki sıra sayısı, ilk derzin yeri (sıra kesri), sıra / tuğla renk farkı]
# Sıra sayıları dokulardan ölçüldü: doku değişirse yeniden ölçülmeli. Burada olmayan dokular olduğu gibi döşenir.
const BREAK := {
	"tugla": ["ROWS", 12, 0.02, 0.3], "heykel": ["ROWS", 6, -0.04, 0.2], "arduvaz": ["ROWS", 11, 0.06, 0.24],
	"tahta": ["ROWS", 13, 0.5, 0.2], "tas_duvar": ["BLEND"], "siva": ["BLEND"],
}

const SURFACE_SHADER := "res://planet/planet_surface.gdshader"
# Yıpranma: [yosun, kir, kirin yüksekliği (m), is izi, geniş leke]
const WEAR := {
	"tugla": [0.55, 0.65, 1.8, 0.55, 0.45], "tas_duvar": [0.8, 0.6, 1.8, 0.5, 0.45], "arduvaz": [0.75, 0.0, 1.0, 0.35, 0.5],
	"siva": [0.5, 0.6, 1.8, 0.7, 0.35], "tahta": [0.15, 0.4, 0.6, 0.3, 0.35], "kapi": [0.0, 0.5, 0.5, 0.3, 0.2],
	"demir": [0.0, 0.3, 0.4, 0.0, 0.3], "heykel": [0.6, 0.6, 1.2, 0.65, 0.35], "kabuk": [0.9, 0.45, 0.6, 0.0, 0.4],
	"kaya": [0.9, 0.5, 0.25, 0.0, 0.4],
}

# Dokusunu paylaştığı yapılardan farklı yıpranan malzemeler ve tekrar kırmanın yanına eklenen gölgelendirici halleri
const OWN_WEAR := {"mezar": [0.85, 0.7, 0.35, 0.8, 0.45]}
const EXTRA_MODE := {"mezar": "CARVED", "rock": "ROCK", "rockS": "ROCK"} # yazıtlı yüzler (tools/planet/graves.mjs, tools/textures/make_graves.mjs)
const CARVING := "res://textures/mezar/oyma.png"

const BOOK_DIR := "res://textures/kitap/" # tools/textures/make_books.mjs: Hafıza Mahzeni'nin kitapları ve ceviz kitaplıkları
const BOOKS := {"kitap": [1.75, 0.075, "kitap"], "ceviz": [1.5, 0.03, "ceviz"], "cevizK": [0.5, 0.0, "ceviz"]} # [parlaklık, ışıma, çizim; K: rafın içi, gölgede]: mahzenin mavi ışığı kahverengi deriyi karartıyor
const LEAF_DIR := "res://textures/yaprak/" # tools/textures/make_leaves.mjs
const LEAVES := ["lfOak", "lfOak2", "lfMaple", "lfBirch", "lfYew", "lfBush", "lfBeech", "lfDead"]
const SPRAYS := ["dlOak", "dlOak2", "dlMaple", "dlBirch", "dlYew", "dlBare", "dlFern", "dlBush", "dlBeech"] # ağaçların sürgünleri (planet_sprays.gdshader)
# Dolu gövdeler → [yaprak çizimi, içinin rengi, çizimin boyu (m), parlaklığı (1 değilse)]
const CORES := {"lvYew2": ["lfYew", "#141d12", 0.7], "yewCore": ["lfYew", "#141d12", 0.7], "bushCore": ["lfBeech", "#1c130c", 0.34, 0.75], "beechCore": ["lfBeech", "#24170e", 0.36]}

# Pencere camları (planet_glass.gdshader): düz, vitray; LIT: içerisi aydınlık
const GLASS_SHADER := "res://planet/planet_glass.gdshader"
const GLASS := {"glassLit": "LIT", "glassDark": "PLAIN", "stain": "LIT HOLY", "stainDark": "HOLY"}

# Meshy'nin taş heykelleri (tools/planet/statues.mjs; dokuları kendilerinin): [ad, yosun, kir, kirin yüksekliği (m), is izi, geniş leke, renk]
const STATUE_DIR := "res://assets/kit/"
const STATUES := {
	"tasMelek": ["melek", 0.9, 0.0, 1.0, 0.9, 0.5, "#69655b"], "tasOluk": ["oluk-canavari", 0.7, 0.0, 1.0, 0.7, 0.45, "#5f594e"],
	"tasCesme": ["cesme", 0.95, 0.75, 1.0, 0.85, 0.5, "#5d594f"],
}

# Editör malzemesi → [doku, ts (editördeki doku boyu, m), editörün rengi, (varsa) ek parlaklık çarpanı]
# (planet_assets.mjs MATS ve VIC paleti; yalnızca kullanılanlar)
const MAP := {
	"brick": ["tugla", 1.0, "#b8705a"], "brickY": ["tugla", 1.0, "#cdb58c"], "brickD": ["tugla", 1.0, "#7a5144"],
	"stone": ["tas_duvar", 1.8, "#c2b8a8"], "stoneD": ["tas_duvar", 1.8, "#77716a"], "graveS": ["tas_duvar", 1.1, "#9c988e"],
	"slate": ["arduvaz", 1.1, "#8a92a2"], "slateD": ["arduvaz", 1.1, "#666b78"],
	"trim": ["siva", 1.0, "#dccfb8"], "trimD": ["tahta", 1.0, "#2b2b2c"], "trimG": ["tahta", 1.0, "#2e4636"],
	"wood": ["tahta", 1.0, "#5a3f2c"], "door": ["kapi", 1.0, "#5e211d"], "doorG": ["kapi", 1.0, "#223a2c"],
	"mezar": ["siva", 1.0, "#8b877c", 0.9], # mezar taşları
	"iron": ["demir", 1.0, "#1d1d20"], "statue": ["heykel", 1.0, "#cfccc2"],
	"bark": ["kabuk", 2.2, "#4c4234"], "birch": ["kabuk", 1.0, "#ffffff"], "rock": ["kaya", 1.0, "#7d786f"], "rockS": ["kaya", 1.5, "#8a857c", 0.64],
	# Viktorya yapıları (konak, sıra ev, kır evi, kilise, şapel): duvar (taş ya da tuğla), pervaz (taş), çatı
	"vSt0": ["tas_duvar", 2.2, "#8d8a90"], "vSt1": ["tas_duvar", 2.2, "#a8977f"], "vSt2": ["tas_duvar", 2.2, "#6f6d73"],
	"vSt3": ["tugla", 1.4, "#9a5a48"], "vSt4": ["tugla", 1.4, "#b39b76"], "vSt5": ["tas_duvar", 2.2, "#7f8072"],
	"vSt6": ["tas_duvar", 2.2, "#5f5c62"],
	"vTr0": ["heykel", 2.2, "#a39f9f"], "vTr1": ["heykel", 2.2, "#bfb099"], "vTr2": ["heykel", 2.2, "#8a8688"],
	"vTr3": ["heykel", 2.2, "#bdb2a0"], "vTr4": ["heykel", 2.2, "#d3c7b0"], "vTr5": ["heykel", 2.2, "#9c9a8e"],
	"vTr6": ["heykel", 2.2, "#7a7678"],
	# Evlerin ayrıntıları (tools/planet/facades.mjs): sıva, ahşap karkas, boyasız kapı; kesme taş kilise duvarları
	"plaster": ["siva", 1.0, "#cbbd9f"], "timber": ["tahta", 1.0, "#3a2c22"], "doorW": ["kapi", 1.0, "#5a4632"],
	"vPl0": ["siva", 1.0, "#a7a49c"], "vPl1": ["siva", 1.0, "#c2ae8c"], "vPl2": ["siva", 1.0, "#8f8c86"], "vPl3": ["siva", 1.0, "#b09a86"],
	"vPl4": ["siva", 1.0, "#c9b78f"], "vPl5": ["siva", 1.0, "#a3a48c"], "vPl6": ["siva", 1.0, "#86827e"], "lhRed": ["siva", 1.0, "#8e2a22", 0.5],
	"vAs0": ["heykel", 2.2, "#8d8a90"], "vAs1": ["heykel", 2.2, "#a8977f"], "vAs2": ["heykel", 2.2, "#6f6d73"],
	"vAs3": ["heykel", 2.2, "#8f8a82"], "vAs4": ["heykel", 2.2, "#a39678"], "vAs5": ["heykel", 2.2, "#7f8072"],
	"vAs6": ["heykel", 2.2, "#5f5c62"],
	"vRf0": ["arduvaz", 1.2, "#626674"], "vRf1": ["arduvaz", 1.2, "#55505a"], "vRf2": ["arduvaz", 1.2, "#4a4e5a"],
}

static var cache := {} # malzeme adı → Material
static var tree_materials: Array[ShaderMaterial] = [] # görüş penceresi hep açık olanlar: sürgünler ve gövdeler (planet_window.gd ayarlar)
static var averages := {} # doku → ortalama renk (doğrusal)
static var available := -1 # dokular var mı (-1: bakılmadı)
static var missing: Array[String] = [] # rengi bulunamayan dokular
static var shaders := {} # gölgelendiricinin halleri: yöntem + ("cift" / "pencere") → Shader
static var noise: ImageTexture3D
static var enabled := true # kapatılırsa editörün dokuları kalır (karşılaştırma için; modeller yüklenmeden önce)


## Mesh'in tablodaki yüzeylerine dokulu malzeme takar (mesh paylaşılır: bir kez yeterli)
## far: sade ağaç modeli (planet_decor.gd): gövde ve sürgünlerin hafif gölgelendiricisi
static func apply(mesh: Mesh, far := false) -> void:
	if mesh == null or not enabled or not has_textures():
		return
	for i in mesh.get_surface_count():
		var old := mesh.surface_get_material(i)
		if old and old.resource_name in ["fener", "fenerDuvar"]:
			mesh.surface_set_material(i, lamp_material(old))
			continue
		if old and old.resource_name == "gul":
			mesh.surface_set_material(i, rose_material(old))
			continue
		if old and STATUES.has(old.resource_name):
			mesh.surface_set_material(i, statue_material(old.resource_name, old))
			continue
		if old and old.resource_name in ["cesmeSu", "cesmeAkar"]:
			mesh.surface_set_material(i, fountain_water(old.resource_name))
			continue
		if old and GLASS.has(old.resource_name):
			mesh.surface_set_material(i, glass_material(old.resource_name))
			continue
		if old == null or not (MAP.has(old.resource_name) or old.resource_name in LEAVES or old.resource_name in SPRAYS or old.resource_name in BOOKS or CORES.has(old.resource_name)):
			continue
		var material := material_for(old.resource_name, old)
		mesh.surface_set_material(i, far_material(material) if far and material in tree_materials else material)


## Ağaç malzemesinin uzak hali: aynı dokular ve renk, pencere ve kabartma yok
static func far_material(material: ShaderMaterial) -> ShaderMaterial:
	var key := material.resource_name + "_uzak"
	if not cache.has(key):
		var m := material.duplicate() as ShaderMaterial
		m.resource_name = key
		if material.resource_name in SPRAYS:
			if not shaders.has("surgun_uzak"):
				var shader := Shader.new()
				shader.code = (load("res://planet/planet_sprays.gdshader") as Shader).code.replace("//MODE", "#define FAR")
				shaders["surgun_uzak"] = shader
			m.shader = shaders["surgun_uzak"]
		else:
			m.shader = load("res://planet/planet_trunk_far.gdshader")
		cache[key] = m
	return cache[key]


static func glass_material(name: String) -> Material:
	if not cache.has(name):
		var m := ShaderMaterial.new()
		m.resource_name = name
		m.set_meta("mode", GLASS[name])
		m.shader = surface_shader(false, GLASS[name])
		cache[name] = m
	return cache[name]


## Taş heykel: kendi dokusu + oyunun yosunu, kiri ve is izi (öteki taşlarla aynı gölgelendirici)
static func statue_material(name: String, old: Material) -> Material:
	var entry: Array = STATUES[name]
	var path: String = STATUE_DIR + entry[0]
	if not ResourceLoader.exists(path + "_renk.jpg") or not ResourceLoader.exists(TEXTURE_DIR + "siva/color.jpg"):
		return old
	if not cache.has(name):
		var m := ShaderMaterial.new()
		m.resource_name = name
		m.set_meta("mode", "GRAIN")
		m.shader = surface_shader(false, "GRAIN")
		var stone := load(TEXTURE_DIR + "siva/color.jpg") as Texture2D # yağmur izli, çatlaklı
		var mean := average("siva", stone)
		m.set_shader_parameter("grain_map", stone)
		m.set_shader_parameter("grain_mean", Vector3(mean.r, mean.g, mean.b))
		var color_tex := load(path + "_renk.jpg") as Texture2D
		var avg := average(name, color_tex)
		var goal := Color.html(entry[6]).srgb_to_linear()
		m.set_shader_parameter("noise_cube", noise_cube())
		m.set_shader_parameter("albedo_map", color_tex)
		m.set_shader_parameter("normal_map", load(path + "_normal.jpg"))
		m.set_shader_parameter("rough_map", load(path + "_puruz.jpg"))
		m.set_shader_parameter("average", Vector3(avg.r, avg.g, avg.b))
		m.set_shader_parameter("color", Vector3(goal.r / avg.r, goal.g / avg.g, goal.b / avg.b))
		for i in 5:
			m.set_shader_parameter(["moss", "grime", "grime_height", "streaks", "macro"][i], entry[i + 1])
		cache[name] = m
	return cache[name]


## Çeşmenin havuzu ve oluklarından dökülen su (planet_fountain.gdshader)
static func fountain_water(name: String) -> Material:
	if not cache.has(name):
		var m := ShaderMaterial.new()
		m.resource_name = name
		m.shader = Shader.new()
		var code: String = (load("res://planet/planet_fountain.gdshader") as Shader).code
		m.shader.code = code.replace("//MODE", "#define FALLING") if name == "cesmeAkar" else code
		m.set_shader_parameter("noise_cube", noise_cube())
		cache[name] = m
	return cache[name]


## Evlerin duvarına tırmanan gül
static func rose_material(old: Material) -> Material:
	if not ResourceLoader.exists(LEAF_DIR + "gul.png"):
		return old
	if not cache.has("gul"):
		var m := ShaderMaterial.new()
		m.resource_name = "gul"
		m.shader = load("res://planet/planet_roses.gdshader")
		m.set_shader_parameter("drawing", load(LEAF_DIR + "gul.png"))
		m.set_shader_parameter("drawing_normal", load(LEAF_DIR + "gul_normal.png"))
		cache["gul"] = m
	return cache["gul"]


## Gotik sokak lambası: dokular modelin kendisinden; uzak kopyanın dokusu yok, yakındakinin malzemesini kullanır (önce o yüklenir)
## (evlerin kapı fenerleri de onun dokularını: "fenerDuvar")
static func lamp_material(old: Material) -> Material:
	if old.resource_name == "fenerDuvar":
		if not cache.has("fenerDuvar"):
			var wall := lamp_from(load_lamp()).duplicate() as ShaderMaterial
			wall.resource_name = "fenerDuvar"
			wall.shader = Shader.new()
			wall.shader.code = (load("res://planet/planet_lamp.gdshader") as Shader).code.replace("//WALL", "#define WALL //")
			cache["fenerDuvar"] = wall
		return cache["fenerDuvar"]
	return lamp_from(old as BaseMaterial3D)


static func load_lamp() -> BaseMaterial3D:
	var scene := (load("res://assets/kit/fener.glb") as PackedScene).instantiate()
	var mesh := (scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	scene.free()
	return mesh.surface_get_material(0) as BaseMaterial3D


static func lamp_from(from: BaseMaterial3D) -> ShaderMaterial:
	if not cache.has("fener"):
		var m := ShaderMaterial.new()
		m.resource_name = "fener"
		m.shader = load("res://planet/planet_lamp.gdshader")
		m.set_shader_parameter("albedo_map", from.albedo_texture)
		m.set_shader_parameter("orm_map", from.roughness_texture)
		m.set_shader_parameter("normal_map", from.normal_texture)
		cache["fener"] = m
	return cache["fener"]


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
	if not MAP.has(name):
		cache[name] = book_material(name, old) if name in BOOKS else leaf_material(name, old)
		return cache[name]
	var entry: Array = MAP[name]
	var key: String = entry[0]
	if key in missing:
		cache[name] = old # bu doku yok: editörün malzemesi kalır
		return old
	var ts: float = entry[1]
	var dir := TEXTURE_DIR + key + "/"
	var size: Array = SIZE[key]
	var uv_scale := Vector2(ts / size[0], ts / size[1])
	var m := ShaderMaterial.new()
	m.resource_name = name
	var double_sided := old is BaseMaterial3D and (old as BaseMaterial3D).cull_mode == BaseMaterial3D.CULL_DISABLED
	var breaking: Array = BREAK.get(key, [""]) if name != "birch" else [""]
	var mode := (str(breaking[0]) + " " + str(EXTRA_MODE.get(name, ""))).strip_edges()
	if key == "kabuk": # ağaç gövdesi: karakterin önüne girince o da silinir, evlerin penceresinden bağımsız
		m.shader = window_shader()
		tree_materials.append(m)
	else:
		m.shader = surface_shader(double_sided, mode)
		m.set_meta("mode", mode)
	if name == "mezar" and ResourceLoader.exists(CARVING):
		m.set_shader_parameter("carve_map", load(CARVING))
	if breaking.size() > 1:
		m.set_shader_parameter("rows", float(breaking[1]))
		m.set_shader_parameter("row_phase", breaking[2])
		m.set_shader_parameter("row_tint", breaking[3])
	var color_tex := load(dir + "color.jpg") as Texture2D
	var avg := average(key, color_tex)
	m.set_shader_parameter("noise_cube", noise_cube())
	m.set_shader_parameter("normal_scale", uv_scale)
	if name == "birch": # kendi (beyaz, çizgili) rengi, meşe kabuğunun kabartması
		var own := ResourceLoader.exists(LEAF_DIR + "husKabuk.png") # tools/textures/make_leaves.mjs çizer
		m.set_shader_parameter("albedo_map", load(LEAF_DIR + "husKabuk.png") if own else (old as BaseMaterial3D).albedo_texture)
		m.set_shader_parameter("average", Vector3(0.6, 0.57, 0.5))
		m.set_shader_parameter("color", Vector3(0.66, 0.64, 0.6))
		m.set_shader_parameter("normal_scale", Vector2(1.0, 1.0))
	else:
		m.set_shader_parameter("albedo_map", color_tex)
		m.set_shader_parameter("average", Vector3(avg.r, avg.g, avg.b))
		m.set_shader_parameter("color", tone(key, Color.html(entry[2]).srgb_to_linear(), avg) * (float(entry[3]) if entry.size() > 3 else 1.0))
		m.set_shader_parameter("uv_scale", uv_scale)
		m.set_shader_parameter("rough_map", load(dir + "roughness.jpg"))
		if ResourceLoader.exists(dir + "ao.jpg"):
			m.set_shader_parameter("ao_map", load(dir + "ao.jpg"))
	m.set_shader_parameter("normal_map", load(LEAF_DIR + "husKabuk_normal.png") if name == "birch" and ResourceLoader.exists(LEAF_DIR + "husKabuk_normal.png") else load(dir + "normal.jpg"))
	if old is BaseMaterial3D:
		m.set_shader_parameter("metallic", (old as BaseMaterial3D).metallic)
	var wear: Array = OWN_WEAR.get(name, WEAR[key])
	for i in 5:
		m.set_shader_parameter(["moss", "grime", "grime_height", "streaks", "macro"][i], wear[i])
	cache[name] = m
	return m


## Dokunun rengine çarpan: tonu editörün (soldurulmuş) renginden, parlaklığı büyük ölçüde dokudan
static func tone(key: String, target: Color, avg: Color) -> Vector3:
	var lt := luminance(target)
	target = target.lerp(Color(lt, lt, lt), float(DULL.get(key, 0.0)))
	var la := luminance(avg)
	var hue := Color(target.r / lt / maxf(avg.r / la, 0.01), target.g / lt / maxf(avg.g / la, 0.01),
		target.b / lt / maxf(avg.b / la, 0.01))
	var bright := clampf(pow(lt / la, BRIGHT), BRIGHT_MIN, BRIGHT_MAX) * float(GAIN.get(key, 1.0))
	return Vector3(lerpf(1.0, hue.r, TINT), lerpf(1.0, hue.g, TINT), lerpf(1.0, hue.b, TINT)) * bright


## Aynı gölgelendiricinin halleri (ayarlar kodda sabit, her hal ayrı kopya). mode: BREAK'teki yöntem, GLASS'taki tür ya da ""
static func surface_shader(double_sided: bool, mode := "") -> Shader:
	return shader_kind(mode, "cift" if double_sided else "tek")


## Karakterin önünü açan hali (planet_window.gd, planet_library.gd): ayrı gölgelendirici, çünkü piksel silmek bütün yapıları yavaşlatırdı
static func window_shader(mode := "") -> Shader:
	return shader_kind(mode, "pencere")


static func shader_kind(mode: String, kind: String) -> Shader:
	var key := mode + kind
	if not shaders.has(key):
		var code := (load(GLASS_SHADER if mode in GLASS.values() else SURFACE_SHADER) as Shader).code
		if kind != "tek":
			code = code.replace("render_mode cull_back;", "render_mode cull_disabled;" + ("\n#define WINDOW" if kind == "pencere" else ""))
		if mode != "":
			code = code.replace("//MODE", "#define " + "\n#define ".join(mode.split(" ")))
		var shader := Shader.new()
		shader.code = code
		shaders[key] = shader
	return shaders[key]


## Bu malzeme kaplama ya da cam mı; pencereli hali için: window_shader(material.get_meta("mode"))
static func is_surface(material: Material) -> bool:
	return material is ShaderMaterial and material.has_meta("mode")


## Kitaplar ve kitaplık: kendi çizdiğimiz renk, kabartma, gölge / pürüzlülük / metal (yaldız) dokuları
static func book_material(name: String, old: Material) -> Material:
	var file: String = BOOK_DIR + str(BOOKS[name][2])
	if not ResourceLoader.exists(file + ".png"):
		if not "kitap" in missing:
			missing.append("kitap")
			push_warning("Kitap çizimleri yok: node tools/textures/make_books.mjs, sonra godot --headless --path godot --import")
		return old
	var m := ORMMaterial3D.new()
	m.resource_name = name
	m.albedo_texture = load(file + ".png")
	m.normal_enabled = true
	m.normal_texture = load(file + "_normal.png")
	m.orm_texture = load(file + "_orm.png")
	m.albedo_color = Color.WHITE * float(BOOKS[name][0])
	m.emission_enabled = true
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.emission = Color.WHITE * float(BOOKS[name][1])
	m.emission_texture = m.albedo_texture
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


## Yaprak kartı ya da dolu gövde. Çizimler yoksa (make_leaves.mjs çalışmadıysa) editörün malzemesi kalır.
static func leaf_material(name: String, old: Material) -> Material:
	var core: Array = CORES.get(name, [])
	var leaf: String = core[0] if not core.is_empty() else name
	if not ResourceLoader.exists(LEAF_DIR + leaf + ".png"):
		if not "yaprak" in missing:
			missing.append("yaprak")
			push_warning("Yaprak çizimleri yok: node tools/textures/make_leaves.mjs, sonra godot --headless --path godot --import")
		return old
	var m := ShaderMaterial.new()
	m.resource_name = name
	if name in SPRAYS:
		m.shader = load("res://planet/planet_sprays.gdshader")
		tree_materials.append(m)
	else:
		m.shader = load("res://planet/planet_leaves.gdshader" if core.is_empty() else "res://planet/planet_hedge.gdshader")
	m.set_shader_parameter("leaves", load(LEAF_DIR + leaf + ".png"))
	m.set_shader_parameter("leaves_normal", load(LEAF_DIR + leaf + "_normal.png"))
	if leaf in ["lfYew", "dlYew"]: # porsuğun yeşili çok koyu
		m.set_shader_parameter("bright", 2.6)
	if not core.is_empty():
		var inside := Color.html(core[1]).srgb_to_linear()
		m.set_shader_parameter("inside", Vector3(inside.r, inside.g, inside.b))
		m.set_shader_parameter("size", core[2])
		if core.size() > 3:
			m.set_shader_parameter("bright", core[3])
	return m


## Gölgelendiricilerin gürültüsü: 32 x 32 x 32 rastgele sayı (dikişsiz tekrar eder; hep aynı tohum)
static func noise_cube() -> ImageTexture3D:
	if noise == null:
		var random := RandomNumberGenerator.new()
		random.seed = 1837
		var slices: Array[Image] = []
		for z in 32:
			var bytes := PackedByteArray()
			for k in 32 * 32:
				bytes.append(random.randi() % 256)
			slices.append(Image.create_from_data(32, 32, false, Image.FORMAT_R8, bytes))
		noise = ImageTexture3D.new()
		noise.create(Image.FORMAT_R8, 32, 32, 32, false, slices)
	return noise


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
