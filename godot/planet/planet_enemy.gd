# Küre gezegende düşman: eski düşmanın (enemies/enemy.gd) bütün davranışı aynen (dövüş tarzları, rakip seçme, kızma,
# kas gösterisi, pençe ve darbe anı, şaşırma, kırmızı parlama, ölüm ve mühür kırılması); yalnızca hareket küreye uyarlı.
# Navmesh ajanı yerine: yer bir yönle tutulur (direction), yürüyüş PlanetMove.step ile yüzeye teğet adımlar (deniz,
# dik yamaç, gövde, yapı engel; önü kapalıysa yanlara sapar). Yol bulma yok: düşman kısa mesafelerde kovalar.
# Dönüş yalnızca y ekseni etrafında değil, yerel "yukarı"nın etrafında (facing).
# Model: Altın Ölümsüz (assets/enemies/altin-olumsuz.glb; Meshy, 15 bin üçgen, Mixamo adlı iskelet, içinde Walking ve
# Running). Zırhın altını oyunda parlatılır (GOLD_*): dokusu bronza kaçıyordu, bulutlu ışıkta kahverengi kalıyordu.
# Darbeye tepkisi (bükülme, sendeleme, yere serilme, yıkılış) planet_reaction.gd'de; taunt ya da vuruşu ağır darbede kesilir.
# Oyuncudan ACTIVE_RANGE'den uzaksa bekler: engeller (ağaç gövdeleri, yapılar) yalnızca oyuncunun çevresinde biliniyor.

class_name PlanetEnemy
extends "res://enemies/enemy.gd"

const ACTIVE_RANGE := 30.0 # m
const PATROL_RANGE := 75.0 # devriye oyuncudan bu kadar uzaktayken de yürür: uzun caddede uzaktan görünür (m)
const PATROL_SPEED := 1.4
const ARRIVE := 0.3
const MODEL_FILE := "res://assets/enemies/altin-olumsuz.glb"
const GOLD_TINT := Color(1.45, 1.42, 1.25) # dokunun rengi bununla çarpılır
const GOLD_GLOW := 0.07 # kendi renginde hafif ışıma: gölgede de okunsun (0.35 düz turuncu plastik gibi gösteriyordu)

# Şampiyonun nabız atan altın katmanı ve ışığı eski (gümüş zırhlı) modele göreydi; altın zırhta gövdeyi düz sarı bir gölgeye
# çeviriyordu: katman hafif, ışık başının üstünde
const CHAMPION_VEIL := 0.25 # katmanın eskisine oranı
const CHAMPION_LIGHT := 0.9
const CHAMPION_LIGHT_HEIGHT := 3.3

# Kutsanmış düşman (planet_blesser.gd): Kutsayan ayaktayken ve halkasının içindeyken mührü kırılmaz, canı BLESSED_HEALTH'in
# altına inmez; o an altın parlar ve Kutsayan onu yeniden doldurur
const BLESSED_HEALTH := 1.0
const BLESSED_GOLD := Color(1.0, 0.76, 0.28)
const SAVED_FLASH := 0.6 # sn

# Darbe
const THROWS := 14.0 # canını bitiren vuruş bundan ağırsa (mızrak, golem, kılıcın üçüncüsü) geriye uçar
# Kılıç zinciri eski tek tek vuruşlardan güçlü, darbeler de düşmanı sendeletiyor: denk olsun diye eski sayılar (enemy.gd STYLES) çarpılır
const HARDER := {"health": 1.35, "damage": 1.2, "cooldown": 0.7, "attack_speed": 1.25}
const BIG := 1.25 # boyu (style.size) bundan büyük olan (Altın Şampiyon, Mühür Bekçisi) yere serilmez, sendeler
const PARRIED_TIME := 1.1 # karşılanan boss bu kadar açık kalır (sn)
const GLINT_BEFORE := 0.46 # pençesi inmeden bu kadar önce parlar (sn): F'nin zamanı

static var kits := {} # kendi iskeletine uyarlanmış animasyonu olanlar (own_animations): dosya → [kütüphane, ayak hızları, darbe anı, yere varma]
static var golds := {} # model dosyası → parlatılmış malzeme; aynı modeldeki düşmanlar paylaşır

const JOLT_TIME := 0.24 # kılıç değince titremesi (sn), genliği (m), sıklığı (1/sn)
const JOLT_REACH := 0.07
const JOLT_RATE := 21.0
const FLASH := Color(1.0, 0.86, 0.62) # ve bir an çaktığı renk
const FLASH_TIME := 0.075
const HURT_VEIL := 0.42 # ardından gelen kırmızı parlama (altını örtmesin)

var planet: Planet
var objects: PlanetObjects
var decor: PlanetDecor
var direction := Vector3.UP
var facing := Vector3.FORWARD
var home_direction := Vector3.UP
var goal := Vector3.ZERO # yürüdüğü yerin yönü; ZERO ise durur
var patrol := PackedVector3Array() # doluysa evinin çevresinde dolaşmaz, bu yönler arasında sırayla yürür
var patrol_next := 0
var own_animations := false # iskeleti ötekilerden farklı oranlı (Yüzbaşı, Kutsayan): _ready'den önce true
var speeds := {} # yürüme / koşmanın ayak hızı (boy 1 iken)
var sealed := true # false: altın mührü ve bedeni yok (Act III gölgeleri, planet_shade.gd): kırılınca mavi ruh yükselir, ceset kalmaz
var leaves_body := true # false: kırılınca yerinde ceset kalmaz (kurt: planet_wolf.gd)
var break_power := 1.0 # mührünün kırılışının büyüklüğü (ışık, kıymık, sarsıntı)
var pick_height := 2.0 # fare bu yükseklikteki bir çizgiyi arar (m; planet_player.gd enemy_under_cursor)
var blesser: Node3D # onu kutsayan Kutsayan; yoksa null
var saved_at := -10.0 # mührü en son ne zaman kutsamayla kurtuldu
var reaction: PlanetReaction
var flinch: PlanetFlinch # tepki vermediği darbede bile sarsılır (o an oynayan hareketin üstüne)
var force := 0 # süren darbenin gücü (planet_reaction.gd); yalnızca hit sırasında
var struck_from := Vector3.ZERO
var jolt_way := Vector3.ZERO # kılıcın değdiği anki titreme (jolt): yönü bedene göre, gücü, başladığı an
var jolt_power := 0.0
var jolt_began := 0
var fall_time := -1.0 # yeni yıkılışlardan biriyse yere varma süresi


func _ready() -> void:
	reaction = PlanetReaction.new(self)
	var file := model_file()
	if own_animations:
		# Paylaşılan animasyonları bir an kendininkiyle değiştir, hazırla, geri koy
		var shared := [shared_library, clip_speeds, claw_hit_moment, landing_moment]
		var kit: Array = kits.get(file, [null, {}, claw_hit_moment, landing_moment])
		use_kit(kit)
		super._ready()
		kits[file] = [shared_library, clip_speeds, claw_hit_moment, landing_moment]
		speeds = clip_speeds
		use_kit(shared) # boşsa ilk sıradan düşman kendi için hazırlar
	else:
		super._ready()
		speeds = clip_speeds
	if hardens():
		style = style.duplicate()
		for part: String in HARDER:
			if part != "damage" or style["size"] < BIG: # irilerin vuruşu zaten ağır
				style[part] *= HARDER[part]
		health = style["health"]
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if not golds.has(file):
			var gold: StandardMaterial3D = mesh.get_active_material(0).duplicate()
			gold.albedo_color = gold_tint()
			gold.emission_enabled = true
			gold.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			gold.emission = Color.WHITE
			gold.emission_texture = gold.albedo_texture
			gold.emission_energy_multiplier = GOLD_GLOW
			golds[file] = gold
		mesh.set_surface_override_material(0, golds[file])
	if animation_player.has_animation("hareket/bukulme"):
		flinch = PlanetFlinch.new(animation_player.get_animation("hareket/bukulme"), skeleton)
		skeleton.add_child(flinch)
	if champion:
		$AltinIsik.position.y = CHAMPION_LIGHT_HEIGHT
		$AltinIsik.light_energy = CHAMPION_LIGHT


func use_kit(kit: Array) -> void:
	shared_library = kit[0]
	clip_speeds = kit[1]
	claw_hit_moment = kit[2]
	landing_moment = kit[3]


## Mührünü bir Kutsayan tutuyor mu
func is_blessed() -> bool:
	return is_instance_valid(blesser) and blesser.alive


func hit(from: Vector3, damage: float) -> bool:
	if not alive:
		return false
	if force == 0 and damage >= STUN_MIN_DAMAGE: # mızrak, golem, dışarıdan gelen: hafif kılıç darbesi gibi; iskeletin vuruşu yalnızca sarsar
		force = 1
	if is_blessed() and health - damage < BLESSED_HEALTH:
		damage = maxf(health - BLESSED_HEALTH, 0.0)
		saved_at = now()
		blesser.on_saved(self)
	struck_from = from
	var facing_before := facing
	var down := reaction.is_down()
	var busy := attack_time >= 0 # başladığı vuruşu hafif darbe kesmez: ya karşılanır (F) ya kaçılır (Boşluk) ya da ağır vuruşla yere serilir
	var dead := super(from, damage)
	if down and alive: # yatanı döndürme
		facing = facing_before
		apply_transform()
	if not dead and alive:
		if reacts():
			stun_time = 0.0 # şaşırmanın yerini tepki aldı
		var title := answer(busy, down)
		if title == "" or not reaction.start(title, from):
			if flinch and damage > 0.0 and not down:
				flinch.start(damage, busy)
	force = 0
	return dead


## Bu darbeye hangi tepki (boş: yalnızca sarsılır). busy: vuruşunun ortasında; hafif darbe onu kesmez
func answer(busy: bool, down: bool) -> String:
	if not reacts() or force == 0 or (down and force < 3):
		return ""
	if force >= 3:
		return "savrulma" if style["size"] >= BIG or not reaction.knows("yikilma") else ("yikilma" if not down else "")
	return "" if busy or (reaction.active() and reaction.kind != "bukulme") else ("savrulma" if force == 2 else "bukulme")


## Kılıç darbesi: gücüyle birlikte (planet_combat.gd)
func take_strike(from: Vector3, damage: float, power: int) -> bool:
	force = power
	var dead := hit(from, damage)
	force = 0
	return dead


## Yeni dövüşe göre sertleşir mi (boss'ların, Kutsayan'ın ve Lorelai'ın sayıları kendilerine göre)
func hardens() -> bool:
	return true


## Tepkilerini oynatabilir mi (boss'lar ve Kutsayan yalnızca sarsılır)
func reacts() -> bool:
	return true


## Bu türün öğrendiği tepkiler (Lorelai yere serilmez)
func reactions() -> Array:
	return PlanetReaction.CLIPS.keys() if reacts() else ["bukulme"]


func is_down() -> bool:
	return alive and reaction.is_down()


func is_falling() -> bool:
	return alive and reaction.kind == "yikilma" and not reaction.is_down()


## Bitirici vuruş geliyor: kalkmasın
func hold_down() -> void:
	if reaction.kind == "kalkma":
		reaction.kind = "yerde"
		animation_player.speed_scale = 0.0
	if reaction.kind == "yerde":
		reaction.lying = maxf(reaction.lying, PlanetReaction.HOLD_TIME)


func chest_point() -> Vector3:
	var bone := skeleton.find_bone("mixamorig_Spine2")
	return skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin if bone != -1 else global_position


## Vurmadan önce altın yıldızın parladığı kemik (planet_glint.gd)
func glint_bone() -> String:
	return "mixamorig_RightHand"


## Vuruşu F ile karşılandı (planet_combat.gd parries): sendeler, bir süre açık kalır
func parried(by: Vector3) -> void:
	attack_time = -1.0
	cooldown = style["cooldown"]
	if reacts() and reaction.start("savrulma", by):
		return
	stun_time = PARRIED_TIME
	if flinch:
		flinch.start(PlanetFlinch.FULL_DAMAGE, false)


func attack_progress() -> float:
	return attack_time * float(style["attack_speed"]) / animation_player.get_animation("hareket/pence").length


## Pençesi inmeden az önce parlar
func update_attack(delta: float) -> void:
	warn((claw_hit_moment - attack_progress()) * animation_player.get_animation("hareket/pence").length / float(style["attack_speed"]), delta)
	super(delta)


## left: darbeye kalan süre (sn)
func warn(left: float, delta: float) -> void:
	if foe == player and left > 0.0 and left <= GLINT_BEFORE and left + delta > GLINT_BEFORE:
		PlanetGlint.show_on(self)
		PlanetCombat.hint(player.get_parent(), PlanetCombat.PARRY_HINT)


func prepare_shared_animations() -> void:
	super()
	animation_player.add_animation_library("hareket", shared_library)
	PlanetReaction.prepare(shared_library, animation_player, skeleton, fit_animations, reactions())
	animation_player.remove_animation_library("hareket")


func landing_time() -> float:
	return fall_time if fall_time >= 0.0 else super()


## Modelin dosyası (Yüzbaşı kendi modelini verir: planet/planet_captain.gd)
func model_file() -> String:
	return MODEL_FILE


func gold_tint() -> Color:
	return GOLD_TINT


func update_flash() -> void:
	super()
	if alive and not champion:
		flash_material.albedo_color.a *= HURT_VEIL
	if champion and alive and now() - hit_time > HIT_FLASH: # vurulunca kırmızı parlama olduğu gibi
		flash_material.albedo_color.a *= CHAMPION_VEIL
	var saved := 1.0 - (now() - saved_at) / SAVED_FLASH
	if alive and saved > 0.0: # mührü kurtuldu: kırmızı yerine altın parlar
		flash_material.albedo_color = Color(BLESSED_GOLD, saved * 0.8)


func animation_list() -> Array:
	return ANIMATIONS.map(func(spec: Array) -> Array:
		return [spec[0], model_file(), spec[2], spec[3]] if spec[0] in ["walk", "run"] else spec)


## Gezegene koy (sahneye eklemeden önce de çağrılabilir: dünyadaki yeri add_child'dan sonra uygulanır)
func place(at: Vector3) -> void:
	direction = at.normalized()
	home_direction = direction
	facing = PlanetMove.tangent(direction, Vector3.FORWARD.rotated(direction, randf() * TAU))
	if is_inside_tree():
		apply_transform()


func _enter_tree() -> void:
	if planet:
		apply_transform()


func apply_transform() -> void:
	global_position = direction * (planet.radius + maxf(planet.height_at(direction), 0.0))
	global_basis = PlanetMove.surface_basis(direction, facing)


func _physics_process(delta: float) -> void:
	update_flash()
	if not alive:
		reaction.update_fall(delta)
		update_death(delta)
		return
	if player == null:
		player = get_tree().get_first_node_in_group("oyuncu")
		if player == null:
			return
	if reaction.update(delta):
		cooldown -= delta # kendine gelir gelmez karşılık verebilsin
		return # darbenin etkisinde
	if attack_time >= 0:
		update_attack(delta)
		return
	if global_position.distance_to(player.global_position) > (ACTIVE_RANGE if patrol.is_empty() else PATROL_RANGE) and not chasing:
		play(idle_animation)
		return
	cooldown -= delta
	foe_timer -= delta
	if foe_timer <= 0 or not is_foe_valid(foe):
		foe_timer = FOE_SCAN
		foe = pick_foe()
	if taunt_time > 0:
		taunt_time -= delta
		if is_foe_valid(foe):
			face_now(foe.global_position)
		return
	if stun_time > 0:
		stun_time -= delta
		play(idle_animation)
		return

	if foe == null:
		if chasing:
			chasing = false # kaçtı ya da öldü: evine dön, sonra yine dolaşsın
			goal = home_direction
		wander(delta)
		return
	var distance := ground_distance(foe.global_position)

	if not chasing:
		chasing = true
		if style["taunts"] and now() >= angry_until and shared_library.has_animation("gosteri"):
			goal = Vector3.ZERO
			face_now(foe.global_position)
			animation_player.speed_scale = 1.0
			play("hareket/gosteri")
			taunt_time = animation_player.current_animation_length
			return

	if distance <= ATTACK_RANGE:
		goal = Vector3.ZERO
		face_now(foe.global_position)
		if cooldown <= 0:
			start_attack()
		else:
			play(idle_animation)
			animation_player.speed_scale = 1.0
		return

	# Kovala: rakibin bana bakan tarafına, ondan 1 m öteye
	repath_timer -= delta
	if repath_timer <= 0:
		repath_timer = CHASE_REPATH
		var away := (global_position - foe.global_position).normalized()
		goal = (foe.global_position + away).normalized()
	move(style["chase"], style["chase_speed"], delta)


## Bekle, sonra evinin çevresinde rastgele bir yere yürü
func wander(delta: float) -> void:
	if not patrol.is_empty():
		walk_patrol(delta)
		return
	if goal == Vector3.ZERO:
		play(idle_animation)
		animation_player.speed_scale = 1.0
		wait_time -= delta
		if wait_time > 0:
			return
		wait_time = randf_range(WAIT_MIN, WAIT_MAX)
		var east := PlanetMove.tangent(home_direction, Vector3.UP)
		var north := home_direction.cross(east)
		var angle := randf() * TAU
		var radius := sqrt(randf()) * WANDER_RADIUS
		goal = (home_direction * planet.radius + (east * cos(angle) + north * sin(angle)) * radius).normalized()
		return
	move("walk", WALK_SPEED, delta)


## Devriye: sıradaki noktaya yürü; dövüşten sonra kaldığı yerden sürdürür
func walk_patrol(delta: float) -> void:
	home_direction = direction
	if goal == Vector3.ZERO:
		patrol_next = (patrol_next + 1) % patrol.size()
		goal = patrol[patrol_next]
	move("walk", PATROL_SPEED, delta)


## goal'a doğru bir adım; animasyonu gerçek hıza uydur. Vardıysa ya da önü tamamen kapalıysa durur.
func move(animation: String, speed: float, delta: float) -> void:
	if goal == Vector3.ZERO:
		return
	if direction.distance_to(goal) * planet.radius < ARRIVE:
		goal = Vector3.ZERO
		return
	var result := PlanetMove.step(planet, objects, decor, direction, PlanetMove.tangent(direction, goal), speed * delta)
	var heading: Vector3 = result[1]
	if heading == Vector3.ZERO:
		if not chasing:
			goal = Vector3.ZERO # dolaşırken takıldı: bekle, sonra başka yere
		play(idle_animation)
		return
	direction = result[0]
	face(heading, delta)
	play("hareket/" + animation)
	var clip_speed: float = speeds.get(animation, 0.0) * style["size"]
	animation_player.speed_scale = speed / clip_speed if clip_speed > 0 else 1.0


func die() -> void:
	goal = Vector3.ZERO
	super.die()


## Nasıl yıkılacağı darbeye bağlı (planet_reaction.gd fall); bilmiyorsa kendi yıkılışı
func fall_down() -> void:
	fall_time = reaction.fall(struck_from, 3 if last_damage >= THROWS else force) if reacts() else -1.0
	if fall_time < 0.0:
		super()


## Yumuşak dönüş: bakış yönünü verilen (dünya) yöne, yerel yukarının etrafında
func face(toward: Vector3, delta: float) -> void:
	var want := PlanetMove.tangent(direction, toward)
	facing = PlanetMove.tangent(direction, facing)
	facing = facing.rotated(direction, facing.signed_angle_to(want, direction) * (1.0 - exp(-TURN_SPEED * delta)))
	apply_transform()


func face_now(point: Vector3) -> void:
	if point.distance_to(global_position) > 0.01:
		facing = PlanetMove.tangent(direction, point - global_position)
		apply_transform()


func ground_distance(point: Vector3) -> float:
	return global_position.distance_to(point)


## Kıvılcım göğüs hizasında, vurandan uzağa; yukarısı yerel yukarı
func spark(from: Vector3, damage: float) -> void:
	var effect: HitSpark = HitSpark.SCENE.instantiate()
	effect.strength = clampf(damage / 12.0, 0.3, 1.0)
	var away := PlanetMove.tangent(direction, global_position - from)
	# Efektin +z'si darbenin gittiği yön (HitSpark.burst'teki gibi), yukarısı yerel yukarı
	PlanetMove.add_effect(get_parent(), effect, global_position + direction * (0.3 if reaction.is_down() else HitSpark.CHEST) - away * 0.3, direction, away)


## Düz dünyada model zemine göre kaldırılıyordu (Terrain); kürede konum zaten yerde. Burada yalnızca darbenin titremesi
func _process(_delta: float) -> void:
	if jolt_power > 0.0:
		shiver()


## Ruh Kıran'ın kılıcı değdi: bir an beyaza çakar, kılıcın gittiği yönde titrer (gerçek saatle: donmada da)
func jolt(way: Vector3, power: float) -> void:
	jolt_way = global_basis.inverse() * way
	jolt_way.y = 0.0
	jolt_power = power
	jolt_began = Time.get_ticks_usec()


func shiver() -> void:
	var time := (Time.get_ticks_usec() - jolt_began) / 1_000_000.0
	var left := 1.0 - time / JOLT_TIME
	if left <= 0.0:
		jolt_power = 0.0
		left = 0.0
	var shake := jolt_way * sin(time * TAU * JOLT_RATE) * JOLT_REACH * jolt_power * left
	model.position.x = shake.x
	model.position.z = shake.z
	if time < FLASH_TIME:
		flash_material.albedo_color = Color(FLASH, lerpf(0.12, 0.5, jolt_power) * (1.0 - 0.6 * time / FLASH_TIME))
	else:
		update_flash()
