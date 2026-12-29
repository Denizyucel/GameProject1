# Kemik golemi: gotik binanın mahzenindeki rün halkasında kazanılan büyük minion (yan görev zincirinin sonu).
# X'in halkaya bağladığı kemikler tek bir beden hâlinde, gönüllü olarak kalkar. İskeletin betiğini (minion.gd)
# genişletir: efendisini takip eder, yakındaki düşmana koşup vurur, canı var, düşmanlar ona da saldırır.
# Farkları: silahsız (pençesiyle vurur), iri (2.55 m), dayanıklı ve ağır vurur; vuruşu ekranı hafifçe sarsar.
# Aynı anda tek golem olur; 2 tuşuyla çağrılır (planet_world.gd: summon_golem). Modeli ve gezegendeki hali: planet/planet_golem.gd
# (kemik-golemi.glb; içinde Walking ve Running). Bekleme ve vuruşlar düşmanların "Creature" animasyonlarından.

extends "res://minions/minion.gd"

const GOLEM_ANIMATIONS := [
	["idle", "res://assets/animations/creature/mutant-breathing-idle.fbx", "mixamo_com", true],
	["run", "res://assets/minion/kemik-golemi.glb", "Running", true],
	["walk", "res://assets/minion/kemik-golemi.glb", "Walking", true],
	["vurus1", "res://assets/animations/creature/mutant-swiping.fbx", "mixamo_com", false],
	["vurus2", "res://assets/animations/sword/attack3.fbx", "mixamo_com", false],
]
const HIT_SHAKE := 0.25 # vuruşu değince ekran sarsıntısı (oyuncunun kılıcı 0.35)


func _init() -> void:
	setup(self)


## Golemin sayıları; gezegendeki golem de bunları kullanır (planet/planet_golem.gd)
static func setup(golem: Node3D) -> void:
	golem.kind = "golem"
	golem.animations = GOLEM_ANIMATIONS
	golem.fit_animations = true
	golem.move_speed = 3.3
	golem.run_stride = 4.8 # ağır: uzun ve seyrek adım, ayağını az kaldırır
	golem.run_lift = 0.6
	golem.slot_distance = 2.4 # iri olduğu için efendisinden biraz uzakta durur
	golem.attack_range = 1.9
	golem.hit_reach = 2.7
	golem.damage = 14.0 # iskeletin yaklaşık üç katı; düşmanı şaşırtır (enemy.STUN_MIN_DAMAGE 8)
	golem.max_health = 160.0
	golem.attack_time_scale = 1.2
	golem.attack_cooldown = 0.8
	golem.rise_duration = 1.5
	golem.rise_depth = 2.7
	golem.body_radius = 0.65
	golem.body_weight = 3.0


func _ready() -> void:
	super()
	add_to_group("golem")


## Silahsız: pençesiyle vurur
func attach_gear() -> void:
	pass


func on_hit_landed() -> void:
	GameCamera.shake(HIT_SHAKE)
