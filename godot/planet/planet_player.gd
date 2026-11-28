# Küre gezegende yürüyen Ruh Kıran (şimdilik yalnızca yürüme; dövüş ve büyüler sonraki aşamada).
# Düz dünyadan farkı: "yukarı" her yerde farklı = gezegenin merkezinden karaktere doğru yön (up). Karakterin yeri bu
# yönle tutulur (direction, birim vektör); dünya konumu = yön x (yarıçap + zemin yüksekliği).
# Yürürken yön küre üstünde kayar: adım, yüzeye teğet (yere paralel) bir vektör boyunca atılır, sonra yeniden
# küreye oturtulur. Tıklanan yere yol bulunur (PlanetPath: yere yatırılmış ızgarada A*; binalar, gövdeler, deniz, dik
# yamaç kapalı) ve köşeleri sırayla izlenir. Adım atarken de engele girmez, takılırsa yanlara kaymayı dener.
# Fare basılı tutulunca farenin peşinden yürür; WASD ekrana göre yürütür.

class_name PlanetPlayer
extends Node3D

const MOVE_SPEED := 3.0 # m / sn
const TURN_SPEED := 12.0
const ANIMATION_BLEND := 0.2
const ARRIVE := 0.3 # hedefe bu kadar yaklaşınca durur (m)
const SEA_LEVEL := 0.15 # zemin bundan alçaksa deniz/kıyı: yürünmez (editörde de nesne konmaz)
const MAX_SLOPE := 1.0 # adım başına yükselme / yatay mesafe (1 = 45°); daha dik yamaç yürünmez
const HOLD_REPATH := 0.12 # fare basılıyken hedef bu aralıkla farenin altına taşınır
const REPLAN := 0.3 # fare basılıyken yol en sık bu aralıkla yeniden aranır (arada yalnızca son köşe kayar)
const CORNER := 0.4 # yolun ara köşesine bu kadar yaklaşınca sıradakine geçer (m)
const SWORD_FILE := "res://assets/weapons/sword.glb"

@export_file("*.fbx", "*.glb") var idle_file := "res://assets/character/idle.fbx"
@export var idle_name := "mixamo_com"
@export_file("*.fbx", "*.glb") var walk_file := "res://assets/character/necromancer-kadin.glb"
@export var walk_name := "Running"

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


func _ready() -> void:
	add_to_group("oyuncu")
	var library := AnimationLibrary.new()
	library.add_animation("idle", RigAnimations.take(idle_file, idle_name, animation_player, skeleton))
	var walk := RigAnimations.take(walk_file, walk_name, animation_player, skeleton)
	RigAnimations.remove_root_motion(walk)
	library.add_animation("walk", walk)
	animation_player.add_animation_library("hareket", library)
	walk_clip_speed = RigAnimations.stride_speed(animation_player, skeleton, "hareket/walk")
	animation_player.play("hareket/idle")
	var sword_scene := load(SWORD_FILE) as PackedScene
	if sword_scene:
		var sword := Weapon.prepare_sword(sword_scene.instantiate(), 1.1, 0.89)
		if not Weapon.attach_to_hand(skeleton, "Right", sword):
			sword.free()


## Karakteri gezegenin bir yönüne koy (doğuş, ışınlanma)
func place(at_direction: Vector3) -> void:
	direction = at_direction.normalized()
	facing = tangent(facing if facing != Vector3.ZERO else Vector3.FORWARD)
	target = Vector3.ZERO
	path.clear()
	apply_transform()


## Bir vektörün buradaki yüzeye teğet kısmı (birim); yukarıya paralelse başka bir yön seçer
func tangent(v: Vector3) -> Vector3:
	var t := v - direction * v.dot(direction)
	if t.length() < 1e-4:
		t = Vector3.RIGHT - direction * Vector3.RIGHT.dot(direction)
	return t.normalized()


func apply_transform() -> void:
	var ground := maxf(planet.height_at(direction), 0.0)
	global_position = direction * (planet.radius + ground)
	var forward := tangent(facing)
	global_basis = Basis(direction.cross(forward), direction, forward) # model +z'ye bakar


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and button.button_index == MOUSE_BUTTON_LEFT:
		holding = button.pressed
		if button.pressed:
			hold_timer = HOLD_REPATH
			aim_at_mouse(button.position, true)


## Ekrandaki noktanın altındaki zemine hedef koy
func aim_at_mouse(screen_point: Vector2, ring: bool) -> void:
	var camera := get_viewport().get_camera_3d()
	var hit: Variant = planet.raycast(camera.project_ray_origin(screen_point), camera.project_ray_normal(screen_point))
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


## Bu yönde bir adım atılabilir mi: deniz değil, çok dik değil, ağaç gövdesi yok
func can_step(from: Vector3, to: Vector3, length: float) -> bool:
	if (decor and decor.blocked(to)) or (objects and objects.blocked(to)):
		return false
	var h_to := planet.height_at(to)
	if h_to < SEA_LEVEL:
		return false
	return (h_to - planet.height_at(from)) / maxf(length, 1e-3) <= MAX_SLOPE


## Teğet bir yönde length metre ilerle; önü kapalıysa ±35°, ±70° sapmayı dener. Atılan adımın yönünü döndürür (ZERO: kaldı)
func step(heading: Vector3, length: float) -> Vector3:
	for angle in [0.0, 0.6, -0.6, 1.2, -1.2]:
		var h := heading.rotated(direction, angle)
		var next := (direction * planet.radius + h * length).normalized()
		# Dikliği adımın kendisiyle değil 0.5 m ileriyle ölç: küçük adımlarda gürültü olmasın
		var probe := (direction * planet.radius + h * 0.5).normalized()
		# Gövde / yapı engeline adımın vardığı yerde de bak: yan yan sıyırırken 0.5 m ilerisi boş olsa da adım gövdeye girebilir
		if can_step(direction, probe, 0.5) and not (decor and decor.blocked(next)) and not (objects and objects.blocked(next)):
			direction = next
			return h
	return Vector3.ZERO


func _physics_process(delta: float) -> void:
	if planet == null:
		return
	var keys := keyboard_direction()
	plan_timer -= delta
	if keys != Vector3.ZERO:
		target = Vector3.ZERO
		path.clear()
		holding = false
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
		if moved == Vector3.ZERO and keys == Vector3.ZERO:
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
