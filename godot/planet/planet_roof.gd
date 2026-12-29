# Zirvenin zemini (planet_summit.gd): bulutların üstünde düz, yuvarlak bir döşeme. planet_spiral.gd'nin yaptığını yapar (Planet.spiral
# doluyken "bu yönde zemin ne kadar yüksek" sorusuna o cevap verir), yalnızca kat yoktur: yarıçapın içi düz, dışı yürünmez.

class_name PlanetRoof
extends PlanetSpiral


func _init(frame: Transform3D, radius: float) -> void:
	super(frame, {"step": 30.0, "rise": 0.0, "every": 1, "count": 12, "walk": [0.0, radius], "wall": radius + 1.0})


func level(_angle: float) -> float:
	return 0.0


func height(direction: Vector3) -> float:
	return OUTSIDE if distance(direction) > walk.y else base / direction.dot(at) - Planet.active.radius


## TPS kamerası girilen kapının içine ve ışınların arkasına geçmesin
func beyond_wall(direction: Vector3) -> bool:
	return distance(direction) > walk.y + 1.1


func follow(_direction: Vector3) -> void:
	pass


## Ortaya uzaklık (m)
func distance(direction: Vector3) -> float:
	return flat(direction).length()


## Yön → döşemedeki (x, z)
func flat(direction: Vector3) -> Vector2:
	var k := base / direction.dot(at)
	return Vector2(direction.dot(x), direction.dot(z)) * k


## Döşemedeki (x, z) ve yükseklik → dünya noktası
func world_point(spot_at: Vector2, high := 0.0) -> Vector3:
	return at * (base + high) + x * spot_at.x + z * spot_at.y


func way(spot_at: Vector2) -> Vector3:
	return world_point(spot_at).normalized()
