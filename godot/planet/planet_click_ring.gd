# Gezegende tıklama halkası: ClickRing'in aynısı, yalnızca o noktanın "yukarı"sına göre yere yatırılır.

class_name PlanetClickRing
extends ClickRing


static func spawn(parent: Node, at: Vector3) -> void:
	var ring := PlanetClickRing.new()
	parent.add_child(ring)
	var up := at.normalized()
	ring.global_position = at + up * 0.06
	ring.quaternion = Quaternion(Vector3.UP, up) # halkanın ekseni (y) yüzeyin yukarısına; scale bu dönüşü korur
