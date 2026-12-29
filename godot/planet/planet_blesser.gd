# Kutsayan: X'in altın rahibi (Act II). Kendisi vurmaz: çevresindeki altın halkada (RANGE) duran düşmanları altın ışık
# zincirleriyle kutsar. O ayaktayken onların mührü kırılmaz (planet_enemy.gd hit): canları bitecekken altın parlarlar ve
# MEND_TIME içinde yarıya kadar dolarlar. İki çıkış: önce Kutsayan'ın mührünü kırmak ya da düşmanı halkanın dışına çekmek.
# Vurulunca kutsadıkları kızar (uzaktan mızrakla avlanmasın); biri yaklaşınca evinden LEASH'ten fazla uzaklaşmadan kaçar;
# kılıç yiyince COWER boyunca yerinde kalır (hep kaçınca onu indirmek 50 sn sürüyordu).
# Mührü kırılınca zincirler söner, kutsadıkları bir an sersemler.
# Duruşu: "dua" (spell11'in kolların göğe açıldığı anı, ileri geri yavaşça oynatılır). Cüppesi bacak kemiklerine bağlı: beklerken
# ve dua ederken bacaklar dik tutulur (freeze_legs), yoksa kumaş açılıp içi görünüyordu.

class_name PlanetBlesser
extends PlanetEnemy

## Bir düşmanın mührünü kurtardı
signal saved(enemy: PlanetEnemy)

const STYLE := {"name": "Kutsayan", "health": 60.0, "damage": 0.0, "size": 1.12, "chase": "walk", "chase_speed": 1.6,
	"attack_speed": 1.0, "cooldown": 1.0, "taunts": false}
const FILE := "res://assets/enemies/kutsayan.glb"
const RANGE := 9.0 # kutsama halkasının yarıçapı (m)
const MEND_TO := 0.5 # kurtardığının canını buraya kadar doldurur (0..1)
const MEND_TIME := 1.2 # sn
const SHY := 4.5 # biri bu kadar yaklaşınca kaçar (m)
const LEASH := 6.0 # evinden en fazla bu kadar uzaklaşır (m)
const COWER := 2.5 # sn
const DAZE := 1.3 # mührü kırılınca kutsadıkları bu kadar sersemler (sn)
const SCAN := 0.25
const DUA_AT := 0.5 # spell11'in bu anı (0..1)
const CHAIN_SHADER := preload("res://planet/planet_chain.gdshader")
const HAND_HEIGHT := 2.5 # zincirler buradan çıkar (m)
const CHEST := 1.25
const RING_DEPTH := 8.0 # halkanın zemine yansıtma derinliği (engebe için, m)

static var chain_mesh: QuadMesh

var flock: Array[PlanetEnemy] = [] # şu an kutsadıkları
var chains := {} # düşman → zinciri
var scan_left := 0.0
var flee_left := 0.0
var cower_until := 0.0
var ring: Decal


func _ready() -> void:
	custom_style = STYLE.duplicate()
	own_animations = true
	var first := not kits.has(FILE)
	super._ready()
	if first:
		for clip: String in ["idle", "dua"]:
			RigAnimations.freeze_legs(animation_player.get_animation("hareket/" + clip), skeleton)
	idle_animation = "hareket/idle"
	var light := OmniLight3D.new()
	light.name = "AltinIsik"
	light.light_color = BLESSED_GOLD
	light.light_energy = 1.3
	light.omni_range = 7.0
	light.position.y = 2.6
	add_child(light)
	ring = Decal.new()
	ring.texture_albedo = PlanetBoss.ring_texture(0.88, Color(BLESSED_GOLD, 0.0), Color(BLESSED_GOLD, 0.7), Color(BLESSED_GOLD, 0.0))
	ring.texture_emission = PlanetBoss.ring_texture(0.88, Color.BLACK, BLESSED_GOLD, Color.BLACK) # ışımada boş yer siyah olmalı
	ring.emission_energy = 0.7
	ring.normal_fade = 0.5
	ring.size = Vector3(RANGE * 2.0, RING_DEPTH, RANGE * 2.0)
	add_child(ring)


func model_file() -> String:
	return FILE


func gold_tint() -> Color:
	return Color(1.12, 1.1, 1.02) # cüppesi zaten fildişi: fazlası bembeyaz yapıyordu


func animation_list() -> Array:
	return super() + [["dua", "res://assets/animations/spell/spell11.fbx", "mixamo_com", false]]


func _physics_process(delta: float) -> void:
	update_flash()
	if not alive:
		update_death(delta)
		return
	if player == null:
		player = get_tree().get_first_node_in_group("oyuncu")
		return
	scan_left -= delta
	if scan_left <= 0:
		scan_left = SCAN
		gather()
	for enemy in flock:
		if is_instance_valid(enemy) and enemy.alive and now() - enemy.saved_at < MEND_TIME:
			var full: float = enemy.style["health"]
			enemy.health = maxf(enemy.health, minf(enemy.health + full * MEND_TO / MEND_TIME * delta, full * MEND_TO))
	if stun_time > 0:
		stun_time -= delta
		goal = Vector3.ZERO
		pray()
		return
	flee(delta)


## Halkanın içindekileri kutsa, çıkanları bırak
func gather() -> void:
	var inside: Array[PlanetEnemy] = []
	for node in get_tree().get_nodes_in_group("dusman"):
		var enemy := node as PlanetEnemy
		if enemy == null or enemy is PlanetBlesser or enemy is PlanetCaptain or not enemy.alive or ground_distance(enemy.global_position) > RANGE:
			continue
		if not enemy.is_blessed():
			enemy.blesser = self
		if enemy.blesser == self:
			inside.append(enemy)
	for enemy in flock:
		if is_instance_valid(enemy) and enemy not in inside and enemy.blesser == self:
			enemy.blesser = null
	flock = inside


## Yaklaşan varsa ondan uzağa, evinin çevresinde kalarak; yoksa ya da köşeye sıkıştıysa dua eder
func flee(delta: float) -> void:
	flee_left -= delta
	if flee_left <= 0:
		flee_left = CHASE_REPATH
		var threat := nearest_threat()
		if threat or patrol.is_empty() or flock_fights():
			goal = Vector3.ZERO
		if threat and now() >= cower_until:
			var away := PlanetMove.tangent(direction, global_position - threat.global_position)
			for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4]:
				var spot := (direction * planet.radius + away.rotated(direction, turn) * 1.5).normalized()
				if spot.distance_to(home_direction) * planet.radius <= LEASH and PlanetMove.open_at(planet, objects, decor, spot):
					goal = spot
					break
	if goal == Vector3.ZERO:
		var threat := nearest_threat()
		if threat:
			face(threat.global_position - global_position, delta)
		elif not patrol.is_empty() and not flock_fights() and global_position.distance_to(player.global_position) < PATROL_RANGE:
			animation_player.speed_scale = 1.0
			walk_patrol(delta) # alay: kutsadıkları çevresinde, birlikte yürürler
			return
		pray()
		return
	if nearest_threat() == null and not patrol.is_empty(): # alay yürüyüşü
		walk_patrol(delta)
		return
	animation_player.speed_scale = 1.0
	move("walk", style["chase_speed"], delta)


func flock_fights() -> bool:
	return flock.any(func(enemy: PlanetEnemy) -> bool: return is_instance_valid(enemy) and enemy.alive and enemy.chasing)


func nearest_threat() -> Node3D:
	var best: Node3D = null
	var nearest := SHY
	for node: Node3D in get_tree().get_nodes_in_group("iskelet") + [player]:
		if node.alive and ground_distance(node.global_position) < nearest:
			nearest = ground_distance(node.global_position)
			best = node
	return best


## Kolları göğe açık: animasyonun ortasında yavaşça ileri geri
func pray() -> void:
	var length := animation_player.get_animation("hareket/dua").length
	if current != "hareket/dua":
		play("hareket/dua")
		animation_player.seek(length * DUA_AT, true)
	elif absf(animation_player.current_animation_position - length * DUA_AT) > 0.5:
		animation_player.seek(length * DUA_AT, true)
	animation_player.speed_scale = cos(now() * 1.1) * 0.22


## Yere serilmez: vurulunca olduğu yerde büzülür (cower_until)
func reacts() -> bool:
	return false


func hardens() -> bool:
	return false


func hit(from: Vector3, damage: float) -> bool:
	for enemy in flock:
		if is_instance_valid(enemy):
			enemy.angry_until = enemy.now() + ANGER_TIME
	if damage >= STUN_MIN_DAMAGE:
		cower_until = now() + COWER
		flee_left = 0.0
	return super(from, damage)


## Kutsadığı birinin mührü kırılacaktı (planet_enemy.gd hit)
func on_saved(enemy: PlanetEnemy) -> void:
	if chains.has(enemy):
		var chain: MeshInstance3D = chains[enemy]
		var tween := chain.create_tween()
		tween.tween_method(func(value: float) -> void: chain.set_instance_shader_parameter("strength", value), 5.0, 1.0, 0.7)
	saved.emit(enemy)


func die() -> void:
	for enemy in flock:
		if is_instance_valid(enemy):
			enemy.blesser = null
			enemy.stun_time = DAZE
			enemy.attack_time = -1.0
	flock.clear()
	for chain: MeshInstance3D in chains.values():
		var tween := chain.create_tween()
		tween.tween_method(func(value: float) -> void: chain.set_instance_shader_parameter("strength", value), 4.0, 0.0, 0.5)
		tween.tween_callback(chain.queue_free)
	chains.clear()
	var tween := create_tween().set_parallel()
	tween.tween_property($AltinIsik, "light_energy", 0.0, 0.8)
	tween.tween_property(ring, "emission_energy", 0.0, 0.6)
	tween.tween_property(ring, "modulate:a", 0.0, 0.6)
	super.die()


## Zincirler her karede iki ucunu izler
func _process(delta: float) -> void:
	super(delta)
	if not alive:
		return
	for enemy: Variant in chains.keys():
		if not is_instance_valid(enemy) or enemy not in flock:
			chains[enemy].queue_free()
			chains.erase(enemy)
	for enemy in flock:
		if not is_instance_valid(enemy) or not enemy.alive:
			continue
		if not chains.has(enemy):
			chains[enemy] = make_chain()
		var from := global_position + direction * HAND_HEIGHT
		var to := enemy.global_position + enemy.direction * CHEST
		var way := to - from
		var side := way.cross(direction).normalized() if way.length() > 0.1 else Vector3.RIGHT
		(chains[enemy] as MeshInstance3D).global_transform = Transform3D(Basis(side, way, side.cross(way).normalized()), (from + to) / 2.0)


func make_chain() -> MeshInstance3D:
	if chain_mesh == null:
		chain_mesh = QuadMesh.new()
		chain_mesh.subdivide_depth = 12 # sarkabilsin
		var material := ShaderMaterial.new()
		material.shader = CHAIN_SHADER
		chain_mesh.material = material
	var chain := MeshInstance3D.new()
	chain.mesh = chain_mesh
	chain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chain.extra_cull_margin = 1.0
	chain.top_level = true
	add_child(chain)
	return chain
