# Küre gezegende hareketli çarpışma: oyuncu, düşmanlar, iskeletler, golem ve köylü birbirinin içinden geçmesin. Eski
# haritadakinin (characters/crowd.gd) küreye uyarlanmışı: her karakter yerde bir daire sayılır; her fizik karesinde herkes
# kendi hareketini yaptıktan sonra üst üste binen ikililer birbirinden itilir. İtme ağırlığa göre paylaşılır: ağır olan az
# kayar (iskeletler oyuncuya yol verir). Kimse yapının, gövdenin ya da denizin içine itilmez; biri kayamıyorsa itmenin
# hepsini öteki alır. planet_world.gd "Kalabalik" düğümü olarak ekler.

class_name PlanetCrowd
extends Node

# Grup → [yarıçap (m), ağırlık]; body_radius / body_weight'i olan (iskelet, golem, Yüzbaşı) kendi ölçüsünü söyler.
# İki yarıçapın toplamı vuruş menzilinden (enemy.ATTACK_RANGE 1.6) küçük kalmalı, yoksa birbirlerine yetişemezler
const BODIES := {
	"oyuncu": [0.4, 4.0],
	"dusman": [0.45, 2.0], # düşmanın boyu (style.size) ile büyür
	"iskelet": [0.35, 1.0],
	"koylu": [0.35, INF], # yerinden oynamaz
	"at": [0.6, 6.0],
}
const ROUNDS := 2 # kalabalıkta bir itme başka bir çakışma yaratabilir; iki tur çoğu zaman yeter
const RANGE := 32.0 # oyuncudan bundan uzaktakiler sayılmaz (m): engeller yalnızca onun çevresinde biliniyor
const SLIDE := 0.25 # itme bu kadar (radyan) yana kaçar: tam karşıdan gelen, önündekinin çevresinden dolanabilsin

var world: Node3D # planet_world.gd


func _ready() -> void:
	process_physics_priority = 100 # herkesin _physics_process'inden sonra


func _physics_process(_delta: float) -> void:
	var bodies := gather()
	for round in ROUNDS:
		for i in bodies.size():
			for j in range(i + 1, bodies.size()):
				separate(bodies[i], bodies[j])
	for body in bodies:
		if body["moved"]:
			body["node"].apply_transform()


func gather() -> Array[Dictionary]:
	var bodies: Array[Dictionary] = []
	for group: String in BODIES:
		for node: Node3D in get_tree().get_nodes_in_group(group):
			if not node.alive or node.global_position.distance_to(world.player.global_position) > RANGE:
				continue # ölüler ve topraktan henüz çıkmamış iskeletler engel değil
			if node == world.player and (node.roll_time >= 0 or node.ride.mounted() or (node.sail and node.sail.aboard())):
				continue # takla atarken düşmanların arasından geçer; atta ve kayıkta yeri onlarındır
			if node is PlanetEnemy and node.reaction.is_down():
				continue # yerde yatıyor: yanına, üstüne basılabilir
			var radius: float = BODIES[group][0]
			var weight: float = BODIES[group][1]
			if group == "dusman":
				radius *= float(node.style["size"])
			if "body_radius" in node:
				radius = node.body_radius
				weight = node.body_weight
			bodies.append({"node": node, "radius": radius, "weight": weight, "moved": false})
	return bodies


func separate(a: Dictionary, b: Dictionary) -> void:
	var node_a: Node3D = a["node"]
	var node_b: Node3D = b["node"]
	var up: Vector3 = node_a.direction
	var distance: float = up.distance_to(node_b.direction) * world.planet.radius
	var needed: float = a["radius"] + b["radius"]
	if distance >= needed:
		return
	# Tam üst üste ise rastgele değil, sabit bir yöne it (her karede başka yöne zıplamasın)
	var away := PlanetMove.tangent(up, (node_b.direction - up) * world.planet.radius) if distance > 0.01 \
			else PlanetMove.tangent(up, Vector3.UP).rotated(up, float(node_a.get_instance_id() % 628) / 100.0)
	away = away.rotated(up, SLIDE)
	var overlap := needed - distance
	var share := 0.5 # a'nın payı
	if is_inf(a["weight"]) or is_inf(b["weight"]):
		share = 0.0 if is_inf(a["weight"]) else 1.0
	else:
		share = b["weight"] / (a["weight"] + b["weight"])
	var left := 0.0 # a'nın kayamadığı
	if share > 0.0 and not push(a, -away * overlap * share):
		left = share
	if share < 1.0 and not push(b, away * overlap * (1.0 - share + left)) and left == 0.0:
		push(a, -away * overlap * (1.0 - share))
	stop_if_occupied(a, b, needed)
	stop_if_occupied(b, a, needed)


## Karakteri yüzeyde kaydır; varacağı yer kapalıysa kaydırmaz (false)
func push(body: Dictionary, by: Vector3) -> bool:
	if is_inf(body["weight"]):
		return false
	var node: Node3D = body["node"]
	var next: Vector3 = (node.direction * world.planet.radius + by).normalized()
	if not PlanetMove.open_at(world.planet, world.objects, world.decor, next):
		return false
	node.direction = next
	body["moved"] = true
	return true


## Oyuncu yerinden oynamayan birinin (köylü) durduğu yere yürümek istiyorsa yanına gelince dursun, yerinde koşmasın
func stop_if_occupied(who: Dictionary, other: Dictionary, needed: float) -> void:
	var node: Node3D = who["node"]
	if node != world.player or not is_inf(other["weight"]) or node.holding or node.target == Vector3.ZERO:
		return
	if node.target.distance_to(other["node"].direction) * world.planet.radius < needed:
		node.target = Vector3.ZERO
		node.path.clear()
