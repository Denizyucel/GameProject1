# Mixamo kemik adlı karakterler için ortak animasyon işleri: başka bir dosyadaki animasyonu bu modele
# uyarlamak, yürüme hızını ayaktan ölçmek, vuruşun darbe anını bulmak. Oyuncu ve düşmanlar kullanır.

class_name RigAnimations

const HIPS_BONE := "mixamorig_Hips"


## Bir dosyadaki animasyonun kopyasını al ve hedef modelin iskeletine uyarla: iz yolları hedef iskelete
## yönlendirilir, kalça konumu iki karakterin kalça yüksekliği oranında ölçeklenir.
## fit: hazır (Mixamo .fbx, tools/strip_motion.gd'nin .scn'si) hareketi match_rest ile kemiklerin dinlenme açılarına da uyarla. Kemikleri Mixamo'dan farklı duran
## Meshy modellerinde (Ruh Kıran, golem, kadın köylü) şart: yoksa omuzlar içe gömülür, etek ve ayaklar burkulur.
## Modelin kendi .glb'sindeki hareketler zaten uyar, onlara dokunulmaz.
static func take(path: String, animation_name: String, player: AnimationPlayer, skeleton: Skeleton3D, loop := true, fit := false) -> Animation:
	path = light_copy(path)
	var file := load(path) as PackedScene # fonksiyon bitene kadar bellekte: match_rest diskten yeniden okumasın
	var source: Node = file.instantiate()
	var source_player: AnimationPlayer = source.find_child("AnimationPlayer")
	var source_skeleton: Skeleton3D = source.find_child("Skeleton3D")
	var animation: Animation = source_player.get_animation(animation_name).duplicate()

	var target_path := String(player.get_node(player.root_node).get_path_to(skeleton))
	var height_ratio := hips_height(skeleton) / hips_height(source_skeleton)
	for track in animation.get_track_count():
		var bone := String(animation.track_get_path(track)).get_slice(":", 1)
		animation.track_set_path(track, NodePath(target_path + ":" + bone))
		if bone == HIPS_BONE and animation.track_get_type(track) == Animation.TYPE_POSITION_3D:
			for key in animation.track_get_key_count(track):
				animation.track_set_key_value(track, key, animation.track_get_key_value(track, key) * height_ratio)
	source.free()
	if fit and path.get_extension().to_lower() != "glb":
		match_rest(animation, path, skeleton, true)
	animation.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	return animation


## Hareket dosyasının içinde model ve dokular da varsa (idle.fbx: 16 MB) her okunuşu oyunu ~240 ms donduruyordu. Yanında aynı adlı .scn
## (yalnızca iskelet ve hareket; tools/strip_motion.gd yazar) varsa o okunur; yoksa dosyanın kendisi.
static func light_copy(path: String) -> String:
	var light := path.get_basename() + ".scn"
	if light == path or not ResourceLoader.exists(light):
		return path
	if FileAccess.get_modified_time(path) > FileAccess.get_modified_time(light): # .fbx sonradan değiştirilmiş: eski hareketi oynatma
		push_warning("%s değişmiş, hafif kopyası eski: tools/strip_motion.gd ile yeniden yaz (komut dosyanın başında)" % path.get_file())
		return path
	return light


## Animasyonu, kemiklerinin dinlenme açıları Mixamo'dan farklı bir iskelete uyarla (take'ten sonra). Bazı Meshy iskeletlerinde
## kemiklerin kendi ekseni başka yöne bakar (X'in omzu ~140°, kasabalıların beli ve kolları): dönüşleri olduğu gibi kopyalamak
## bedeni burkuyor ya da animasyonlar arası geçişte kolları savuruyordu. Burada her kemiğin dünyada dinlenme halinden ne kadar
## döndüğü bulunur ve aynı dönüş hedefin kemiğine verilir. source_path: animasyonun geldiği dosya.
## align_arms: hedefin kolları dinlenirken Mixamo'daki gibi yana açık değilse (kadın köylü: aşağıda) önce sanal olarak açılır.
static func match_rest(animation: Animation, source_path: String, skeleton: Skeleton3D, align_arms := false) -> void:
	var source: Node = (load(light_copy(source_path)) as PackedScene).instantiate()
	var source_skeleton: Skeleton3D = source.find_child("Skeleton3D")
	var rotation_tracks := {} # kemik adı → iz
	for track in animation.get_track_count():
		if animation.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			rotation_tracks[String(animation.track_get_path(track)).get_slice(":", 1)] = track
	var bones := range(skeleton.get_bone_count()) # ebeveynler önce gelir (Skeleton3D sırası)
	var source_rest := {} # kemik adı → kaynakta dünyadaki dinlenme dönüşü
	var target_rest := {}
	for bone in bones:
		var bone_name := skeleton.get_bone_name(bone)
		target_rest[bone_name] = skeleton.get_bone_global_rest(bone).basis.get_rotation_quaternion()
		var source_bone := source_skeleton.find_bone(bone_name)
		source_rest[bone_name] = source_skeleton.get_bone_global_rest(source_bone).basis.get_rotation_quaternion() if source_bone != -1 else target_rest[bone_name]
	if align_arms:
		var swing := {} # kemik adı → kolu kaynağın dinlenme yönüne çeviren dönüş
		for bone in bones:
			var bone_name := skeleton.get_bone_name(bone)
			var parent := skeleton.get_bone_parent(bone)
			var turn: Quaternion = swing.get(skeleton.get_bone_name(parent), Quaternion.IDENTITY) if parent != -1 else Quaternion.IDENTITY
			for link: Array in [["Arm", "ForeArm"], ["ForeArm", "Hand"]]:
				for side: String in ["Left", "Right"]:
					if bone_name == "mixamorig_" + side + link[0]:
						var child: String = "mixamorig_" + side + link[1]
						var mine := skeleton.get_bone_global_rest(skeleton.find_bone(child)).origin - skeleton.get_bone_global_rest(bone).origin
						var theirs := source_skeleton.get_bone_global_rest(source_skeleton.find_bone(child)).origin - source_skeleton.get_bone_global_rest(source_skeleton.find_bone(bone_name)).origin
						turn = Quaternion(mine.normalized(), theirs.normalized())
			swing[bone_name] = turn
			target_rest[bone_name] = turn * target_rest[bone_name]
	# Her karede: kaynakta kemiklerin dünyadaki dönüşü → dinlenmeden farkı → hedefte dünya dönüşü → yerel dönüş
	var step := 1.0 / 30.0
	var frames := int(ceil(animation.length / step)) + 1
	var new_keys := {} # kemik adı → [zaman, dönüş] listesi
	for frame in frames:
		var time := minf(frame * step, animation.length)
		var source_global := {}
		var target_global := {}
		for bone in bones:
			var bone_name := skeleton.get_bone_name(bone)
			var source_bone := source_skeleton.find_bone(bone_name)
			var local: Quaternion
			if rotation_tracks.has(bone_name):
				local = animation.rotation_track_interpolate(rotation_tracks[bone_name], time)
			elif source_bone != -1:
				local = source_skeleton.get_bone_rest(source_bone).basis.get_rotation_quaternion()
			else:
				local = skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
			var parent := skeleton.get_bone_parent(bone)
			var parent_name := skeleton.get_bone_name(parent) if parent != -1 else ""
			source_global[bone_name] = (source_global[parent_name] * local) if parent != -1 else local
			var turned: Quaternion = source_global[bone_name] * source_rest[bone_name].inverse()
			target_global[bone_name] = turned * target_rest[bone_name]
			if rotation_tracks.has(bone_name):
				var target_local: Quaternion = (target_global[parent_name].inverse() * target_global[bone_name]) if parent != -1 else target_global[bone_name]
				if not new_keys.has(bone_name):
					new_keys[bone_name] = []
				new_keys[bone_name].append([time, target_local.normalized()])
	for bone_name in new_keys:
		var track: int = rotation_tracks[bone_name]
		for key in range(animation.track_get_key_count(track) - 1, -1, -1):
			animation.track_remove_key(track, key)
		for pair in new_keys[bone_name]:
			animation.rotation_track_insert_key(track, pair[0], pair[1])
	source.free()


## Kalça ve bacaklar dinlenme halinde sabit; yalnızca bel, kollar ve baş oynar. Eteği, cüppesi ya da pelerini bacak kemiklerine
## bağlı modellerde başkaları için yapılmış animasyonlar kumaşı bacakların arasına sıkıştırıyordu.
static func freeze_legs(animation: Animation, skeleton: Skeleton3D) -> void:
	for track in animation.get_track_count():
		var bone_name := String(animation.track_get_path(track)).get_slice(":", 1)
		var bone := skeleton.find_bone(bone_name)
		if bone == -1 or not (bone_name == HIPS_BONE or bone_name.contains("Leg") or bone_name.contains("Foot") or bone_name.contains("Toe")):
			continue
		var rest := skeleton.get_bone_rest(bone)
		var type := animation.track_get_type(track)
		for key in animation.track_get_key_count(track):
			if type == Animation.TYPE_ROTATION_3D:
				animation.track_set_key_value(track, key, rest.basis.get_rotation_quaternion())
			elif type == Animation.TYPE_POSITION_3D:
				animation.track_set_key_value(track, key, rest.origin)


static func hips_height(target: Skeleton3D) -> float:
	var bone := target.find_bone(HIPS_BONE)
	return target.get_bone_global_rest(bone).origin.y if bone != -1 else 1.0


## Kalçanın yatay kaymasını (root motion) sil: karakteri oyun yürütür, animasyon yerinde oynasın
static func remove_root_motion(animation: Animation) -> void:
	for track in animation.get_track_count():
		if not String(animation.track_get_path(track)).ends_with(":" + HIPS_BONE):
			continue
		if animation.track_get_type(track) != Animation.TYPE_POSITION_3D:
			continue
		var first: Vector3 = animation.track_get_key_value(track, 0)
		for key in animation.track_get_key_count(track):
			var value: Vector3 = animation.track_get_key_value(track, key)
			animation.track_set_key_value(track, key, Vector3(first.x, value.y, first.z))


## Yürüme/koşma animasyonunda ayakların karakteri ne hızla taşıdığı (metre / saniye, oyundaki ölçekte).
## Yere basan ayak bir adım boyunca geriye kayar; bir döngüde iki adım atılır.
static func stride_speed(player: AnimationPlayer, skeleton: Skeleton3D, animation_name: String) -> float:
	var foot := skeleton.find_bone("mixamorig_LeftFoot")
	var animation := player.get_animation(animation_name)
	if foot == -1 or animation == null:
		return 0.0
	var min_z := INF
	var max_z := -INF
	player.play(animation_name)
	const SAMPLES := 40
	for i in SAMPLES:
		player.seek(animation.length * i / SAMPLES, true)
		var z := skeleton.get_bone_global_pose(foot).origin.z
		min_z = minf(min_z, z)
		max_z = maxf(max_z, z)
	player.stop()
	return 2.0 * (max_z - min_z) / animation.length * skeleton.global_basis.get_scale().x


## Koşuyu istenen hıza uydur: ayak yerdeyken tam speed (metre / saniye, animasyon olağan hızındayken) ile geriye gitsin. Hazır
## koşular daha hızlı koşana göre yapılmış: yavaş ilerleyen karakterde basan ayak geriye kayıyordu. Ayağın ucu (parmak kökü) her
## karede yeni yerine alınır: adım aynı oranda kısalır, basarken zeminde ve sabit hızda kalır; ayağın havada kalkışı lift ile
## çarpılır. Diz ve kalçanın açısı iki kemikli ters kinematikle bulunur (IK: ayağın yeri belli, bacağın açısı hesaplanır); ayağın
## eğimi değişmez. Bacak dümdüz açılınca diz bir karede yerine çarpar: açılmasın diye gövde gerektiği kadar (birkaç cm) alçalır.
## Kollar olduğu gibi. Döngü olan, root motion'ı silinmiş animasyon içindir.
## Döndürür: animasyonun asıl hızı (ölçülen, metre / saniye); basış bulunamazsa 0 ve animasyona dokunmaz.
static func fit_stride(animation: Animation, player: AnimationPlayer, skeleton: Skeleton3D, animation_name: String, speed: float, lift := 1.0) -> float:
	const CONTACT := 0.05 # ayak ucu en alçak yerinden bu kadar yukarıya dek basıyor sayılır (m)
	const EASE := 0.07 # basıştan önce ve sonra bu sürede kendi yörüngesine karışır (sn)
	const STRETCH := 0.965 # bacak en çok bu kadar açılır (1 = dümdüz)
	const MAX_SINK := 0.08 # gövde en çok bu kadar alçalır (m)
	var unit := skeleton.global_basis.get_scale().x # iskelet birimi → metre
	var frames := ceili(animation.length * 60.0)
	var step := animation.length / frames
	var hips := skeleton.find_bone(HIPS_BONE)
	var hips_turn: Array[Quaternion] = []
	var legs: Array[Dictionary] = []
	for side: String in ["Left", "Right"]:
		var leg := {"poses": []}
		for part: String in ["UpLeg", "Leg", "Foot", "ToeBase"]:
			leg[part] = skeleton.find_bone("mixamorig_" + side + part)
			if leg[part] == -1:
				return 0.0
		legs.append(leg)
	player.play(animation_name)
	for i in frames:
		player.seek(i * step, true)
		hips_turn.append(skeleton.get_bone_global_pose(hips).basis.get_rotation_quaternion())
		for leg in legs:
			var pose := []
			for part: String in ["UpLeg", "Leg", "Foot", "ToeBase"]:
				pose.append(skeleton.get_bone_global_pose(leg[part]))
			leg["poses"].append(pose)
	player.stop()
	# Basış: ayak ucunun en alçak olduğu karenin iki yanında, alçak ve geriye giden kesintisiz aralık
	var natural := 0.0
	for leg in legs:
		var toes: Array[Vector3] = []
		for pose: Array in leg["poses"]:
			toes.append(pose[3].origin)
		var low := INF
		for toe in toes:
			low = minf(low, toe.y)
		var down := func(i: int) -> bool:
			return toes[posmod(i, frames)].y < low + CONTACT / unit and toes[posmod(i + 1, frames)].z < toes[posmod(i - 1, frames)].z
		var from := 0
		var count := 0
		for i in frames: # en uzun aralık (döngünün sonundan başına sarabilir)
			var n := 0
			while n < frames and down.call(i + n):
				n += 1
			if n > count:
				count = n
				from = i
		if count < 3:
			return 0.0
		leg.merge({"toes": toes, "low": low, "from": from, "count": count,
			"speed": (toes[from].z - toes[posmod(from + count - 1, frames)].z) / ((count - 1) * step)})
		natural += leg["speed"] * unit / 2.0
	var keys := {} # kemik → dönüşler
	var sink := 0.0
	for leg in legs:
		var floor_y: float = skeleton.get_bone_global_rest(leg["ToeBase"]).origin.y
		var toes: Array[Vector3] = leg["toes"]
		var ratio: float = speed / unit / leg["speed"]
		var middle: float = leg["from"] + (leg["count"] - 1) / 2.0
		var middle_z: float = (toes[leg["from"]].z + toes[posmod(leg["from"] + leg["count"] - 1, frames)].z) / 2.0 * ratio
		var ankles: Array[Vector3] = []
		for i in frames:
			var away := wrapf(i - middle, -frames / 2.0, frames / 2.0) # basışın ortasından kaç kare
			var planted := 1.0 - smoothstep(0.0, EASE, (absf(away) - (leg["count"] - 1) / 2.0) * step)
			var toe := toes[i]
			var next := Vector3(toe.x, floor_y + (toe.y - leg["low"]) * lift, toe.z * ratio)
			next.y = lerpf(next.y, floor_y, planted)
			next.z = lerpf(next.z, middle_z - away * step * speed / unit, planted)
			var pose: Array = leg["poses"][i]
			var ankle: Vector3 = pose[2].origin + next - toe
			ankles.append(ankle)
			var hip: Vector3 = pose[0].origin
			var length: float = (hip.distance_to(pose[1].origin) + pose[1].origin.distance_to(pose[2].origin)) * STRETCH
			var flat := Vector2(ankle.x - hip.x, ankle.z - hip.z).length()
			sink = maxf(sink, hip.y - ankle.y - sqrt(maxf(length * length - flat * flat, 0.0)))
		leg["ankles"] = ankles
	sink = minf(sink, MAX_SINK / unit)
	for leg in legs:
		for part: String in ["UpLeg", "Leg", "Foot"]:
			keys[leg[part]] = []
		for i in frames:
			var pose: Array = leg["poses"][i]
			var down_by := Vector3.DOWN * sink
			var turns := bend_leg(pose[0].translated(down_by), pose[1].translated(down_by), pose[2].translated(down_by), leg["ankles"][i])
			var foot: Quaternion = pose[2].basis.get_rotation_quaternion()
			keys[leg["UpLeg"]].append(hips_turn[i].inverse() * turns[0])
			keys[leg["Leg"]].append(turns[0].inverse() * turns[1])
			keys[leg["Foot"]].append(turns[1].inverse() * foot)
	for track in animation.get_track_count():
		var bone := skeleton.find_bone(String(animation.track_get_path(track)).get_slice(":", 1))
		if bone == hips and animation.track_get_type(track) == Animation.TYPE_POSITION_3D:
			for key in animation.track_get_key_count(track):
				animation.track_set_key_value(track, key, (animation.track_get_key_value(track, key) as Vector3) + Vector3.DOWN * sink)
		if not keys.has(bone) or animation.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue
		for key in range(animation.track_get_key_count(track) - 1, -1, -1):
			animation.track_remove_key(track, key)
		for i in frames + 1:
			animation.rotation_track_insert_key(track, minf(i * step, animation.length), (keys[bone][i % frames] as Quaternion).normalized())
	return natural


## Yaratığın koşusunu hazırla: adımı fit_stride ile speed'e uydur; basış bulunamazsa hareketi olduğu gibi bırakıp eskisi gibi ölç.
## Döndürür: oynatma hızını hesaplamak için hareketin ayak hızı (metre / saniye).
static func prepare_run(player: AnimationPlayer, skeleton: Skeleton3D, animation_name: String, speed: float, lift: float) -> float:
	var animation := player.get_animation(animation_name)
	if animation and fit_stride(animation, player, skeleton, animation_name, speed, lift) > 0.0:
		return speed
	return stride_speed(player, skeleton, animation_name)


## Bacağı bük: kalça yerinde, ayak bileği ankle'a gelsin, diz eskisi gibi öne baksın. Döndürür: [uyluk, baldır] yeni dönüşleri
static func bend_leg(thigh: Transform3D, shin: Transform3D, foot: Transform3D, ankle: Vector3) -> Array[Quaternion]:
	var hip := thigh.origin
	var knee := shin.origin
	var a := hip.distance_to(knee)
	var b := knee.distance_to(foot.origin)
	var old_way := (foot.origin - hip).normalized()
	var pole := knee - hip - old_way * (knee - hip).dot(old_way) # dizin büküldüğü yan
	# Bacak dümdüze yakınken bu yan belirsizdir (diz bir karede arkaya dönebiliyordu): öne doğru küçük bir pay
	pole += (Vector3.BACK - old_way * Vector3.BACK.dot(old_way)).normalized() * a * 0.08
	pole = pole.normalized()
	var way := (ankle - hip).normalized()
	var reach := clampf(hip.distance_to(ankle), absf(a - b) * 1.001, (a + b) * 0.9995)
	var new_pole := Quaternion(old_way, way) * pole # bacakla birlikte dönsün: izdüşüm alınca çok katlanan bacakta diz yana savruluyordu
	var along := (a * a + reach * reach - b * b) / (2.0 * reach)
	var new_knee := hip + way * along + new_pole * sqrt(maxf(a * a - along * along, 0.0))
	var new_ankle := hip + way * reach
	var side := old_way.cross(pole)
	var new_side := way.cross(new_pole)
	var frame := func(bone_way: Vector3, across: Vector3) -> Quaternion:
		return Basis(across, bone_way, across.cross(bone_way)).orthonormalized().get_rotation_quaternion()
	var thigh_turn: Quaternion = frame.call((new_knee - hip).normalized(), new_side) * (frame.call((knee - hip).normalized(), side) as Quaternion).inverse()
	var shin_turn: Quaternion = frame.call((new_ankle - new_knee).normalized(), new_side) * (frame.call((foot.origin - knee).normalized(), side) as Quaternion).inverse()
	return [thigh_turn * thigh.basis.get_rotation_quaternion(), shin_turn * shin.basis.get_rotation_quaternion()]


## Bir vuruşun darbe anı (0..1): sağ elin en hızlı hareket ettiği an (kılıç ya da pençe en hızlı o an iner)
static func fastest_hand_moment(player: AnimationPlayer, skeleton: Skeleton3D, animation_name: String, fallback := 0.45) -> float:
	var hand := skeleton.find_bone("mixamorig_RightHand")
	var animation := player.get_animation(animation_name)
	if hand == -1 or animation == null:
		return fallback
	player.play(animation_name)
	const SAMPLES := 60
	var previous := Vector3.ZERO
	var best_speed := -1.0
	var best_step := 0
	for step in SAMPLES + 1:
		player.seek(animation.length * step / SAMPLES, true)
		var current := skeleton.get_bone_global_pose(hand).origin
		if step > 0 and current.distance_to(previous) > best_speed:
			best_speed = current.distance_to(previous)
			best_step = step
		previous = current
	player.stop()
	return float(best_step) / SAMPLES


## İlerleyen bir hareketin (takla) öne gidişini izden al: kalça yerinde kalır, döndürülen eğri (0..1) hareketin her anında
## yolun ne kadarının gidildiğini söyler; karakteri kod taşır (yüzeyi izlesin, engelde dursun).
static func take_travel(animation: Animation, skeleton: Skeleton3D) -> PackedFloat32Array:
	var progress := PackedFloat32Array()
	var parent := skeleton.get_bone_parent(skeleton.find_bone(HIPS_BONE))
	var turn := skeleton.get_bone_global_rest(parent).basis if parent != -1 else Basis.IDENTITY
	for track in animation.get_track_count():
		if animation.track_get_type(track) != Animation.TYPE_POSITION_3D or not String(animation.track_get_path(track)).ends_with(":" + HIPS_BONE):
			continue
		var first := (turn * animation.position_track_interpolate(track, 0.0)).z
		var whole := (turn * animation.position_track_interpolate(track, animation.length)).z - first
		if absf(whole) < 0.01:
			return progress
		for i in 41:
			progress.append(((turn * animation.position_track_interpolate(track, animation.length * i / 40.0)).z - first) / whole)
		for key in animation.track_get_key_count(track):
			var place: Vector3 = turn * (animation.track_get_key_value(track, key) as Vector3)
			animation.track_set_key_value(track, key, turn.inverse() * Vector3(0.0, place.y, 0.0))
	return progress


## Bir hareketin from - to saniyeleri arası, yeni bir hareket olarak (hazır hareketin yalnızca işe yarayan yeri).
## before: verilirse bu hareketin son duruşundan başlar, lead saniyede asıl harekete karışır (yerde yatıştan kalkışa)
static func cut(animation: Animation, from: float, to: float, before: Animation = null, lead := 0.0) -> Animation:
	const RATE := 60.0
	var part := Animation.new()
	part.length = to - from
	var frames := int(ceil(part.length * RATE))
	for source in animation.get_track_count():
		var kind := animation.track_get_type(source)
		if kind != Animation.TYPE_POSITION_3D and kind != Animation.TYPE_ROTATION_3D:
			continue
		var track := part.add_track(kind)
		var path := animation.track_get_path(source)
		part.track_set_path(track, path)
		var other := before.find_track(path, kind) if before else -1
		for frame in frames + 1:
			var time := minf(frame / RATE, part.length)
			var mix := smoothstep(0.0, lead, time) if other != -1 and lead > 0.0 else 1.0
			if kind == Animation.TYPE_POSITION_3D:
				var place := animation.position_track_interpolate(source, from + time)
				part.position_track_insert_key(track, time, before.position_track_interpolate(other, before.length).lerp(place, mix) if mix < 1.0 else place)
			else:
				var turn := animation.rotation_track_interpolate(source, from + time)
				part.rotation_track_insert_key(track, time, before.rotation_track_interpolate(other, before.length).slerp(turn, mix) if mix < 1.0 else turn)
	return part


static func hips_track(animation: Animation, kind := Animation.TYPE_POSITION_3D) -> int:
	for track in animation.get_track_count():
		if animation.track_get_type(track) == kind and String(animation.track_get_path(track)).ends_with(":" + HIPS_BONE):
			return track
	return -1


## Kalçanın yerdeki yolunu izden al: hareket yerinde oynar, bedeni kod taşır (yüzeyi izlesin, engelde dursun, basan ayak kaymasın).
## Döndürür: saniyede ROOT_RATE nokta, başa göre (x: modelin +x'i, y: önü) m. rise: ayakta duruştan yukarı çıkan kısmın oranı (uçuşu alçaltmak için)
const ROOT_RATE := 30.0

static func take_root(animation: Animation, skeleton: Skeleton3D, rise := 1.0) -> PackedVector2Array:
	var way := PackedVector2Array()
	var track := hips_track(animation)
	if track == -1:
		return way
	var parent := skeleton.get_bone_parent(skeleton.find_bone(HIPS_BONE))
	var turn := skeleton.get_bone_global_rest(parent).basis if parent != -1 else Basis.IDENTITY
	var size := skeleton.global_basis.get_scale().x
	var first := turn * animation.position_track_interpolate(track, 0.0)
	for i in int(ceil(animation.length * ROOT_RATE)) + 1:
		var place := turn * animation.position_track_interpolate(track, minf(i / ROOT_RATE, animation.length)) - first
		way.append(Vector2(place.x, place.z) * size)
	var stand := hips_height(skeleton)
	for key in animation.track_get_key_count(track):
		var high := (turn * (animation.track_get_key_value(track, key) as Vector3)).y
		if high > stand:
			high = stand + (high - stand) * rise
		animation.track_set_key_value(track, key, turn.inverse() * Vector3(0.0, high, 0.0))
	return way


## take_root'un yolunda bir an (sn)
static func root_at(way: PackedVector2Array, time: float) -> Vector2:
	if way.is_empty():
		return Vector2.ZERO
	var at := clampf(time * ROOT_RATE, 0.0, way.size() - 1.0)
	return way[int(at)].lerp(way[mini(int(at) + 1, way.size() - 1)], at - int(at))


## Düşme / çökme hareketinde beden havada kalmasın: ayaktayken ve diz çökerken en alçak ayak ucu ya da diz hep yerde durur
## (kalça o kadar alçalır ya da yükselir). Beden yere yatınca (kalça alçalınca) hareketin kendi yüksekliği geçerlidir.
## rolling (takla): bütün gövde sayılır; sırt, kalça, baş ya da el, hangisi en alçaksa o yere değer.
static func keep_grounded(animation: Animation, player: AnimationPlayer, skeleton: Skeleton3D, animation_name: String, rolling := false) -> void:
	var hips := skeleton.find_bone(HIPS_BONE)
	var stand := hips_height(skeleton)
	var track := -1
	for i in animation.get_track_count():
		if animation.track_get_type(i) == Animation.TYPE_POSITION_3D and String(animation.track_get_path(i)).ends_with(":" + HIPS_BONE):
			track = i
	if track == -1:
		return
	var contacts := {} # kemik → yere değerken ne kadar yukarıda olduğu
	for side: String in ["Left", "Right"]:
		var toe := skeleton.find_bone("mixamorig_" + side + "ToeBase")
		contacts[toe] = skeleton.get_bone_global_rest(toe).origin.y
		contacts[skeleton.find_bone("mixamorig_" + side + "Leg")] = stand * 0.06
		if rolling:
			contacts[skeleton.find_bone("mixamorig_" + side + "Hand")] = stand * 0.05
			contacts[skeleton.find_bone("mixamorig_" + side + "Arm")] = stand * 0.08
			contacts[skeleton.find_bone("mixamorig_" + side + "UpLeg")] = stand * 0.12
	if rolling:
		for part: String in ["Spine", "Spine1", "Spine2", "Head"]:
			contacts[skeleton.find_bone("mixamorig_" + part)] = stand * 0.13
		contacts[hips] = stand * 0.13
	player.play(animation_name)
	var keys: Array[Vector2] = [] # zaman, yükseklik düzeltmesi
	var frames := int(ceil(animation.length * 30.0))
	for frame in frames + 1:
		var time := minf(frame / 30.0, animation.length)
		player.seek(time, true)
		var low := INF
		for bone: int in contacts:
			low = minf(low, skeleton.get_bone_global_pose(bone).origin.y - contacts[bone])
		keys.append(Vector2(time, -low * (1.0 if rolling else smoothstep(0.18, 0.42, skeleton.get_bone_global_pose(hips).origin.y / stand))))
	player.stop()
	var places: Array[Vector3] = []
	for key in keys:
		places.append(animation.position_track_interpolate(track, key.x))
	# Kalçanın izi ebeveyninin uzayında: yukarı yönü oraya çevir
	var parent := skeleton.get_bone_parent(hips)
	var up := (skeleton.get_bone_global_rest(parent).basis.inverse() * Vector3.UP) if parent != -1 else Vector3.UP
	for key in range(animation.track_get_key_count(track) - 1, -1, -1):
		animation.track_remove_key(track, key)
	for i in keys.size():
		animation.position_track_insert_key(track, keys[i].x, places[i] + up * keys[i].y)


## Düşüş animasyonunda bedenin yere vardığı an (saniye): kalçanın en alçak yüksekliğe ilk kez (neredeyse)
## indiği an. Ölüm animasyonları devrildikten sonra bir süre yerde yatmaya devam eder; bu, yatışın başı.
static func landing_moment(player: AnimationPlayer, skeleton: Skeleton3D, animation_name: String) -> float:
	var hips := skeleton.find_bone(HIPS_BONE)
	var animation := player.get_animation(animation_name)
	if hips == -1 or animation == null:
		return 1.0
	player.play(animation_name)
	const SAMPLES := 80
	var heights: Array[float] = []
	for step in SAMPLES + 1:
		player.seek(animation.length * step / SAMPLES, true)
		heights.append(skeleton.get_bone_global_pose(hips).origin.y)
	player.stop()
	var lowest: float = heights.min()
	var landed := lowest + (heights[0] - lowest) * 0.08 # düşüşün %92'si tamam
	for step in heights.size():
		if heights[step] <= landed:
			return animation.length * step / SAMPLES
	return animation.length


## Ajanın bulduğu yolda bir adım yürü. Gidilen yönü döndürür (yürümediyse sıfır); dönüşü çağıran yapar.
static func step_along_path(agent: NavigationAgent3D, body: Node3D, speed: float, delta: float) -> Vector3:
	if agent.is_navigation_finished():
		return Vector3.ZERO
	var next := agent.get_next_path_position()
	var to_next := Vector3(next.x - body.global_position.x, 0, next.z - body.global_position.z)
	var step := speed * delta
	if to_next.length() <= step:
		body.global_position = Vector3(next.x, body.global_position.y, next.z)
	else:
		body.global_position += to_next.normalized() * step
	return to_next
