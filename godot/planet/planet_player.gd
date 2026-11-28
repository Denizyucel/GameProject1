# Küre gezegende Ruh Kıran: yürüme, kılıç dövüşü, iskelet kaldırma büyüsü (start_cast) ve kemik mızrağı (sağ tık).
# Düz dünyadan farkı: "yukarı" her yerde farklı = gezegenin merkezinden karaktere doğru yön (up). Karakterin yeri bu
# yönle tutulur (direction, birim vektör); dünya konumu = yön x (yarıçap + zemin yüksekliği).
# Yürürken yön küre üstünde kayar: adım, yüzeye teğet (yere paralel) bir vektör boyunca atılır, sonra yeniden
# küreye oturtulur (PlanetMove). Tıklanan yere yol bulunur (PlanetPath: yere yatırılmış ızgarada A*; binalar, gövdeler,
# deniz, dik yamaç kapalı) ve köşeleri sırayla izlenir. Fare basılı tutulunca farenin peşinden yürür; WASD ekrana göre.
# Dövüş (eski oyuncunun, characters/player.gd, kurallarıyla): Shift + tık olduğu yerde o yöne kılıç sallar; düşmana tık
# onu kovalar, yetişince ölene kadar vurur. Darbe anı (sağ elin en hızlı anı) önündeki 2.2 m içindeki düşmana 10 hasar.
# Sağ tık (Mac'te Ctrl + tık da): kemik mızrağı (planet/planet_spear.gd), düşmanın üstüne tıklandıysa ona; 12 mana, 0.8 sn bekleme.

class_name PlanetPlayer
extends Node3D

# HUD (can ve mana küreleri, "Öldün", düşman barı) eski oyuncununkiyle aynı sinyalleri ve alanları kullanır
signal health_changed(health: float, max_health: float)
signal mana_changed(mana: float, max_mana: float)
signal not_enough_mana
signal died
signal respawned

const MOVE_SPEED := 3.0 # m / sn
const TURN_SPEED := 12.0
const ANIMATION_BLEND := 0.2
const ARRIVE := 0.3 # hedefe bu kadar yaklaşınca durur (m)
const SEA_LEVEL := PlanetMove.SEA_LEVEL
const HOLD_REPATH := 0.12 # fare basılıyken hedef bu aralıkla farenin altına taşınır
const REPLAN := 0.3 # fare basılıyken yol en sık bu aralıkla yeniden aranır (arada yalnızca son köşe kayar)
const CORNER := 0.4 # yolun ara köşesine bu kadar yaklaşınca sıradakine geçer (m)
const SWORD_FILE := "res://assets/weapons/sword.glb"
# Can ve mana: eski oyuncunun kurallarıyla aynı
const MANA_REGEN := 5.0 # saniyede dolan mana
const HEALTH_REGEN := 1.0 # saniyede dolan can
const HEALTH_REGEN_DELAY := 5.0 # son hasardan bu kadar sonra can dolmaya başlar
const RESPAWN_TIME := 4.0 # ölünce bu kadar sonra doğuş noktasında tam canla kalkar
# Kılıç (eski oyuncuyla aynı)
const ATTACK_FILES := [
	"res://assets/animations/sword/attack.fbx",
	"res://assets/animations/sword/attack2.fbx",
	"res://assets/animations/sword/attack3.fbx",
	"res://assets/animations/sword/attack4.fbx",
]
const ATTACK_TIME_SCALE := 1.3
const ATTACK_BLEND := 0.1
const ATTACK_DAMAGE := 10.0
const HIT_REACH := 2.2 # darbe anında düşman en fazla bu kadar uzakta (m)
const HIT_ARC := 0.3 # düşman ne kadar önde olmalı (kosinüs: 1 tam önde, 0 yanda)
const HIT_STOP := 0.2 # isabette oyun bu sürede yavaştan normal hıza döner (effects/hit_stop.gd)
const ENGAGE_RANGE := 1.7 # kovalanan düşmana bu kadar yaklaşınca vurur
const CHASE_REPATH := 0.3 # kovalarken yol bu aralıkla yenilenir
const PICK_HEIGHT := 2.0 # düşmana tıklama: ayağından bu kadar yukarısına uzanan çizgi
const PICK_RADIUS := 0.6 # o çizgiye ekranda bu kadar metre yakın tık düşmanı seçer
# Büyü (Magic Spell Pack; eski oyuncuyla aynı): iskelet kaldırırken rastgele biri 1.5 kat hızlı oynar
const SPELL_COUNT := 12
const SPELL_FILE := "res://assets/animations/spell/spell%d.fbx"
const SPELL_TIME_SCALE := 1.5
const RAISE_MANA := 25.0 # bir iskelet kaldırma (planet_world.gd ve beceri çubuğu okur)
# Kemik mızrağı (eski oyuncuyla aynı)
const BONE_SPEAR := preload("res://planet/planet_spear.tscn")
const SPEAR_SPELLS := [1, 2, 3] # Magic Spell Pack'in "Standing 1H Magic Attack 01-03"ü
const SPEAR_TIME_SCALE := 1.8
const SPEAR_COOLDOWN := 0.8 # iki mızrak arasında en az bu kadar saniye
const SPEAR_HEIGHT := 1.3 # mızrağın çıktığı yükseklik (göğüs)
const SPEAR_FORWARD := 0.6 # karakterin ne kadar önünden çıktığı
const SPEAR_MANA := 12.0

@export_file("*.fbx", "*.glb") var idle_file := "res://assets/character/idle.fbx"
@export var idle_name := "mixamo_com"
@export_file("*.fbx", "*.glb") var walk_file := "res://assets/character/necromancer-kadin.glb"
@export var walk_name := "Running"

@export var max_health := 100.0
@export var max_mana := 100.0

@onready var model: Node3D = $Model
@onready var animation_player: AnimationPlayer = model.find_child("AnimationPlayer")
@onready var skeleton: Skeleton3D = model.find_child("Skeleton3D")

var planet: Planet
var decor: PlanetDecor # ağaç gövdeleri engel (yoksa yalnızca deniz ve dik yamaç)
var objects: PlanetObjects # yerleşimlerin yapıları engel
var direction := Vector3.UP # gezegenin merkezinden karaktere (birim)
var facing := Vector3.FORWARD # karakterin baktığı yön (yüzeye teğet, birim)
var target := Vector3.ZERO # yürünen hedefin yönü; ZERO ise hedef yok
var path := PackedVector3Array() # hedefe giden yolun kalan köşeleri (son eleman hedef)
var pather: PlanetPath
var plan_timer := 0.0 # fare basılı tutulurken yol en sık REPLAN'da bir yeniden aranır
var walking := false
var holding := false
var hold_timer := 0.0
var walk_clip_speed := 0.0
var health := max_health
var mana := max_mana
var alive := true
var last_hurt_at := -100.0
var dead_time := 0.0
var spawn_direction := Vector3.ZERO # ölünce burada kalkar (son place: doğuş ya da ışınlanma)
var attack_moves: Array[Dictionary] = [] # her vuruş: {name, hit_moment}
var attack: Dictionary = {} # süren vuruş; boşsa vurmuyor
var attack_time := 0.0
var attack_has_hit := false
var attack_target: Node3D # tıklanıp kovalanan düşman; null ise kimseyi kovalamıyor
var chase_timer := 0.0
var spell_names: Array[String] = []
var cast_time := -1.0 # büyü başladıysa kaç saniyedir sürdüğü; -1 ise büyü yapmıyor
var cast_duration := 1.0
var spear_moves: Array[Dictionary] = [] # her mızrak hareketi: {name, release}
var spear: Dictionary = {} # süren mızrak büyüsü; boşsa yok
var spear_time := 0.0
var spear_released := false
var spear_direction := Vector3.FORWARD # fırlatma yönü (teğet)
var spear_ready_at := 0.0 # bir sonraki mızrağın atılabileceği an (saniye)


func _ready() -> void:
	add_to_group("oyuncu")
	var library := AnimationLibrary.new()
	library.add_animation("idle", RigAnimations.take(idle_file, idle_name, animation_player, skeleton))
	var walk := RigAnimations.take(walk_file, walk_name, animation_player, skeleton)
	RigAnimations.remove_root_motion(walk)
	library.add_animation("walk", walk)
	for i in ATTACK_FILES.size():
		if not ResourceLoader.exists(ATTACK_FILES[i]):
			continue
		var move := RigAnimations.take(ATTACK_FILES[i], "mixamo_com", animation_player, skeleton, false)
		RigAnimations.remove_root_motion(move) # vururken öne kaymasın
		library.add_animation("vurus%d" % (i + 1), move)
	for i in range(1, SPELL_COUNT + 1):
		var spell_file := SPELL_FILE % i
		if ResourceLoader.exists(spell_file):
			var spell := RigAnimations.take(spell_file, "mixamo_com", animation_player, skeleton, false)
			RigAnimations.remove_root_motion(spell)
			library.add_animation("buyu%d" % i, spell)
			spell_names.append("hareket/buyu%d" % i)
	animation_player.add_animation_library("hareket", library)
	walk_clip_speed = RigAnimations.stride_speed(animation_player, skeleton, "hareket/walk")
	for i in ATTACK_FILES.size():
		var animation_name := "hareket/vurus%d" % (i + 1)
		if animation_player.has_animation(animation_name):
			attack_moves.append({"name": animation_name, "hit_moment": RigAnimations.fastest_hand_moment(animation_player, skeleton, animation_name)})
	for index in SPEAR_SPELLS:
		var spell_name := "hareket/buyu%d" % index
		if animation_player.has_animation(spell_name):
			spear_moves.append({"name": spell_name, "release": RigAnimations.fastest_hand_moment(animation_player, skeleton, spell_name, 0.4)})
	animation_player.play("hareket/idle")
	var sword_scene := load(SWORD_FILE) as PackedScene
	if sword_scene:
		var sword := Weapon.prepare_sword(sword_scene.instantiate(), 1.1, 0.89)
		if not Weapon.attach_to_hand(skeleton, "Right", sword):
			sword.free()


## Karakteri gezegenin bir yönüne koy (doğuş, ışınlanma)
func place(at_direction: Vector3) -> void:
	direction = at_direction.normalized()
	spawn_direction = direction
	facing = tangent(facing if facing != Vector3.ZERO else Vector3.FORWARD)
	target = Vector3.ZERO
	path.clear()
	attack_target = null
	apply_transform()


## Bir vektörün buradaki yüzeye teğet kısmı (birim)
func tangent(v: Vector3) -> Vector3:
	return PlanetMove.tangent(direction, v)


func apply_transform() -> void:
	global_position = direction * (planet.radius + maxf(planet.height_at(direction), 0.0))
	global_basis = PlanetMove.surface_basis(direction, facing) # model +z'ye bakar


## En fazla manayı kalıcı olarak artır (görev ödülü); mana da o kadar dolar
func raise_max_mana(amount: float) -> void:
	max_mana += amount
	mana = minf(mana + amount, max_mana)
	mana_changed.emit(mana, max_mana)


## En fazla canı kalıcı olarak artır (görev ödülü); can da o kadar dolar
func raise_max_health(amount: float) -> void:
	max_health += amount
	health = minf(health + amount, max_health)
	health_changed.emit(health, max_health)


## Canı artır (iksir); ölüyken işe yaramaz
func heal(amount: float) -> void:
	take_damage(-amount)


## Canı azalt (eksi değer artırır). Can biterse ölür.
func take_damage(amount: float) -> void:
	if not alive:
		return
	health = clampf(health - amount, 0.0, max_health)
	if amount > 0:
		last_hurt_at = Time.get_ticks_msec() / 1000.0
		PlanetCamera.shake(0.5)
	health_changed.emit(health, max_health)
	if health <= 0:
		die()


## Büyünün bedelini öde; yetmiyorsa harcamaz, not_enough_mana gönderir, false döner
func spend_mana(cost: float) -> bool:
	if mana < cost:
		not_enough_mana.emit()
		return false
	mana -= cost
	mana_changed.emit(mana, max_mana)
	return true


func regenerate(delta: float) -> void:
	if mana < max_mana:
		mana = minf(mana + MANA_REGEN * delta, max_mana)
		mana_changed.emit(mana, max_mana)
	if health < max_health and Time.get_ticks_msec() / 1000.0 - last_hurt_at >= HEALTH_REGEN_DELAY:
		health = minf(health + HEALTH_REGEN * delta, max_health)
		health_changed.emit(health, max_health)


## Ölüm: durur (ölüm animasyonu henüz yok), RESPAWN_TIME sonra doğuş noktasında kalkar
func die() -> void:
	alive = false
	target = Vector3.ZERO
	path.clear()
	holding = false
	attack = {}
	attack_target = null
	cast_time = -1.0
	spear = {}
	dead_time = 0.0
	walking = true # set_walking beklemeye döndürsün
	set_walking(false)
	died.emit()


func respawn() -> void:
	alive = true
	health = max_health
	mana = max_mana
	place(spawn_direction)
	health_changed.emit(health, max_health)
	mana_changed.emit(mana, max_mana)
	respawned.emit()


## Ölüyken, vururken ya da büyü yaparken yeni bir şey başlamaz
func is_busy() -> bool:
	return not alive or not attack.is_empty() or cast_time >= 0 or not spear.is_empty()


## Kemik mızrağı büyüsünü başlat: hedefe dön, el hareketi oynar, fırlatma anında mızrak çıkar (update_spear)
func start_spear(toward: Vector3) -> bool:
	if is_busy() or spear_moves.is_empty() or Time.get_ticks_msec() / 1000.0 < spear_ready_at:
		return false
	if not spend_mana(SPEAR_MANA):
		return false
	target = Vector3.ZERO
	path.clear()
	holding = false
	attack_target = null
	walking = false
	if (toward - global_position).length() > 0.05:
		facing = tangent(toward - global_position)
		apply_transform()
	spear_direction = facing
	spear = spear_moves.pick_random()
	spear_time = 0.0
	spear_released = false
	spear_ready_at = Time.get_ticks_msec() / 1000.0 + SPEAR_COOLDOWN
	animation_player.play(spear["name"], ATTACK_BLEND)
	animation_player.seek(0.0, true)
	animation_player.speed_scale = SPEAR_TIME_SCALE
	return true


func update_spear(delta: float) -> void:
	spear_time += delta
	var duration: float = animation_player.get_animation(spear["name"]).length / SPEAR_TIME_SCALE
	var progress := spear_time / duration
	if not spear_released and progress >= spear["release"]:
		spear_released = true
		var projectile: PlanetSpear = BONE_SPEAR.instantiate()
		projectile.planet = planet
		projectile.objects = objects
		projectile.decor = decor
		get_parent().add_child(projectile)
		var start := (direction * planet.radius + spear_direction * SPEAR_FORWARD).normalized()
		projectile.launch_on(start, spear_direction, SPEAR_HEIGHT)
	if progress >= 1.0:
		spear = {}
		animation_player.play("hareket/idle", ANIMATION_BLEND)
		animation_player.speed_scale = 1.0


## Büyüye başla: yürümeyi bırak, hedefe dön, rastgele bir büyü animasyonu. Süresini döndürür; meşgulse -1.
func start_cast(toward: Vector3) -> float:
	if is_busy():
		return -1.0
	target = Vector3.ZERO
	path.clear()
	holding = false
	attack_target = null
	walking = false
	if (toward - global_position).length() > 0.05:
		facing = tangent(toward - global_position)
		apply_transform()
	cast_time = 0.0
	cast_duration = 1.0
	if not spell_names.is_empty():
		var spell: String = spell_names.pick_random()
		animation_player.play(spell, ATTACK_BLEND)
		animation_player.seek(0.0, true)
		animation_player.speed_scale = SPELL_TIME_SCALE
		cast_duration = animation_player.get_animation(spell).length / SPELL_TIME_SCALE
	return cast_duration


## Süren büyünün ilerlemesi (0..1); büyü yapmıyorsa -1
func cast_progress() -> float:
	return minf(cast_time / cast_duration, 1.0) if cast_time >= 0 else -1.0


func is_target_valid() -> bool:
	return attack_target != null and is_instance_valid(attack_target) and attack_target.alive


func ground_distance(point: Vector3) -> float:
	return global_position.distance_to(point)


func _unhandled_input(event: InputEvent) -> void:
	if not alive:
		return
	var button := event as InputEventMouseButton
	if button == null or (button.button_index != MOUSE_BUTTON_LEFT and button.button_index != MOUSE_BUTTON_RIGHT):
		return
	var spear_click := button.button_index == MOUSE_BUTTON_RIGHT or button.ctrl_pressed
	if button.button_index == MOUSE_BUTTON_LEFT:
		holding = button.pressed and not button.shift_pressed and not spear_click
	if not button.pressed or is_busy():
		return # vururken ya da büyü yaparken yeni bir şey başlamaz
	var enemy := enemy_under_cursor(button.position)
	if spear_click:
		# Sağ tık (Mac'te Ctrl + tık da): kemik mızrağı, düşmanın üstüne tıklandıysa ona
		var aim: Variant = enemy.global_position if enemy else ground_under(button.position)
		if aim != null:
			start_spear(aim)
		return
	if button.shift_pressed:
		var point: Variant = ground_under(button.position)
		if enemy:
			start_attack(enemy.global_position)
		elif point != null:
			start_attack(point)
		return
	if enemy:
		attack_target = enemy # kovala, yetişince vur, ölene kadar vurmaya devam et
		chase_timer = 0.0
		holding = false
		return
	attack_target = null # zemine tıklamak saldırıyı bırakır
	hold_timer = HOLD_REPATH
	aim_at_mouse(button.position, true)


## Ekrandaki noktanın altındaki zemin (dünya konumu) ya da null
func ground_under(screen_point: Vector2) -> Variant:
	var camera := get_viewport().get_camera_3d()
	return planet.raycast(camera.project_ray_origin(screen_point), camera.project_ray_normal(screen_point))


## Ekrandaki noktanın altındaki zemine hedef koy
func aim_at_mouse(screen_point: Vector2, ring: bool) -> void:
	var hit: Variant = ground_under(screen_point)
	if hit == null:
		return
	var point: Vector3 = hit
	if holding and not ring and point.distance_to(global_position) < ARRIVE:
		return
	go_to(point.normalized(), not ring)
	if ring:
		PlanetClickRing.spawn(get_parent(), point)


## Hedefe yol bul ve yürümeye başla. holding_mouse: fare basılı tutuluyor (yol sık sık aranmasın, arada son köşe kayar)
func go_to(at: Vector3, holding_mouse := false) -> void:
	target = at
	if holding_mouse and plan_timer > 0 and not path.is_empty():
		path[path.size() - 1] = at
		return
	plan_timer = REPLAN
	if pather == null:
		pather = PlanetPath.new(planet)
	path = pather.find(direction, at, objects, decor)
	if path.is_empty():
		path = PackedVector3Array([at]) # yol yok (ör. hedef denizde): eskisi gibi düz yürü, engelde durur


## Ekranda tıklanan noktanın altındaki canlı düşman (yoksa null): her düşmanın ayağından başına uzanan çizgiye
## ekranda PICK_RADIUS metreden yakın tık o düşmanı seçer (eski oyuncuyla aynı; "yukarı" düşmanın yerel yukarısı)
func enemy_under_cursor(screen_point: Vector2) -> Node3D:
	var camera := get_viewport().get_camera_3d()
	var best: Node3D = null
	var best_distance := INF
	for enemy in get_tree().get_nodes_in_group("dusman"):
		var feet: Vector3 = enemy.global_position
		if camera.is_position_behind(feet):
			continue
		var head := feet + feet.normalized() * PICK_HEIGHT
		var feet_on_screen := camera.unproject_position(feet)
		var head_on_screen := camera.unproject_position(head)
		var radius := (camera.unproject_position(feet + camera.global_basis.x * PICK_RADIUS) - feet_on_screen).length()
		var distance := Geometry2D.get_closest_point_to_segment(screen_point, feet_on_screen, head_on_screen).distance_to(screen_point)
		if distance <= radius and distance < best_distance:
			best = enemy
			best_distance = distance
	return best


## Yürümeyi bırak, hedefe dön ve rastgele bir kılıç vuruşu başlat
func start_attack(toward: Vector3) -> void:
	if attack_moves.is_empty():
		return
	target = Vector3.ZERO
	path.clear()
	walking = false
	var to_target := tangent(toward - global_position)
	if (toward - global_position).length() > 0.05:
		facing = to_target # vuruşta beklemeden hedefe dön
		apply_transform()
	attack = attack_moves.pick_random()
	attack_time = 0.0
	attack_has_hit = false
	animation_player.play(attack["name"], ATTACK_BLEND)
	animation_player.seek(0.0, true)
	animation_player.speed_scale = ATTACK_TIME_SCALE


## Vuruşu ilerlet: darbe anında kovalanana (erişimdeyse) ya da önündeki en yakın düşmana vur
func update_attack(delta: float) -> void:
	attack_time += delta
	var duration: float = animation_player.get_animation(attack["name"]).length / ATTACK_TIME_SCALE
	var progress := attack_time / duration
	if not attack_has_hit and progress >= attack["hit_moment"]:
		attack_has_hit = true
		var victim := enemy_in_front()
		if is_target_valid() and ground_distance(attack_target.global_position) <= HIT_REACH:
			victim = attack_target
		if victim:
			victim.hit(global_position, ATTACK_DAMAGE)
			PlanetCamera.shake(0.35)
			HitStop.freeze(HIT_STOP)
	if progress >= 1.0:
		attack = {}
		animation_player.play("hareket/idle", ANIMATION_BLEND)
		animation_player.speed_scale = 1.0


## Kılıcın erişebileceği, önündeki en yakın canlı düşman (yoksa null)
func enemy_in_front() -> Node3D:
	var best: Node3D = null
	var best_distance := HIT_REACH
	for enemy in get_tree().get_nodes_in_group("dusman"):
		if not enemy.alive:
			continue
		var to_enemy: Vector3 = enemy.global_position - global_position
		var distance := to_enemy.length()
		if distance > best_distance:
			continue
		if distance > 0.3 and facing.dot(tangent(to_enemy)) < HIT_ARC:
			continue # arkada ya da çok yanda
		best = enemy
		best_distance = distance
	return best


## Ekrana göre yön tuşları (fiziksel tuş): ekranın sağı / yukarısı yüzeye yatırılır
func keyboard_direction() -> Vector3:
	var input := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		input.y -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		input.y += 1
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		input.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		input.x += 1
	if input == Vector2.ZERO:
		return Vector3.ZERO
	var camera := get_viewport().get_camera_3d()
	var right := tangent(camera.global_basis.x)
	var up := tangent(-camera.global_basis.z)
	if absf(camera.global_basis.z.dot(direction)) > 0.98: # tam tepeden bakıyorsa ekranın yukarısı = kameranın y'si
		up = tangent(camera.global_basis.y)
	return (right * input.x - up * input.y).normalized()


## Teğet bir yönde length metre ilerle (PlanetMove.step). Atılan adımın yönünü döndürür (ZERO: kaldı)
func step(heading: Vector3, length: float) -> Vector3:
	var result := PlanetMove.step(planet, objects, decor, direction, heading, length)
	direction = result[0]
	return result[1]


func _physics_process(delta: float) -> void:
	if planet == null:
		return
	if not alive:
		dead_time += delta
		if dead_time >= RESPAWN_TIME:
			respawn()
		return
	regenerate(delta)
	if not attack.is_empty():
		update_attack(delta)
		return # vururken yürümez
	if not spear.is_empty():
		update_spear(delta)
		return # mızrak atarken yürümez
	if cast_time >= 0:
		cast_time += delta
		if cast_time >= cast_duration:
			cast_time = -1.0
			animation_player.play("hareket/idle", ANIMATION_BLEND)
			animation_player.speed_scale = 1.0
		return # büyü yaparken yürümez
	var keys := keyboard_direction()
	plan_timer -= delta
	if keys != Vector3.ZERO:
		target = Vector3.ZERO
		path.clear()
		holding = false
		attack_target = null
	elif is_target_valid():
		if ground_distance(attack_target.global_position) <= ENGAGE_RANGE:
			start_attack(attack_target.global_position) # yetişti: vur (bitince hâlâ yaşıyorsa yine buraya gelir)
			return
		chase_timer -= delta
		if chase_timer <= 0:
			chase_timer = CHASE_REPATH
			go_to(attack_target.global_position.normalized())
	elif attack_target != null:
		attack_target = null # öldü: kovalamayı bırak
	elif holding:
		hold_timer -= delta
		if hold_timer <= 0:
			hold_timer = HOLD_REPATH
			aim_at_mouse(get_viewport().get_mouse_position(), false)
	var heading := keys
	if heading == Vector3.ZERO and target != Vector3.ZERO:
		if path.is_empty():
			path = PackedVector3Array([target])
		# Kiriş (düz fark) ile: Vector3 tek duyarlıklı, acos(dot) bu yarıçapta 0.4 m'den kısa mesafeyi ölçemez
		while not path.is_empty() and direction.distance_to(path[0]) * planet.radius < (ARRIVE if path.size() == 1 else CORNER):
			path.remove_at(0)
		if path.is_empty():
			target = Vector3.ZERO
		else:
			heading = tangent(path[0])
	var moved := Vector3.ZERO
	if heading != Vector3.ZERO:
		moved = step(heading, MOVE_SPEED * delta)
		if moved == Vector3.ZERO and keys == Vector3.ZERO and not is_target_valid():
			target = Vector3.ZERO # önü tamamen kapalı: dur
			path.clear()
	# Yeni yerde teğet düzlem biraz döndü: bakış yönünü yeniden yatır, sonra gidilen yöne çevir
	facing = tangent(facing)
	if moved != Vector3.ZERO:
		var want := tangent(moved)
		var angle := facing.signed_angle_to(want, direction)
		facing = facing.rotated(direction, angle * (1.0 - exp(-TURN_SPEED * delta)))
	apply_transform()
	set_walking(moved != Vector3.ZERO)


func set_walking(on: bool) -> void:
	if on == walking:
		return
	walking = on
	if on:
		animation_player.play("hareket/walk", ANIMATION_BLEND)
		animation_player.speed_scale = MOVE_SPEED / walk_clip_speed if walk_clip_speed > 0 else 1.0
	else:
		animation_player.play("hareket/idle", ANIMATION_BLEND)
		animation_player.speed_scale = 1.0
