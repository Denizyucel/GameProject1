# Kırılan Mühür ve veda (Act IV'ün 5. adımı). Işık Tiranı'nın mührü çatlayınca (planet_summit.gd cracked) X diz çöktüğü yerden
# kalkar: artık mühür onu bırakmıyor (planet_broken.gd). Canı bitince mührü açıkta bekler; Ruh Kıran son darbeyi kendisi vurur
# (tıklayarak). Sonra veda, kendi kamerasıyla (iki oyun kamerasında aynı): kılıç mühre girer, altın yüzünden dökülür, kardeşinin
# kucağında konuşurlar, ruhu yükselir, bulutların altından bütün ruhlar göğe çıkar. Bitince farewell sinyali: epilog
# (planet_epilogue.gd). Son konuşma Hikaye.md'den; ötekileri Claude yazdı. Michael adı oyunda yalnızca burada, bir kez söylenir.
# planet_act4.gd "Veda" diye ekler.

class_name PlanetBrokenSeal
extends Node3D

signal farewell

const BOSS := preload("res://planet/planet_broken.tscn")
const QUEST := "act4-muhur"
const TITLE := "Kardeşini mühürden kurtar"
const LAST_TITLE := "Kılıcını ana mühre sapla"
const X := "X"
const HERO := PlanetStory.HERO
const RISE_LINES := [[2.5, "X: «Hayır… Bırakmıyor beni. Beth, bırakmıyor!»"], [2.6, "Artık o değil. Göğsündeki mühür dövüşüyor."]]
const MEMORY_LINES := ["X: «Sesler… Hepsini duyuyorum. Hepsi aynı anda uyanıyor…»",
	"X: «Onlara sormadım. Bir kez bile sormadım, istiyor musunuz diye…»"]
const SPENT_LINE := "X: «Mühür açıkta. Yap, Beth… Ben yapamıyorum.»"
const WAIT_LINE := "Yüzlerce mühür kırdım. Elim ilk kez titriyor."
const WAIT_TIME := 9.0
# Veda, çekim çekim
const FIRST := [
	[X, "Beth…? Burası neden bu kadar soğuk?"],
	[HERO, "Soğuk değil. Yeniden hissediyorsun."],
]
const SECOND := [
	[X, "Bir gün… Annem için yalnızca bir gün istemiştim. Sonra duramadım."],
	[X, "Ben… sadece kimsenin ölmesini istememiştim."],
	[HERO, "Biliyorum."],
]
const THIRD := [[HERO, "Şimdi dinlenme sırası sende, Michael."]]
const LAST := [
	["Michael", "Elimi… bırakma."],
	[HERO, "Bırakmıyorum."],
]
const SOUL_WORDS := "Teşekkür ederim… Beth."
const END_LINES := [[5.5, "Bütün mühürler aynı anda kırıldı. Hepsi yükseliyor."]]
const STAGE := Vector2(0, -2.0) # vedanın döşemedeki yeri; arkasında güneş halkası
const HILT := Vector2(0.92, 0.16) # son darbede kabzanın yeri: göğüsteki mühürden (geri, yukarı) m
const ARM := 0.52 # kolun boyu (m)
const FADE := 0.6
## Ruh Kıran: topuklarının üstünde oturur, kolları kardeşinin altında ve göğsünde
const HOLD := [["Spine1", Vector3.RIGHT, 0.12], ["Neck", Vector3.RIGHT, 0.2], ["Head", Vector3.RIGHT, 0.25],
	["LeftArm", Vector3.RIGHT, -0.75], ["LeftForeArm", Vector3.RIGHT, -0.5], ["RightArm", Vector3.RIGHT, -0.7], ["RightForeArm", Vector3.RIGHT, -0.6]]
## X: sırtüstü, başı ve omuzları kardeşinin dizlerinde
const LIE := [["Spine", Vector3.RIGHT, 0.22], ["Spine1", Vector3.RIGHT, 0.16], ["Spine2", Vector3.RIGHT, 0.08],
	["LeftUpLeg", Vector3.RIGHT, -0.25], ["LeftLeg", Vector3.RIGHT, 0.5]]

var world: Node3D # planet_world.gd
var story: PlanetStory
var summit: PlanetSummit
var boss: PlanetBroken
var target := Node3D.new()
var camera := Camera3D.new()
var moving: Tween
var her_kneel := PlanetKneel.new()
var her_pose := PlanetPose.new()
var his_pose := PlanetPose.new()
var souls: GPUParticles3D
var key_light := OmniLight3D.new() # yüzleri okunsun
var shown := {} # gizlenen arayüz: ad → görünür müydü
var running := false
var over := false


func _ready() -> void:
	target.name = "Hedef"
	add_child(target)
	camera.near = 0.05
	camera.far = 4000.0
	add_child(camera)
	key_light.visible = false
	add_child(key_light)


func begin() -> void:
	var old := summit.boss
	boss = world.add_enemy(old.direction, BOSS, func(one: PlanetBroken) -> void: one.roof = summit.roof)
	boss.remove_from_group("dusman")
	boss.player = world.player
	boss.direction = old.direction
	boss.facing = old.facing
	boss.apply_transform()
	boss.blade.visible = false
	boss.kneel.amount = 1.0
	boss.kneel.current = old.kneel.current
	boss.home_direction = summit.roof.way(PlanetSummit.HOME)
	boss.remembered.connect(on_remembered)
	boss.spent.connect(on_spent)
	boss.struck.connect(on_struck)
	old.queue_free()
	world.player.respawned.connect(on_respawned)
	for line: Array in RISE_LINES:
		await get_tree().create_timer(line[0]).timeout
		world.hud.say(line[1])
		if line == RISE_LINES[0]:
			boss.kneel.amount = 0.0
			boss.face_now(world.player.global_position)
			PlanetCamera.shake(0.6)
			world.drop_potion(world.player.direction) # ilk evreden yorgun çıktı
	await get_tree().create_timer(1.0).timeout
	running = true
	QuestLog.active.start(QUEST, TITLE)
	boss.add_to_group("dusman")
	boss.begin()


func on_remembered(stage: int) -> void:
	PlanetCamera.shake(0.6)
	world.hud.say(MEMORY_LINES[stage - 1])
	if stage == 2:
		world.drop_potion(boss.direction)


func on_respawned() -> void:
	if running and not over:
		QuestLog.active.retitle(QUEST, TITLE)
		story.set_target(target, false)


func on_spent() -> void:
	PlanetCamera.shake(0.8)
	var player: PlanetPlayer = world.player
	player.attack_target = null # son darbe zincirlenen vuruşla değil, bilerek vurulsun
	player.holding = false
	QuestLog.active.retitle(QUEST, LAST_TITLE)
	target.global_position = boss.global_position
	story.set_target(target, true)
	world.hud.say(SPENT_LINE)
	await get_tree().create_timer(WAIT_TIME).timeout
	if not over and boss.cast == "son":
		world.hud.say(WAIT_LINE)


# ---- Veda ----

func on_struck() -> void:
	over = true
	story.set_target(target, false)
	QuestLog.active.finish(QUEST)
	var player: PlanetPlayer = world.player
	var party: PlanetActTwo = world.get_node("Perde2")
	party.control(false)
	show_interface(false)
	Engine.time_scale = 1.0
	for node in world.get_children(): # dövüşten kalan iksir vedanın görüntüsünde durmasın
		if node.scene_file_path == world.POTION.resource_path:
			node.queue_free()
	await strike()
	await world.hud.fade(1.0, FADE)
	lay_down()
	await warm_up()
	world.hud.fade(0.0, FADE * 2.0)
	await in_her_arms()
	await let_go()
	await world.hud.fade(1.0, 1.4)
	stand_up()
	farewell.emit() # ekran karanlık: epilog (planet_epilogue.gd) buradan sürer


## Kılıç göğsündeki mühre girer; altın yüzünden dökülür
func strike() -> void:
	var player: PlanetPlayer = world.player
	var up := boss.direction
	var way := PlanetMove.tangent(up, player.global_position - boss.global_position)
	boss.facing = way
	boss.apply_transform()
	boss.kneel.bow = 0.15 # başını kaldırır, ona bakar
	var chest := boss.global_position + up * 0.98 + way * 0.24
	var hilt := chest + way * HILT.x + up * HILT.y
	player.place((hilt + way * ARM).normalized())
	player.facing = -way
	player.apply_transform()
	player.attack = {}
	player.animation_player.play("hareket/idle", 0.05)
	player.animation_player.speed_scale = 0.6
	prepare_hers()
	her_pose.turns = [["Spine", Vector3.RIGHT, 0.16], ["Spine1", Vector3.RIGHT, 0.14], ["Neck", Vector3.RIGHT, 0.12]]
	her_pose.aims = [["RightArm", "RightForeArm", hilt], ["RightForeArm", "RightHand", hilt], ["LeftArm", "LeftForeArm", hilt], ["LeftForeArm", "LeftHand", hilt]]
	her_pose.amount = 1.0
	her_pose.current = 1.0
	var thrust := add_sword(hilt, chest, up)
	var frame := Transform3D(Basis(way.cross(up), up, -way), boss.global_position) # x: yandan, z: Ruh Kıran'dan X'e
	camera.current = true
	shot(frame, Vector3(2.9, 1.5, -0.2), Vector3(0, 1.0, -0.75), 40.0, Vector3(2.4, 1.35, -0.4), 5.0)
	PlanetCamera.shake(1.0)
	flakes(Transform3D(frame.basis, chest), 90, 1.6)
	var flare := create_tween()
	flare.tween_property(boss.seal_light, "light_energy", 5.0, 0.12)
	flare.parallel().tween_property(boss.seal_glow, "scale", boss.seal_glow.scale * 3.0, 0.12)
	flare.tween_property(boss.seal_light, "light_energy", 1.2, 2.2)
	flare.parallel().tween_property(boss.seal_glow, "scale", boss.seal_glow.scale * 0.8, 2.2)
	create_tween().tween_property(boss.get_node("AltinIsik"), "light_energy", 0.0, 2.0)
	await get_tree().create_timer(2.4).timeout
	# Yüzü: yaldız dökülür
	boss.fade_face("gilt", 0.0, 2.8)
	boss.fade_face("eyes", 0.0, 1.6)
	boss.fade_face("cracks", 0.0, 2.8)
	dull_gold(3.0)
	var face := Transform3D(frame.basis, boss.head.global_position + up * 0.1)
	flakes(face, 60, 0.35)
	shot(face, Vector3(0.5, 0.04, -0.95), Vector3(0, 0.01, 0), 34.0, Vector3(0.32, 0.03, -0.86), 4.0)
	await get_tree().create_timer(3.8).timeout
	thrust.queue_free()


## Mühre giren kılıç: elindekinin aynısı, ama yeri sahneye göre
func add_sword(hilt: Vector3, tip: Vector3, up: Vector3) -> Node3D:
	(world.player as PlanetPlayer).sheath.snap(true) # kınındaki görünmesin
	(world.player as PlanetPlayer).sword.visible = false
	var holder := Node3D.new()
	add_child(holder)
	holder.add_child(Weapon.prepare_sword((load(PlanetPlayer.SWORD_FILE) as PackedScene).instantiate(), 1.1, 0.89))
	var blade := (tip - hilt).normalized() # tutucunun +y'si kılıcın ucuna
	var side := blade.cross(up).normalized()
	holder.global_transform = Transform3D(Basis(side, blade, side.cross(blade)), hilt)
	return holder


func prepare_hers() -> void:
	if her_kneel.get_parent():
		return
	var skeleton: Skeleton3D = world.player.find_children("*", "Skeleton3D", true, false)[0]
	skeleton.add_child(her_kneel)
	skeleton.add_child(her_pose)
	if is_instance_valid(boss): # epilogdan başlanınca X yok
		boss.skeleton.add_child(his_pose)


## Zırhın altını kararır, ışıması söner
func dull_gold(time: float) -> void:
	var tween := create_tween().set_parallel()
	tween.tween_property(boss.armour, "albedo_color", Color(0.72, 0.72, 0.74), time)
	tween.tween_property(boss.armour, "emission_energy_multiplier", 0.0, time)
	tween.tween_property(boss.seal_material, "albedo_color", Color.BLACK, time)
	tween.tween_property(boss.seal_light, "light_energy", 0.0, time)
	tween.tween_method(func(value: float) -> void:
		summit.power = value
		world.light.tower = 0.35 + 0.65 * value, summit.power, 0.0, time)
	tween.tween_property(world.light, "night", 0.35, time + 1.0)


## Dökülen altın pullar; -z'ye saçılır
func flakes(face: Transform3D, count: int, speed: float) -> void:
	var gold := GPUParticles3D.new()
	gold.amount = count
	gold.lifetime = 1.6
	gold.local_coords = true
	gold.one_shot = true
	gold.explosiveness = 0.15 if speed < 1.0 else 0.95
	var fall := ParticleProcessMaterial.new()
	fall.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	fall.emission_sphere_radius = 0.13
	fall.direction = Vector3(0.2, 0.3, -1.0)
	fall.spread = 50.0
	fall.initial_velocity_min = 0.05
	fall.initial_velocity_max = speed
	fall.gravity = Vector3(0, -0.7, 0)
	fall.scale_min = 0.4
	fall.scale_max = 1.3
	gold.process_material = fall
	var flake := QuadMesh.new()
	flake.size = Vector2(0.012, 0.009) if speed < 1.0 else Vector2(0.03, 0.02)
	var shine := StandardMaterial3D.new()
	shine.albedo_color = Color(1.0, 0.74, 0.3)
	shine.emission_enabled = true
	shine.emission = Color(1.0, 0.62, 0.2)
	shine.emission_energy_multiplier = 0.7
	shine.cull_mode = BaseMaterial3D.CULL_DISABLED
	shine.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	flake.material = shine
	gold.draw_pass_1 = flake
	add_child(gold)
	gold.global_transform = face
	gold.restart()
	gold.finished.connect(gold.queue_free)


## Karanlıkta: ikisi döşemenin ortasına, X kardeşinin kucağına
func lay_down() -> void:
	var player: PlanetPlayer = world.player
	var roof := summit.roof
	var place := stage_frame()
	player.place(roof.way(STAGE))
	player.facing = place.basis.z
	player.apply_transform()
	player.animation_player.play("hareket/idle", 0.0)
	player.animation_player.speed_scale = 0.8
	player.sheath.snap(true)
	player.sword.visible = false
	prepare_hers()
	her_pose.aims = []
	her_kneel.lean = 1.25
	her_kneel.bow = 0.4
	her_kneel.amount = 1.0
	her_kneel.current = 1.0
	her_pose.turns = HOLD
	her_pose.amount = 1.0
	her_pose.current = 1.0
	boss.kneel.amount = 0.0
	boss.kneel.current = 0.0
	his_pose.turns = LIE
	his_pose.amount = 1.0
	his_pose.current = 1.0
	boss.play(boss.idle_animation)
	boss.animation_player.speed_scale = 0.5
	boss.set_face({"gilt": 0.0, "eyes": 0.0, "cracks": 0.0, "tears": 1.0})
	# Ayakları +x'e uzanır, başı Ruh Kıran'ın dizlerinin üstünde
	boss.global_transform = place * Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT).orthonormalized(), Vector3.ZERO)
	boss.global_basis = place.basis * Basis(Vector3.UP, PI / 2.0) * Basis(Vector3.RIGHT, -PI / 2.0)
	boss.global_position = place * Vector3(1.62, 0.2, 0.4)
	boss.model.position.y = 0.0
	key_light.light_color = Color(1.0, 0.86, 0.72)
	key_light.light_energy = 1.5
	key_light.omni_range = 6.0
	key_light.position = Vector3.ZERO
	key_light.global_position = place * Vector3(-1.6, 2.2, 2.2)
	key_light.visible = true


## Ekran karanlıkken ruhun, dağılan bedenin ve göğün efektleri bir kez çizilir: ekran kartı onları ilk kez hazırlarken görüntü
## bir an takılabiliyor, bu ruh yükselirken olmasın
func warm_up() -> void:
	var place := stage_frame()
	shot(place, Vector3(1.9, 0.95, 3.6), Vector3(0.35, 0.62, 0.2), 38.0, Vector3(1.9, 0.95, 3.6), 9.0)
	var soul := soul_rise(place * Vector3(0.45, 0.45, 0.4))
	raise_souls()
	boss.skin.transparency = 0.05
	boss.face_material.set_shader_parameter("ghost", 0.05)
	await get_tree().create_timer(0.5).timeout
	soul.queue_free()
	souls.queue_free()
	boss.skin.transparency = 0.0
	boss.face_material.set_shader_parameter("ghost", 0.0)
	await get_tree().create_timer(0.3).timeout


## Vedanın çerçevesi: -z güneş halkasına, +z girilen kapıya; Ruh Kıran +z'ye bakar
func stage_frame() -> Transform3D:
	var roof := summit.roof
	return Transform3D(Basis(roof.x, roof.at, roof.z), roof.world_point(STAGE))


func in_her_arms() -> void:
	var place := stage_frame()
	shot(place, Vector3(1.9, 0.95, 3.6), Vector3(0.35, 0.62, 0.2), 38.0, Vector3(1.4, 0.9, 3.2), 9.0)
	await get_tree().create_timer(1.8).timeout
	await world.hud.talk(FIRST)
	shot(place, Vector3(0.75, 1.15, 1.75), Vector3(0.12, 0.62, 0.35), 32.0, Vector3(0.6, 1.1, 1.6), 9.0)
	await world.hud.talk(SECOND)
	shot(place, Vector3(0.7, 0.62, 1.75), Vector3(0.05, 0.8, 0.05), 36.0, Vector3(0.62, 0.64, 1.6), 7.0)
	await world.hud.talk(THIRD)
	shot(place, Vector3(1.9, 0.95, 3.6), Vector3(0.35, 0.62, 0.2), 38.0, Vector3(2.2, 1.1, 4.2), 9.0)
	await world.hud.talk(LAST)


## Ruhu yükselir; bedeni ışığa karışır, aşağıdaki bütün ruhlar da onunla
func let_go() -> void:
	var place := stage_frame()
	await get_tree().create_timer(1.0).timeout
	soul_rise(place * Vector3(0.45, 0.45, 0.4))
	var fade := create_tween().set_parallel()
	fade.tween_method(func(value: float) -> void: boss.face_material.set_shader_parameter("ghost", value), 0.0, 1.0, 3.0).set_delay(0.4)
	fade.tween_property(boss.skin, "transparency", 1.0, 3.2)
	fade.tween_property(summit, "soul", 1.0, 3.0).set_delay(1.0)
	fade.tween_property(summit, "power", 0.8, 4.0).set_delay(1.0)
	fade.tween_property(world.light, "night", 1.0, 5.0)
	fade.tween_property(key_light, "light_energy", 0.5, 4.0)
	fade.tween_property(key_light, "light_color", PlanetSummit.SOUL, 4.0)
	world.hud.whisper(SOUL_WORDS, 5.0)
	await get_tree().create_timer(2.6).timeout
	raise_souls()
	shot(place, Vector3(2.2, 1.1, 4.2), Vector3(0.1, 0.9, 0.0), 42.0, Vector3(3.0, 1.0, 11.0), 9.0, Vector3(0, 3.5, 0))
	await get_tree().create_timer(3.0).timeout
	boss.visible = false
	await get_tree().create_timer(1.0).timeout
	world.hud.say(END_LINES[0][1])
	await get_tree().create_timer(END_LINES[0][0]).timeout


## Michael'ın ruhu: göğsünden dönerek yükselen küçük mavi ışıklar
func soul_rise(from: Vector3) -> GPUParticles3D:
	var soul := GPUParticles3D.new()
	soul.amount = 220
	soul.lifetime = 4.5
	soul.one_shot = true
	soul.explosiveness = 0.25
	soul.local_coords = true
	soul.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 16, 8))
	var rise := ParticleProcessMaterial.new()
	rise.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	rise.emission_box_extents = Vector3(0.75, 0.05, 0.18)
	rise.direction = Vector3.UP
	rise.spread = 12.0
	rise.initial_velocity_min = 0.15
	rise.initial_velocity_max = 0.6
	rise.gravity = Vector3(0, 0.75, 0)
	rise.orbit_velocity_min = 0.0
	rise.tangential_accel_min = 0.15
	rise.tangential_accel_max = 0.5
	rise.scale_min = 0.4
	rise.scale_max = 1.4
	soul.process_material = rise
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.075
	quad.material = blue_glow(0.9)
	soul.draw_pass_1 = quad
	soul.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(soul)
	soul.global_transform = Transform3D(stage_frame().basis, from)
	soul.restart()
	soul.finished.connect(soul.queue_free)
	return soul


func blue_glow(strength: float) -> StandardMaterial3D:
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	glow.albedo_texture = PlanetHome.soft_spot()
	glow.albedo_color = PlanetSummit.SOUL * strength
	glow.disable_fog = true
	return glow


## Bulutların altından göğe çıkan mavi ruhlar
func raise_souls() -> void:
	souls = GPUParticles3D.new()
	souls.amount = 1500
	souls.lifetime = 16.0
	souls.local_coords = true
	souls.visibility_aabb = AABB(Vector3(-130, -30, -130), Vector3(260, 220, 260))
	var rise := ParticleProcessMaterial.new()
	rise.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	rise.emission_ring_axis = Vector3.UP
	rise.emission_ring_radius = 95.0
	rise.emission_ring_inner_radius = 17.0
	rise.emission_ring_height = 6.0
	rise.direction = Vector3.UP
	rise.spread = 6.0
	rise.initial_velocity_min = 4.0
	rise.initial_velocity_max = 9.5
	rise.gravity = Vector3.ZERO
	rise.scale_min = 0.5
	rise.scale_max = 1.5
	souls.process_material = rise
	var quad := QuadMesh.new()
	quad.size = Vector2(0.7, 1.1)
	quad.material = blue_glow(1.6)
	souls.draw_pass_1 = quad
	souls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(souls)
	souls.global_transform = summit.place * Transform3D(Basis.IDENTITY, Vector3(0, -PlanetSummit.CLOUDS_DOWN - 2.0, 0))


## Yalnız: ayağa kalkar, oyuna döner
func stand_up() -> void:
	her_kneel.amount = 0.0
	her_kneel.current = 0.0
	her_pose.amount = 0.0
	her_pose.current = 0.0
	boss.queue_free()
	key_light.visible = false
	var player: PlanetPlayer = world.player
	player.sword.visible = true
	player.animation_player.speed_scale = 1.0
	player.facing = summit.roof.z
	player.apply_transform()
	world.camera.current = true
	world.camera.face_now(player.facing)


## Çekim: eye'dan at'e bakar; to'ya time saniyede kayar. Hepsi frame'e göre (m)
func shot(frame: Transform3D, eye: Vector3, at: Vector3, fov: float, to: Vector3, time: float, at_to := Vector3.INF) -> void:
	if moving:
		moving.kill()
	camera.fov = fov
	var last := at if at_to == Vector3.INF else at_to
	var aim := func(t: float) -> void:
		camera.global_position = frame * eye.lerp(to, t)
		camera.look_at(frame * at.lerp(last, t), frame.basis.y)
	aim.call(0.0)
	moving = create_tween()
	moving.tween_method(aim, 0.0, 1.0, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT if at_to != Vector3.INF else Tween.EASE_OUT)


func show_interface(on: bool) -> void:
	for title: String in PlanetTower.HIDDEN + ["DusmanCani"]:
		var part: Control = world.hud.get_node(title)
		if not on:
			shown[title] = part.visible
		part.visible = on and shown.get(title, true)
	if not on:
		world.hud.say_label.modulate.a = 0.0


## İkinci evrenin başından (planet_world.gd start_act = 12)
func skip_to_seal() -> void:
	summit.over = true
	summit.power = 0.25
	world.light.tower = 0.5
	story.set_target(summit.target, false)
	QuestLog.active.finish(PlanetSummit.QUEST)
	var old := summit.boss
	old.alive = false
	old.kneel.amount = 1.0
	old.kneel.current = 1.0
	old.blade.visible = false
	world.stand(summit.roof.way(Vector2(0, 3.0)), old.global_position)
	world.camera.face_now(world.player.facing)
	begin.call_deferred()
