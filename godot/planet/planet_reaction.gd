# Düşmanın darbeye tepkisi (planet_enemy.gd'nin "reaction"ı): bükülür, sendeler, yere serilip kalkar; mührü kırılınca nasıl yıkılacağı da burada.
# Hareketler Meshy'den (assets/animations/dovus/dovus.scn). Geri itilmeyi kod taşır: yüzeyi izler, duvarda durur. Tepki sürerken düşman
# başka bir şey yapmaz (planet_enemy.gd _physics_process). Yerdeyken üstüne tıklanırsa oyuncu bitirici vuruşu yapar (is_down).
# Darbenin gücü (force): 1 bükülür, 2 sendeler, 3 yere serilir, 4 bitirici vuruş.

class_name PlanetReaction
extends RefCounted

const FILE := "res://assets/animations/dovus/dovus.scn"
# from / to: klibin oynanan yeri (sn), push: geri itilme (m, boy 1 iken), rise: uçuşun yükseklik oranı
const CLIPS := {
	"bukulme": {"from": 0.0, "to": 0.62, "speed": 1.2, "push": 0.45},
	"savrulma": {"from": 0.42, "to": 2.5, "speed": 1.75, "push": 0.9},
	"yikilma": {"from": 0.12, "to": 1.72, "speed": 1.3, "push": 1.5, "rise": 0.4},
	"kalkma": {"from": 0.2, "to": 1.62, "speed": 1.15, "push": 0.0},
	"ucarak": {"from": 0.74, "to": 2.1, "speed": 1.1, "push": 2.6},
	"dizustu": {"from": 0.35, "to": 2.45, "speed": 1.35, "push": 0.3, "rise": 0.3},
}
const STANDING := ["bukulme", "savrulma"]
const FALLS := ["ucarak", "dizustu"]
const LIE_TIME := 1.0 # serilince yerde kaldığı süre (sn)
const HOLD_TIME := 1.6 # bitirici vuruş gelirken en çok bu kadar daha
const ROLL_OVER := 0.4 # kalkarken sırtüstünden dönüşü (sn, klibin saati)
const LANDS := {"yikilma": 0.86, "ucarak": 0.44, "dizustu": 1.7} # bedenin yere vardığı an (kesilmiş klibin saniyesi)

static var travels := {} # hareket → geri gidişin eğrisi (0..1), 30 / sn

var enemy: PlanetEnemy
var kind := "" # süren tepki; boşsa yok
var time := 0.0 # klibin saniyesi
var way := Vector3.ZERO # itildiği yön (teğet)
var reach := 0.0 # m
var lying := 0.0 # yerde kalacağı süre
var model_turn := Quaternion.IDENTITY


func _init(of: PlanetEnemy) -> void:
	enemy = of


## Bir düşman türünün kütüphanesine tepkileri ekle (bir kez; planet_enemy.gd prepare_shared_animations). clips: hangileri
static func prepare(library: AnimationLibrary, player: AnimationPlayer, skeleton: Skeleton3D, fit: bool, clips: Array) -> void:
	if not ResourceLoader.exists(FILE):
		return
	for title: String in clips:
		var spec: Dictionary = CLIPS[title]
		var whole := RigAnimations.take(FILE, title, player, skeleton, false, fit)
		var part: Animation
		if title == "kalkma":
			line_up(whole, spec["from"], library.get_animation("yikilma"), skeleton)
			part = RigAnimations.cut(whole, spec["from"], spec["to"], library.get_animation("yikilma"), ROLL_OVER)
		else:
			part = RigAnimations.cut(whole, spec["from"], spec["to"])
		var root := RigAnimations.take_root(part, skeleton, spec.get("rise", 1.0))
		if not travels.has(title):
			travels[title] = curve(root)
		library.add_animation(title, part)


## Kalkış yan yatarken başlar, düşüş sırtüstü biter: bedenin yerdeki doğrultusu tutsun diye kalkışın başı döndürülür, ayağa kalkarken
## geri alınır; sonunda düşman yine önüne bakar
static func line_up(animation: Animation, from: float, fall: Animation, skeleton: Skeleton3D) -> void:
	var track := RigAnimations.hips_track(animation, Animation.TYPE_ROTATION_3D)
	var last := RigAnimations.hips_track(fall, Animation.TYPE_ROTATION_3D)
	if track == -1 or last == -1:
		return
	var parent := skeleton.get_bone_parent(skeleton.find_bone(RigAnimations.HIPS_BONE))
	var base := skeleton.get_bone_global_rest(parent).basis.get_rotation_quaternion() if parent != -1 else Quaternion.IDENTITY
	# Kalçanın kendi +y'si belden yukarı bakar: yatarken yerdeki izi bedenin doğrultusudur
	var lies := base * fall.rotation_track_interpolate(last, fall.length) * Vector3.UP
	var rises := base * animation.rotation_track_interpolate(track, from) * Vector3.UP
	var begin := atan2(lies.x, lies.z) - atan2(rises.x, rises.z)
	var front := base * animation.rotation_track_interpolate(track, animation.length) * (skeleton.get_bone_global_rest(skeleton.find_bone(RigAnimations.HIPS_BONE)).basis.get_rotation_quaternion().inverse() * Vector3.BACK)
	var end := -atan2(front.x, front.z)
	for key in animation.track_get_key_count(track):
		var at := animation.track_get_key_time(track, key)
		var turn := lerp_angle(begin, end, smoothstep(0.35, 1.3, at))
		animation.track_set_key_value(track, key, (base.inverse() * Quaternion(Vector3.UP, turn) * base * (animation.track_get_key_value(track, key) as Quaternion)).normalized())


## Yolun ne kadarının gidildiği (0..1), geriye doğru en uzak yere göre
static func curve(root: PackedVector2Array) -> PackedFloat32Array:
	var way_back := PackedFloat32Array()
	var most := 0.01
	for at in root:
		most = maxf(most, -at.y)
	for at in root:
		way_back.append(clampf(-at.y / most, 0.0, 1.0))
	return way_back


func knows(title: String) -> bool:
	return enemy.animation_player.has_animation("hareket/" + title)


func active() -> bool:
	return kind != ""


## Yerde: bitirici vuruş yapılabilir
func is_down() -> bool:
	return kind == "yerde" or (kind == "yikilma" and time > LANDS["yikilma"]) or (kind == "kalkma" and time < 0.7)


## Tepkiyi başlat. from: vuranın yeri. push: itilme çarpanı
func start(title: String, from: Vector3, push := 1.0) -> bool:
	if not knows(title):
		return false
	if kind == "":
		model_turn = enemy.model.quaternion
	kind = title
	time = 0.0
	way = PlanetMove.tangent(enemy.direction, enemy.global_position - from)
	reach = float(CLIPS[title]["push"]) * push
	enemy.goal = Vector3.ZERO
	enemy.taunt_time = 0.0
	enemy.stun_time = 0.0
	enemy.attack_time = -1.0
	enemy.current = "hareket/" + title
	enemy.animation_player.play("hareket/" + title, 0.06 if title != "kalkma" else 0.0)
	enemy.animation_player.seek(0.0, true)
	enemy.animation_player.speed_scale = CLIPS[title]["speed"]
	return true


## Süren tepkiyi ilerlet; bittiyse false (düşman kendine geldi)
func update(delta: float) -> bool:
	if kind == "":
		return false
	if kind == "yerde":
		lying -= delta
		if lying <= 0.0:
			start("kalkma", enemy.global_position - enemy.facing)
		return true
	move(delta)
	var spec: Dictionary = CLIPS[kind]
	if kind == "kalkma":
		lean(1.0 - smoothstep(0.3, 1.0, time))
	if time < float(spec["to"]) - float(spec["from"]):
		return true
	if kind == "yikilma":
		kind = "yerde"
		lying = LIE_TIME
		return true
	stop()
	return false


## Klibin saatini ve itilmeyi yürüt; düşen beden zeminin eğimine yatar, yere varınca toz kalkar
func move(delta: float) -> void:
	var before := time
	time += delta * float(CLIPS[kind]["speed"])
	var step := gone(time) - gone(before)
	if reach > 0.0 and step != 0.0:
		way = PlanetMove.tangent(enemy.direction, way)
		enemy.direction = PlanetMove.slide(enemy.planet, enemy.objects, enemy.decor, enemy.direction, way * step * reach)
		enemy.facing = PlanetMove.tangent(enemy.direction, enemy.facing)
		enemy.apply_transform()
	if LANDS.has(kind):
		var lands: float = LANDS[kind]
		lean(smoothstep(lands * 0.5, lands, time))
		if before < lands and time >= lands:
			PlanetBlows.dust(enemy.global_position - enemy.facing * 0.3, 9, 1.1, way)


func gone(at: float) -> float:
	if STANDING.has(kind) or kind == "dizustu": # ayakta: birden itilir, hemen durur
		return 1.0 - pow(1.0 - clampf(at / 0.45, 0.0, 1.0), 3.0)
	var curve_now: PackedFloat32Array = travels.get(kind, PackedFloat32Array())
	if curve_now.is_empty():
		return 0.0
	var i := clampf(at * RigAnimations.ROOT_RATE, 0.0, curve_now.size() - 1.0)
	return lerpf(curve_now[int(i)], curve_now[mini(int(i) + 1, curve_now.size() - 1)], i - int(i))


func lean(how_far: float) -> void:
	enemy.model.quaternion = model_turn.slerp(PlanetMove.lie(enemy.planet, enemy.direction, enemy.facing) * model_turn, how_far)


func stop() -> void:
	if kind == "":
		return
	kind = ""
	enemy.model.quaternion = model_turn
	enemy.current = ""
	enemy.animation_player.speed_scale = 1.0


## Mührü kırıldı: nasıl yıkılacağı. Yerdeyse olduğu yerde kalır; ağır darbede geriye uçar; hafifte dizlerinin üstüne çöker ya da eski yıkılışı.
## Bedenin yere varacağı süreyi (sn) döndürür; -1: düşmanın kendi yıkılışı oynasın
func fall(from: Vector3, force: int) -> float:
	if is_down():
		enemy.animation_player.speed_scale = 0.0 if kind != "yikilma" else float(CLIPS["yikilma"]["speed"])
		kind = "yerde"
		return 0.45
	var title := "ucarak" if force >= 3 else ("dizustu" if randf() < 0.5 else "")
	var push: float = {3: 1.0, 4: 1.0}.get(force, 0.85)
	if title == "" or not start(title, from, push):
		stop()
		return -1.0
	return float(LANDS[title]) / float(CLIPS[title]["speed"]) + (0.45 if title == "ucarak" else 0.3)


## Ölü beden: yalnızca itilme sürer
func update_fall(delta: float) -> void:
	if FALLS.has(kind) and time < float(CLIPS[kind]["to"]) - float(CLIPS[kind]["from"]):
		move(delta)
