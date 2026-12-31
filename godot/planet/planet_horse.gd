# Köz atı (Ruh Kıran'ın bineği; kara postunun çatlaklarında köz yanar): verilen yöne (want) istenen hızla (want_speed) gider, hızına göre yürür / tırıs / dörtnal koşar / depar atar, dönerken yana
# yatar, yokuşta gövdesi eğilir. want her karede yeniden verilir; verilmezse durur. Önünde engel varsa yanından dolanır (open_way), dolanamazsa durur.
# Çağrılınca topraktan kalkar (rise), işi bitince toprağa döner (sink; buried). Binmek planet_ride.gd'de; denemek için planet/planet_ride.tscn
# (oyunun yolunda) ya da planet/planet_course.tscn (deneme parkuru).
# Model ve dokuları tools/planet/ember_horse.mjs'te, hareketleri tools/planet/horse.mjs'te hazırlanır: toynak yerde sabit hızla geriye gider; o hızın kaç m/sn olduğunu betik yazar (GAITS).
# Yer, küredeki herkes gibi bir yönle tutulur (direction).

class_name PlanetHorse
extends Node3D

const SCALE := 3.2 # tools/planet/horse.mjs SCALE ile aynı
const FLOOR := -1.188 # modelin tabanı (m, SCALE ile)
const SURFACE := preload("res://planet/planet_horse.gdshader")
# hareket, doğal hızı (m/sn), bu hıza kadar kullanılır
const GAITS := [["yuruyus", 1.86, 2.6], ["tiris", 3.93, 6.2], ["dortnal", 9.48, 8.4], ["depar", 12.09, INF]]
const GALLOPS := ["dortnal", "depar"] # ayak sırası ve süresi aynı: birinden ötekine adımı bozmadan geçer (change_gallop)
const MELT := 0.4 # o geçiş (sn)
const IDLE := "bekleme"
const BLEND := 0.25 # bir hareketten ötekine geçiş (sn)
const SPEED_UP := 5.0 # hızlanma (m/sn, saniyede)
const DASH_UP := 7.0 # depara kalkarken
const SPEED_DOWN := 8.0
const BRAKE := 14.0 # binici inmek istiyor
const TURN := [3.2, 1.7] # dönüş (radyan/sn): dururken, tam hızda (daha geniş kavis)
const FULL_SPEED := 8.0
const DASH_SPEED := 11.0 # Shift'li depar (planet_ride.gd)
const NOSE := 1.3 # gövdenin ortasından önüne bu kadar yer ister (m)
const LOOK := 0.55 # hızının bu kadar saniyelik yolunda engel arar
const WAYS := [0.0, 0.3, -0.3, 0.65, -0.65, 1.05, -1.05, 1.6, -1.6] # önü kapalıysa denenen sapmalar (radyan)
const STEEPEST := 1.2 # yükselme / yatay (50°): Kül Yolu'nun köye inen yamacı 45-48°
const CORNERING := 0.3 # keskin dönüşte hızın oranı
const BANK := 0.024 # dönerken yana yatma (radyan; dönüş hızı x hız başına)
const HOOF_SIDE := 0.21 # toynakların gövdenin ortasından yana uzaklığı (m): yana yatınca iç toynaklar toprağa girmesin diye gövde bu kadar kalkar
const RISE_TIME := 1.0 # sn
const SINK_TIME := 0.7
const DEPTH := 2.9 # toprağın altında bu kadar derinde (m)
const LENGTH := 0.68 # ön ve arka toynakların gövdenin ortasına uzaklığı (m): yokuşun eğimi buradan ölçülür
const TILT_RATE := 8.0 # gövdenin yokuşa uyması
const SEAT := Vector3(0, 0.16, -0.04) # eyerin çukuru, modelin içinde (x SCALE = m); binici buraya oturacak
const SADDLE_BONE := "chest"

const EMBER := Color(1.0, 0.36, 0.1)
const EMBER_AT := Vector3(0, -0.12, 0.05) # közünün yere vuran ışığı: karnının altında
const EMBER_LIGHT := 0.55
const EMBER_RANGE := 2.6
const HEAT := [0.8, 1.5, 4.0] # közü: dururken, dörtnalda (harlanır), topraktan kalkarken
const DASH_HEAT := 2.3 # deparda
const GUST := [0.35, 1.6] # yelenin, kuyruğun ve örtünün dalgası: dururken, dörtnalda
const DASH_GUST := 2.2

var planet: Planet
var objects: PlanetObjects
var decor: PlanetDecor
var direction := Vector3.UP
var facing := Vector3.FORWARD
var speed := 0.0
var want := Vector3.ZERO # gitmek istediği yön (yere paralel); ZERO: durur
var want_speed := 0.0
var dash := 0.0 # ne kadar deparda (0..1): köz, rüzgâr, binicinin eğilmesi buna bakar
var leaving := "" # dörtnal ile depar arasında: sönmekte olan
var fading := 0.0 # ondan ne kadar kaldı (1 → 0)
var gait_time := 0.0 # şimdiki hareket ne kadardır oynuyor (sn)
var tilt := 0.0 # yokuşun eğimi (radyan; burnu yukarı +)
var alive := true
var rider: PlanetPlayer # binen; yoksa null
var braking := false
var bank := 0.0
var pull := 0.0 # binen ya da inen onu yana çekiyor (radyan; planet_rider.gd)
var buried := false # toprağın altında: görünmez, itişmez
var out := 1.0 # topraktan ne kadar çıkmış (0..1)
var shine := StandardMaterial3D.new() # kalkarken ve gömülürken köz rengi parıltı
var look := ShaderMaterial.new()
var light := OmniLight3D.new()
var wind := 0.0
var heat := 1.0 # közün gücü, HEAT'in çarpanı (0: sönük)
var body_radius := 0.6
var body_weight := 6.0

@onready var model: Node3D = $Model
@onready var player: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
@onready var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]


func _ready() -> void:
	add_to_group("at")
	model.scale = Vector3.ONE * SCALE
	model.position.y = -FLOOR
	for clip in player.get_animation_list():
		player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		dress(mesh.mesh.surface_get_material(0))
		mesh.material_override = look
		mesh.material_overlay = shine
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shine.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	shine.albedo_color = Color(EMBER, 0.0)
	var chest := bone("chest")
	light.light_color = EMBER
	light.omni_range = EMBER_RANGE
	chest.add_child(light)
	light.position = EMBER_AT - rest_of("chest")
	burn(0.0)
	add_child(PlanetEmbers.new(self)) # toynaklarından savrulan közler
	player.mixer_applied.connect(blend_gallops)
	player.play(IDLE)
	player.seek(randf() * player.current_animation_length)


## Eyerin çukuru (dünyada): atın gövdesiyle birlikte sallanır
func saddle() -> Transform3D:
	var bone_id := skeleton.find_bone(SADDLE_BONE)
	var moved := skeleton.global_transform * skeleton.get_bone_global_pose(bone_id) * skeleton.get_bone_global_rest(bone_id).affine_inverse()
	return Transform3D(moved.basis.orthonormalized(), moved * SEAT)


func dress(from: BaseMaterial3D) -> void:
	look.shader = SURFACE
	look.set_shader_parameter("albedo_map", from.albedo_texture)
	look.set_shader_parameter("normal_map", from.normal_texture)
	look.set_shader_parameter("orm_map", from.roughness_texture)
	look.set_shader_parameter("noise", PlanetMaterials.noise_cube())


## Közün parlaklığı ve rüzgâr: hıza göre
func burn(delta: float) -> void:
	var run := smoothstep(1.0, FULL_SPEED, speed)
	wind += delta * (1.2 + speed * 1.1)
	var now: float = lerpf(lerpf(HEAT[0], HEAT[1], run), DASH_HEAT, dash) * heat
	look.set_shader_parameter("heat", lerpf(HEAT[2], now, out) if heat > 0.0 else 0.0)
	look.set_shader_parameter("wind", wind)
	look.set_shader_parameter("gust", lerpf(lerpf(GUST[0], GUST[1], run), DASH_GUST, dash))
	light.light_energy = EMBER_LIGHT * now * out


func bone(title: String) -> BoneAttachment3D:
	var holder := BoneAttachment3D.new()
	skeleton.add_child(holder)
	holder.bone_name = title
	return holder


func rest_of(title: String) -> Vector3:
	return skeleton.get_bone_global_rest(skeleton.find_bone(title)).origin


## Gezegene koy (sahneye eklemeden önce de çağrılabilir), toward'a dönük
func place(at: Vector3, toward := Vector3.ZERO) -> void:
	direction = at.normalized()
	facing = PlanetMove.tangent(direction, toward - direction * planet.radius if toward != Vector3.ZERO else Vector3.FORWARD)
	speed = 0.0
	want = Vector3.ZERO
	tilt = slope()
	if is_inside_tree():
		apply_transform()


func _enter_tree() -> void:
	if planet:
		apply_transform()


func ground(at: Vector3) -> float:
	return maxf(planet.height_at(at), 0.0)


## Ön ve arka toynakların bastığı zeminin eğimi
func slope() -> float:
	var step := facing * LENGTH
	var from := direction * planet.radius
	return atan2(ground((from + step).normalized()) - ground((from - step).normalized()), LENGTH * 2.0)


func apply_transform() -> void:
	var upright := PlanetMove.surface_basis(direction, facing)
	# Gövde ön ve arka toynakların ortasında durur: tepede toprağa gömülmez, çukurda havada kalmaz
	var from := direction * planet.radius
	var middle := (ground((from + facing * LENGTH).normalized()) + ground((from - facing * LENGTH).normalized())) / 2.0
	global_position = direction * (planet.radius + middle)
	global_basis = upright * Basis(Vector3.RIGHT, -tilt) * Basis(Vector3.BACK, bank + pull)
	global_position += direction * absf(sin(bank + pull)) * HOOF_SIDE


## at'ten way yönünde reach metre ötesi atın gidebileceği yer mi
func open_to(at: Vector3, way: Vector3, reach: float) -> bool:
	var there := (at * planet.radius + way * reach).normalized()
	return absf(ground(there) - ground(at)) / reach < STEEPEST and PlanetMove.open_at(planet, objects, decor, there) \
			and not PlanetMove.cliff(planet, at, there)


## Burada toward'a dönük durabilir mi: ortası, burnu ve sağrısı boş
func fits(at: Vector3, toward: Vector3) -> bool:
	return PlanetMove.open_at(planet, objects, decor, at) and open_to(at, toward, NOSE) and open_to(at, -toward, NOSE)


## İstenen yöne en yakın açık yön; hiçbiri açık değilse ZERO
func open_way(wanted: Vector3) -> Vector3:
	var near_only := Vector3.ZERO
	for angle: float in WAYS:
		var way := wanted.rotated(direction, angle)
		if not open_to(direction, way, NOSE) or not open_to(direction, way, NOSE / 2):
			continue
		if speed * LOOK < NOSE or (open_to(direction, way, speed * LOOK) and open_to(direction, way, (NOSE + speed * LOOK) / 2)):
			return way
		if near_only == Vector3.ZERO:
			near_only = way
	return near_only


## at'te topraktan kalkar
func rise(at: Vector3, toward: Vector3) -> void:
	direction = at.normalized()
	facing = PlanetMove.tangent(direction, toward)
	speed = 0.0
	want = Vector3.ZERO
	tilt = slope()
	bank = 0.0
	buried = false
	alive = true
	out = 0.0
	apply_transform()


func rising() -> bool:
	return not buried and out < 1.0


## Toprağa dön; at_once: beklemeden (görülmeyecek kadar uzakta)
func sink(at_once := false) -> void:
	buried = true
	alive = false
	want = Vector3.ZERO
	speed = 0.0
	if at_once:
		out = 0.0


func update_burial(delta: float) -> void:
	out = move_toward(out, 0.0 if buried else 1.0, delta / (SINK_TIME if buried else RISE_TIME))
	visible = out > 0.0
	model.position.y = -FLOOR - DEPTH * (1.0 - smoothstep(0.0, 1.0, out))
	shine.albedo_color.a = 0.8 * (1.0 - out)


func _process(delta: float) -> void:
	if visible:
		burn(delta)


func _physics_process(delta: float) -> void:
	if planet == null:
		return
	if out < 1.0 or buried:
		update_burial(delta)
		if buried:
			return
	var goal := 0.0
	var turned := 0.0
	var heading := open_way(PlanetMove.tangent(direction, want)) if want != Vector3.ZERO and out >= 1.0 else Vector3.ZERO
	if heading != Vector3.ZERO:
		var turn := facing.signed_angle_to(heading, direction)
		goal = want_speed * lerpf(1.0, CORNERING, smoothstep(0.6, 1.8, absf(turn)))
		var most := lerpf(TURN[0], TURN[1], clampf(speed / FULL_SPEED, 0.0, 1.0)) * delta
		turned = clampf(turn, -most, most)
		facing = facing.rotated(direction, turned)
	speed = move_toward(speed, goal, ((DASH_UP if goal > FULL_SPEED else SPEED_UP) if goal > speed else (BRAKE if braking else SPEED_DOWN)) * delta)
	if speed > 0.01:
		if open_to(direction, facing, NOSE):
			direction = (direction * planet.radius + facing * speed * delta).normalized()
		else:
			speed = 0.0
	want = Vector3.ZERO # her karede yeniden istenir
	braking = false
	facing = PlanetMove.tangent(direction, facing)
	tilt = lerpf(tilt, slope(), 1.0 - exp(-TILT_RATE * delta))
	bank = lerpf(bank, -turned / delta * speed * BANK / 1.7, 1.0 - exp(-5.0 * delta))
	apply_transform()
	update_gait(delta)


## Hıza uyan hareket; oynatma hızı toynak yerde kaymayacak kadar
func update_gait(delta: float) -> void:
	gait_time += delta
	fading = move_toward(fading, 0.0, delta / MELT)
	dash = move_toward(dash, 1.0 if player.current_animation == GALLOPS[1] else 0.0, delta / MELT)
	if speed < 0.15:
		start_gait(IDLE)
		player.speed_scale = 1.0
		return
	for gait: Array in GAITS:
		if speed > gait[2]:
			continue
		var title: String = gait[0]
		if title in GALLOPS and player.current_animation in GALLOPS and title != player.current_animation:
			if gait_time < BLEND: # tırıstan yeni çıktı: önce o geçiş bitsin
				return
			change_gallop(title)
		start_gait(title)
		player.speed_scale = speed / lerpf(gait[1], natural_speed(leaving), smoothstep(0.0, 1.0, fading))
		return


func start_gait(title: String) -> void:
	if player.current_animation == title:
		return
	gait_time = 0.0
	fading = 0.0
	player.play(title, BLEND)


func natural_speed(title: String) -> float:
	for gait: Array in GAITS:
		if gait[0] == title:
			return gait[1]
	return 1.0


## Dörtnal ↔ depar: yeni hareket adımın aynı anından başlar, eskisi de adımını sürdürerek söner (blend_gallops). AnimationPlayer'ın kendi geçişi yenisini
## baştan başlatıyor, toynaklar şaşıyordu
func change_gallop(title: String) -> void:
	leaving = player.current_animation
	fading = 1.0 - fading
	var at := player.current_animation_position
	player.play(title, 0.0)
	player.seek(at, true)


## Animasyondan hemen sonra: sönen hareketin aynı andaki duruşunu, kalan payı kadar karıştırır
func blend_gallops() -> void:
	if fading <= 0.0 or not player.current_animation in GALLOPS:
		return
	var old := player.get_animation(leaving)
	var at := player.current_animation_position
	var share := smoothstep(0.0, 1.0, fading)
	for track in old.get_track_count():
		var bone_id := skeleton.find_bone(old.track_get_path(track).get_concatenated_subnames())
		if bone_id == -1:
			continue
		match old.track_get_type(track):
			Animation.TYPE_ROTATION_3D:
				skeleton.set_bone_pose_rotation(bone_id, skeleton.get_bone_pose_rotation(bone_id).slerp(old.rotation_track_interpolate(track, at), share))
			Animation.TYPE_POSITION_3D:
				skeleton.set_bone_pose_position(bone_id, skeleton.get_bone_pose_position(bone_id).lerp(old.position_track_interpolate(track, at), share))
