# Ruh Kıran'ın yürüyüşü ve koşusu (player.gait): yürüme, koşma, Shift ile hızlı koşma; her birinin kılıç elinde ve kılıç kınında hali.
# Hız bir anda değişmez, birkaç karede artar (speed); hangi hareketin oynayacağını hız seçer (stride). Hareketlerin hepsi aynı "adım saati"yle
# tutulur: 0 = sol ayak en önde. Yürürken koşmaya geçince yeni hareket aynı adımdan sürer, bacaklar çaprazlaşmaz.
# SkeletonModifier3D (animasyondan sonra, çizimden önce kemiklere dokunan düğüm): hareket BLEND sürede değişir. Yürüme / koşma hareketleri
# arasında eskisi adımını sürdürerek söner (leaving), yoksa basan ayak kayıyordu; ötekilerde eski duruşla yenisinin farkı erir (gap).
# AnimationPlayer'ın kendi geçişi, yeni hareketin ortasından başlatılınca (seek) çalışmıyor.
#   Koşu: Mixamo "sword and shield run" (assets/animations/sword/kosu.scn; iskeletler de kullanır). Kılıç kınındayken kolları modelin kendi
#   "Running"inden: kılıç tutan kollar boş elle tepsi taşır gibi duruyordu. Shift'li koşu aynı koşudan türetilir (press_on): sırt daha öne eğilir,
#   omuzlar daha çok döner, dizler daha yüksek kalkar, boş kollar depar atar gibi savrulur. Yürüyüş: modelin "Walking"i; kılıç elindeyken o kol az sallanır.

class_name PlanetGait
extends SkeletonModifier3D

const WALK := 1.8 # m / sn
const RUN := 3.0
const SPRINT := 5.0 # Shift basılıyken; iskeletler de yetişmeli (planet_minion.gd SPRINT)
const SPEED_UP := 6.0 # hızlanma ve yavaşlama (m / sn, saniyede)
const RUN_OVER := 2.3 # bu hızdan sonra koşar, SPRINT_OVER'dan sonra hızlı koşar
const SPRINT_OVER := 3.5
const EDGE := 0.15 # geri dönerken bu kadar geç: sınırda gidip gelmesin
const RUN_STRIDE := 3.6 # adım hangi hıza göre kısaltılır (RigAnimations.fit_stride): büyürse adım uzar, seyrekleşir
const SPRINT_STRIDE := 4.9
const SPRINT_LIFT := 1.12 # Shift: ayak havada bu kadar kat yükselir
const SPRINT_LEAN := {"Spine": 6.0, "Spine1": 5.0, "Spine2": 3.0, "Neck": -5.0, "Head": -6.0} # Shift: öne eğilme (derece); baş yola bakar
const SPRINT_ARMS := -20.0 # Shift: boş kollar sırtla birlikte öne eğilmesin (derece): arkadaki dirsek başa çıkmaz, öndeki el göğse kalkar
const SPRINT_TWIST := 1.4 # Shift: omuzlar bu kadar kat döner
const SPRINT_KNEE := 16.0 # Shift: öne gelen diz bu kadar daha kalkar (derece); KNEE_UP: adımın hangi arasında (0 = o ayak en önde)
const KNEE_UP := [-0.32, -0.02]
const BODY := "res://assets/character/necromancer-kadin.glb"
const RUN_FILE := "res://assets/animations/sword/kosu.scn"
const RUN_NAME := "sword and shield run"
const ARMS := ["Shoulder", "Arm", "ForeArm", "Hand"]
const FREE_SWING := 0.75 # boş kolların koşarken sallanması ("Running" depar gibi savuruyor)
const SPRINT_SWING := 0.95
const SWORD_SWING := 0.45 # yürürken kılıç kolunun sallanması
const BLEND := {"start": 0.18, "change": 0.25, "stop": 0.28} # sn

var player: PlanetPlayer
var pace := 0.0 # şu anki hız (m / sn)
var clips := {} # ad → {"speed": hareketin ayak hızı, "lead": sol ayağın en önde olduğu an (sn)}
var current := "" # oynayan yürüme / koşma hareketi; boşsa yürümüyor
var was: Array[Quaternion] = [] # hareket değişirken kemiklerin duruşu
var was_hips := Vector3.ZERO
var gap: Array[Quaternion] = [] # eski duruşla yenisinin farkı; erir
var gap_hips := Vector3.ZERO
var leaving := "" # geçişte adımını sürdürerek sönen yürüme / koşma hareketi
var beat := 0.0 # sönen hareketin adımı (0..1); araya vuruş girerse yerinde durur
var parts := {} # hareket → [[iz, kemik], ...]; kalçanın yerinin izinde kemik -1
var left := 0.0 # geçişin kalanı (sn)
var span := 1.0
var hips := -1


func _init(of: PlanetPlayer) -> void:
	name = "Yuruyus"
	player = of
	active = false


## Hareketleri kütüphaneye ("hareket") koy ve hazırla; kütüphane AnimationPlayer'a eklendikten sonra çağrılır
func prepare(library: AnimationLibrary) -> void:
	var animations := player.animation_player
	var skeleton := player.skeleton
	hips = skeleton.find_bone(RigAnimations.HIPS_BONE)
	var arms := RigAnimations.take(BODY, "Running", animations, skeleton)
	RigAnimations.remove_root_motion(arms)
	var walk := RigAnimations.take(BODY, "Walking", animations, skeleton)
	RigAnimations.remove_root_motion(walk)
	var found := ResourceLoader.exists(RUN_FILE) # yoksa (Git dışında) modelin kendi koşusu
	var run := RigAnimations.take(RUN_FILE, RUN_NAME, animations, skeleton, true, true) if found else arms.duplicate(true)
	RigAnimations.remove_root_motion(run)
	library.add_animation("kollar", arms)
	var arms_lead := lead_of("kollar", arms)
	for spec: Array in [["yuru", walk, WALK, 1.0], ["kos", run, RUN_STRIDE, 1.0], ["hizli", run.duplicate(true), SPRINT_STRIDE, SPRINT_LIFT]]:
		var title: String = spec[0]
		var clip: Animation = spec[1]
		library.add_animation(title, clip)
		var fitted := RigAnimations.fit_stride(clip, animations, skeleton, "hareket/" + title, spec[2], spec[3]) > 0.0
		clips[title] = {"speed": spec[2] if fitted else maxf(RigAnimations.stride_speed(animations, skeleton, "hareket/" + title), 0.5),
			"lead": lead_of(title, clip)}
		if title == "hizli":
			press_on(clip, skeleton, clips[title]["lead"])
		var armed: Animation = clip.duplicate(true)
		library.add_animation(title + "_kilic", armed)
		clips[title + "_kilic"] = clips[title]
		if title == "yuru":
			steady_arm(armed, library.get_animation("idle"))
		elif found:
			swap_arms(clip, clips[title]["lead"], arms, arms_lead, SPRINT_SWING if title == "hizli" else FREE_SWING)
			if title == "hizli":
				for side: String in ["Left", "Right"]:
					var track := arm_track(clip, "mixamorig_" + side + "Arm")
					var turn := tilt(skeleton, "mixamorig_" + side + "Arm", SPRINT_ARMS)
					for key in clip.track_get_key_count(track):
						clip.track_set_key_value(track, key, (turn * (clip.track_get_key_value(track, key) as Quaternion)).normalized())
	library.remove_animation("kollar")
	animations.stop()


## Döngünün hangi anında sol ayak en önde (sn)
func lead_of(title: String, clip: Animation) -> float:
	var skeleton := player.skeleton
	var feet := [skeleton.find_bone("mixamorig_LeftToeBase"), skeleton.find_bone("mixamorig_RightToeBase")]
	var best := -INF
	var at := 0.0
	player.animation_player.play("hareket/" + title)
	for i in 40:
		var time := clip.length * i / 40.0
		player.animation_player.seek(time, true)
		var ahead: float = skeleton.get_bone_global_pose(feet[0]).origin.z - skeleton.get_bone_global_pose(feet[1]).origin.z
		if ahead > best:
			best = ahead
			at = time
	player.animation_player.stop()
	return at


static func arm_track(clip: Animation, bone: String) -> int:
	for track in clip.get_track_count():
		if clip.track_get_type(track) == Animation.TYPE_ROTATION_3D and String(clip.track_get_path(track)).ends_with(":" + bone):
			return track
	return -1


## Bir izin ortalama dönüşü: kolun çevresinde sallandığı duruş
static func middle(clip: Animation, track: int) -> Quaternion:
	var mean: Quaternion = clip.track_get_key_value(track, 0)
	for key in clip.track_get_key_count(track):
		mean = mean.slerp(clip.track_get_key_value(track, key), 1.0 / (key + 1))
	return mean.normalized()


## Yürürken kılıç kolu bekleme duruşundaki gibi durur, üstüne az sallanır (kılıç her adımda önden arkaya dönmesin)
static func steady_arm(clip: Animation, idle: Animation) -> void:
	for part: String in ARMS:
		var track := arm_track(clip, "mixamorig_Right" + part)
		var rest := arm_track(idle, "mixamorig_Right" + part)
		if track == -1 or rest == -1:
			continue
		var mean := middle(clip, track)
		var base := idle.rotation_track_interpolate(rest, 0.0)
		for key in clip.track_get_key_count(track):
			var swing: Quaternion = mean.inverse() * (clip.track_get_key_value(track, key) as Quaternion)
			clip.track_set_key_value(track, key, (base * Quaternion.IDENTITY.slerp(swing, SWORD_SWING)).normalized())


## Kemiği modelin sağ-sol ekseninde döndüren dönüş, kemiğin kendi uzayında (artı: ucu yukarı bakan kemik öne eğilir)
static func tilt(skeleton: Skeleton3D, bone: String, degrees: float) -> Quaternion:
	var parent := skeleton.get_bone_global_rest(skeleton.get_bone_parent(skeleton.find_bone(bone))).basis.get_rotation_quaternion()
	return Quaternion((parent.inverse() * Vector3.RIGHT).normalized(), deg_to_rad(degrees))


## Koşuyu Shift'li koşuya çevir: omurlar öne eğilir (SPRINT_LEAN), ortalamalarının çevresindeki dönüşleri büyür (SPRINT_TWIST), havadayken öne
## gelen diz kalkar (SPRINT_KNEE; ayak yere basmadan eski yoluna döner, basış kaymaz)
static func press_on(clip: Animation, skeleton: Skeleton3D, lead: float) -> void:
	for side: String in ["Left", "Right"]:
		var track := arm_track(clip, "mixamorig_" + side + "UpLeg")
		var raise := tilt(skeleton, "mixamorig_" + side + "UpLeg", -SPRINT_KNEE)
		for key in clip.track_get_key_count(track):
			var step := wrapf((clip.track_get_key_time(track, key) - lead) / clip.length - (0.0 if side == "Left" else 0.5), -0.5, 0.5)
			var up := pow(sin(PI * clampf(inverse_lerp(KNEE_UP[0], KNEE_UP[1], step), 0.0, 1.0)), 2.0)
			var raised := Quaternion.IDENTITY.slerp(raise, up) * (clip.track_get_key_value(track, key) as Quaternion)
			clip.track_set_key_value(track, key, raised.normalized())
	for part: String in SPRINT_LEAN:
		var track := arm_track(clip, "mixamorig_" + part)
		if track == -1:
			continue
		var lean := tilt(skeleton, "mixamorig_" + part, SPRINT_LEAN[part])
		var mean := middle(clip, track)
		var twist := SPRINT_TWIST if part.begins_with("Spine") else 1.0
		for key in clip.track_get_key_count(track):
			var swing: Quaternion = mean.inverse() * (clip.track_get_key_value(track, key) as Quaternion)
			clip.track_set_key_value(track, key, (lean * mean * Quaternion.IDENTITY.slerp(swing, twist)).normalized())


## clip'in kollarını from'unkilerle değiştir: aynı adımda aynı kol öne gelsin
static func swap_arms(clip: Animation, lead: float, from: Animation, from_lead: float, swing_size: float) -> void:
	var frames := ceili(clip.length * 60.0)
	for side: String in ["Left", "Right"]:
		for part: String in ARMS:
			var track := arm_track(clip, "mixamorig_" + side + part)
			var source := arm_track(from, "mixamorig_" + side + part)
			if track == -1 or source == -1:
				continue
			var mean := middle(from, source)
			for key in range(clip.track_get_key_count(track) - 1, -1, -1):
				clip.track_remove_key(track, key)
			for i in frames + 1:
				var time := minf(clip.length * i / frames, clip.length)
				var step := fposmod((time - lead) / clip.length, 1.0)
				var swing := mean.inverse() * from.rotation_track_interpolate(source, fposmod(step * from.length + from_lead, from.length))
				clip.rotation_track_insert_key(track, time, (mean * Quaternion.IDENTITY.slerp(swing, swing_size)).normalized())


## Bu karede gidilecek hız: istenene doğru yumuşakça değişir. Dururken yürüme hızından başlar (tık gecikmesin); tehlike varken
## doğrudan koşu hızından: kaçması gecikmesin
func speed(delta: float) -> float:
	var wanted := RUN
	if player.sheath.sheathing() or player.stroll:
		wanted = WALK
	elif Input.is_key_pressed(KEY_SHIFT):
		wanted = SPRINT
	elif player.walk_mode:
		wanted = WALK
	if pace <= 0.0:
		pace = minf(wanted, RUN) if player.sheath.guard > 0.0 else WALK
	pace = move_toward(pace, wanted, SPEED_UP * delta)
	return pace


func halt() -> void:
	pace = 0.0
	current = ""


## Hıza ve kılıcın yerine göre doğru hareketi oynat; adım kaldığı yerden sürer
func stride() -> void:
	if pace <= 0.0: # sahne yürütüyor (tekneye binerken)
		pace = WALK
	var title := "yuru"
	if pace > SPRINT_OVER - (EDGE if current.begins_with("hizli") else 0.0):
		title = "hizli"
	elif pace > RUN_OVER - (0.0 if current.begins_with("yuru") else EDGE):
		title = "kos"
	if player.sheath.in_hand():
		title += "_kilic"
	var animations := player.animation_player
	if title != current or animations.current_animation != "hareket/" + title:
		var step := 0.25 # duruştan: ayaklar yan yanayken başlar
		var going := current != "" and animations.current_animation == "hareket/" + current
		if going:
			step = fposmod((animations.current_animation_position - float(clips[current]["lead"])) / animations.current_animation_length, 1.0)
		var length := animations.get_animation("hareket/" + title).length
		change("hareket/" + title, BLEND["change" if going else "start"], fposmod(step * length + float(clips[title]["lead"]), length), current if going else "")
		current = title
	animations.speed_scale = pace / float(clips[title]["speed"])


## Hareketi değiştir, from anından başlat; şu anki duruştan ona time sn'de geçilir. step_on: adımını sürdürerek sönecek hareket
func change(clip: String, time: float, from := 0.0, step_on := "") -> void:
	var skeleton := player.skeleton
	var kept := ease_left()
	was.resize(skeleton.get_bone_count())
	for bone in was.size():
		var now := skeleton.get_bone_pose_rotation(bone)
		was[bone] = Quaternion.IDENTITY.slerp(gap[bone], kept) * now if kept > 0.0 and not gap.is_empty() else now
	was_hips = skeleton.get_bone_pose_position(hips) + gap_hips * kept
	if leaving != "" and kept > 0.0: # önceki geçiş sürüyor: görünen duruştan başla
		var old := stepping_pose()
		for bone: int in old:
			if bone == -1:
				was_hips = was_hips.lerp(old[bone], kept)
			else:
				was[bone] = was[bone].slerp(old[bone], kept)
	leaving = step_on if kept <= 0.0 else ""
	gap.clear()
	gap_hips = Vector3.ZERO
	span = time
	left = time
	active = true
	player.animation_player.play(clip, 0.0)
	player.animation_player.seek(from, true) # duruşu hemen uygula: fark yenisiyle ölçülsün (bir kare geç kalırsa beden sıçrıyor)
	player.animation_player.speed_scale = 1.0


## Sönen hareketin, oynayanla aynı adımdaki duruşu: kemik → dönüş; -1 → kalçanın yeri
func stepping_pose() -> Dictionary:
	var animations := player.animation_player
	var old := animations.get_animation("hareket/" + leaving)
	if not parts.has(leaving):
		var list: Array[Array] = []
		for track in old.get_track_count():
			var bone := player.skeleton.find_bone(String(old.track_get_path(track)).get_slice(":", 1))
			var turns := old.track_get_type(track) == Animation.TYPE_ROTATION_3D
			if bone != -1 and (turns or (bone == hips and old.track_get_type(track) == Animation.TYPE_POSITION_3D)):
				list.append([track, bone if turns else -1])
		parts[leaving] = list
	var playing := animations.current_animation.trim_prefix("hareket/")
	if clips.has(playing):
		beat = fposmod((animations.current_animation_position - float(clips[playing]["lead"])) / animations.current_animation_length, 1.0)
	var at := fposmod(beat * old.length + float(clips[leaving]["lead"]), old.length)
	var pose := {}
	for part: Array in parts[leaving]:
		if part[1] == -1:
			pose[-1] = old.position_track_interpolate(part[0], at)
		else:
			pose[part[1]] = old.rotation_track_interpolate(part[0], at)
	return pose


func ease_left() -> float:
	return smoothstep(0.0, 1.0, left / span) if active and left > 0.0 else 0.0


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	if leaving == "" and gap.is_empty():
		gap.resize(was.size())
		for bone in was.size():
			gap[bone] = (was[bone] * skeleton.get_bone_pose_rotation(bone).inverse()).normalized()
		gap_hips = was_hips - skeleton.get_bone_pose_position(hips)
	left -= delta
	if left <= 0.0:
		active = false
		return
	var kept := ease_left()
	if leaving != "":
		var old := stepping_pose()
		for bone: int in old:
			if bone == -1:
				skeleton.set_bone_pose_position(hips, skeleton.get_bone_pose_position(hips).lerp(old[bone], kept))
			else:
				skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(old[bone], kept))
		return
	for bone in gap.size():
		skeleton.set_bone_pose_rotation(bone, (Quaternion.IDENTITY.slerp(gap[bone], kept) * skeleton.get_bone_pose_rotation(bone)).normalized())
	skeleton.set_bone_pose_position(hips, skeleton.get_bone_pose_position(hips) + gap_hips * kept)
