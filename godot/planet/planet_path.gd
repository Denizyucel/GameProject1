# Küre gezegende yol bulma. Godot'nun navmesh'i +Y yukarı varsayar, kürede çalışmaz; onun yerine her yol isteğinde
# karakterin bulunduğu yere teğet (yere yatırılmış) düz bir ızgara kurulur ve Godot'nun hazır A*'ı (AStarGrid2D) çalıştırılır.
# - Izgara: başlangıç ile hedefi kapsayan kare + PAD pay, hücre CELL m (en çok MAX_SIZE m kenar). Yerel düzlem koordinatı
#   (x, z) ile küre yönü arasında editörün "stamp"indeki dönüşüm: yön = normalize(U x R + E x x + Z x z).
# - Kapalı hücreler: yapıların engel kutuları (PlanetObjects.blocks; editörün oyun kipindeki kural, kutu + 0.35 m), ağaç
#   gövdeleri (PlanetDecor.trunks, 0.55 m), deniz (zemin 0.15 m'den alçak) ve 45°'den dik yamaç.
# - Bulunan hücre yolu "görüş hattı" ile düzleştirilir: aradaki hücreler kapalı değilse köşe atlanır (gereksiz zikzak olmasın).
# Hedef kapalıysa (binanın içine tıklandı) hedefe en yakın açık hücreye gidilir.

class_name PlanetPath
extends RefCounted

const CELL := 0.5 # m
const PAD := 30.0 # başlangıç / hedef kutusunun çevresine eklenen pay (dolanmak için yer: sıra evlerin arkasına
# ancak aradaki seyrek boşluklardan girilir)
const MAX_SIZE := 180.0 # ızgara kenarı en çok (m): çok uzağa tıklanınca ızgara bununla sınırlı
const HEIGHT_STEP := 2.0 # zemin yüksekliği bu aralıkla örneklenir (arazi verisi zaten ~5 m'lik karelerde)
const SPIRAL_PAD := 4.0 # kulenin içindeki merdivende: dar ve kıvrık, küçük ızgara sık örnek
const SPIRAL_STEP := 0.5
const SEA_LEVEL := 0.15
const MAX_SLOPE := 1.0
const MARGIN := 0.35 # yapı kutusunun çevresine (PlanetObjects.MARGIN ile aynı)
const TRUNK := 0.55 # ağaç gövdesi (PlanetDecor.TRUNK_REACH ile aynı)
# Izgara hücrenin yalnızca ortasına bakar; karakterin adım denetimi gerçek kutuya. Yol bir köşeyi sıyırınca karakter
# "kapalı" deyip durmasın diye engeller ızgarada bu kadar fazladan şişirilir (yarım hücre köşegeni ~0.35 m)
const SAFETY := 0.3
# Başlangıcın bu kadar çevresi hep açık sayılır: karakter gerçekte orada duruyor, ama şişirilmiş payın içinde kalabilir;
# o zaman "en yakın açık hücre" evlerin arasındaki kapalı bir cep olabiliyordu. Gerçek çarpışmayı adım denetimi yapar.
const START_CLEAR := 1.0

var planet: Planet
var up: Vector3 # ızgaranın merkezindeki "yukarı" (başlangıç yönü)
var east: Vector3
var north: Vector3
var origin := Vector2.ZERO # ızgaranın (0, 0) hücresinin yerel düzlemdeki köşesi (m)
var size := Vector2i.ZERO
var grid := AStarGrid2D.new()
var solid := PackedByteArray()
var last_ms := 0.0 # son yol aramasının süresi (deneme için)


func _init(on: Planet) -> void:
	planet = on


## Yerel düzlemdeki (x, z) noktanın küredeki yönü
func dir_at(x: float, z: float) -> Vector3:
	return (up * planet.radius + east * x + north * z).normalized()


## Küre yönünün yerel düzlemdeki (x, z)'si
func local(d: Vector3) -> Vector2:
	var k := d.dot(up)
	return Vector2(d.dot(east), d.dot(north)) / k * planet.radius


func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(floori((p.x - origin.x) / CELL), floori((p.y - origin.y) / CELL))


func center_of(c: Vector2i) -> Vector2:
	return origin + (Vector2(c) + Vector2(0.5, 0.5)) * CELL


func is_solid(c: Vector2i) -> bool:
	if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y:
		return true
	return solid[c.y * size.x + c.x] != 0


## from'dan to'ya yol: köşe yönleri (başlangıç hariç, son eleman hedef). Yol yoksa boş.
func find(from: Vector3, to: Vector3, objects: PlanetObjects, decor: PlanetDecor) -> PackedVector3Array:
	var t0 := Time.get_ticks_usec()
	up = from.normalized()
	east = Vector3.UP.cross(up)
	if east.length() < 0.1:
		east = Vector3.RIGHT.cross(up)
	east = east.normalized()
	north = up.cross(east)
	var goal := local(to)
	var pad := PAD if planet.spiral == null else SPIRAL_PAD
	var low := Vector2(minf(0, goal.x), minf(0, goal.y)) - Vector2(pad, pad)
	var high := Vector2(maxf(0, goal.x), maxf(0, goal.y)) + Vector2(pad, pad)
	if planet.spiral: # yol ortadaki boşluğun çevresinden dolanır: halkanın tamamı ızgarada olsun
		var middle := local(planet.spiral.at)
		var reach := Vector2.ONE * (planet.spiral.walk.y + 1.0)
		low = middle - reach
		high = middle + reach
	# Çok uzak hedef: ızgarayı başlangıç çevresinde sınırla, hedef ızgaranın kenarına çekilir
	var limit := MAX_SIZE / 2.0
	low = low.clamp(Vector2(-limit, -limit), Vector2(limit, limit))
	high = high.clamp(Vector2(-limit, -limit), Vector2(limit, limit))
	origin = low
	size = Vector2i(ceili((high.x - low.x) / CELL), ceili((high.y - low.y) / CELL))
	solid = PackedByteArray()
	solid.resize(size.x * size.y)
	mark_terrain()
	if objects:
		mark_boxes(objects)
	if decor:
		mark_trunks(decor)
	var near := ceili(START_CLEAR / CELL)
	var s0 := cell_of(Vector2.ZERO)
	for j in range(maxi(s0.y - near, 0), mini(s0.y + near + 1, size.y)):
		for i in range(maxi(s0.x - near, 0), mini(s0.x + near + 1, size.x)):
			var c := center_of(Vector2i(i, j))
			# Yalnızca şişirilmiş pay açılır; dibindeki gerçek engel (ör. mezar taşı) kapalı kalır, yoksa yol içinden geçiyordu
			if c.length() < START_CLEAR and PlanetMove.open_at(planet, objects, decor, dir_at(c.x, c.y)):
				solid[j * size.x + i] = 0

	grid.region = Rect2i(Vector2i.ZERO, size)
	grid.cell_size = Vector2.ONE
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	grid.fill_solid_region(grid.region, false) # boyu aynı kalınca önceki aramanın engelleri duruyordu
	for j in size.y:
		for i in size.x:
			if solid[j * size.x + i]:
				grid.set_point_solid(Vector2i(i, j))

	var start := cell_of(Vector2.ZERO)
	var end := cell_of(goal.clamp(low, high - Vector2(0.01, 0.01)))
	if is_solid(start):
		start = nearest_open(start) # karakter bir kutunun payına girmiş olabilir: en yakın açık hücreden başla
	if is_solid(end):
		end = nearest_open(end)
	var result := PackedVector3Array()
	if start.x < 0 or end.x < 0:
		last_ms = (Time.get_ticks_usec() - t0) / 1000.0
		return result
	var cells := grid.get_id_path(start, end, true)
	if cells.is_empty():
		last_ms = (Time.get_ticks_usec() - t0) / 1000.0
		return result
	# Görüş hattıyla düzleştir: bulunduğun köşeden ileri doğru, görüş kesilene kadar hücre atla (sondan geriye taramak
	# uzun yollarda milyonlarca denetim ediyordu)
	var points: Array[Vector2] = []
	var here := Vector2.ZERO
	var k := 0
	while k < cells.size() - 1:
		var far := k + 1
		for m in range(k + 2, cells.size()):
			if not clear_line(here, center_of(cells[m])):
				break
			far = m
		here = center_of(cells[far])
		points.append(here)
		k = far
	# Son nokta: hedef açıksa tam tıklanan yer, kapalıysa en yakın açık hücrenin ortası
	if not points.is_empty() and end == cell_of(goal) and clear_line(points[points.size() - 2] if points.size() > 1 else Vector2.ZERO, goal):
		points[points.size() - 1] = goal
	for p in points:
		result.append(dir_at(p.x, p.y))
	last_ms = (Time.get_ticks_usec() - t0) / 1000.0
	return result


## İki nokta arasındaki düz çizgi kapalı hücreye değiyor mu (çeyrek hücre aralıkla bakılır)
func clear_line(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / (CELL * 0.25))
	for i in range(1, n + 1):
		if is_solid(cell_of(a.lerp(b, float(i) / n))):
			return false
	return true


## Halka halka genişleyerek en yakın açık hücre; yoksa (-1, -1)
func nearest_open(c: Vector2i) -> Vector2i:
	for r in range(1, 40):
		var best := Vector2i(-1, -1)
		var best_d := INF
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var q := c + Vector2i(dx, dy)
				if not is_solid(q) and Vector2(dx, dy).length() < best_d:
					best_d = Vector2(dx, dy).length()
					best = q
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)


## Deniz ve dik yamaç: yükseklik HEIGHT_STEP aralıkla örneklenir, hücreler bu örneklerin karesine göre işaretlenir
func mark_terrain() -> void:
	var gap := HEIGHT_STEP if planet.spiral == null else SPIRAL_STEP
	var per := int(gap / CELL) # bir örnek karesinde kaç hücre
	var nx := size.x / per + 2
	var nz := size.y / per + 2
	var heights := PackedFloat32Array()
	heights.resize(nx * nz)
	for b in nz:
		for a in nx:
			heights[b * nx + a] = planet.height_at(dir_at(origin.x + a * gap, origin.y + b * gap))
	for b in nz - 1:
		for a in nx - 1:
			var h00 := heights[b * nx + a]
			var h10 := heights[b * nx + a + 1]
			var h01 := heights[(b + 1) * nx + a]
			var h11 := heights[(b + 1) * nx + a + 1]
			var steep := maxf(maxf(absf(h10 - h00), absf(h01 - h00)), maxf(absf(h11 - h10), absf(h11 - h01))) / gap > MAX_SLOPE
			steep = steep or Vector2(h10 + h11 - h00 - h01, h01 + h11 - h00 - h10).length() / (2.0 * gap) > PlanetMove.CLIFF
			var wet := minf(minf(h00, h10), minf(h01, h11)) < SEA_LEVEL
			if steep or wet:
				fill(a * per, b * per, per, per)


func fill(i0: int, j0: int, w: int, h: int) -> void:
	for j in range(maxi(j0, 0), mini(j0 + h, size.y)):
		for i in range(maxi(i0, 0), mini(i0 + w, size.x)):
			solid[j * size.x + i] = 1


## Yapı kutuları: döndürülmüş dikdörtgen (kutu + pay), yerel düzleme izdüşürülüp içindeki hücreler kapanır
func mark_boxes(objects: PlanetObjects) -> void:
	var middle := origin + Vector2(size) * CELL / 2.0
	var reach := Vector2(size).length() * CELL / 2.0
	for list: Array in objects.blocks.values():
		for box: Array in list:
			var c := local((box[0] as Vector3).normalized())
			var hx: float = box[4] + MARGIN + SAFETY
			var hz: float = box[5] + MARGIN + SAFETY
			if c.distance_to(middle) > reach + hx + hz:
				continue
			var ax := Vector2((box[1] as Vector3).dot(east), (box[1] as Vector3).dot(north)).normalized()
			var az := Vector2((box[2] as Vector3).dot(east), (box[2] as Vector3).dot(north)).normalized()
			var half := absf(ax.x) * hx + absf(az.x) * hz # kutunun yerel düzlemdeki yatay yarı genişliği
			var half_z := absf(ax.y) * hx + absf(az.y) * hz
			var lo := cell_of(c - Vector2(half, half_z))
			var hi := cell_of(c + Vector2(half, half_z))
			for j in range(maxi(lo.y, 0), mini(hi.y + 1, size.y)):
				for i in range(maxi(lo.x, 0), mini(hi.x + 1, size.x)):
					var rel := center_of(Vector2i(i, j)) - c
					if absf(rel.dot(ax)) < hx and absf(rel.dot(az)) < hz:
						solid[j * size.x + i] = 1


func mark_trunks(decor: PlanetDecor) -> void:
	var reach := TRUNK + SAFETY
	var r := ceili(reach / CELL)
	for list: PackedVector3Array in decor.trunks.values():
		for trunk in list:
			if trunk.dot(up) < 0.99:
				continue
			var c := local(trunk)
			var cc := cell_of(c)
			if cc.x < -r or cc.y < -r or cc.x > size.x + r or cc.y > size.y + r:
				continue
			for j in range(maxi(cc.y - r, 0), mini(cc.y + r + 1, size.y)):
				for i in range(maxi(cc.x - r, 0), mini(cc.x + r + 1, size.x)):
					if center_of(Vector2i(i, j)).distance_to(c) < reach:
						solid[j * size.x + i] = 1
