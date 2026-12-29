# Küre gezegende köylü: npcs/villager.gd'nin aynısı (bekleme, "!" işareti, oyuncuya dönme); yalnızca yeri ve dönüşü küreye
# uyarlı. Yeri bir yönle tutulur (direction), yerel "yukarı"nın etrafında döner (facing).

class_name PlanetVillager
extends Villager

var planet: Planet
var direction := Vector3.UP
var facing := Vector3.FORWARD
var home_facing := Vector3.FORWARD # ilk baktığı yön; küsünce buna döner


## Gezegene koy (sahneye eklemeden önce): toward noktasına bakar
func place(at: Vector3, toward: Vector3) -> void:
	direction = at.normalized()
	facing = PlanetMove.tangent(direction, toward - direction * planet.radius)
	home_facing = facing


func _enter_tree() -> void:
	apply_transform()


func apply_transform() -> void:
	global_position = direction * (planet.radius + maxf(planet.height_at(direction), 0.0))
	global_basis = PlanetMove.surface_basis(direction, facing)


func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("oyuncu") as Node3D
	if not watches:
		turn(home_facing, TURN_SPEED * 0.4 * delta) # yavaşça sırtını döner
	elif player and player.global_position.distance_to(global_position) < LOOK_RANGE:
		turn(player.global_position - global_position, TURN_SPEED * delta)
	if marker and marker.visible:
		marker.position.y = MARKER_HEIGHT + sin(Time.get_ticks_msec() / 300.0) * 0.08


func turn(toward: Vector3, amount: float) -> void:
	var want := PlanetMove.tangent(direction, toward)
	facing = facing.rotated(direction, facing.signed_angle_to(want, direction) * (1.0 - exp(-amount)))
	apply_transform()


func face_now(point: Vector3) -> void:
	facing = PlanetMove.tangent(direction, point - global_position)
	apply_transform()
