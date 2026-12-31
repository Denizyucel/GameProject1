# Gezegen boyunda rota (dünya haritasındaki işarete giden kırmızı şerit): yakın yolu planet_path.gd bulur (en çok 180 m), uzağı bu.
# Arazi verisinin karadaki her ikinci köşesi (~10 m) bir nokta olur, komşu noktalar birbirine bağlanır (deniz ve 45°'den dik yamaç
# bağlanmaz) ve Godot'nun hazır A*'ı (AStar3D: noktalar ve aralarındaki bağlarla çalışan en kısa yol araması) bu ağda en ucuz yolu arar.
# Noktanın "ağırlığı" oradan geçmenin bedeli: yolda 1, yol dışında OFF_ROAD; yapıların içi, duvar dibi ve dik yamaç daha pahalı.
# Tekne de bir yol sayılır: karadan dolaşmak ile tekneye binmekten ucuz olanı seçilir (hikâye Act II'ye tekneyle geçiyor).
# Ağ bir kez kurulur (~88 bin nokta, ~70 MB). Hepsi arka planda çalışır (planet_navigator.gd): sahnedeki düğümlere dokunmaz, yalnızca
# oyun boyunca değişmeyen veriyi (arazi, yapı listesi) okur.

class_name PlanetRoute
extends RefCounted

const STEP := 2 # arazinin kaçıncı köşesinde bir nokta (2 = ~10 m)
const ROADS := PlanetRide.ROAD_TYPES # atın hızlı gittiği yollar
const OFF_ROAD := 1.7 # yol dışında gitmenin bedeli: yol bundan az uzatıyorsa yoldan gidilir
const HOUSE := 10.0 # yapının içi: rota çevresinden dolansın
const WALL := 3.0 # ince uzun engelin (duvar, çit) ya da evin dibi
const WALL_REACH := 1.5 # dibi: engele bu kadar yakın (m)
const SMALL := 1.5 # yarı uzunluğu bundan kısa engeller (lamba, bank, mezar taşı) sayılmaz (m)
const SHORE := 2.0 # iki nokta arası bundan alçaksa su var mı diye sık bakılır (m)
const HILL := 0.3 # bundan dik yamaç pahalılaşır (yükselme / yatay)
const HILL_COST := 2.0
const FERRY_COST := 80.0 # tekneye binmek kaç metre yol yürümeye bedel
const SMOOTH := 3 # ağın 45°'lik zikzakları kaç kez yumuşatılır

var planet: Planet
var objects: PlanetObjects
var ash: Array = [] # Kül Yolu'nun iki ucu (yön): boyalı yolu yok ama yol sayılır (planet_story.gd on_ash_road)
var graph: AStar3D
var walls: Array[PackedByteArray] = [] # yüz başına köşeler: 0 boş, 1 engelin dibi, 2 yapının içi
var build_ms := 0.0
var search_ms := 0.0


func _init(on: Planet, with_objects: PlanetObjects, ash_road: Array) -> void:
	planet = on
	objects = with_objects
	ash = ash_road


## from'dan to'ya rota. ferry: [binilen kıyı, inilen kıyı] ya da boş.
## Sonuç: {points: yönler (ilki from, sonuncusu to), sea: tekneyle geçilen parçanın sırası ya da -1}; yol yoksa points boş.
func find(from: Vector3, to: Vector3, ferry: Array) -> Dictionary:
	if graph == null:
		build()
	var began := Time.get_ticks_usec()
	var best := leg(from, to)
	var points: PackedVector3Array = best[0]
	var sea := -1
	if ferry:
		var first := leg(from, ferry[0])
		var second := leg(ferry[1], to)
		if first[0] and second[0] and first[1] + second[1] + FERRY_COST < best[1]:
			points = first[0]
			sea = points.size() - 1
			points.append_array(second[0])
	search_ms = (Time.get_ticks_usec() - began) / 1000.0
	return {"points": points, "sea": sea}


## Karadan bir parça: [noktalar, bedeli]; yol yoksa [boş, INF]
func leg(from: Vector3, to: Vector3) -> Array:
	var ids := graph.get_id_path(graph.get_closest_point(from * planet.radius), graph.get_closest_point(to * planet.radius))
	if ids.is_empty():
		return [PackedVector3Array(), INF]
	var points := PackedVector3Array()
	var cost := 0.0
	for id in ids:
		var at := graph.get_point_position(id)
		if points:
			cost += at.distance_to(points[-1]) * graph.get_point_weight_scale(id)
		points.append(at)
	for k in SMOOTH:
		var before := points.duplicate()
		for i in range(1, points.size() - 1):
			var soft := (before[i - 1] + before[i] * 2.0 + before[i + 1]) * 0.25
			if not in_house(soft) and planet.height_at(soft) > PlanetMove.SEA_LEVEL:
				points[i] = soft
	for i in points.size():
		points[i] = points[i].normalized()
	# Uçtaki noktalar yerin kendisi değil, en yakın köşe: geri dönüp ona uğramasın
	while points.size() > 1 and from.distance_to(points[1]) < points[0].distance_to(points[1]):
		points.remove_at(0)
	while points.size() > 1 and to.distance_to(points[-2]) < points[-1].distance_to(points[-2]):
		points.remove_at(points.size() - 1)
	points.insert(0, from)
	points.append(to)
	return [points, cost]


# ---- Ağın kurulması ----

func build() -> void:
	var began := Time.get_ticks_usec()
	mark_walls()
	var made := AStar3D.new()
	var row := planet.grid + 1
	var side := planet.grid / STEP + 1
	var spots := PackedInt32Array() # noktanın yüzündeki köşesi; kara değilse -1
	var ids := PackedInt32Array() # iki yüzün ortak kenarındaki köşe tek noktadır
	var shared := {}
	spots.resize(6 * side * side)
	spots.fill(-1)
	ids.resize(6 * side * side)
	for f in 6:
		var heights := planet.heights[f]
		var types := planet.types[f]
		var wall := walls[f]
		for b in side:
			for a in side:
				var n := (f * side + b) * side + a
				ids[n] = n
				var edge := a == 0 or b == 0 or a == side - 1 or b == side - 1
				# Nokta, 2 x 2 köşenin en ucuzunda durur: 5 m'lik yollar 10 m'lik ağda kaybolmasın. Yüzün kenarında tam köşede
				var spot := -1
				var cost := INF
				for k in (1 if edge else STEP * STEP):
					var x := (b * STEP + k / STEP) * row + a * STEP + k % STEP
					if heights[x] < PlanetMove.SEA_LEVEL:
						continue
					var c: float = (1.0 if types[x] in ROADS else OFF_ROAD) * [1.0, WALL, HOUSE][wall[x]]
					if c < cost:
						cost = c
						spot = x
				if spot < 0:
					continue
				spots[n] = spot
				var i := spot % row
				var j := spot / row
				var across := absf(heights[j * row + mini(i + 1, row - 1)] - heights[j * row + maxi(i - 1, 0)])
				var along := absf(heights[mini(j + 1, row - 1) * row + i] - heights[maxi(j - 1, 0) * row + i])
				if Vector2(across, along).length() / (2.0 * planet.cell_m) > PlanetMove.CLIFF:
					spots[n] = -1 # uçurum
					continue
				var at := planet.vertex_dir(f, i, j)
				if edge:
					var key := Vector3i((at * 10000.0).round())
					if shared.has(key):
						ids[n] = shared[key]
						continue
					shared[key] = n
				if not types[spot] in ROADS and on_ash_road(at):
					cost /= OFF_ROAD
				cost *= 1.0 + HILL_COST * maxf(maxf(across, along) / (2.0 * planet.cell_m) - HILL, 0.0)
				made.add_point(n, at * planet.radius, cost)
	for f in 6:
		var heights := planet.heights[f]
		var wall := walls[f]
		for b in side:
			for a in side:
				var n := (f * side + b) * side + a
				if spots[n] < 0:
					continue
				for way: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]:
					if a + way.x < 0 or a + way.x >= side or b + way.y >= side:
						continue
					var m := n + way.y * side + way.x
					if spots[m] < 0 or ids[n] == ids[m]:
						continue
					var middle := (spots[n] / row + spots[m] / row) / 2 * row + (spots[n] % row + spots[m] % row) / 2
					if wall[middle] == 2 and wall[spots[n]] < 2 and wall[spots[m]] < 2:
						continue # iki nokta evin iki yanında
					var here := made.get_point_position(ids[n])
					var there := made.get_point_position(ids[m])
					if absf(heights[spots[n]] - heights[spots[m]]) > here.distance_to(there) * PlanetMove.MAX_SLOPE:
						continue
					if minf(heights[middle], minf(heights[spots[n]], heights[spots[m]])) > SHORE or dry(here, there):
						made.connect_points(ids[n], ids[m])
	graph = made
	build_ms = (Time.get_ticks_usec() - began) / 1000.0


## Alçak kıyıda iki nokta arası kuru mu (karakterin yürüdüğü kuralla): bir köşesi karada bir köşesi suda geçitler var
func dry(from: Vector3, to: Vector3) -> bool:
	for i in range(1, 8):
		if planet.height_at(from.lerp(to, i / 8.0)) < PlanetMove.SEA_LEVEL:
			return false
	return true


## Buraya en yakın köşe bir yapının içinde mi
func in_house(at: Vector3) -> bool:
	var g := planet.grid_pos(at.normalized())
	return walls[int(g.x)][roundi(g.z) * (planet.grid + 1) + roundi(g.y)] == 2


func on_ash_road(at: Vector3) -> bool:
	if ash.is_empty():
		return false
	var side: Vector3 = ash[0].cross(ash[1]).normalized()
	return absf(at.dot(side)) * planet.radius < PlanetStory.ASH_SIDE and ash[0].cross(at).dot(side) > 0.0 and at.cross(ash[1]).dot(side) > 0.0


## Gezegendeki bütün yapıların altında ve dibinde kalan köşeler. Yalnızca oyuncunun çevresindekiler kurulu olduğu için
## listenin kendisi okunur (PlanetObjects.data)
func mark_walls() -> void:
	var row := planet.grid + 1
	for f in 6:
		var empty := PackedByteArray()
		empty.resize(row * row)
		walls.append(empty)
	if objects == null:
		return
	for at in objects.offsets:
		for q in objects.data.decode_s32(at):
			var o := at + 4 + q * PlanetObjects.ITEM
			if not objects.blocking[objects.data[o]]:
				continue
			var m := objects.data.slice(o + 2, o + PlanetObjects.ITEM).to_float32_array()
			if maxf(m[18], m[19]) >= SMALL:
				mark_box(Vector3(m[9], m[10], m[11]), Vector3(m[12], m[13], m[14]), Vector3(m[15], m[16], m[17]), m[18], m[19])


func mark_box(origin: Vector3, x_axis: Vector3, z_axis: Vector3, half_x: float, half_z: float) -> void:
	var row := planet.grid + 1
	var g := planet.grid_pos(origin.normalized())
	var wall := walls[int(g.x)]
	var reach := ceili((Vector2(half_x, half_z).length() + WALL_REACH) / (planet.cell_m * 0.7)) # köşeler yüzün kenarında sıklaşır
	for j in range(maxi(roundi(g.z) - reach, 0), mini(roundi(g.z) + reach + 1, row)):
		for i in range(maxi(roundi(g.y) - reach, 0), mini(roundi(g.y) + reach + 1, row)):
			var away := planet.vertex_dir(int(g.x), i, j) * origin.length() - origin
			var out := maxf(absf(away.dot(x_axis)) - half_x, absf(away.dot(z_axis)) - half_z) # kutunun ne kadar dışında (m)
			if out < WALL_REACH:
				var x := j * row + i
				wall[x] = maxi(wall[x], 2 if out < 0.0 else 1)
	walls[int(g.x)] = wall
