# Büyük savaşın kalabalığı (Act IV, planet_battle.gd): avlunun kenarlarında birbiriyle dövüşen onlarca ölümsüz ve iskelet.
# Gerçek karakter değiller: yapay zekâları, çarpışmaları ve iskelet hesapları yok; hareketleri dokudan okunur ve her taraf tek
# seferde çizilir (MultiMesh, planet_army.gdshader). Oyuncu bir ölümsüze yaklaşınca planet_battle.gd onu take_near ile alır ve
# yerine gerçek bir düşman koyar. Yerler avlunun ortasından (x, z) m (PlanetTower): +z dış kapı.

class_name PlanetArmy
extends Node3D

const DIR := "res://planet/army/"
const MOST := 50 # bir tarafın en çok figürü
const CLIPS := {true: ["bekle", "kos", "vur", "ol"], false: ["bekle", "kos", "vur", "vur2"]} # gölgelendiricideki sıra
const TICK := 60.0 # gölgelendiriciye giden saatin birimi (planet_army.gdshader)
const WRAP := 2048.0
const RENEW := 25.0 # uzun süren hareket bu kadar sonra (sn) aynı yerden yeniden başlatılır: saat 34 sn'de başa dönüyor
const RUN := {true: 3.1, false: 3.5} # m/sn; koşu kaydı da bu hıza göre oynar (tools/build_army.gd), değişince yeniden kaydet
const TURN := 9.0
const PAIR_GAP := 1.35 # dövüşen ikisinin arası (m)
const REST := [0.25, 1.1] # iki vuruş arası (sn)
const LIFE := [9.0, 24.0] # bir çiftin dövüşü bu kadar sürer (sn), sonra biri düşer
const GOLD_FALLS := 0.7 # düşenin ölümsüz olma olasılığı
const DEATH_RATE := 1.5 # düşme hareketi bu kadar hızlı
const LIE := 2.5 # düştükten sonra yerde kalma (sn)
const SINK := 0.9 # toprağa batma / topraktan çıkma (sn)
const DEPTH := 1.9
const AWAKE := 3.0 # batan iskelet bu kadar sonra yeniden kalkar (sn)
const ARRIVAL_GAP := 0.13 # kapıdan art arda girenlerin arası (sn)
const GATE_IN := 32.0 # kapıdan geçince (z, m) kendi yerine döner
const PERSONAL := 1.3 # oyuncu ve golem bu kadar yaklaşınca yana çekilirler (m)
# Çiftlerin yerleri: ortası gerçek dövüşe ayrılmış, kapıdan gelen yol açık
const STEP := 4.5
const FIELD := 29.0 # sekizgenin yarıçapı
const ARENA := 11.5 # ortadaki boşluk (m), (0, 1) çevresinde
const BACK := -10.0 # kulenin önünde kalabalık yok

class Figure:
	var gold := false
	var at := Vector2.ZERO
	var turn := 0.0
	var goal := Vector2.ZERO
	var spot := -1 # SPOTS'taki yeri (ölümsüz)
	var foe: Figure
	var state := "yok"
	var clip := 0
	var start := 0.0
	var frozen := -1.0
	var glow := 0.0
	var low := 0.0 # yerin altında (m)
	var time := 0.0 # durumunda geçen süre
	var wait := 0.0
	var life := 0.0
	var swinging := false
	var dirty := true

var tower: PlanetTower
var world: Node3D
var spots := PackedVector2Array()
var golds: Array[Figure] = []
var bones: Array[Figure] = []
var drawn := {} # taraf → MultiMesh
var clips := {} # taraf → [Vector4]
var materials: Array[ShaderMaterial] = []
var clock := 0.0
var gold_target := 0 # ayakta tutulmaya çalışılan ölümsüz sayısı: eksildikçe kapıdan yenisi koşar
var reserve := 0 # kapıdan daha kaç kişi girebilir
var arrival := 0.0
var fighting := false # iskeletler saldırsın mı


func _ready() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var row := 0
	var z := BACK
	while z < FIELD:
		var x := -FIELD + (STEP / 2.0 if row % 2 else 0.0)
		while x < FIELD:
			var at := Vector2(x, z) + Vector2(random.randf_range(-0.9, 0.9), random.randf_range(-0.9, 0.9))
			var reach := maxf(maxf(absf(at.x), absf(at.y)), (absf(at.x) + absf(at.y)) / sqrt(2.0))
			if reach < FIELD and at.distance_to(Vector2(0, 1)) > ARENA and not (absf(at.x) < 4.0 and at.y > 0.0):
				spots.append(at)
			x += STEP
		z += STEP * 0.87
		row += 1
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "ordu.json"))
	setup(true, "olumsuz", table["olumsuz"])
	setup(false, "iskelet", table["iskelet"])


func setup(gold: bool, key: String, table: Dictionary) -> void:
	var rows: Array[Vector4] = []
	for clip: String in CLIPS[gold]:
		var line: Array = table[clip]
		rows.append(Vector4(line[0], line[1], line[2] / (DEATH_RATE if clip == "ol" else 1.0), 1.0 if line[3] else 0.0))
	clips[gold] = rows
	var mesh: ArrayMesh = load(DIR + "ordu_%s.res" % key)
	for i in mesh.get_surface_count():
		var from := mesh.surface_get_material(i) as StandardMaterial3D
		if from == null:
			continue
		var material := ShaderMaterial.new()
		material.shader = preload("res://planet/planet_army.gdshader")
		material.set_shader_parameter("places", load(DIR + "ordu_%s_yer.res" % key))
		material.set_shader_parameter("ways", load(DIR + "ordu_%s_yon.res" % key))
		material.set_shader_parameter("clips", rows)
		material.set_shader_parameter("albedo_map", from.albedo_texture)
		material.set_shader_parameter("rough_map", from.roughness_texture)
		material.set_shader_parameter("tint", Vector3(from.albedo_color.r, from.albedo_color.g, from.albedo_color.b))
		material.set_shader_parameter("metallic", from.metallic)
		material.set_shader_parameter("roughness", from.roughness)
		if gold:
			material.set_shader_parameter("glow", PlanetEnemy.GOLD_GLOW)
			material.set_shader_parameter("flash", PlanetEnemy.BLESSED_GOLD)
		mesh.surface_set_material(i, material)
		materials.append(material)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = mesh
	many.instance_count = MOST
	drawn[gold] = many
	var node := MultiMeshInstance3D.new()
	node.name = "Olumsuzler" if gold else "Iskeletler"
	node.multimesh = many
	node.custom_aabb = AABB(Vector3(-60, -8, -60), Vector3(120, 20, 120))
	add_child(node)
	node.global_transform = tower.place
	var list := golds if gold else bones
	for i in MOST:
		var one := Figure.new()
		one.gold = gold
		list.append(one)


## count iskelet kalksın: kulenin önünde, dış kapıya dönük sıralar
func raise_bones(count: int) -> void:
	var line := 10
	for i in mini(count, MOST):
		var one := bones[i]
		var row := i / line
		one.at = Vector2((i % line - (line - 1) / 2.0) * 2.3 + (row % 2) * 1.1, -11.0 + row * 2.2) + Vector2(randf_range(-0.4, 0.4), randf_range(-0.4, 0.4))
		one.turn = randf_range(-0.2, 0.2)
		one.goal = one.at
		one.wait = randf_range(0.0, 0.9)
		enter(one, "uyku")


func standing(gold: bool) -> int:
	var count := 0
	for one in (golds if gold else bones):
		if one.state not in ["yok", "ol", "bat", "uyku"]:
			count += 1
	return count


## at'e reach'ten yakın ayakta bir ölümsüzü kalabalıktan çıkar: [yer, dönüş]; yoksa boş
func take_near(at: Vector2, reach: float) -> Array:
	var best: Figure = null
	for one in golds:
		if one.state in ["kos", "dovus", "bekle"] and one.at.y < GATE_IN and one.at.distance_to(at) < reach:
			reach = one.at.distance_to(at)
			best = one
	if best == null:
		return []
	part(best)
	enter(best, "yok")
	return [best.at, best.turn]


## Bekçinin çevresine count ölümsüz: kapıdan koşup orada durur, oyuncu yaklaşınca gerçek düşman olurlar
func send_guards(around: Vector2, count: int) -> void:
	for i in count:
		var one := free_figure()
		if one == null:
			return
		come_in(one, around + Vector2.from_angle(TAU * (i + 0.3) / count) * 3.4)


## Epilog: nöbettekiler yolun iki yanına dizilir. places: [yer, baktığı yön]
func line_up(places: Array) -> void:
	fighting = false
	gold_target = 0
	reserve = 0
	for one in golds:
		enter(one, "yok")
	for i in bones.size():
		var one := bones[i]
		one.foe = null
		one.low = 0.0
		one.glow = 0.0
		if i >= places.size():
			enter(one, "yok")
			continue
		one.at = places[i][0]
		one.turn = atan2(places[i][1].x, places[i][1].y)
		enter(one, "nobet")


## at'e reach'ten yakın nöbetçiler ruhunu bırakıp toprağa döner: yerleri
func dismiss(at: Vector2, reach: float) -> PackedVector2Array:
	var gone := PackedVector2Array()
	for one in bones:
		if one.state == "nobet" and one.at.distance_to(at) < reach:
			enter(one, "git")
			gone.append(one.at)
	return gone


## Bütün mühürler çözüldü: ölümsüzler yere düşer
func free_all() -> void:
	gold_target = 0
	reserve = 0
	for one in golds:
		if one.state in ["kos", "dovus", "bekle"]:
			part(one)
			one.wait = randf_range(0.0, 1.6)
			enter(one, "cozul")
	fighting = false
	for one in bones:
		if one.state != "yok":
			one.foe = null


func free_figure() -> Figure:
	for one in golds:
		if one.state == "yok":
			return one
	return null


func come_in(one: Figure, goal: Vector2) -> void:
	one.at = Vector2(randf_range(-2.4, 2.4), 39.0 + randf_range(0.0, 3.0))
	one.goal = goal
	one.turn = PI
	enter(one, "kos")


func enter(one: Figure, state: String) -> void:
	one.state = state
	one.time = 0.0
	one.swinging = false
	one.dirty = true
	match state:
		"kos": play(one, 1)
		"bekle", "dovus", "uyku", "nobet": play(one, 0)
		"ol": play(one, 3)
	if state == "dovus":
		one.wait = randf_range(0.0, 0.6)


func play(one: Figure, clip: int) -> void:
	if one.clip == clip and clips[one.gold][clip].w > 0.5:
		return
	one.frozen = row_now(one)
	one.clip = clip
	one.start = clock
	if clips[one.gold][clip].w > 0.5:
		one.frozen = -1.0 if one.state == "uyku" else one.frozen
	one.dirty = true


func row_now(one: Figure) -> float:
	var clip: Vector4 = clips[one.gold][one.clip]
	var at := (clock - one.start) / clip.z
	return clip.x + floorf(fposmod(at, 1.0) * clip.y if clip.w > 0.5 else minf(at, 1.0) * (clip.y - 1.0))


## Çifti ayır: öteki boşa çıkar
func part(one: Figure) -> void:
	if one.foe:
		one.foe.foe = null
		if one.foe.state == "dovus":
			enter(one.foe, "bekle")
		one.foe = null
	one.spot = -1


func _process(delta: float) -> void:
	clock += delta
	for material in materials:
		material.set_shader_parameter("clock", fposmod(clock * TICK, WRAP))
	send_in(delta)
	var walkers := [world.player]
	if is_instance_valid(world.golem):
		walkers.append(world.golem)
	var here: Array[Vector2] = []
	for walker: Node3D in walkers:
		var local: Vector3 = tower.place.affine_inverse() * walker.global_position
		here.append(Vector2(local.x, local.z))
	for one in golds:
		if one.state != "yok":
			update_gold(one, delta)
			make_room(one, here)
	for one in bones:
		if one.state != "yok":
			update_bone(one, delta)
			make_room(one, here)
	draw(golds, drawn[true])
	draw(bones, drawn[false])


func send_in(delta: float) -> void:
	arrival -= delta
	if arrival > 0.0 or reserve <= 0 or standing(true) >= gold_target:
		return
	arrival = ARRIVAL_GAP
	var one := free_figure()
	var spot := free_spot()
	if one == null or spot < 0:
		return
	reserve -= 1
	one.spot = spot
	come_in(one, spots[spot])


func free_spot() -> int:
	var taken := {}
	for one in golds:
		if one.state != "yok" and one.spot >= 0:
			taken[one.spot] = true
	var open: Array[int] = []
	for i in spots.size():
		if not taken.has(i):
			open.append(i)
	return open.pick_random() if not open.is_empty() else -1


func update_gold(one: Figure, delta: float) -> void:
	one.time += delta
	one.glow = maxf(0.0, one.glow - delta * 2.0)
	match one.state:
		"kos":
			# Önce kapıdan geç, sonra kendi yerine
			var to := Vector2(clampf(one.at.x, -2.4, 2.4), GATE_IN - 0.5) if one.at.y > GATE_IN else one.goal
			if run(one, to, delta) and to == one.goal:
				enter(one, "bekle")
		"dovus":
			duel(one, delta)
			one.life -= delta
			if one.life <= 0.0 and one.foe:
				var loser := one if randf() < GOLD_FALLS else one.foe
				part(one)
				if loser == one:
					one.glow = 1.6
					enter(one, "ol")
				else:
					enter(loser, "bat")
					enter(one, "bekle")
		"cozul":
			if one.time > one.wait:
				one.glow = 1.6
				enter(one, "ol")
		"ol":
			var down: float = clips[true][3].z + LIE
			one.low = DEPTH * 0.35 * clampf((one.time - down) / SINK, 0.0, 1.0)
			one.dirty = true
			if one.time > down + SINK:
				one.low = 0.0
				one.spot = -1
				enter(one, "yok")


func update_bone(one: Figure, delta: float) -> void:
	one.time += delta
	match one.state:
		"uyku":
			one.low = DEPTH
			if one.time > one.wait:
				enter(one, "kalk")
		"kalk":
			var t := smoothstep(0.0, 1.0, one.time / SINK)
			one.low = DEPTH * (1.0 - t)
			one.glow = 1.8 * (1.0 - t)
			one.dirty = true
			if one.time > SINK:
				one.low = 0.0
				one.glow = 0.0
				enter(one, "bekle")
		"bat":
			var t := smoothstep(0.0, 1.0, one.time / SINK)
			one.low = DEPTH * t
			one.glow = 1.8 * t
			one.dirty = true
			if one.time > SINK:
				one.wait = AWAKE
				enter(one, "uyku")
		"git": # epilog: bir daha kalkmaz
			var t := smoothstep(0.0, 1.0, one.time / (SINK * 1.6))
			one.low = DEPTH * t
			one.glow = 1.8 * minf(one.time * 3.0, 1.0)
			one.dirty = true
			if one.time > SINK * 1.6:
				enter(one, "yok")
		"bekle":
			if fighting:
				seek(one)
			else: # savaş bitti: kapıya dön
				face(one, Vector2(0, tower.details["front"]) - one.at, delta * 0.4)
		"kos":
			if one.foe == null:
				enter(one, "bekle")
				return
			# Ölümsüzün yoluna değil, varacağı yerin önüne koş
			var side := (one.at - one.foe.goal).normalized()
			if run(one, one.foe.goal + side * PAIR_GAP, delta):
				if one.foe.state == "bekle":
					var life := randf_range(LIFE[0], LIFE[1])
					one.foe.life = life
					enter(one, "dovus")
					enter(one.foe, "dovus")
				else:
					play(one, 0)
			elif one.clip != 1:
				play(one, 1)
		"dovus":
			duel(one, delta)


## Boştaki iskelet: en yakın, rakibi olmayan ölümsüz
func seek(one: Figure) -> void:
	var best: Figure = null
	var nearest := INF
	for other in golds:
		if other.foe == null and other.state in ["bekle", "kos"] and other.goal.distance_to(one.at) < nearest:
			nearest = other.goal.distance_to(one.at)
			best = other
	if best:
		one.foe = best
		best.foe = one
		enter(one, "kos")


## Sırayla vururlar: biri vururken öteki bekler
func duel(one: Figure, delta: float) -> void:
	if one.foe == null:
		enter(one, "bekle")
		return
	face(one, one.foe.at - one.at, delta)
	if one.swinging:
		if clock - one.start > clips[one.gold][one.clip].z:
			one.swinging = false
			one.wait = randf_range(REST[0], REST[1])
			play(one, 0)
		return
	one.wait -= delta
	if one.wait <= 0.0 and not one.foe.swinging:
		one.swinging = true
		play(one, 2 if one.gold or randf() < 0.5 else 3)


## to'ya koş; varınca true
func run(one: Figure, to: Vector2, delta: float) -> bool:
	var way := to - one.at
	var step: float = RUN[one.gold] * delta
	if way.length() <= step * 1.5:
		return true
	face(one, way, delta)
	one.at += way.normalized() * step
	one.dirty = true
	return false


func face(one: Figure, way: Vector2, delta: float) -> void:
	if way.length_squared() < 0.0001:
		return
	var want := atan2(way.x, way.y)
	if absf(angle_difference(one.turn, want)) > 0.01:
		one.turn = lerp_angle(one.turn, want, 1.0 - exp(-TURN * delta))
		one.dirty = true


func make_room(one: Figure, walkers: Array[Vector2]) -> void:
	for at in walkers:
		var away := one.at - at
		if away.length() < PERSONAL and one.state != "ol":
			one.at = at + (away.normalized() if away.length() > 0.01 else Vector2.RIGHT) * PERSONAL
			one.dirty = true


func draw(list: Array[Figure], many: MultiMesh) -> void:
	for i in list.size():
		var one := list[i]
		var since := clock - one.start
		if one.frozen >= 0.0 and since > 0.25: # geçiş bitti
			one.frozen = -1.0
			one.dirty = true
		if since > RENEW and clips[one.gold][one.clip].w > 0.5:
			var length: float = clips[one.gold][one.clip].z
			one.start += floorf(since / length) * length
			one.dirty = true
		if not one.dirty and one.glow <= 0.0:
			continue
		one.dirty = false
		if one.state in ["yok", "uyku"]:
			many.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -20, 0)))
			continue
		var floor_y := PlanetTower.ground_y(one.at.length())
		many.set_instance_transform(i, Transform3D(Basis(Vector3.UP, one.turn), Vector3(one.at.x, floor_y - one.low, one.at.y)))
		many.set_instance_custom_data(i, Color(one.clip, fposmod(floorf(one.start * TICK), WRAP), one.frozen, one.glow))
