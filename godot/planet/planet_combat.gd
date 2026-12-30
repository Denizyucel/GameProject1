# Ruh Kıran'ın kılıç dövüşü (planet_player.gd'nin "combat"ı; hareketler Meshy'den, assets/animations/dovus/dovus.scn).
#   Zincir: savuruş → ters savuruş → tepeden indirme. İlk ikisi önündeki herkesi biçer, üçüncüsü yere serer. Düşmana bir kez tıklamak ölene kadar
#     vurur; vuruş sürerken yeniden tıklamak toparlanmayı keser, sıradaki vuruş daha erken gelir (free).
#   Sıçrama: kovalanan düşman LEAP_RANGE uzaklığındaysa üstüne atlayıp tepesinden iner, çevresindekileri savurur (LEAP_REST sn'de bir).
#   Bitirici: yere serilmiş düşmana yetişince kılıç iki elle saplanır, mührü kırılır.
#   Karşılama (F): düşmanın pençesi indiği an (parıltısı: planet_glint.gd) kılıç oradaysa hasar yok; düşman sendeler, ardından gelen vuruş ağırdır.
# Her hareket kalçasının gerçek yolunu taşır (RigAnimations.take_root): beden öne kod ile gider, basan ayak kaymaz. Hedefe kalan mesafeyi atılma
# (lunge) kapatır. Zamanlar klibin kendi saniyesiyle: from / to oynanan yer, hit darbe anı, free bundan sonra kesilebilir.

class_name PlanetCombat
extends RefCounted

const FILE := "res://assets/animations/dovus/dovus.scn"
# force: düşmanda ne yapar (planet_reaction.gd): 1 bükülür, 2 sendeler, 3 yere serilir, 4 bitirici. side: ana hedefin yanındakilere düşen hasar payı.
# reach: erişim (m), arc: ne kadar önde olmalı (kosinüs), stand: darbe anında hedeften uzaklık, lunge: en çok bu kadar atılır (m), stop: HitStop (sn)
const CHAIN := [
	{"name": "savurus", "from": 0.14, "hit": 0.52, "free": 0.74, "to": 0.9, "speed": 1.15, "damage": 9.0, "side": 0.6, "force": 1,
		"reach": 2.3, "arc": 0.1, "stand": 1.35, "lunge": 1.1, "stop": 0.14, "shake": 0.35},
	{"name": "ters", "from": 0.84, "hit": 1.19, "free": 1.42, "to": 1.6, "speed": 1.15, "damage": 9.0, "side": 0.6, "force": 1,
		"reach": 2.3, "arc": 0.1, "stand": 1.35, "lunge": 1.0, "stop": 0.14, "shake": 0.35},
	{"name": "indirme", "from": 0.46, "hit": 1.12, "free": 1.48, "to": 1.72, "speed": 1.2, "damage": 17.0, "side": 0.5, "force": 3,
		"reach": 2.4, "arc": 0.6, "stand": 1.35, "lunge": 1.2, "stop": 0.26, "shake": 0.6},
]
const LEAP := {"name": "sicrama", "from": 1.36, "hit": 2.42, "free": 2.8, "to": 3.1, "speed": 1.3, "damage": 17.0, "side": 0.5, "force": 3,
	"reach": 2.3, "arc": -1.0, "stand": 1.1, "lunge": 5.5, "stop": 0.32, "shake": 0.75, "rise": 0.55, "off": 1.62}
const FINISHER := {"name": "bitirici", "from": 0.55, "hit": 1.73, "free": 2.05, "to": 2.1, "speed": 1.4, "damage": 60.0, "side": 0.0, "force": 4,
	"reach": 2.6, "arc": -1.0, "stand": 1.2, "lunge": 2.2, "stop": 0.5, "shake": 0.8}
const PARRY := {"name": "karsilama", "from": 0.0, "hit": 9.0, "free": 0.62, "to": 0.85, "speed": 1.35}
const CHAIN_GAP := 0.8 # vuruş bittikten sonra bu kadar içinde gelen vuruş zinciri sürdürür (sn)
const ENGAGE := 2.4 # hedef bu kadar yakındaysa vuruşa başlar (aradaki mesafeyi atılma kapatır)
const ENGAGE_BLOCKED := 1.7 # arada engel varsa
const LEAP_RANGE := [3.1, 5.6] # m
const LEAP_REST := 6.0
const PARRY_KEY := KEY_F
const PARRY_WINDOW := [0.03, 0.42] # basıştan sonra karşılayabildiği aralık (sn)
const PARRY_REST := 0.8 # iki karşılama arası en az (sn)
const PARRY_ARC := -0.35 # saldıran ne kadar önde olmalı
const PARRY_REACH := 3.5 # F'ye basınca bu kadar yakındaki saldırana döner
const RIPOSTE := 1.3 # karşılamadan sonra bu kadar içinde gelen vuruş ağırdır (sn)
const RIPOSTE_SPEED := 1.25 # ve bu kadar hızlı
const NEXT_REACH := 3.6 # hedefi ölünce yeniden tıklandıysa bu kadar yakındakine geçer
const TURN := 9.0 # darbeden önce hedefe dönme sıkılığı
# Vuruşun temposu: kılıç kalkarken ağırlaşır, inerken hızlanır (toplam süre aynı kalır)
const WINDUP := 0.84
const SNAP := 1.65
const FOLLOW := 0.92 # darbeden sonra
const SNAP_FROM := [0.25, 0.14] # darbeden bu kadar önce hızlanmaya başlar, tam hızına varır (klibin saniyesi)
const JOLT := [0.0, 0.45, 0.7, 1.0, 1.0] # darbenin gücüne (force) göre çakış, titreme ve kameranın tekmesi
const BLEND := 0.09
const PARRY_HINT := "Düşman parlayınca F'ye bas: darbeyi karşıla"
const FINISH_HINT := "Yere serildi: üstüne tıkla, mührünü kır"

static var hinted := {} # bu açılışta gösterilen ipuçları

var player: PlanetPlayer
var chain: Array[Dictionary] = []
var leap := {}
var finisher := {}
var parry := {}
var trail: PlanetSwordTrail

var time := 0.0 # süren hareketin klibindeki saniye (from'dan başlar)
var speed := 1.0
var landed := false # darbesi indi
var victim: Node3D # bu hareketin hedefi (boş olabilir)
var lunge := 0.0
var link := 0 # zincirin sıradaki vuruşu
var linked_until := 0.0
var queued := false # vuruş sürerken yeniden tıklandı
var queued_at: Variant # Shift + tıkta nereye
var walk_next := false # vuruş sürerken yere tıklandı: biter bitmez oraya
var leap_left := 0.0
var parry_left := 0.0
var riposte_left := 0.0
var parried_one := false # bu karşılama tuttu
var clock := 0.0 # oyun saati (sn)


func _init(of: PlanetPlayer) -> void:
	player = of


## Hareketleri oyuncunun kütüphanesine hazırla (planet_player.gd _ready; kılıç takıldıktan sonra)
func prepare(library: AnimationLibrary) -> void:
	var moves := load_moves(library, player.animation_player, player.skeleton)
	chain = moves["chain"]
	leap = moves["leap"]
	finisher = moves["finisher"]
	parry = moves["parry"]
	if not finisher.is_empty():
		aim_finisher()
	if player.sword and is_instance_valid(player.sword):
		trail = PlanetSwordTrail.new(player.skeleton, player.sword)
		player.add_child(trail)


## Bütün hareketleri bir iskelete uydurup kütüphanesine ("hareket") koy: Ruh Kıran ve yansıması Ayna Tayfı (planet_mirror.gd) aynı yerden alır
static func load_moves(library: AnimationLibrary, animations: AnimationPlayer, skeleton: Skeleton3D) -> Dictionary:
	var moves := {"leap": {}, "finisher": {}, "parry": {}}
	var links: Array[Dictionary] = []
	if ResourceLoader.exists(FILE):
		for spec: Dictionary in CHAIN:
			links.append(load_move(spec, library, animations, skeleton))
		moves["leap"] = load_move(LEAP, library, animations, skeleton)
		moves["finisher"] = load_move(FINISHER, library, animations, skeleton)
		moves["parry"] = load_move(PARRY, library, animations, skeleton)
	else: # hareketler yok (Git dışında): eski vuruşlar
		for i in PlanetPlayer.ATTACK_FILES.size():
			if not ResourceLoader.exists(PlanetPlayer.ATTACK_FILES[i]):
				continue
			var animation := RigAnimations.take(PlanetPlayer.ATTACK_FILES[i], "mixamo_com", animations, skeleton, false, true)
			RigAnimations.remove_root_motion(animation)
			library.add_animation("vurus%d" % (i + 1), animation)
			var move: Dictionary = CHAIN[mini(i, CHAIN.size() - 1)].duplicate()
			move.merge({"clip": "hareket/vurus%d" % (i + 1), "from": 0.0, "to": animation.length, "free": animation.length, "speed": 1.3, "way": PackedVector2Array()}, true)
			move["hit"] = animation.length * RigAnimations.fastest_hand_moment(animations, skeleton, move["clip"])
			links.append(move)
	moves["chain"] = links
	return moves


static func load_move(spec: Dictionary, library: AnimationLibrary, animations: AnimationPlayer, skeleton: Skeleton3D) -> Dictionary:
	var move := spec.duplicate()
	var whole := RigAnimations.take(FILE, spec["name"], animations, skeleton, false, true)
	var animation := RigAnimations.cut(whole, spec["from"], minf(spec["to"], whole.length)) # bitirici son duruşunda biraz bekler: to klipten uzun
	move["way"] = RigAnimations.take_root(animation, skeleton, spec.get("rise", 1.0))
	library.add_animation(spec["name"], animation)
	move["clip"] = "hareket/" + String(spec["name"])
	return move


## Bitirici vuruşta kılıcın ucu yatanın göğsüne insin: ucun bedene göre yeri ölçülür (x yana, y öne; m)
func aim_finisher() -> void:
	finisher["tip"] = Vector2(0.0, finisher["stand"])
	if not player.sword or not is_instance_valid(player.sword):
		return
	var pivot := player.sword.get_parent() as Node3D
	var hand := player.skeleton.find_bone("mixamorig_RightHand")
	player.animation_player.play(finisher["clip"])
	player.animation_player.seek(float(finisher["hit"]) - float(finisher["from"]), true)
	var at := player.skeleton.global_transform * player.skeleton.get_bone_global_pose(hand) * pivot.transform
	var tip := player.global_transform.affine_inverse() * (at.origin + at.basis.y.normalized() * PlanetSwordTrail.TIP)
	finisher["tip"] = Vector2(tip.x, tip.z)
	player.animation_player.stop()


## Bütün hareketler (deneme parkuru sırayla oynatır)
func all_moves() -> Array[Dictionary]:
	var list := chain.duplicate()
	for move: Dictionary in [leap, finisher, parry]:
		if not move.is_empty():
			list.append(move)
	return list


func active() -> bool:
	return not player.attack.is_empty()


func doing(title: String) -> bool:
	return active() and player.attack.get("name", "") == title


## Her fizik karesinde (vuruş sürmese de): bekleme süreleri
func tick(delta: float) -> void:
	clock += delta
	leap_left -= delta
	parry_left -= delta
	riposte_left -= delta
	if trail and trail.on and not active(): # vuruş dışarıdan kesildi (takla, ölüm, sahne)
		trail.on = false


## Kovalanan düşmana bu uzaklıktan vuruşa başlanır mı
func in_range(enemy: Node3D) -> bool:
	if enemy.has_method("is_falling") and enemy.is_falling():
		return false # savruluyor: yere varsın
	var distance := player.ground_distance(enemy.global_position)
	if distance <= ENGAGE_BLOCKED:
		return true
	return (distance <= ENGAGE or can_leap(enemy, distance)) and PlanetMove.clear_way(player.planet, player.objects, player.decor, player.direction, enemy.global_position.normalized())


func can_leap(enemy: Node3D, distance: float) -> bool:
	return leap_left <= 0.0 and not leap.is_empty() and distance >= LEAP_RANGE[0] and distance <= LEAP_RANGE[1] and not is_down(enemy) \
		and absf(enemy.global_position.length() - player.global_position.length()) < 1.2


static func is_down(enemy: Node3D) -> bool:
	return enemy != null and enemy.has_method("is_down") and enemy.is_down()


## Duruma göre doğru vuruş: yatana bitirici, uzaktakine sıçrama, yoksa zincirin sıradaki halkası
func strike(toward: Vector3, enemy: Node3D = null) -> void:
	if chain.is_empty():
		return
	if enemy == null:
		enemy = nearest(ENGAGE, 0.6, PlanetMove.tangent(player.direction, toward - player.global_position)) # Shift + tık: o yöndeki
	var distance := player.ground_distance(enemy.global_position) if enemy else 0.0
	if is_down(enemy) and not finisher.is_empty() and distance <= ENGAGE:
		enemy.hold_down()
		start(finisher, enemy.chest_point(), enemy)
	elif enemy and can_leap(enemy, distance):
		leap_left = LEAP_REST
		start(leap, enemy.global_position, enemy)
	elif riposte_left > 0.0:
		link = 0
		start(chain[-1], toward, enemy, RIPOSTE_SPEED)
	else:
		if clock > linked_until:
			link = 0
		var move := chain[link]
		link = (link + 1) % chain.size()
		start(move, toward, enemy)
	riposte_left = 0.0


func start(move: Dictionary, toward: Vector3, enemy: Node3D = null, faster := 1.0) -> void:
	player.sheath.snap(true)
	player.target = Vector3.ZERO
	player.path.clear()
	player.walking = false
	if (toward - player.global_position).length() > 0.05:
		player.facing = PlanetMove.tangent(player.direction, toward - player.global_position) # vuruşta beklemeden hedefe dön
	player.attack = move
	victim = enemy
	time = move["from"]
	speed = float(move["speed"]) * faster
	landed = false
	queued = false
	queued_at = null
	walk_next = false
	lunge = 0.0
	if move.has("lunge") and enemy:
		var step := RigAnimations.root_at(move["way"], float(move["hit"]) - float(move["from"])) # hareketin kendi yolu
		var gap: float = player.ground_distance(toward)
		if move == finisher: # ucun ineceği yer (hareketin yana kayması dahil) göğsüne gelecek kadar döner ve yaklaşır
			var tip: Vector2 = move["tip"] + step
			player.facing = player.facing.rotated(player.direction, -asin(clampf(tip.x / maxf(gap, 0.5), -0.5, 0.5)))
			lunge = clampf(sqrt(maxf(gap * gap - tip.x * tip.x, 0.0)) - tip.y, -0.9, move["lunge"])
		else:
			lunge = clampf(gap - step.y - float(move["stand"]), 0.0, move["lunge"])
	player.apply_transform()
	player.animation_player.play(move["clip"], BLEND)
	player.animation_player.seek(0.0, true)
	player.animation_player.speed_scale = speed


## Süren vuruşu ilerlet (planet_player.gd _physics_process)
func update(delta: float) -> void:
	var move := player.attack
	var from: float = move["from"]
	var hit: float = move["hit"]
	var before := time
	var pace := speed * tempo(move, time)
	player.animation_player.speed_scale = pace
	time += delta * pace
	travel(move, before)
	var off: float = move.get("off", -1.0)
	if off > 0.0: # sıçrama: havadayken ayaklar zemini aramaz
		player.feet.active = time < off or time > hit
	if trail:
		trail.on = time > maxf(from, hit - 0.24) and time < hit + 0.1
		trail.strength = 1.0 if int(move.get("force", 0)) >= 3 else 0.75
	if not landed and time >= hit:
		landed = true
		land(move)
		if not active():
			return # darbe bir sahneyi başlattı
	if time >= float(move["free"]) or (parried_one and time > 0.3):
		if walk_next:
			finish()
			player.walk_to_click()
			return
		if queued:
			follow_up()
			return
		if player.keyboard_direction() != Vector3.ZERO:
			finish()
			return
	if time >= float(move["to"]):
		finish()


## Vuruşun o anki temposu (1: hazır hareketin hızı)
static func tempo(move: Dictionary, now: float) -> float:
	var hit: float = move["hit"]
	if not move.has("damage"): # karşılama
		return 1.0
	if now < hit:
		return lerpf(WINDUP, SNAP, smoothstep(hit - SNAP_FROM[0], hit - SNAP_FROM[1], now))
	return lerpf(SNAP, FOLLOW, smoothstep(hit, hit + 0.08, now))


## Bedeni taşı: hareketin kendi yolu + hedefe atılma; darbeden önce hedefe dönmeyi sürdürür
func travel(move: Dictionary, before: float) -> void:
	carry(player, move, before, time, lunge)
	if not landed and move != finisher and is_instance_valid(victim) and victim.alive and player.ground_distance(victim.global_position) > 0.3:
		turn_to(player, victim, TURN * (time - before))
	player.apply_transform()


## Karakteri (oyuncu ya da Ayna Tayfı) hareketin before - now arasındaki yolu kadar taşı; reach: hedefe atılma (m)
static func carry(body: Node3D, move: Dictionary, before: float, now: float, reach: float) -> void:
	var from: float = move["from"]
	var hit: float = move["hit"]
	var starts: float = move.get("off", lerpf(from, hit, 0.25))
	var shift: Vector2 = RigAnimations.root_at(move["way"], now - from) - RigAnimations.root_at(move["way"], before - from)
	shift.y += reach * (smoothstep(starts, hit, now) - smoothstep(starts, hit, before))
	var side: Vector3 = body.direction.cross(body.facing)
	body.direction = PlanetMove.slide(body.planet, body.objects, body.decor, body.direction, side * shift.x + body.facing * shift.y)
	body.facing = PlanetMove.tangent(body.direction, body.facing)


## Vururken hedefine dönmeyi sürdür
static func turn_to(body: Node3D, target: Node3D, amount: float) -> void:
	var want := PlanetMove.tangent(body.direction, target.global_position - body.global_position)
	body.facing = body.facing.rotated(body.direction, body.facing.signed_angle_to(want, body.direction) * (1.0 - exp(-amount)))


## Darbe indi: ana hedef (kovalanan ya da en yakın) tam, erişimdeki ötekiler side kadar hasar alır
func land(move: Dictionary) -> void:
	var reach: float = move["reach"]
	var main := victim if is_instance_valid(victim) and victim.alive and player.ground_distance(victim.global_position) <= reach else nearest(reach, move["arc"], player.facing)
	if move == leap:
		var ground := player.global_position + player.facing * 0.9
		PlanetBlows.dust(ground, 14, 1.9)
		PlanetCamera.shake(0.5)
	elif move == finisher and trail:
		PlanetBlows.dust(player.global_position + player.facing * float((move["tip"] as Vector2).length()), 8, 1.0)
	if main == null:
		return
	var others := around(reach, move["arc"]) if float(move["side"]) > 0.0 else []
	strike_one(main, float(move["damage"]), move["force"])
	if is_instance_valid(main) and main.has_method("is_falling") and main.is_falling():
		hint(player.get_parent(), FINISH_HINT)
	for enemy: Node3D in others:
		if enemy != main and is_instance_valid(enemy) and enemy.alive:
			strike_one(enemy, float(move["damage"]) * float(move["side"]), 3 if move == leap else int(move["force"]) - 1) # yandakiler daha az etkilenir
	if int(move["force"]) >= 3 or (is_instance_valid(main) and not main.alive):
		var up := player.direction
		PlanetBlows.sparks(main.global_position + up * (0.35 if move == finisher else HitSpark.CHEST) - player.facing * 0.3, up,
			up if move == finisher else player.facing, 34 if move == finisher else 22, 1.0)
	else:
		var way := sword_way()
		PlanetBlows.sparks(contact(main), player.direction, (way + player.facing * 0.5).normalized(), 10, 0.75) # hafif vuruş kılıcın gittiği yöne saçar
	PlanetCamera.shake(move["shake"])
	PlanetCamera.punch(float(move["shake"]) * 0.9)
	PlanetCamera.kick(sword_way(), JOLT[int(move["force"])])
	HitStop.freeze(move["stop"])


## Kılıcın gittiği yön (dünya)
func sword_way() -> Vector3:
	var way := trail.sweep() if trail else Vector3.ZERO
	return way if way != Vector3.ZERO else player.facing


## Kılıcın değdiği yer: düşmanın göğsünün oyuncuya bakan yanı
func contact(enemy: Node3D) -> Vector3:
	var chest: Vector3 = enemy.chest_point() if enemy.has_method("chest_point") else enemy.global_position + player.direction * HitSpark.CHEST
	return chest + PlanetMove.tangent(player.direction, player.global_position - enemy.global_position) * 0.25


func strike_one(enemy: Node3D, damage: float, force: int) -> void:
	var power: float = JOLT[clampi(force, 1, 4)]
	PlanetImpact.strike(enemy, contact(enemy), sword_way(), power)
	if enemy.has_method("jolt"):
		enemy.jolt(sword_way(), power)
	if enemy.has_method("take_strike"):
		enemy.take_strike(player.global_position, damage, force)
	else:
		enemy.hit(player.global_position, damage) # kukla, kandil, altın at


## Yeniden tıklandıysa zincirin sıradaki vuruşu; hedefi öldüyse yakındaki bir başkası
func follow_up() -> void:
	var at: Variant = queued_at
	var enemy: Node3D = player.attack_target if player.is_target_valid() else null
	linked_until = clock + CHAIN_GAP
	if at != null:
		strike(at)
		return
	if enemy == null:
		enemy = nearest(NEXT_REACH, -1.0, player.facing)
		player.attack_target = enemy
	if enemy and in_range(enemy):
		strike(enemy.global_position, enemy)
	else:
		finish()


func finish() -> void:
	var hard := player.attack == leap
	player.attack = {}
	linked_until = clock + CHAIN_GAP
	queued = false
	parried_one = false
	if trail:
		trail.on = false
	if hard:
		player.feet.active = true
	player.animation_player.play("hareket/idle", PlanetPlayer.ANIMATION_BLEND)
	player.animation_player.speed_scale = 1.0


## Vuruş sürerken gelen tık (planet_player.gd _unhandled_input): düşmana ise zinciri sürdürür, yere ise bitince oraya yürür
func click(enemy: Node3D, shift: bool, point: Variant) -> void:
	if enemy:
		player.attack_target = enemy
		queued = true
		walk_next = false
		if shift:
			queued_at = enemy.global_position
	elif shift and point != null:
		queued = true
		queued_at = point


func walk_after() -> void:
	player.attack_target = null
	queued = false
	walk_next = true


## F: kılıcı kaldır. Süren vuruşu keser (havadayken ve bitirici vuruşta değil)
func start_parry() -> bool:
	if parry.is_empty() or parry_left > 0.0 or player.bowed or player.ride.mounted() or not player.alive or player.roll_time >= 0 \
			or player.cast_time >= 0 or not player.spear.is_empty() or doing("sicrama") or doing("bitirici") or doing("karsilama"):
		return false
	parry_left = PARRY_REST
	parried_one = false
	var threat := attacker()
	start(parry, threat.global_position if threat else player.global_position + player.facing)
	return true


## Yakında, saldırmakta olan (yoksa en yakın) düşman
func attacker() -> Node3D:
	var best: Node3D = null
	var least := INF
	for enemy: Node3D in around(PARRY_REACH, -1.0):
		var left := player.ground_distance(enemy.global_position)
		if not "attack_time" in enemy or enemy.attack_time < 0 or enemy.attack_has_hit:
			left += 10.0
		if left < least:
			least = left
			best = enemy
	return best


## Düşmanın pençesi / kılıcı değdi (planet_player.gd take_blow): karşılandıysa true
func parries(enemy: Node3D) -> bool:
	if not doing("karsilama"):
		return false
	var since := time / float(PARRY["speed"])
	if since < PARRY_WINDOW[0] or (since > PARRY_WINDOW[1] and not parried_one) \
			or player.facing.dot(PlanetMove.tangent(player.direction, enemy.global_position - player.global_position)) < PARRY_ARC:
		return false
	parried_one = true
	riposte_left = RIPOSTE
	parry_left = 0.0
	if not player.is_target_valid():
		player.attack_target = enemy # karşılığı kendiliğinden gelir; yürümek ya da başkasına tıklamak bırakır
	if enemy.has_method("parried"):
		enemy.parried(player.global_position)
	clash(player, enemy)
	return true


## Vuruşumu karşıladı (planet_mirror.gd): zincir baştan başlar, kollar sarsılır
func blocked() -> void:
	link = 0
	if player.flinch:
		player.flinch.start(PlanetFlinch.FULL_DAMAGE, false)


## Kılıç kılıca: tutan ile vuranın arasında çelik kıvılcımı
static func clash(holder: Node3D, striker: Node3D) -> void:
	var up: Vector3 = holder.direction
	var way := PlanetMove.tangent(up, striker.global_position - holder.global_position)
	var at := holder.global_position + way * 0.65 + up * 1.35
	PlanetMove.add_effect(holder.get_parent(), HitSpark.SCENE.instantiate(), at, up, way)
	PlanetBlows.sparks(at, up, up.cross(way) * (1.0 if randf() < 0.5 else -1.0) + way * 0.3, 26, 1.1, false)
	PlanetCamera.shake(0.45)
	PlanetCamera.punch(0.5)
	HitStop.freeze(0.3)


## Havadayken ve bitirici vuruşta hasar almaz (planet_player.gd take_damage)
func safe() -> bool:
	return doing("bitirici") or (doing("sicrama") and time > float(LEAP["off"]) and time < float(LEAP["hit"]) + 0.1)


## Bitirici vuruşta kamera yaklaşır (planet_camera.gd okur; 0..1)
func closeness() -> float:
	return 1.0 if doing("bitirici") and time < float(FINISHER["hit"]) + 0.25 else 0.0


## Önündeki (way yönünde, arc içinde) en yakın canlı düşman
func nearest(reach: float, arc: float, way: Vector3) -> Node3D:
	var best: Node3D = null
	var least := INF
	for enemy: Node3D in around(reach, arc, way):
		var distance := player.ground_distance(enemy.global_position)
		if distance < least:
			best = enemy
			least = distance
	return best


func around(reach: float, arc: float, way := player.facing) -> Array:
	return player.get_tree().get_nodes_in_group("dusman").filter(func(enemy: Node3D) -> bool:
		if not enemy.alive:
			return false
		var to_enemy: Vector3 = enemy.global_position - player.global_position
		var distance := to_enemy.length()
		return distance <= reach and (distance < 0.3 or way.dot(PlanetMove.tangent(player.direction, to_enemy)) >= arc))


## Bir ipucunu bu açılışta bir kez göster
static func hint(world: Node, text: String) -> void:
	if hinted.has(text) or not "hud" in world or world.hud == null:
		return
	hinted[text] = true
	world.hud.whisper(text, 5.0)
