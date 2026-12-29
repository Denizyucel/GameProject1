# Dönüştürülmüş Yüzbaşı: Act I'in boss'u, Ruh Kıran'ın çocukluk arkadaşı (Hikaye.md). Boss'ların ortak kuralları
# (planet_boss.gd) + yer sarsması: rakibinin altında altın bir daire belirir (SLAM_WARNING sn), dolunca içindeki herkes
# (oyuncu, iskeletler) ağır hasar alır; daireden çıkan kurtulur. İkinci evrede daha hızlı, daha sık vurur ve iki muhafız
# çağırır (second_phase sinyali; planet_story.gd koyar).

class_name PlanetCaptain
extends PlanetBoss

const CAPTAIN_STYLE := {"name": "Yüzbaşı", "health": 300.0, "damage": 7.0, "size": 1.25, "chase": "walk",
	"chase_speed": 2.2, "attack_speed": 0.95, "cooldown": 1.0, "taunts": false}
const GOLEM_HEALTH := 450.0 # golemsiz 300
const GOLEM_CLAW := 22.0 # goleme pençesi (golemin canı 160); ötekilere style'daki 7
const CAPTAIN_FILE := "res://assets/enemies/yuzbasi.glb"
const SLAM_WARNING := 1.6 # dairenin dolma süresi: oyuncu 0.4 sn'de fark edip 3 m/sn yürüyerek tam ortasından kaçabilsin
const SLAM_RADIUS := 3.0 # m
const SLAM_REACH := 9.0 # rakip bundan uzaksa sarsmaz
const SLAM_DAMAGE := 22.0
const SLAM_EVERY := [7.0, 5.5] # evrelere göre bekleme (sn)
const SLAM_HIT_AT := 0.62 # kas gösterisi animasyonunun, darbeye denk getirilen anı (0..1)

var slam_left := 4.0
var slam_time := -1.0 # sarsma başladıysa kaç saniyedir; -1 ise yok
var slam_at := Vector3.ZERO # dairenin ortası (yön)
var circle: Decal
var circle_fill: Decal


func _init() -> void:
	boss_style = CAPTAIN_STYLE
	golem_health = GOLEM_HEALTH
	golem_claw = GOLEM_CLAW


func model_file() -> String:
	return CAPTAIN_FILE


func gold_tint() -> Color:
	return Color(1.35, 1.32, 1.2) # yüzünün yarısı insan teni: fazla parlatılınca sararıyordu


func on_player_respawned() -> void:
	super()
	slam_left = 4.0


func update_ability(delta: float) -> bool:
	if slam_time >= 0:
		update_slam(delta)
		return true
	slam_left -= delta
	if slam_left <= 0 and attack_time < 0 and is_foe_valid(foe) and ground_distance(foe.global_position) <= SLAM_REACH:
		start_slam()
		return true
	return false


func is_casting() -> bool:
	return slam_time >= 0


func enter_second_phase() -> void:
	style["chase"] = "run"
	style["chase_speed"] = 2.8
	style["attack_speed"] = 1.05
	style["cooldown"] = 0.9
	slam_left = minf(slam_left, 1.0)
	second_phase.emit()


func start_slam() -> void:
	slam_time = 0.0
	slam_at = ability_target(SLAM_REACH).global_position.normalized()
	face_now(slam_at * planet.radius)
	goal = Vector3.ZERO
	current = ""
	play("hareket/gosteri")
	animation_player.seek(0.0, true)
	animation_player.speed_scale = animation_player.current_animation_length * SLAM_HIT_AT / SLAM_WARNING
	circle = make_circle(slam_at, SLAM_RADIUS, 0.75, 1.0)
	circle_fill = make_circle(slam_at, SLAM_RADIUS, 0.0, 0.45)
	circle_fill.size = Vector3(0.1, DECAL_DEPTH, 0.1)


func update_slam(delta: float) -> void:
	slam_time += delta
	if circle:
		var grown := clampf(slam_time / SLAM_WARNING, 0.0, 1.0) * SLAM_RADIUS * 2.0
		circle_fill.size = Vector3(maxf(grown, 0.1), DECAL_DEPTH, maxf(grown, 0.1))
		if slam_time >= SLAM_WARNING: # daire doldu
			hurt_circle(slam_at, SLAM_RADIUS, SLAM_DAMAGE)
			PlanetCamera.shake(0.7)
			flash_out([circle, circle_fill])
			circle = null
			circle_fill = null
	elif slam_time >= SLAM_WARNING + 0.5: # toparlanma: oyuncuya vuruş fırsatı
		slam_time = -1.0
		slam_left = SLAM_EVERY[phase]
		current = ""


func end_ability() -> void:
	for ring: Decal in [circle, circle_fill]:
		if ring:
			ring.queue_free()
	circle = null
	circle_fill = null
	slam_time = -1.0
