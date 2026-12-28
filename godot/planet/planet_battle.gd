# Act IV'ün 2. adımı: Büyük Savaş (Hikaye.md: "Kemik ordusu ile canlı tutsak ordusunun büyük savaşı"). Altın ordu şehirden
# avluya dolar, özgür ruhların kemikleri Ruh Kıran'ın önünde kalkar. Kulenin kapısını tutan üç mührün her biri bir Mühür
# Bekçisi'ne ışık zinciriyle bağlı (WAVES, sırayla): bekçinin mührü kırılınca kapıdaki de kırılır; üçüncüde kapı açılır,
# avludaki bütün ölümsüzler çözülür. Kenarlarda dövüşen kalabalık planet_army.gd'de: oyuncu yaklaşınca oradaki ölümsüz gerçek
# düşmana dönüşür (en çok REAL_MOST). Oyuncu ölürse kırdığı mühürler kırık kalır.
# planet_act4.gd "Savas" diye ekler; kapının önündeki konuşma bitince begin().

class_name PlanetBattle
extends Node3D

signal door_opened

const QUEST := "act4-savas"
const TITLE := "Kapıyı tutan mühürleri kır"
## Dalgalar: at: bekçinin yeri (avlunun ortasından x, z), health, guards: çevresindeki ölümsüzler, priest: Kutsayan var mı,
## line: düşünce söylenen
const WAVES := [
	{"at": Vector2(-11, 3), "health": 170.0, "guards": 4, "priest": false, "line": "Biri kırıldı. Kapı titriyor."},
	{"at": Vector2(11, 4), "health": 210.0, "guards": 5, "priest": true, "line": "X: «Onlara acı çektiriyorsun, Beth. Ben hiçbirine çektirmedim.»"},
	{"at": Vector2(0, 11), "health": 250.0, "guards": 5, "priest": true, "line": ""},
]
const KEEPER := {"name": "Mühür Bekçisi", "health": 160.0, "damage": 13.0, "size": 1.34, "chase": "run", "chase_speed": 2.5,
	"attack_speed": 1.0, "cooldown": 0.9, "taunts": true}
const WAVE_WAIT := 4.5 # bir mühürden sonra sıradaki bekçi (sn)
const PRIEST_BEHIND := 5.0
const GOLEM_HEALTH := 1.3 # golem kazanıldıysa bekçilerin canı bu katı
const CROWD := 36 # aynı anda ayakta duran kalabalık (her taraf)
const RESERVE := 56 # baştan kapıdan girecekler; her dalgada REFILL kişi daha
const REFILL := 18
const ALLIES := 4 # oyuncunun yanında dövüşen gerçek iskeletler (kaldırdıklarından ayrı); her dalgada tamamlanır
const ALLY_DISTANCE := 3.4
const REAL_MOST := 7 # aynı anda en çok bu kadar gerçek ölümsüz
const TAKE_RANGE := 6.0 # oyuncu bu kadar yaklaşınca kalabalıktaki gerçek olur (m)
const TAKE_GAP := 0.6 # iki dönüşüm arası (sn)
const MARCH_LINE := "X: «Kimse ölmek istemiyor, Beth. Bak: hepsi benim için geldi.»"
const RISE_LINE := "Uyanmak zorunda değildiniz… Yine de kalktınız."
const KEEPER_LINE := "Kapıdaki mühür ona bağlı. Önce onu."
const FREE_LINE := "Teşekkür ederiz… Kapıyı biz tutarız. Sen çık."
const LAST_LINE := "X: «Hepsini bıraktın demek… Peki. Yukarı gel, Beth. Yalnız.»"
const CHAIN_SHADER := preload("res://planet/planet_chain.gdshader")
const BEAM_SHADER := preload("res://planet/planet_sunbeam.gdshader")
const DOOR_TURN := deg_to_rad(86.0)
const DOOR_TIME := 3.2
const SHOT := [Vector3(3.2, 1.7, -8.0), Vector3(1.6, 1.9, -13.0)] # kapının açılışında kameranın yolu (avlunun ortasından, m)
const SHOT_AT := Vector3(0, 5.2, -27.0)
const SHOT_TIME := 5.4

var world: Node3D
var story: PlanetStory
var tower: PlanetTower
var army: PlanetArmy
var wave := -1
var broken := 0
var running := false
var won := false
var keeper: PlanetEnemy
var chain: MeshInstance3D
var allies: Array[PlanetMinion] = []
var recruits: Array[PlanetEnemy] = [] # kalabalıktan gerçeğe dönenler ve Kutsayanlar
var take_left := 0.0
var mark := Node3D.new() # görevin haritadaki yeri: bekçi
var curtain: MeshInstance3D
var barrier: Array = []
var ally_count := 0


func _ready() -> void:
	mark.name = "Hedef"
	add_child(mark)


## Kalabalığı önceden kur (planet_act4.gd: avluya girince)
func prepare() -> void:
	if army:
		return
	army = PlanetArmy.new()
	army.name = "Ordu"
	army.tower = tower
	army.world = world
	add_child(army)


func begin() -> void:
	prepare()
	var player: PlanetPlayer = world.player
	var party: PlanetActTwo = world.get_node("Perde2")
	party.control(false)
	player.set_walking(false)
	world.get_node("Otlar").visible = false # surların içinde ot yok: çizilmesin
	world.get_node("Cozunurluk").lighten(true)
	player.spawn_direction = tower.spot(Vector2(0, -18.5))
	var out: Vector3 = tower.place.basis.z
	player.facing = PlanetMove.tangent(player.direction, out)
	player.apply_transform()
	if world.camera.third_person:
		var camera: PlanetCamera = world.camera
		var from := PlanetMove.tangent(player.direction, camera.ahead)
		var angle := from.signed_angle_to(player.facing, player.direction)
		create_tween().tween_method(func(t: float) -> void: camera.ahead = from.rotated(player.direction, angle * t), 0.0, 1.0, 1.4).set_trans(Tween.TRANS_SINE)
	else:
		world.camera.face_ahead(out) # ordu ekranın yukarısından gelsin
		world.camera.zoom_target = minf(world.camera.zoom_target, 0.72)
	army.gold_target = CROWD
	army.reserve = RESERVE
	world.hud.say(MARCH_LINE)
	PlanetCamera.shake(0.4)
	await get_tree().create_timer(4.2).timeout
	player.animation_player.play(player.spell_names[0], 0.2)
	army.raise_bones(CROWD)
	for i in ALLIES:
		add_ally(Vector2((i - 1.5) * 2.6, -14.0))
	PlanetCamera.shake(0.7)
	world.hud.say(RISE_LINE)
	await get_tree().create_timer(2.6).timeout
	close_gate()
	army.fighting = true
	player.animation_player.play("hareket/idle", 0.2)
	party.control(true)
	running = true
	QuestLog.active.start(QUEST, TITLE, WAVES.size())
	next_wave()


func next_wave() -> void:
	wave += 1
	var plan: Dictionary = WAVES[wave]
	if wave > 0:
		army.reserve += REFILL
		allies = allies.filter(func(one: Variant) -> bool: return is_instance_valid(one))
		for i in ALLIES - allies.size():
			add_ally(local(world.player.direction) + Vector2.from_angle(TAU * i / ALLIES) * 2.5)
	army.send_guards(plan["at"], plan["guards"])
	if plan["priest"]:
		var back: Vector2 = plan["at"]
		come_down(back + Vector2(0, PRIEST_BEHIND), PlanetActTwo.BLESSER)
	await come_down(plan["at"], world.ENEMY_SCENE, true)
	world.hud.say(KEEPER_LINE if wave == 0 else "")


## Gökten inen ışığın içinde belirir
func come_down(at: Vector2, scene: PackedScene, is_keeper := false) -> void:
	var beam := make_beam(at, 1.7 if is_keeper else 1.1)
	await get_tree().create_timer(0.7).timeout
	var enemy: PlanetEnemy = world.add_enemy(tower.spot(at), scene, func(one: PlanetEnemy) -> void:
		if is_keeper:
			one.champion = true
			one.custom_style = KEEPER.duplicate()
			one.custom_style["health"] = WAVES[wave]["health"] * (GOLEM_HEALTH if world.has_golem else 1.0))
	enemy.face_now(world.player.global_position)
	PlanetCamera.shake(0.5 if is_keeper else 0.2)
	if is_keeper:
		keeper = enemy
		keeper.seal_broken.connect(on_keeper_broken)
		chain = make_chain()
	else:
		recruits.append(enemy)
	var tween := beam.create_tween()
	tween.tween_method(func(value: float) -> void: beam.set_instance_shader_parameter("strength", value), 1.0, 0.0, 0.9)
	tween.tween_callback(beam.queue_free)


func on_keeper_broken(enemy: Node3D) -> void:
	if broken < WAVES.size() - 1: # sıradaki bekçiden önce bir soluk
		world.drop_potion(enemy.direction)
	snap_chain()
	break_seal(WAVES.size() - 1 - broken) # üstten başlayarak
	broken += 1
	QuestLog.active.advance(QUEST)
	if broken == WAVES.size():
		win()
		return
	var line: String = WAVES[wave]["line"]
	await get_tree().create_timer(1.4).timeout
	world.hud.say(line)
	await get_tree().create_timer(WAVE_WAIT).timeout
	next_wave()


## Kapıdaki mühür kırılır
func break_seal(i: int) -> void:
	var seal: Node3D = tower.seals[i]
	seal.visible = false
	var effect: Node3D = world.SEAL_BREAK.instantiate()
	effect.with_soul = false
	PlanetMove.add_effect(world, effect, seal.global_position, tower.place.basis.y)
	effect.scale *= 2.2


func win() -> void:
	won = true
	running = false
	story.set_target(mark, false)
	open_gate()
	var player: PlanetPlayer = world.player
	army.free_all()
	free_souls()
	for enemy in recruits:
		if is_instance_valid(enemy) and enemy.alive:
			enemy.blesser = null
			enemy.stun_time = 1.0
			enemy.hit(player.global_position, 999.0)
	PlanetCamera.shake(1.0)
	await get_tree().create_timer(2.6).timeout
	world.hud.whisper(FREE_LINE, 5.0)
	await show_door()
	await get_tree().create_timer(1.0).timeout
	world.hud.say(LAST_LINE)
	world.get_node("Otlar").visible = true
	world.get_node("Cozunurluk").lighten(false)
	for ally in allies: # onlar da ötekilerle nöbette kalır
		if is_instance_valid(ally):
			world.release_minion(ally)
	allies.clear()
	door_opened.emit()


## Kapının açılışı kendi kamerasından: oyuncu çoğu zaman arkası dönükken kırılıyor
func show_door() -> void:
	var party: PlanetActTwo = world.get_node("Perde2")
	while not world.player.alive:
		await get_tree().process_frame
	party.control(false)
	world.player.set_walking(false)
	var camera := Camera3D.new()
	camera.fov = 58.0
	camera.near = 0.1
	camera.far = 4000.0
	add_child(camera)
	var up: Vector3 = tower.place.basis.y
	var look := func(t: float) -> void:
		camera.global_position = tower.place * (SHOT[0] as Vector3).lerp(SHOT[1], t)
		camera.look_at(tower.place * SHOT_AT, up)
	look.call(0.0)
	camera.current = true
	tower.shown = true
	create_tween().tween_method(look, 0.0, 1.0, SHOT_TIME).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(0.7).timeout
	open_door()
	await get_tree().create_timer(SHOT_TIME - 0.7).timeout
	tower.shown = false
	camera.queue_free()
	world.camera.current = true
	party.control(true)


func open_door() -> void:
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	for s: int in 2:
		tween.tween_property(tower.doors[s], "rotation:y", DOOR_TURN * (s * 2 - 1), DOOR_TIME)
	PlanetCamera.shake(0.6)


func _physics_process(delta: float) -> void:
	if not running:
		return
	var player: PlanetPlayer = world.player
	story.set_target(mark, is_instance_valid(keeper) and keeper.alive)
	if is_instance_valid(keeper):
		mark.global_position = keeper.global_position
	take_left -= delta
	if take_left <= 0.0 and player.alive:
		take_left = TAKE_GAP
		recruits = recruits.filter(func(one: Variant) -> bool: return is_instance_valid(one) and one.alive)
		if recruits.size() < REAL_MOST:
			recruit()


## Kalabalıktan oyuncuya en yakın ölümsüzün yerine gerçek bir düşman
func recruit() -> void:
	var found := army.take_near(local(world.player.direction), TAKE_RANGE)
	if found.is_empty():
		return
	var style: Dictionary = PlanetEnemy.STYLES.pick_random().duplicate()
	style["size"] = 1.0 # kalabalıktakiyle aynı boy: değişim görülmesin
	style["taunts"] = false
	var enemy: PlanetEnemy = world.add_enemy(tower.spot(found[0]), world.ENEMY_SCENE, func(one: PlanetEnemy) -> void: one.custom_style = style)
	enemy.facing = PlanetMove.tangent(enemy.direction, tower.place.basis * Vector3(sin(found[1]), 0, cos(found[1])))
	enemy.apply_transform()
	enemy.angry_until = enemy.now() + 8.0
	recruits.append(enemy)


func local(direction: Vector3) -> Vector2:
	var at: Vector3 = tower.place.affine_inverse() * (direction * tower.place.origin.length())
	return Vector2(at.x, at.z)


## Oyuncunun yanında dövüşen iskelet: kaldırdıklarından sayılmaz
func add_ally(at: Vector2) -> void:
	var ally: PlanetMinion = world.MINION.instantiate()
	ally.planet = world.planet
	ally.objects = world.objects
	ally.decor = world.decor
	ally.leader = world.player
	ally.slot_distance = ALLY_DISTANCE
	ally.slot_angle = TAU * ally_count / ALLIES + 0.6
	ally_count += 1
	ally.place(world.free_spot(tower.spot(at)), tower.on_floor(Vector2(0, 30)))
	world.get_node("Iskeletler").add_child(ally)
	ally.fell.connect(world.release_minion)
	allies.append(ally)


func _process(_delta: float) -> void:
	if chain and is_instance_valid(keeper):
		var from: Vector3 = tower.seals[WAVES.size() - 1 - broken].global_position
		var to := keeper.global_position + keeper.direction * 2.0
		var way := to - from
		var side := way.cross(keeper.direction).normalized()
		chain.global_transform = Transform3D(Basis(side, way, side.cross(way).normalized()), (from + to) / 2.0)


func make_chain() -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.subdivide_depth = 28
	var material := ShaderMaterial.new()
	material.shader = CHAIN_SHADER
	material.set_shader_parameter("width", 0.55)
	material.set_shader_parameter("link", 0.7)
	material.set_shader_parameter("sag", 1.6)
	mesh.material = material
	var strip := MeshInstance3D.new()
	strip.mesh = mesh
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	strip.extra_cull_margin = 4.0
	strip.top_level = true
	add_child(strip)
	return strip


func snap_chain() -> void:
	var old := chain
	chain = null
	if old == null:
		return
	var tween := old.create_tween()
	tween.tween_method(func(value: float) -> void: old.set_instance_shader_parameter("strength", value), 6.0, 0.0, 0.7)
	tween.tween_callback(old.queue_free)


func make_beam(at: Vector2, radius: float) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 46.0
	mesh.radial_segments = 20
	mesh.cap_top = false
	mesh.cap_bottom = false
	var material := ShaderMaterial.new()
	material.shader = BEAM_SHADER
	material.set_shader_parameter("height", mesh.height)
	mesh.material = material
	var beam := MeshInstance3D.new()
	beam.mesh = mesh
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	beam.global_transform = tower.place * Transform3D(Basis.IDENTITY, Vector3(at.x, mesh.height / 2.0 - 0.3, at.y))
	beam.set_instance_shader_parameter("strength", 0.0)
	beam.create_tween().tween_method(func(value: float) -> void: beam.set_instance_shader_parameter("strength", value), 0.0, 1.0, 0.35)
	return beam


## Dış kapı altın bir perdeyle kapanır: savaş bitene kadar avludan çıkılmaz (kalabalık içinden geçer)
func close_gate() -> void:
	var at := Vector2(tower.details["gate"][0], tower.details["gate"][1])
	var gradient := PlanetBoss.gradient_texture([0.0, 0.7, 1.0], [Color(0.1, 0.07, 0.02), Color(0.5, 0.36, 0.13), Color(1.0, 0.76, 0.32)], 64)
	gradient.fill_from = Vector2(0, 0)
	gradient.fill_to = Vector2(0, 1)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_texture = gradient
	material.albedo_color = Color(1, 1, 1, 0.0)
	curtain = MeshInstance3D.new()
	curtain.mesh = QuadMesh.new()
	(curtain.mesh as QuadMesh).size = Vector2(7.0, 9.0)
	curtain.material_override = material
	curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(curtain)
	curtain.global_transform = tower.place * Transform3D(Basis.IDENTITY, Vector3(at.x, 4.2, at.y))
	curtain.create_tween().tween_property(material, "albedo_color:a", 0.75, 1.0)
	barrier = [tower.on_floor(at), tower.place.basis.x, tower.place.basis.z, tower.place.basis.y, 3.6, 0.6, PlanetTower.BLOCK]
	world.objects.add_block(barrier)


func open_gate() -> void:
	world.objects.blocks[-1].erase(barrier)
	world.objects.update_nearby()
	if curtain:
		var tween := curtain.create_tween()
		tween.tween_property(curtain.material_override, "albedo_color:a", 0.0, 1.0)
		tween.tween_callback(curtain.queue_free)


## Bütün avludan mavi ruhlar yükselir
func free_souls() -> void:
	var souls := GPUParticles3D.new()
	var material := ParticleProcessMaterial.new()
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	material.emission_box_extents = Vector3(29, 0.3, 26)
	material.direction = Vector3.UP
	material.spread = 12.0
	material.initial_velocity_min = 1.5
	material.initial_velocity_max = 4.0
	material.gravity = Vector3(0, 1.1, 0)
	material.scale_min = 0.5
	material.scale_max = 1.4
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.12, 0.7, 1.0])
	fade.colors = PackedColorArray([Color(0.4, 0.7, 1, 0), Color(0.55, 0.82, 1, 1), Color(0.45, 0.72, 1, 0.8), Color(0.4, 0.7, 1, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	material.color_ramp = ramp
	var dot := QuadMesh.new()
	dot.size = Vector2(0.16, 0.16)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true
	look.albedo_texture = PlanetBoss.ring_texture(0.02, Color.WHITE, Color(1, 1, 1, 0), Color(1, 1, 1, 0))
	dot.material = look
	souls.draw_pass_1 = dot
	souls.process_material = material
	souls.local_coords = true
	souls.amount = 900
	souls.lifetime = 6.0
	souls.explosiveness = 0.55
	souls.one_shot = true
	souls.visibility_aabb = AABB(Vector3(-32, -2, -32), Vector3(64, 60, 64))
	add_child(souls)
	souls.global_transform = tower.place * Transform3D(Basis.IDENTITY, Vector3(0, 0, 3))
	souls.emitting = true
	souls.finished.connect(souls.queue_free)
