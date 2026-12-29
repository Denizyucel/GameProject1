# Yerdeki rün halkası (Sessizlik Manastırı'nın önünde): X altına kemik golemini bağlamış, üstünü altın bir mühürle
# kapatmış. Kapalıyken altın (tehlike), açılınca mavi (özgür ruh) parlar; mühür kırılır. Model dosyası yok: halka yere
# yansıtılan bir çizim (Decal; deseni kodla çizilir, engebeye uyar), mühür kodla kurulan bir madalyon.
# Yukarısı kendi +Y'si; planet_champion.gd koyar.

class_name PlanetRuneCircle
extends Node3D

const RADIUS := 2.6 # m
const DEPTH := 1.6 # Decal kutusunun yüksekliği: engebe bunun içinde kalmalı
const GOLD := Color(1.0, 0.72, 0.25)
const BLUE := Color(0.35, 0.65, 1.0)
const SEAL_HEIGHT := 1.35
const PIXELS := 512
const RUNES := 12
const SEAL_BREAK := preload("res://effects/seal_break.tscn")

static var drawing: ImageTexture # desen: beyaz çizgi, siyah zemin (bir kez çizilir)
static var mask: ImageTexture # aynı desen, saydam zeminli

var ring := Decal.new()
var light := OmniLight3D.new()
var seal := Node3D.new()
var opened := false
var glow := GOLD
var age := 0.0


func _ready() -> void:
	if drawing == null:
		draw_runes()
	ring.texture_albedo = mask
	ring.texture_emission = drawing
	ring.normal_fade = 0.3
	ring.size = Vector3(RADIUS * 2.0, DEPTH, RADIUS * 2.0)
	add_child(ring)
	light.omni_range = 5.0
	light.position.y = 1.0
	add_child(light)
	make_seal()


func _process(delta: float) -> void:
	age += delta
	glow = glow.lerp(BLUE if opened else GOLD, 1.0 - exp(-2.5 * delta))
	ring.modulate = glow
	ring.emission_energy = (1.6 if opened else 1.1) + sin(age * 2.0) * 0.35
	light.light_color = glow
	light.light_energy = 1.3 + sin(age * 2.0) * 0.3
	seal.rotation.y += 0.7 * delta
	seal.position.y = SEAL_HEIGHT + sin(age * 1.6) * 0.06


## Mührü kır: altın kıymıklar saçılır, altındaki ruhlar yükselir, halka maviye döner
func open() -> void:
	opened = true
	seal.visible = false
	PlanetMove.add_effect(get_parent(), SEAL_BREAK.instantiate(), global_position, global_basis.y)


## Kayıttan: çoktan açılmış (efektsiz)
func stand_open() -> void:
	opened = true
	seal.visible = false
	glow = BLUE


## Dik duran altın madalyon: kalın halka ve içinde ince disk
func make_seal() -> void:
	var gold := StandardMaterial3D.new()
	gold.albedo_color = GOLD
	gold.metallic = 0.8
	gold.roughness = 0.3
	gold.emission_enabled = true
	gold.emission = GOLD
	gold.emission_energy_multiplier = 0.45
	var rim := TorusMesh.new()
	rim.inner_radius = 0.36
	rim.outer_radius = 0.48
	var disc := CylinderMesh.new()
	disc.top_radius = 0.4
	disc.bottom_radius = 0.4
	disc.height = 0.05
	var core := TorusMesh.new() # ortadaki anahtar deliğinin çerçevesi
	core.inner_radius = 0.07
	core.outer_radius = 0.13
	for shape: PrimitiveMesh in [rim, disc, core]:
		var part := MeshInstance3D.new()
		part.mesh = shape
		part.material_override = gold
		part.rotation.x = PI / 2
		seal.add_child(part)
	add_child(seal)


## Deseni çiz: iki dış halka, aralarında rün çizgileri, içte bir halka ve iki üçgen (yıldız)
static func draw_runes() -> void:
	var image := Image.create(PIXELS, PIXELS, true, Image.FORMAT_RGBA8)
	image.fill(Color(1, 1, 1, 0))
	for spec: Array in [[0.97, 7], [0.76, 4], [0.5, 4]]:
		var steps := 1500
		for i in steps:
			dot(image, Vector2.from_angle(TAU * i / steps) * spec[0], spec[1])
	var random := RandomNumberGenerator.new()
	random.seed = 7
	for i in RUNES: # her rün: dik bir çizgi ve ondan çıkan iki eğik kol
		var angle := TAU * i / RUNES
		var out := Vector2.from_angle(angle)
		var side := out.orthogonal()
		line(image, out * 0.81, out * 0.93, 5)
		for k in 2:
			var from := out * random.randf_range(0.81, 0.93)
			line(image, from, from + side * (0.055 if random.randf() < 0.5 else -0.055) + out * random.randf_range(-0.04, 0.04), 5)
	for turn in 2:
		for i in 3:
			line(image, Vector2.from_angle(TAU * i / 3 + PI * turn) * 0.76, Vector2.from_angle(TAU * (i + 1) / 3 + PI * turn) * 0.76, 4)
	mask = with_mipmaps(image)
	var black := Image.create(PIXELS, PIXELS, true, Image.FORMAT_RGBA8)
	black.fill(Color.BLACK) # ışıma saydamlığa bakmaz: boş yer siyah olmalı
	black.blend_rect(image, Rect2i(0, 0, PIXELS, PIXELS), Vector2i.ZERO)
	drawing = with_mipmaps(black)


static func with_mipmaps(image: Image) -> ImageTexture:
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## Noktalar -1..1 arasında (1 = halkanın kenarı), kalınlık piksel
static func dot(image: Image, at: Vector2, width: int) -> void:
	var p := Vector2i(((at * 0.98 + Vector2.ONE) * 0.5 * PIXELS).round())
	image.fill_rect(Rect2i(p - Vector2i.ONE * (width / 2), Vector2i.ONE * width), Color.WHITE)


static func line(image: Image, from: Vector2, to: Vector2, width: int) -> void:
	var steps := ceili(from.distance_to(to) * PIXELS * 0.5)
	for i in steps + 1:
		dot(image, from.lerp(to, float(i) / steps), width)
