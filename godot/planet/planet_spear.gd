# Küre gezegende kemik mızrağı: eski mızrağın (effects/bone_spear.gd) kuralları aynen (16 m/sn, 14 m menzil, yolundaki
# her düşmana bir kez 15 hasar, delip geçer, menzil bitince ya da engele çarpınca kırılır, köz izi söner). Kürede:
# - Uçuş yüzeyi izler: yeri bir yönle tutulur (ground_direction), her karede uçuş yönüne teğet ilerler; zeminden
#   yüksekliği sabit (göğüs hizası).
# - Engel: navmesh yerine PlanetMove.open_at (yapı, ağaç gövdesi, deniz) ve önündeki zemin mızrağın yüksekliğini aşarsa.
# - İsabet: düşmana yere paralel uzaklık (yerel yukarı çıkarılır) HIT_RADIUS'tan az.

class_name PlanetSpear
extends "res://effects/bone_spear.gd"

const TRAIL_RISE := 0.6 # izin kıvılcımları yavaşça yukarı süzülür (eskiden dünyanın +Y'si; burada yerel yukarı)

var flight_speed := SPEED
var planet: Planet
var objects: PlanetObjects
var decor: PlanetDecor
var ground_direction := Vector3.UP # mızrağın altındaki yer (gezegenin merkezinden birim yön)


## Sahneye eklendikten sonra: from yönünden (yerden height metre yukarıda), toward (teğet) yönüne fırlat
func launch_on(at: Vector3, toward: Vector3, height: float) -> void:
	ground_direction = at.normalized()
	direction = PlanetMove.tangent(ground_direction, toward)
	height_above_ground = height
	var material := trail.process_material.duplicate() as ParticleProcessMaterial
	material.gravity = ground_direction * TRAIL_RISE
	trail.process_material = material
	place()


func place() -> void:
	global_position = ground_direction * (planet.radius + maxf(planet.height_at(ground_direction), 0.0) + height_above_ground)
	# Mızrak +z boyunca çizildi: uçtuğu yöne çevir (look_at -z'yi hedefe çevirir)
	look_at(global_position - direction, ground_direction)


func _physics_process(delta: float) -> void:
	if broken:
		fade_left -= delta
		light.light_energy = maxf(0.0, light.light_energy - delta * 8.0)
		if fade_left <= 0:
			queue_free()
		return

	var step := flight_speed * delta
	ground_direction = (ground_direction * planet.radius + direction * step).normalized()
	direction = PlanetMove.tangent(ground_direction, direction) # yeni yerde yüzeye yeniden yatır
	travelled += step
	place()

	for victim in targets():
		if victim in already_hit:
			continue
		var to: Vector3 = victim.global_position - global_position
		var flat := to - ground_direction * to.dot(ground_direction)
		if flat.length() <= HIT_RADIUS:
			already_hit.append(victim)
			pierce(victim)

	if travelled >= RANGE or hit_wall():
		break_apart()


## Kimleri deler (Ayna Tayfı'nın mızrağı oyuncuyu ve iskeletlerini: planet_mirror_spear.gd)
func targets() -> Array:
	return get_tree().get_nodes_in_group("dusman")


func pierce(victim: Node3D) -> void:
	PlanetImpact.strike(victim, global_position, direction, 0.3)
	if victim.has_method("jolt"):
		victim.jolt(direction, 0.6)
	victim.hit(global_position - direction, DAMAGE)
	PlanetCamera.shake(0.3)


## Yapı, gövde ya da deniz; ya da önündeki zemin mızrağın uçtuğu yükseklikten yüksek (tepe)
func hit_wall() -> bool:
	if not PlanetMove.open_at(planet, objects, decor, ground_direction):
		return true
	return planet.height_at(ground_direction) > global_position.length() - planet.radius - 0.2
