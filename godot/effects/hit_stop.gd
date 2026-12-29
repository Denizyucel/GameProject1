# Hit stop (darbe donması): oyuncunun kılıcı isabet edince oyun bir anlığına neredeyse durur (kılıç bedene saplanmış gibi;
# Engine.time_scale küçülür), HOLD'dan sonra hızla çözülüp normal hızına (1) döner. Göz bunu "tok bir darbe" olarak
# algılar. Süre gerçek saatle ölçülür. Hızı her kare ağaçtaki küçük bir yardımcı düğüm ayarlar (oyun yavaşken de
# çalışır, PROCESS_MODE_ALWAYS); süre bitince hızı kesin olarak 1'e çeker, yavaşlıkta takılı kalamaz.
# Kullanım: HitStop.freeze(saniye) her yerden. Üst üste gelirse yenisi baştan başlar.
# normal: oyunun olağan hızı; yalnızca deneme parkurunun ağır çekimi (planet_course.gd) 1'den küçük yapar.

class_name HitStop
extends Node

const SLOW := 0.03 # darbe anındaki oyun hızı (0 = tam durur, 1 = normal)
const HOLD := 0.45 # sürenin bu kadarında donuk kalır, kalanında çözülür

static var normal := 1.0
static var helper: HitStop
static var start_usec := 0
static var duration_usec := 0


static func freeze(seconds: float) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	if helper == null or not is_instance_valid(helper):
		helper = HitStop.new()
		helper.name = "HitStop"
		helper.process_mode = Node.PROCESS_MODE_ALWAYS
		tree.root.add_child(helper)
	start_usec = Time.get_ticks_usec()
	duration_usec = int(seconds / normal * 1_000_000.0)
	Engine.time_scale = SLOW * normal


func _process(_delta: float) -> void:
	if duration_usec <= 0:
		return
	var t := float(Time.get_ticks_usec() - start_usec) / duration_usec
	if t >= 1.0:
		duration_usec = 0
		Engine.time_scale = normal
		return
	Engine.time_scale = lerpf(SLOW, 1.0, smoothstep(HOLD, 1.0, t)) * normal


func _exit_tree() -> void:
	Engine.time_scale = 1.0 # sahne kapanırken yavaş kalmasın
