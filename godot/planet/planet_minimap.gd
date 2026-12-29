# Gezegenin küçük haritası (sağ üst): eski hud/minimap.gd'yi GENİŞLETİR; oyuncu oku, düşman / iskelet / köylü noktaları ve
# çerçeve oradan. Farkı: dünya düz değil. "Yukarı" karakterin yeri olduğu için her nokta karakterin yüzeyine teğet düzleme
# yatırılır (to_map); zemin navmesh resmi yerine arazi verisinden ekran kartında boyanır (planet_minimap.gdshader), üstüne
# yapıların tabanları çizilir. Hedef harita dışındaysa kenarda dışa bakan bir ok olur. Haritanın yukarısı = ekranın ilerisi.
# planet_walk.tscn'de HUD/Harita'nın betiği olarak takılı.

extends "res://hud/minimap.gd"

const DIAMETER := 110.0 # haritanın çapı (m)
const BLOCKS_EVERY := 0.4 # yapı listesi bu kadar saniyede bir yenilenir
const HOUSE_SIZE := 1.0 # yarı genişliği bundan büyük olanlar dolu çizilir (m); ince uzunlar (duvar, çit) çizgi
const HOUSE := Color(0.13, 0.12, 0.14)
const HOUSE_EDGE := Color(0.62, 0.58, 0.52, 0.9)
const CAVE_LINE := Color(0.55, 0.68, 0.9, 0.9) # mahzenin duvarları
const STAIR_LINE := Color(1.0, 0.8, 0.46, 0.9) # kulenin içi (planet_climb.gd)
const FENCE := Color(0.16, 0.14, 0.13, 0.8)
const GROUND_SHADER := preload("res://planet/planet_minimap.gdshader")
const ROADS := ["d", "c", "f"] # yol ve döşemeler haritada açık renkli: yön bulmaya yarasın
const ROAD_COLOR := Color(0.66, 0.57, 0.44)
const GROUND_DARKEN := 0.75

var planet: Planet
var objects: PlanetObjects
var ground: ShaderMaterial
var houses: Array = [] # [dört köşe (dünya), dolu mu]
var blocks_left := 0.0
var cave := false: # oyuncu mahzende (planet_act3.gd)
	set(value):
		cave = value
		if ground: # mahzende başlanırsa (start_act 7) harita henüz kurulmamış olur
			ground.set_shader_parameter("cave", 1.0 if cave else 0.0)
var up := Vector3.UP
var right := Vector3.RIGHT
var ahead := Vector3.FORWARD


func _process(delta: float) -> void:
	super._process(delta)
	if player == null or camera == null or Planet.active == null:
		return
	if ground == null:
		planet = Planet.active
		objects = player.objects
		make_ground()
	up = player.direction
	right = PlanetMove.tangent(up, camera.global_basis.x)
	ahead = up.cross(right)
	ground.set_shader_parameter("up", up)
	ground.set_shader_parameter("right", right)
	ground.set_shader_parameter("ahead", ahead)
	blocks_left -= delta
	if blocks_left <= 0:
		blocks_left = BLOCKS_EVERY
		collect_houses()


## Zemin: bu düğümün arkasında, gölgelendiricili bir kare. Arazi verisi olduğu gibi iki doku dizisine girer.
func make_ground() -> void:
	var palette := PackedVector3Array()
	for kind: Array in Planet.GROUND:
		var color := ROAD_COLOR if kind[0] in ROADS else Color(kind[2]) * GROUND_DARKEN
		palette.append(Vector3(color.r, color.g, color.b))
	ground = ShaderMaterial.new()
	ground.shader = GROUND_SHADER
	ground.set_shader_parameter("kinds", planet.data_textures()[0])
	ground.set_shader_parameter("heights", planet.data_textures()[1])
	ground.set_shader_parameter("palette", palette)
	ground.set_shader_parameter("radius", float(planet.radius))
	ground.set_shader_parameter("grid", float(planet.grid))
	ground.set_shader_parameter("metres", DIAMETER)
	ground.set_shader_parameter("cave", 1.0 if cave else 0.0)
	var rect := ColorRect.new()
	rect.name = "Zemin"
	rect.material = ground
	rect.show_behind_parent = true
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(rect)


## Haritaya giren yapıların tabanları (PlanetObjects'in engel kutuları)
func collect_houses() -> void:
	houses.clear()
	if objects == null or planet.spiral:
		return
	var here := player.global_position
	for list: Array in objects.blocks.values():
		for box: Array in list:
			var wide := maxf(box[4], box[5])
			if wide < HOUSE_SIZE or (box[0] as Vector3).distance_to(here) > DIAMETER * 0.5 + wide:
				continue
			var x: Vector3 = box[1] * box[4]
			var z: Vector3 = box[2] * box[5]
			houses.append([[box[0] + x + z, box[0] + x - z, box[0] - x - z, box[0] - x + z], minf(box[4], box[5]) >= HOUSE_SIZE])


func to_map(world: Vector3) -> Vector2:
	var offset := world - player.global_position
	return size * 0.5 + Vector2(offset.dot(right), -offset.dot(ahead)) * size.x / DIAMETER


func _draw() -> void:
	if ground == null:
		return
	var center := size * 0.5
	var radius := size.x * 0.5
	var round_edge := PackedVector2Array() # yapılar yuvarlak pencerenin dışına taşmasın
	for i in SEGMENTS:
		round_edge.append(center + Vector2.from_angle(TAU * i / SEGMENTS) * (radius - 2.0))
	for house: Array in houses:
		var corners := PackedVector2Array()
		for corner: Vector3 in house[0]:
			corners.append(to_map(corner))
		if not house[1]:
			var a := (corners[0] + corners[1]) * 0.5 # ince: uzun ekseni boyunca çizgi
			var b := (corners[2] + corners[3]) * 0.5
			if a.distance_to(b) < corners[0].distance_to(corners[1]):
				a = (corners[0] + corners[3]) * 0.5
				b = (corners[1] + corners[2]) * 0.5
			if a.distance_to(center) < radius - 2.0 and b.distance_to(center) < radius - 2.0:
				draw_line(a, b, CAVE_LINE if cave else FENCE, 1.0, true)
			continue
		for shape in Geometry2D.intersect_polygons(corners, round_edge):
			if Geometry2D.triangulate_polygon(shape).is_empty():
				continue # kenara ucu ucuna değen ev: çizilemeyecek kadar ince parça
			draw_colored_polygon(shape, HOUSE)
			shape.append(shape[0])
			draw_polyline(shape, HOUSE_EDGE, 1.0, true)
	if planet.spiral: # kulenin içi: merdivenin iki kenarı
		for edge: float in [planet.spiral.walk.x, planet.spiral.wall]:
			draw_arc(to_map(planet.spiral.at * player.global_position.length()), edge * size.x / DIAMETER, 0, TAU, SEGMENTS, STAIR_LINE, 1.5, true)
	draw_markers(radius)
	draw_arc(center, radius - 1.0, 0, TAU, SEGMENTS, BORDER, 3.0, true)


## Görev hedefi: haritadaysa halka, dışındaysa kenarda o yöne bakan ok
func draw_target(at: Vector2, limit: float) -> void:
	var center := size * 0.5
	if at.distance_to(center) <= limit:
		super.draw_target(at, limit)
		return
	var out := (at - center).normalized()
	var side := Vector2(-out.y, out.x)
	var tip := center + out * (limit + 1.0 + sin(Time.get_ticks_msec() / 250.0))
	draw_colored_polygon(PackedVector2Array([tip, tip - out * 11.0 + side * 6.5, tip - out * 8.0, tip - out * 11.0 - side * 6.5]), TARGET)
