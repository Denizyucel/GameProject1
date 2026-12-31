# Küre gezegende Ruh Kıran: yürüme, kılıç dövüşü, iskelet kaldırma büyüsü (start_cast) ve kemik mızrağı (sağ tık).
# Düz dünyadan farkı: "yukarı" her yerde farklı = gezegenin merkezinden karaktere doğru yön (up). Karakterin yeri bu
# yönle tutulur (direction, birim vektör); dünya konumu = yön x (yarıçap + zemin yüksekliği).
# Yürürken yön küre üstünde kayar: adım, yüzeye teğet (yere paralel) bir vektör boyunca atılır, sonra yeniden
# küreye oturtulur (PlanetMove). Tıklanan yere yol bulunur (PlanetPath: yere yatırılmış ızgarada A*; binalar, gövdeler,
# deniz, dik yamaç kapalı) ve köşeleri sırayla izlenir. Fare yerinde basılı tutulunca (HOLD_START) farenin peşinden yürür;
# basıp sürüklemek yürütmez, kamerayı döndürür (planet_camera.gd): bu yüzden zemine tık, tuş bırakılınca yürütür. WASD ekrana göre.
# Dövüş: düşman yakındayken Shift + tık olduğu yerde o yöne kılıç sallar (yakında düşman yoksa Shift hızlı koşmaktır); düşmana tık onu kovalar, yetişince ölene kadar vurur. Vuruşların kendisi (zincir, sıçrama,
# bitirici, F ile karşılama) planet_combat.gd'de; burada yalnızca girdi, kovalama ve sıra var.
# Sağ tık (Mac'te Ctrl + tık da): kemik mızrağı (planet/planet_spear.gd), düşmanın üstüne tıklandıysa ona; 12 mana, 0.8 sn bekleme.
# X: atı çağır / gönder, bekleyen ata tık: bin (planet_ride.gd). At üstündeyken yürüme girdileri atı sürer; saldırı ve büyü tuşları indirir.
# Boşluk: takla (WASD basılıysa o yöne, değilse fareye doğru); ilk yarısında hasar almaz, vuruşu ve büyüyü yarıda keser.

class_name PlanetPlayer
extends Node3D

# HUD (can ve mana küreleri, "Öldün", düşman barı) eski oyuncununkiyle aynı sinyalleri ve alanları kullanır
signal health_changed(health: float, max_health: float)
signal mana_changed(mana: float, max_mana: float)
signal not_enough_mana
signal died
signal respawned

const MOVE_SPEED := PlanetGait.RUN # m / sn; yürüme, koşma ve Shift: planet_gait.gd
const WALK_KEY := KEY_R # yürüme / koşma arasında geçirir
const STROLL := 2.6 # yakında düşman yokken bundan yakına tıklayınca yürür (m)
const BOWED_SPEED := 1.6 # başı eğik yürürken (taşlanma sahnesi)
const TURN_SPEED := 12.0
const ANIMATION_BLEND := 0.2
const ARRIVE := 0.3 # hedefe bu kadar yaklaşınca durur (m)
const SEA_LEVEL := PlanetMove.SEA_LEVEL
const HOLD_REPATH := 0.12 # fare basılıyken hedef bu aralıkla farenin altına taşınır
const HOLD_START := 0.25 # sol tuş yerinde bu kadar basılı kalınca (sn) farenin peşinden yürüme başlar
const REPLAN := 0.3 # fare basılıyken yol en sık bu aralıkla yeniden aranır (arada yalnızca son köşe kayar)
const CORNER := 0.4 # yolun ara köşesine bu kadar yaklaşınca sıradakine geçer (m)
const SWORD_FILE := "res://assets/weapons/sword.glb"
# Can ve mana: eski oyuncunun kurallarıyla aynı
const MANA_REGEN := 5.0 # saniyede dolan mana
const HEALTH_REGEN := 1.0 # saniyede dolan can
const HEALTH_REGEN_DELAY := 5.0 # son hasardan bu kadar sonra can dolmaya başlar
const RESPAWN_TIME := 4.0 # ölünce bu kadar sonra doğuş noktasında tam canla kalkar
# Ölüm ve vurulma (Meshy hareketleri; tools/strip_motion.gd ile hazırlandı). Dosya yoksa eskisi gibi durur.
const MOTIONS_FILE := "res://assets/animations/necromancer/hareketler.scn"
const DEATH_SPEED := 1.35 # 3,5 sn'lik hareket ~2,6 sn'de biter, kalkana kadar yerde yatar
# Takla (kaçınma)
const ROLL_KEY := KEY_SPACE
const ROLL_SPEED := 1.35 # 1,3 sn'lik hareket ~0,95 sn sürer
const ROLL_DISTANCE := 4.8 # m; boss'ların 3 m'lik dairesinden çıkmaya yeter
const ROLL_SAFE := 0.55 # baştan bu kadar saniye hasar almaz
const ROLL_COOLDOWN := 1.6 # bir takla başladıktan bu kadar sonra yenisi başlayabilir
# Eski kılıç vuruşları: yansıma iskeletleri kullanır (planet_mirror_minion.gd); oyuncununkiler ve Ayna Tayfı'nınkiler planet_combat.gd'de
const ATTACK_FILES := [
	"res://assets/animations/sword/attack.fbx",
	"res://assets/animations/sword/attack2.fbx",
	"res://assets/animations/sword/attack3.fbx",
	"res://assets/animations/sword/attack4.fbx",
]
const ATTACK_BLEND := 0.1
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
var pressed_ground := false # zemine basıldı; tık mı, basılı tutma mı, kamera sürüklemesi mi henüz belli değil
var press_at := Vector2.ZERO
var press_time := 0.0
var gait: PlanetGait # yürüme, koşma
var sheath: PlanetSheath # kın: kılıcı koyar, çeker
var walk_mode := false # R: hep yürür
var stroll := false # yakına tıklandı: oraya yürür
var move_speed := MOVE_SPEED
var bowed := false # taşlanma sahnesi (planet_stoning.gd): kılıcı yok, başı eğik ve yavaş yürür, dövüşmez
var bowed_clip_speed := 0.0
var bow := PlanetBow.new()
var feet: PlanetFeet
var sail: PlanetSail # kayık (B tuşu; planet_sail.gd); deneme alanında null
var ride: PlanetRide # at (X tuşu)
var flinch: PlanetFlinch # vurulunca sarsılma; hareket dosyası yoksa null
var health := max_health
var mana := max_mana
var alive := true
var last_hurt_at := -100.0
var dead_time := 0.0
var model_turn := Quaternion.IDENTITY # modelin sahnedeki kendi dönüşü
var spawn_direction := Vector3.ZERO # ölünce burada kalkar (son place: doğuş ya da ışınlanma)
var combat: PlanetCombat # kılıç vuruşları
var attack: Dictionary = {} # süren vuruş; boşsa vurmuyor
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
var roll_time := -1.0 # takla başladıysa kaç saniyedir sürdüğü; -1 ise atmıyor
var roll_travel := PackedFloat32Array() # taklanın hangi anında yolun ne kadarı gidildi (0..1); boşsa takla yok
var roll_ready := 0.0 # yeni takla için kalan süre
var sword: Node3D
var spear_ready_at := 0.0 # bir sonraki mızrağın atılabileceği an (saniye)


func _ready() -> void:
	add_to_group("oyuncu")
	ride = PlanetRide.new(self)
	add_child(ride)
	model_turn = model.quaternion
	var library := AnimationLibrary.new()
	library.add_animation("idle", RigAnimations.take(idle_file, idle_name, animation_player, skeleton, true, true))
	var slow := RigAnimations.take(PlanetGait.BODY, "Walking", animation_player, skeleton)
	RigAnimations.remove_root_motion(slow)
	library.add_animation("egik", slow)
	for i in range(1, SPELL_COUNT + 1):
		var spell_file := SPELL_FILE % i
		if ResourceLoader.exists(spell_file):
			var spell := RigAnimations.take(spell_file, "mixamo_com", animation_player, skeleton, false, true)
			RigAnimations.remove_root_motion(spell)
			library.add_animation("buyu%d" % i, spell)
			spell_names.append("hareket/buyu%d" % i)
	var hurt: Animation
	if ResourceLoader.exists(MOTIONS_FILE):
		library.add_animation("olum", RigAnimations.take(MOTIONS_FILE, "olum", animation_player, skeleton, false, true))
		hurt = RigAnimations.take(MOTIONS_FILE, "vurulma", animation_player, skeleton, false, true)
		var roll := RigAnimations.take(MOTIONS_FILE, "takla", animation_player, skeleton, false, true)
		if roll:
			roll_travel = RigAnimations.take_travel(roll, skeleton)
			library.add_animation("takla", roll)
	if ResourceLoader.exists(PlanetRide.MOTION):
		for way: String in ["sol", "sag"]:
			library.add_animation("binis_" + way, RigAnimations.take(PlanetRide.MOTION, way, animation_player, skeleton, false, true))
	animation_player.add_animation_library("hareket", library)
	if not roll_travel.is_empty():
		RigAnimations.keep_grounded(library.get_animation("takla"), animation_player, skeleton, "hareket/takla", true)
	if hurt:
		RigAnimations.keep_grounded(library.get_animation("olum"), animation_player, skeleton, "hareket/olum")
	gait = PlanetGait.new(self)
	gait.prepare(library)
	skeleton.add_child(gait)
	sheath = PlanetSheath.new(self)
	skeleton.add_child(sheath)
	bowed_clip_speed = RigAnimations.stride_speed(animation_player, skeleton, "hareket/egik")
	feet = PlanetFeet.new(self)
	skeleton.add_child(feet)
	skeleton.add_child(bow)
	if hurt:
		flinch = PlanetFlinch.new(hurt, skeleton)
		skeleton.add_child(flinch)
	skeleton.add_child(ride.rider) # en son: eyerdeki duruş ötekilerin üstüne biner
	for index in SPEAR_SPELLS:
		var spell_name := "hareket/buyu%d" % index
		if animation_player.has_animation(spell_name):
			spear_moves.append({"name": spell_name, "release": RigAnimations.fastest_hand_moment(animation_player, skeleton, spell_name, 0.4)})
	var sword_scene := load(SWORD_FILE) as PackedScene
	if sword_scene:
		sword = Weapon.prepare_sword(sword_scene.instantiate(), 1.1, 0.89)
		if not Weapon.attach_to_hand(skeleton, "Right", sword):
			sword.free()
	combat = PlanetCombat.new(self)
	combat.prepare(library)
	sheath.prepare()
	animation_player.play("hareket/idle")


## Başı eğik kip: kılıç kınında, yavaş yürür; tık yalnızca yürütür
func set_bowed(on: bool) -> void:
	ride.leave_now()
	if sail:
		sail.leave_now()
	bowed = on
	bow.amount = 1.0 if on else 0.0
	move_speed = BOWED_SPEED if on else MOVE_SPEED
	attack_target = null
	sheath.snap(not on)
	if walking: # yürüyüş animasyonu değişsin
		walking = false
		set_walking(true)


## Epilog: kılıcı elinde ama dövüşmez; ağır ağır yürür, başı hafifçe eğik
func set_calm(speed: float) -> void:
	set_bowed(true)
	bow.amount = 0.35
	move_speed = speed
	sheath.snap(true)


## Karakteri gezegenin bir yönüne koy (doğuş, ışınlanma)
func place(at_direction: Vector3) -> void:
	ride.leave_now()
	if sail:
		sail.leave_now()
	direction = at_direction.normalized()
	spawn_direction = direction
	facing = tangent(facing if facing != Vector3.ZERO else Vector3.FORWARD)
	target = Vector3.ZERO
	path.clear()
	attack_target = null
	gait.halt()
	end_roll()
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
	if not alive or (amount > 0 and ((roll_time >= 0 and roll_time < ROLL_SAFE) or combat.safe())):
		return # takla atarken, sıçrarken ve bitirici vuruşta darbe boşa gider
	health = clampf(health - amount, 0.0, max_health)
	if amount > 0:
		last_hurt_at = Time.get_ticks_msec() / 1000.0
		if ride.riding():
			ride.leaving = true
			ride.hurry = true
			ride.get_off()
		PlanetCamera.shake(0.5)
		if flinch and health > 0 and not bowed: # başı eğikken (taşlanma) kendi irkilmesi var
			flinch.start(amount, is_busy())
	health_changed.emit(health, max_health)
	if health <= 0:
		die()


## Düşmanın pençesi ya da kılıcı değdi (enemies/enemy.gd land_blow): F ile karşılandıysa hasar yok
func take_blow(amount: float, attacker: Node3D) -> void:
	if alive and combat.parries(attacker):
		return
	take_damage(amount)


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


## Ölüm: karnını tutup dizlerinin üstüne çöker, yere yığılır; RESPAWN_TIME sonra doğuş noktasında kalkar
func die() -> void:
	alive = false
	ride.leave_now()
	if sail:
		sail.leave_now()
	target = Vector3.ZERO
	path.clear()
	holding = false
	pressed_ground = false
	attack = {}
	attack_target = null
	cast_time = -1.0
	spear = {}
	end_roll()
	dead_time = 0.0
	walking = true # set_walking beklemeye döndürsün
	set_walking(false)
	if animation_player.has_animation("hareket/olum"):
		animation_player.play("hareket/olum", ANIMATION_BLEND)
		animation_player.seek(0.0, true)
		animation_player.speed_scale = DEATH_SPEED
		feet.active = false # yatarken ayak yere basmaz
	died.emit()


## Yere yığılırken bedeni zeminin eğimine yatır (yokuşta yarısı toprağa girmesin)
func lie_down() -> void:
	if animation_player.has_animation("hareket/olum"):
		tilt_body(smoothstep(0.2, 0.55, animation_player.current_animation_position / animation_player.current_animation_length))


## Modeli zeminin eğimine yatır (0: dik, 1: bütünüyle eğimde)
func tilt_body(how_far: float) -> void:
	model.quaternion = model_turn.slerp(PlanetMove.lie(planet, direction, facing) * model_turn, how_far)


func respawn() -> void:
	alive = true
	health = max_health
	mana = max_mana
	model.quaternion = model_turn
	feet.active = true
	animation_player.play("hareket/idle", 0.0)
	animation_player.speed_scale = 1.0
	place(spawn_direction)
	health_changed.emit(health, max_health)
	mana_changed.emit(mana, max_mana)
	respawned.emit()


## Ölüyken, vururken ya da büyü yaparken yeni bir şey başlamaz
func is_busy() -> bool:
	return not alive or not attack.is_empty() or cast_time >= 0 or not spear.is_empty() or roll_time >= 0 or (ride.mounted() and not ride.riding()) or (sail != null and sail.aboard())


## Takla: basılı yön tuşlarına, yoksa fareye doğru yuvarlan. Süren vuruşu ya da büyüyü yarıda keser (kaçmak için beklenmez).
## toward: yön elle verilir (denemeler)
func start_roll(toward := Vector3.ZERO) -> bool:
	if not alive or bowed or roll_time >= 0 or roll_ready > 0 or roll_travel.is_empty():
		return false
	var heading := toward if toward != Vector3.ZERO else keyboard_direction()
	if heading == Vector3.ZERO:
		var point: Variant = ground_under(get_viewport().get_mouse_position())
		heading = tangent(point - global_position) if point != null and (point as Vector3).distance_to(global_position) > ARRIVE else facing
	target = Vector3.ZERO
	path.clear()
	attack_target = null # yoksa taklanın sonunda düşmana geri koşardı
	attack = {}
	spear = {}
	cast_time = -1.0
	walking = false
	facing = heading
	apply_transform()
	roll_time = 0.0
	roll_ready = ROLL_COOLDOWN
	feet.active = false # ayaklar havada
	animation_player.play("hareket/takla", ATTACK_BLEND)
	animation_player.seek(0.0, true)
	animation_player.speed_scale = ROLL_SPEED
	return true


func update_roll(delta: float) -> void:
	var duration := animation_player.get_animation("hareket/takla").length / ROLL_SPEED
	var before := roll_way(roll_time / duration)
	roll_time += delta
	var progress := minf(roll_time / duration, 1.0)
	step(facing, (roll_way(progress) - before) * ROLL_DISTANCE)
	facing = tangent(facing)
	apply_transform()
	tilt_body(smoothstep(0.1, 0.35, progress) * (1.0 - smoothstep(0.65, 0.95, progress)))
	if progress >= 1.0:
		end_roll()


## Hareketin bu anında (0..1) yolun ne kadarı gidildi
func roll_way(progress: float) -> float:
	var at := clampf(progress, 0.0, 1.0) * (roll_travel.size() - 1)
	var before := int(at)
	return lerpf(roll_travel[before], roll_travel[mini(before + 1, roll_travel.size() - 1)], at - before)


func end_roll() -> void:
	if roll_time < 0:
		return
	roll_time = -1.0
	model.quaternion = model_turn
	feet.active = true
	animation_player.play("hareket/idle", ANIMATION_BLEND)
	animation_player.speed_scale = 1.0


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
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.physical_keycode == ROLL_KEY:
		if not ride.get_off(): # at üstünde: iner
			start_roll()
		return
	if key and key.pressed and not key.echo and key.physical_keycode == WALK_KEY:
		walk_mode = not walk_mode
		return
	if key and key.pressed and not key.echo and key.physical_keycode == PlanetCombat.PARRY_KEY:
		combat.start_parry()
		return
	var button := event as InputEventMouseButton
	if button == null or (button.button_index != MOUSE_BUTTON_LEFT and button.button_index != MOUSE_BUTTON_RIGHT):
		return
	var spear_click := button.button_index == MOUSE_BUTTON_RIGHT or button.ctrl_pressed
	var strike_click := button.shift_pressed and shift_strikes()
	if button.button_index == MOUSE_BUTTON_LEFT:
		holding = false
		if not button.pressed:
			if pressed_ground and not camera_dragged():
				if not is_busy():
					walk_to_click()
				elif combat.active() and alive:
					combat.walk_after()
			pressed_ground = false
			return
		pressed_ground = not strike_click and not spear_click
		press_at = button.position
		press_time = 0.0
	if button.pressed and combat.active() and not spear_click: # vuruş sürüyor: tık zinciri sürdürür
		var next := enemy_under_cursor(button.position)
		if next or strike_click:
			pressed_ground = false
		combat.click(next, strike_click, ground_under(button.position) if strike_click else null)
		return
	if not button.pressed or is_busy():
		return # büyü yaparken yeni bir şey başlamaz
	if bowed and (spear_click or strike_click):
		return
	var enemy := enemy_under_cursor(button.position) if not bowed else null
	if ride.riding() and (spear_click or strike_click):
		ride.hurry = true
		ride.get_off() # at üstünde dövüşmez
		return
	if spear_click:
		# Sağ tık (Mac'te Ctrl + tık da): kemik mızrağı, düşmanın üstüne tıklandıysa ona
		var aim: Variant = enemy.global_position if enemy else ground_under(button.position)
		if aim != null:
			start_spear(aim)
		return
	if strike_click:
		var point: Variant = ground_under(button.position)
		if enemy:
			start_attack(enemy.global_position, enemy)
		elif point != null:
			start_attack(point)
		return
	if enemy:
		attack_target = enemy # kovala, yetişince vur, ölene kadar vurmaya devam et
		chase_timer = 0.0
		pressed_ground = false
		follow_with_camera()
	elif not bowed and ride.click(button.position):
		pressed_ground = false
		follow_with_camera()


## Shift + tık yerinde vuruş mu? Yalnızca düşman yakındayken; değilse Shift hızlı koşmaktır, tık gidilecek yeri gösterir.
## At üstünde hep depardır (düşmana tık, sağ tık ve Boşluk indirir)
func shift_strikes() -> bool:
	return not ride.mounted() and (sheath.guard > 0.0 or combat.active())


## Zemine tık: saldırıyı bırak, basılan yere yürü
func walk_to_click() -> void:
	attack_target = null
	follow_with_camera()
	aim_at_mouse(press_at, true)
	stroll = sheath.guard <= 0.0 and target != Vector3.ZERO and way_left() < STROLL


## Yolun kalanı (m)
func way_left() -> float:
	var from := direction
	var long := 0.0
	for corner in path:
		long += from.distance_to(corner) * planet.radius
		from = corner
	return long


## Zemine basılı: yeterince uzun ve yerinde kaldıysa farenin peşinden yürümeye başla
func update_press(delta: float) -> void:
	if not pressed_ground:
		return
	if camera_dragged() or not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		pressed_ground = false # kamera döndürülüyor ya da bırakıldığını göremedik (duraklama)
		return
	press_time += delta
	if press_time < HOLD_START or is_busy() or keyboard_direction() != Vector3.ZERO:
		return
	pressed_ground = false
	walk_to_click()
	holding = true
	hold_timer = HOLD_REPATH


func camera_dragged() -> bool:
	return PlanetCamera.active != null and PlanetCamera.active.dragged


## Yeni bir hedef seçildi: TPS kamerası yine karakterin arkasına dönebilir
func follow_with_camera() -> void:
	if PlanetCamera.active:
		PlanetCamera.active.turned_by_hand = false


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
	stroll = false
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
		var head: Vector3 = feet + feet.normalized() * (enemy.pick_height if "pick_height" in enemy else PICK_HEIGHT)
		var feet_on_screen := camera.unproject_position(feet)
		var head_on_screen := camera.unproject_position(head)
		var radius := (camera.unproject_position(feet + camera.global_basis.x * PICK_RADIUS) - feet_on_screen).length()
		var distance := Geometry2D.get_closest_point_to_segment(screen_point, feet_on_screen, head_on_screen).distance_to(screen_point)
		if distance <= radius and distance < best_distance:
			best = enemy
			best_distance = distance
	return best


## Yürümeyi bırak, hedefe dön ve sıradaki kılıç vuruşunu başlat (planet_combat.gd strike)
func start_attack(toward: Vector3, enemy: Node3D = null) -> void:
	combat.strike(toward, enemy)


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


## Fare basılı: hedefi arada bir farenin altına taşı
func follow_mouse(delta: float) -> void:
	hold_timer -= delta
	if hold_timer <= 0:
		hold_timer = HOLD_REPATH
		aim_at_mouse(get_viewport().get_mouse_position(), false)


## Yolun sıradaki köşesine giden yön; hedefe vardıysa ya da hedef yoksa ZERO. Köşeye corner, sona arrive metre kala varmış sayılır
func along_path(corner: float, arrive: float) -> Vector3:
	if target == Vector3.ZERO:
		return Vector3.ZERO
	if path.is_empty():
		path = PackedVector3Array([target])
	# Kiriş (düz fark) ile: Vector3 tek duyarlıklı, acos(dot) bu yarıçapta 0.4 m'den kısa mesafeyi ölçemez
	while not path.is_empty() and direction.distance_to(path[0]) * planet.radius < (arrive if path.size() == 1 else corner):
		path.remove_at(0)
	if path.is_empty():
		target = Vector3.ZERO
		return Vector3.ZERO
	return tangent(path[0])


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
		lie_down()
		if dead_time >= RESPAWN_TIME:
			respawn()
		return
	regenerate(delta)
	update_press(delta)
	roll_ready -= delta
	combat.tick(delta)
	sheath.update(delta, walking)
	if ride.update(delta):
		return # ata biniyor, sürüyor ya da iniyor
	if roll_time >= 0:
		update_roll(delta)
		return
	if not attack.is_empty():
		combat.update(delta)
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
		if combat.in_range(attack_target):
			start_attack(attack_target.global_position, attack_target) # yetişti: vur (bitince hâlâ yaşıyorsa yine buraya gelir)
			return
		chase_timer -= delta
		if chase_timer <= 0:
			chase_timer = CHASE_REPATH
			go_to(attack_target.global_position.normalized())
	elif attack_target != null:
		attack_target = null # öldü: kovalamayı bırak
	elif holding:
		follow_mouse(delta)
	var heading := keys if keys != Vector3.ZERO else along_path(CORNER, ARRIVE)
	var moved := Vector3.ZERO
	if heading != Vector3.ZERO:
		if not bowed:
			move_speed = gait.speed(delta)
		moved = step(heading, move_speed * delta)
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
	if on and not bowed:
		walking = true
		gait.stride()
		return
	if on == walking:
		return
	walking = on
	if on:
		animation_player.play("hareket/egik", ANIMATION_BLEND)
		animation_player.speed_scale = move_speed / bowed_clip_speed if bowed_clip_speed > 0 else 1.0
	else:
		gait.halt()
		gait.change("hareket/idle", PlanetGait.BLEND["stop"])
