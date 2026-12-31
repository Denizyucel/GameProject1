# Kayık için yol bulma: PlanetPath'in deniz hali. Kayığın bulunduğu yere teğet, CELL m'lik kaba bir ızgara; derin su açık, kıyı ve sığlık kapalı. Arası dümdüz
# derinse ızgara hiç kurulmaz. Hedef ızgaradan uzaksa ya da kapalıysa ona en yakın yere kadar gidilir.

class_name PlanetSeaPath
extends RefCounted

const CELL := 3.0 # m
const REACH := 120.0 # ızgara kayığın en çok bu kadar uzağına uzanır (m)
const PAD := 45.0
const LOOK := 1.5 # düz çizgi bu aralıkla yoklanır (m)
const SIDE := 1.4 # çizginin iki yanında da bu kadar açık su (m)

var planet: Planet
var up := Vector3.UP
var east := Vector3.RIGHT
var north := Vector3.FORWARD


func deep(at: Vector3) -> bool:
	return planet.height_at(at) < PlanetSail.NAV


func clear(from: Vector3, to: Vector3) -> bool:
	var long := from.distance_to(to) * planet.radius
	var side := from.cross(to).normalized() * SIDE
	for i in range(1, ceili(long / LOOK) + 1):
		var at := from.slerp(to, minf(i * LOOK / long, 1.0)) * planet.radius
		if not deep((at + side).normalized()) or not deep((at - side).normalized()):
			return false
	return true


func spot(cell: Vector2i, low: Vector2) -> Vector3:
	var p := low + (Vector2(cell) + Vector2(0.5, 0.5)) * CELL
	return (up * planet.radius + east * p.x + north * p.y).normalized()


## from'dan to'ya köşeler (başlangıç hariç); yol yoksa boş
func find(from: Vector3, to: Vector3) -> PackedVector3Array:
	if clear(from, to):
		return PackedVector3Array([to])
	up = from
	east = PlanetMove.tangent(from, Vector3.UP)
	north = up.cross(east)
	var goal := Vector2(to.dot(east), to.dot(north)) / maxf(to.dot(up), 0.1) * planet.radius
	goal = goal.limit_length(REACH)
	var low := Vector2(minf(goal.x, 0.0), minf(goal.y, 0.0)) - Vector2(PAD, PAD)
	var high := Vector2(maxf(goal.x, 0.0), maxf(goal.y, 0.0)) + Vector2(PAD, PAD)
	var grid := AStarGrid2D.new()
	var size := Vector2i(((high - low) / CELL).ceil())
	grid.region = Rect2i(Vector2i.ZERO, size)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for y in size.y:
		for x in size.x:
			if not deep(spot(Vector2i(x, y), low)):
				grid.set_point_solid(Vector2i(x, y))
	var start := open_near(grid, Vector2i((-low / CELL).floor()), size)
	var end := open_near(grid, Vector2i(((goal - low) / CELL).floor()), size)
	var points := PackedVector3Array()
	if start.x < 0 or end.x < 0:
		return points
	var cells := grid.get_id_path(start, end, true)
	var here := from
	var k := 0
	while k < cells.size():
		var far := k
		while far + 1 < cells.size() and clear(here, spot(cells[far + 1], low)):
			far += 1
		here = spot(cells[far], low)
		points.append(here)
		k = far + 1
	if points and clear(points[-1], to):
		points.append(to)
	return points


func open_near(grid: AStarGrid2D, cell: Vector2i, size: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_far := INF
	for y in range(maxi(cell.y - 6, 0), mini(cell.y + 7, size.y)):
		for x in range(maxi(cell.x - 6, 0), mini(cell.x + 7, size.x)):
			var far := Vector2(cell).distance_squared_to(Vector2(x, y))
			if far < best_far and not grid.is_point_solid(Vector2i(x, y)):
				best_far = far
				best = Vector2i(x, y)
	return best
