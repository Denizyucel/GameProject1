# Kayıkçı ve kayığı (Act II'ye deniz geçişi; kullanıcı seçti): kafataslı kayık, pruvasında fenerli, iskelet yüzlü kayıkçı. Kıyıda beklemez: Ruh Kıran
# çağırınca denizin içinden yükselir (come), onu götürür (glide), indirince yine suya gömülür (leave). Akışı planet_act2.gd yönetir.
# Model assets/npc/kayikci.glb (Meshy topluluğu, "The Ferryman", CC0; tools/planet/ferry.mjs), malzemesi planet_ferry.gdshader.
# Yeri bir yönle tutulur (direction), pruvası facing'e bakar, deniz yüzeyinde hafifçe sallanır.

class_name PlanetBoat
extends Node3D

const MODEL := "res://assets/npc/kayikci.glb"
const SEA := -0.25 # deniz yüzeyi (Planet.make_sea)
const DECK := Vector3(0, 0.29, -1.95) # yolcunun durduğu yer: kıçtaki döşeme
const LAMP := Vector3(-0.08, 1.5, 2.6) # kayıkçının feneri (gölgelendiricideki lamp_at)
const EMBER := Color(1.0, 0.45, 0.16)
const LIGHT_COLOR := Color(1.0, 0.62, 0.34) # çevresine düşen ışık: közün kendisi kadar kızıl olunca kıyı kıpkırmızı görünüyordu
const LIGHT := 1.3
const OWN_LAYER := 1 << 10
const DEPTH := 3.4 # görünmezken bu kadar derinde (m): kayıkçının kukuletası da suyun altında
const RISE_TIME := 2.6
const SINK_TIME := 2.4
const LOOK_MOST := 1.1 # kayıkçının başı en çok bu kadar döner (radyan)

var planet: Planet
var direction := Vector3.UP
var facing := Vector3.FORWARD
var hull := Node3D.new() # sallanan kısım
var skin := ShaderMaterial.new()
var light := OmniLight3D.new()
var last := Vector3.ZERO
var speed := 0.0 # m/sn (sudaki iz için)
var lift := 0.0 # 0: suyun altında, görünmez .. 1: yüzüyor
var watch: Node3D # kayıkçının baktığı kişi (yoksa önüne bakar)
var look := 0.0
var lean := 0.0 # dönerken yana yatışı (radyan; planet_sail.gd)
var moves: Array[Tween] = []


func _ready() -> void:
	add_child(hull)
	skin.shader = load("res://planet/planet_ferry.gdshader")
	for map: Array in [["color_map", "renk"], ["rough_map", "puruz"], ["normal_map", "normal"]]:
		skin.set_shader_parameter(map[0], load("%s_%s.jpg" % [MODEL.get_basename(), map[1]]))
	skin.set_shader_parameter("lamp_at", LAMP)
	skin.set_shader_parameter("ember", EMBER)
	var model: Node3D = (load(MODEL) as PackedScene).instantiate()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D"):
		mesh.material_override = skin
		mesh.layers = OWN_LAYER
	hull.add_child(model)
	light.light_color = LIGHT_COLOR
	light.omni_range = 7.0
	light.light_specular = 0.35
	light.light_cull_mask = ~OWN_LAYER # kayığın kendisini gölgelendiricisi aydınlatır: gölgesiz ışık kayıkçının içinden geçiyordu, gölgelisi pahalıydı
	light.position = LAMP + Vector3(0, 0, 0.25)
	hull.add_child(light)
	set_lift(lift)
	apply_transform()


func place(at: Vector3, toward: Vector3) -> void:
	direction = at.normalized()
	facing = PlanetMove.tangent(direction, toward)
	if is_inside_tree():
		apply_transform()


func apply_transform() -> void:
	global_position = direction * (planet.radius + SEA)
	global_basis = PlanetMove.surface_basis(direction, facing)


## Yolcunun ayakta durduğu nokta (dünyada)
func deck() -> Vector3:
	return hull.to_global(DECK)


func set_lift(value: float) -> void:
	lift = value
	hull.visible = lift > 0.001
	light.light_energy = LIGHT * smoothstep(0.35, 0.8, lift)
	skin.set_shader_parameter("lit", smoothstep(0.35, 0.8, lift))


func _process(delta: float) -> void:
	var moved := global_position.distance_to(last) / maxf(delta, 0.001)
	speed = lerpf(speed, moved if moved < 30.0 else 0.0, 1.0 - exp(-3.0 * delta)) # 30'dan hızlıysa öteki kıyıya ışınlandı
	last = global_position
	var sea: ShaderMaterial = (planet.get_node("Deniz") as MeshInstance3D).material_override
	sea.set_shader_parameter("boat_at", global_position if hull.visible else Vector3.ZERO)
	if not hull.visible:
		return
	sea.set_shader_parameter("boat_way", facing)
	sea.set_shader_parameter("boat_speed", speed)
	sea.set_shader_parameter("boat_lift", lift)
	var t := Time.get_ticks_msec() / 1000.0
	hull.rotation = Vector3(sin(t * 0.9) * 0.016 - (1.0 - lift) * 0.3, 0, sin(t * 1.3 + 0.7) * 0.024 + lean) # yükselirken önce pruvası çıkar
	hull.position.y = sin(t * 1.1) * 0.03 - (1.0 - lift) * DEPTH
	var want := 0.0
	if is_instance_valid(watch):
		var way := to_local(watch.global_position)
		want = clampf(atan2(way.x - LAMP.x, way.z - 2.2), -LOOK_MOST, LOOK_MOST)
	look = lerpf(look, want, 1.0 - exp(-1.6 * delta))
	skin.set_shader_parameter("look", look)


## Denizin length metre açığından yükselip at'e gelir, orada yan döner (side_way): yolcu kıçından biner
func come(at: Vector3, out: Vector3, length: float, time: float, side_way: Vector3) -> Signal:
	stop()
	lean = 0.0
	place((at * planet.radius + out * length).normalized(), -out)
	last = global_position
	rise(1.0, RISE_TIME, Tween.EASE_OUT)
	return glide(-out, length, time, Tween.EASE_OUT, side_way, maxf(time - 3.2, 0.0))


## Yolcusunu bıraktı: açılırken suya gömülür
func leave(out: Vector3, length: float, time: float) -> Signal:
	stop()
	var gone := glide(out, length, time, Tween.EASE_IN, out)
	rise(0.0, SINK_TIME, Tween.EASE_IN, time - SINK_TIME)
	return gone


func rise(to: float, time: float, ease_type: Tween.EaseType, delay := 0.0) -> void:
	var tween := new_tween()
	tween.tween_method(set_lift, lift, to, time).set_trans(Tween.TRANS_SINE).set_ease(ease_type).set_delay(delay)


## heading yönünde length metre kayar (yavaş başlar / yavaş durur: ease), turn_after sn sonra pruvası turn_to'ya döner
func glide(heading: Vector3, length: float, time: float, ease_type: Tween.EaseType, turn_to: Vector3, turn_after := 0.0) -> Signal:
	var from := direction
	var bow := facing
	var angle := PlanetMove.tangent(from, bow).signed_angle_to(PlanetMove.tangent(from, turn_to), from)
	var tween := new_tween()
	tween.tween_method(func(gone: float) -> void:
		direction = (from * planet.radius + heading * gone).normalized()
		apply_transform(), 0.0, length, time).set_trans(Tween.TRANS_QUAD).set_ease(ease_type)
	tween.tween_method(func(turned: float) -> void: facing = PlanetMove.tangent(direction, bow.rotated(from, turned)),
			0.0, angle, minf(time - turn_after, 3.2)).set_trans(Tween.TRANS_SINE).set_delay(turn_after)
	return tween.finished


func new_tween() -> Tween:
	var tween := create_tween().set_parallel()
	moves.append(tween)
	return tween


## Süren hareketleri bırak (yeniden çağrıldı ya da kayıttan dönüldü)
func stop() -> void:
	for tween in moves:
		tween.kill()
	moves.clear()
