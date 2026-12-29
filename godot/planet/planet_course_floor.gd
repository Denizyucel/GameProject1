# Deneme parkurunun zemini (planet_course.gd): denizin üstünde düz, dikdörtgen bir döşeme; kuzey şeridinde yokuş, sahanlık ve
# merdiven. planet_roof.gd gibi Planet.spiral yerine geçer: "bu yönde zemin ne kadar yüksek" sorusuna o cevap verir.
# Merdivende iki ayrı yükseklik var: height (yürünen: basamak uçlarından geçen düz eğim, oyundaki bütün merdivenler gibi) ve
# seen (görünen basamağın üstü). Aradaki fark ayağın basamağa ne kadar battığı / havada kaldığıdır (motion_meter.gd ölçer).
# Yerler hep (x, z) metre: parkurun ortasından, +x doğu, +z güney.

class_name PlanetCourseFloor
extends PlanetRoof

const HALF := Vector2(26, 17) # yarı boyu (m)
const LANE_Z := -12.0 # yokuş ve merdivenin şeridi
const LANE_HALF := 2.0
const HIGH := 2.4 # sahanlığın yüksekliği
const RAMP := [16.0, 8.0] # x: dibi, tepesi (8 m'de 2,4 m: ~17°)
const STAIRS := [0.0, -4.8] # x: tepesi, dibi
const STEPS := 12 # basamak: 20 cm yüksek, 40 cm derin


func _init(frame: Transform3D) -> void:
	super(frame, HALF.length())
	near = cos((HALF.length() + 3.0) / base)


func height(direction: Vector3) -> float:
	var p := flat(direction)
	if absf(p.x) > HALF.x or absf(p.y) > HALF.y:
		return OUTSIDE
	return (base + lift(p)) / direction.dot(at) - Planet.active.radius


## Yürünen zeminin döşemeden yüksekliği
func lift(p: Vector2) -> float:
	if absf(p.y - LANE_Z) > LANE_HALF or p.x > RAMP[0] or p.x < STAIRS[1]:
		return 0.0
	if p.x > RAMP[1]:
		return HIGH * (RAMP[0] - p.x) / (RAMP[0] - RAMP[1])
	if p.x < STAIRS[0]:
		return HIGH * (p.x - STAIRS[1]) / (STAIRS[0] - STAIRS[1])
	return HIGH


## Görünen zeminin yüksekliği (merdivende basamağın üstü)
func seen(p: Vector2) -> float:
	var high := lift(p)
	if absf(p.y - LANE_Z) <= LANE_HALF and p.x < STAIRS[0] and p.x > STAIRS[1]:
		return ceilf(high / HIGH * STEPS) * HIGH / STEPS
	return high


func tread(direction: Vector3) -> Vector2:
	var p := flat(direction)
	if absf(p.y - LANE_Z) > LANE_HALF or p.x >= STAIRS[0] or p.x <= STAIRS[1]:
		return Vector2.ZERO
	return Vector2(seen(p) - lift(p), HIGH / STEPS)


func beyond_wall(_direction: Vector3) -> bool:
	return false


## Dünya noktasının görünen zeminden yüksekliği (m)
func above(point: Vector3) -> float:
	var p := Vector2(point.dot(x), point.dot(z))
	return point.dot(at) - base - seen(p)


## (x, z) → yön; yükseklik de hesaba katılır (yokuşun tepesinde birkaç cm kaymasın)
func way(spot_at: Vector2) -> Vector3:
	return world_point(spot_at, lift(spot_at)).normalized()
