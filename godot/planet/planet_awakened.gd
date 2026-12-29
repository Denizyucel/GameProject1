# Uykudan uyananlar (epilog; Hikaye.md: "ağladılar, kucaklaştılar ve acıyı yeniden hissettiler"): mühürleri çözülmüş insanlar,
# kulenin dışındaki yolda. Kasabalının (planet_townsfolk.gd) duruşlu hali. manner: "sar" (partner'ına sarılır), "agla" (dizlerinin
# üstünde, yüzü ellerinde), "gok" (başını kaldırmış, yıldızlara bakar), "cekil" (Ruh Kıran yaklaşınca geri çekilir, geçince
# arkasını döner). Duruşlar animasyondan sonra kemiklere uygulanır (planet_pose.gd, planet_kneel.gd).

class_name PlanetAwakened
extends PlanetTownsfolk

const HUG := 0.46 # sarılanların arası (m)
const NEAR := 7.0 # bu kadar yaklaşınca çekilir (m)
const PASSED := 3.0 # geçtikten bu kadar sonra (m) arkasını döner

var manner := "dur"
var partner: PlanetAwakened
var back := Vector3.ZERO # çekileceği yer (yön)
var stepped := false
var pose := PlanetPose.new()


func _ready() -> void:
	super()
	watches = manner == "cekil"
	skeleton.add_child(pose)
	pose.amount = 1.0
	pose.current = 1.0
	animation_player.speed_scale = randf_range(0.8, 1.05)
	match manner:
		"agla":
			var kneel := PlanetKneel.new()
			kneel.lean = 1.15
			kneel.bow = 1.5
			kneel.amount = 1.0
			kneel.current = 1.0
			skeleton.add_child(kneel)
			skeleton.move_child(kneel, pose.get_index()) # önce diz çöker, sonra elleri yüzüne
			for s: String in ["Right", "Left"]:
				var out := -1.0 if s == "Right" else 1.0
				pose.near.append([s + "Arm", s + "ForeArm", "Head", Vector3(out * 0.15, -0.34, 0.2)])
				pose.near.append([s + "ForeArm", s + "Hand", "Head", Vector3(out * 0.05, -0.02, 0.15)])
		"gok":
			pose.turns = [["Spine2", Vector3.RIGHT, -0.1], ["Neck", Vector3.RIGHT, -0.28], ["Head", Vector3.RIGHT, -0.34]]


## İkisi de yerindeyken: kollar ötekinin sırtına, baş omzuna
func embrace(other: PlanetAwakened) -> void:
	partner = other
	var side := facing.cross(direction)
	var there := other.global_position
	var high: float = 1.18 if kind == "kadin" else 1.3
	pose.turns = [["Spine1", Vector3.RIGHT, 0.1], ["Neck", Vector3.RIGHT, 0.2], ["Neck", Vector3.BACK, 0.22], ["Head", Vector3.BACK, 0.2]]
	for s: String in ["Right", "Left"]:
		var out := side * (1.0 if s == "Right" else -1.0)
		var up := 0.12 if (s == "Right") == (get_instance_id() < other.get_instance_id()) else -0.1 # biri üstten, biri alttan
		pose.aims.append([s + "Arm", s + "ForeArm", there + direction * (high + up) + out * 0.3])
		pose.aims.append([s + "ForeArm", s + "Hand", there + direction * (high + up * 0.6) + facing * 0.2 - out * 0.06])


func _process(delta: float) -> void:
	super(delta)
	if manner != "cekil":
		return
	var player := get_tree().get_first_node_in_group("oyuncu") as PlanetPlayer
	var way := player.global_position - global_position
	if not stepped and way.length() < NEAR:
		stepped = true
		step_out(back)
	elif stepped and watches and way.dot(player.facing) > PASSED:
		watches = false
		home_facing = PlanetMove.tangent(direction, back - player.direction)
