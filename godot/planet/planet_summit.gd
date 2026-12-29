# Zirve (Act IV'ün 4. adımı): kulenin tepesinde, bulutların üstünde yuvarlak döşeme; X orada bekler. Tırmanış bitince
# (planet_climb.gd at_the_top) ekran kararır, oyuncu buraya konur. Ortaya yürür, konuşurlar (TALK), Işık Tiranı dövüşü başlar
# (planet_tyrant.gd). Mührü çatlayınca ışığı azalır, X diz çöker; cracked sinyali: ikinci evre (planet_broken_seal.gd).
# Modelleri tools/planet/summit.mjs (buildings/zirve_*.glb, summit.json); zemini planet_roof.gd (Planet.spiral). Aşağıdaki
# dünya bulutların altında kalır: arazi, yapılar, ağaçlar çizilmez. Sözler burada (son konuşma Hikaye.md'den; ötekileri Claude yazdı).
# planet_act4.gd "Zirve" diye ekler. Yalnız dövüşülür: iskeletler ve golem aşağıda.

class_name PlanetSummit
extends Node3D

signal cracked

const DIR := PlanetTower.DIR
const BOSS := preload("res://planet/planet_tyrant.tscn")
const CLOUD_SHADER := preload("res://planet/planet_clouds.gdshader")
const FLOW_SHADER := preload("res://planet/planet_light_well.gdshader")
const GATE_SHADER := preload("res://planet/planet_gate.gdshader")
const QUEST := "act4-zirve"
const TITLE := "Kardeşinin yanına git"
const FIGHT_TITLE := "Işık Tiranı'nın mührünü kır"
const START_WAIT := 2.4 # tepedeki sözden sonra
const FADE := 0.9
const ENTRY := Vector2(0, 13.2) # döşemede (x, z): +z girilen kapı, -z güneş halkası
const HOME := Vector2(0, -3.5)
const MEET := 6.0 # m
const GOLD := Color(1.0, 0.82, 0.5)
const SOUL := Color(0.45, 0.72, 1.0)
## Bulutların rengi (planet_clouds.gdshader): [gün, gece]
const CLOUD_COLORS := {"lit": [Color(1.0, 0.7, 0.4), Color(0.3, 0.42, 0.62)], "body": [Color(0.5, 0.34, 0.27), Color(0.09, 0.13, 0.21)],
	"hollow": [Color(0.13, 0.12, 0.18), Color(0.02, 0.035, 0.07)], "haze": [Color(0.55, 0.37, 0.24), Color(0.1, 0.15, 0.24)]}
const CLOUDS_DOWN := 15.0 # bulutlar döşemeden bu kadar aşağıda (m)
const CLOUDS_REACH := 560.0
const HIDDEN := ["Dekor", "Yapilar", "Otlar", "Arazi"]
const LOOK_UP := 0.55 # TPS kamerası başını biraz kaldırır: ufuk ve bulutlar görünsün
const HIDE_FROM := 0.05 # izometrikte kameradan yana duran ışınlar gizlenir
const SPIRIT := "X"
const TALK := [
	[SPIRIT, "Geldin. Yorgun görünüyorsun, Beth."],
	[PlanetStory.HERO, "Aşağıda yüzlerce insan uyandı. Ağlıyorlar. Ağlayabiliyorlar."],
	[SPIRIT, "Neden anlamıyorsun? İnsanlar özgürken yalnızca kan döküyor, acı içinde ölüyorlar."],
	[SPIRIT, "Ben savaşları bitirdim. Açlığı bitirdim. Yas tutmayı bitirdim. Onlara kusursuz bir dünya verdim!"],
	[PlanetStory.HERO, "Sen onlara bir dünya vermedin. Üstüne altın yaldız çekilmiş bir mezarlık verdin."],
	[SPIRIT, "Mezarlıkta kimse gülümsemez. Benimkiler gülümsüyor."],
	[PlanetStory.HERO, "Gülümsemiyorlar. Yüzleri öyle kalmış."],
	[SPIRIT, "…O zaman seni de ben kurtaracağım. İstemesen de."],
]
const SHIELD_LINES := ["X: «Savaşları ben bitirdim! Açlığı ben! Sen onlara ne verdin, Beth?»",
	"X: «Kimse ağlamıyor artık! Dünyayı kurtardım! Canavar olan sensin!»"]
const HINT_LINE := "Kalkanı kandillerden besleniyor. Önce onları söndürmeliyim."
const LANTERN_LINES := [["X: «Dur! O ışıkta binlerce insan uyuyordu! Acısız!»", "X: «Bak, yine ağlıyorlar! Duyuyor musun?»"],
	["Ya haklıysa? …Uyananların hiçbiri teşekkür etmedi.", "Ama hiçbiri de geri dönmek istemedi."]]
const FALL_LINES := ["Işığı söndü. Şimdi!", "Yoruldu. Eskiden de böyle otururdu, koşmaktan yorulunca."]
const END_LINES := [[2.2, "X: «Kusursuzdu… Beth, kusursuzdu…»"], [5.0, "Mührü çatladı. Altının altından… bir yüz görünüyor."]]

var world: Node3D # planet_world.gd
var story: PlanetStory
var tower: PlanetTower
var ascent: PlanetClimb
var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "summit.json"))
var place := Transform3D.IDENTITY
var roof: PlanetRoof
var boss: PlanetTyrant
var target := Node3D.new()
var rays: Array = [] # [model, dışarı yönü]: izometrikte kameradan yana olanlar gizlenir
var clouds: ShaderMaterial
var flow: Array[ShaderMaterial] = []
var orb_material := StandardMaterial3D.new()
var orb_light := OmniLight3D.new()
var here := false
var meeting := false
var over := false
var hinted := false
var power := 1.0 # göğe akan ışığın gücü: mühür çatlayınca azalır
var soul := 0.0 # 1: ışık altın değil mavi, özgür ruhların rengi (veda)


func _ready() -> void:
	target.name = "Hedef"
	add_child(target)
	set_physics_process(false)


## Tırmanışın sonu: yukarı çık
func begin() -> void:
	await get_tree().create_timer(START_WAIT).timeout
	var party: PlanetActTwo = world.get_node("Perde2")
	party.control(false)
	world.player.set_walking(false)
	await world.hud.fade(1.0, FADE)
	go_up()
	for i in 4:
		await get_tree().process_frame
	party.control(true)
	hold_minions()
	world.hud.fade(0.0, FADE * 1.5)
	QuestLog.active.start(QUEST, TITLE)


## İskeletler ve golem aşağıda bekler (party.control hepsini yürütüyor)
func hold_minions() -> void:
	for minion: Node in get_tree().get_nodes_in_group("iskelet"):
		minion.set_physics_process(false)


func go_up() -> void:
	ascent.take_blocks()
	ascent.inside = false
	ascent.open = false # yeniden girilmesin
	ascent.visible = false
	build()
	here = true
	world.alone = true
	tower.hollow = true
	tower.body.visible = false
	tower.set_process(false) # kamerayı kuleye doğru kaldırmasın
	world.camera.look_up = LOOK_UP
	world.light.summit = true
	world.light.golden = -1.0 # gökyüzü yeniden boyansın
	for title: String in HIDDEN:
		(world.get_node(title) as Node3D).visible = false
	world.planet.spiral = roof
	world.hud.get_node("Harita").cave = true
	add_boss()
	world.stand(roof.way(ENTRY), roof.world_point(Vector2.ZERO) - roof.world_point(ENTRY))
	world.player.spawn_direction = roof.way(ENTRY)
	world.camera.face_now(world.player.facing)
	set_physics_process(true)


func add_boss() -> void:
	boss = world.add_enemy(roof.way(HOME), BOSS, func(one: PlanetTyrant) -> void: one.roof = roof)
	boss.remove_from_group("dusman")
	boss.player = world.player
	boss.facing = PlanetMove.tangent(boss.direction, -roof.z) # güneş halkasına bakıyor, sırtı dönük
	boss.apply_transform()
	boss.shielded.connect(on_shielded)
	boss.lantern_broken.connect(on_lantern_broken)
	boss.shield_broken.connect(on_shield_broken)
	boss.shield_struck.connect(hint)
	boss.seal_broken.connect(on_cracked)
	target.global_position = boss.global_position


func _physics_process(_delta: float) -> void:
	if over or meeting or boss.fighting:
		return
	story.set_target(target, true)
	var player: PlanetPlayer = world.player
	if player.alive and not player.is_busy() and player.global_position.distance_to(boss.global_position) < MEET:
		meet()


func meet() -> void:
	meeting = true
	story.set_target(target, false)
	QuestLog.active.retitle(QUEST, FIGHT_TITLE)
	var from := boss.facing
	var angle := from.signed_angle_to(PlanetMove.tangent(boss.direction, world.player.global_position), boss.direction)
	var turn := create_tween() # ağır ağır döner
	turn.tween_method(func(t: float) -> void:
		boss.facing = from.rotated(boss.direction, angle * t)
		boss.apply_transform(), 0.0, 1.0, 1.3).set_trans(Tween.TRANS_SINE)
	var party: PlanetActTwo = world.get_node("Perde2")
	party.control(false)
	world.player.set_walking(false)
	await turn.finished
	await story.converse(boss, TALK)
	party.control(true)
	hold_minions()
	boss.add_to_group("dusman")
	boss.home_direction = roof.way(HOME)
	boss.begin()
	meeting = false


func on_shielded(stage: int) -> void:
	hinted = false
	world.hud.say(SHIELD_LINES[stage - 1])
	if stage == 1:
		await get_tree().create_timer(6.0).timeout
		if boss.shield_up:
			hint()


## Kalkana vurunca (ya da bir süre sonra) ne yapacağını söyler
func hint() -> void:
	if not hinted and boss.cast_time > 3.0:
		hinted = true
		world.hud.say(HINT_LINE)


func on_lantern_broken(left: int, at: Vector3) -> void:
	hinted = true
	var effect: Node3D = world.SEAL_BREAK.instantiate()
	PlanetMove.add_effect(world, effect, roof.world_point(roof.flat(at), 0.8), roof.at)
	PlanetCamera.shake(0.5)
	if left > 0:
		world.hud.say(LANTERN_LINES[boss.stage - 1][PlanetTyrant.LANTERNS - 1 - left])
	else:
		world.drop_potion(at) # her kalkandan sonra bir soluk


func on_shield_broken() -> void:
	world.hud.say(FALL_LINES[boss.stage - 1])


func on_cracked(_enemy: Node3D) -> void:
	over = true
	QuestLog.active.finish(QUEST)
	PlanetCamera.shake(1.0)
	create_tween().tween_method(func(value: float) -> void:
		power = value
		world.light.tower = 0.35 + 0.65 * value, 1.0, 0.25, 5.0)
	for line: Array in END_LINES:
		await get_tree().create_timer(line[0]).timeout
		world.hud.say(line[1])
	cracked.emit()


func build() -> void:
	if roof:
		return
	var foot: Vector2 = Vector2(tower.details["tower"][0], tower.details["tower"][1])
	var at := tower.spot(foot)
	var ahead := PlanetMove.tangent(at, tower.place.basis.z)
	place = Transform3D(Basis(at.cross(ahead), at, ahead).orthonormalized(), tower.on_floor(foot) + at * float(data["high"]))
	roof = PlanetRoof.new(place, data["walk"])
	add_piece("zirve_doseme", Vector3.ZERO)
	add_piece("zirve_govde", Vector3.ZERO)
	add_piece("zirve_gunes", sun_at())
	var door := add_piece("zirve_kapi", Vector3(0, 0, data["door"]))
	rays.append([door, place.basis.z])
	for i: int in data["rays"]:
		var angle := TAU * (i + 0.5) / float(data["rays"])
		if absf(angle_difference(angle, PI)) < 0.45: # güneş halkasının önü açık
			continue
		var ray := add_piece("zirve_isin_%d" % (i % 2), Vector3(sin(angle), 0, cos(angle)) * float(data["ray_at"]), angle)
		rays.append([ray, ray.global_basis.z])
	add_orb()
	add_clouds()
	add_dust()


func add_piece(file: String, at: Vector3, turn := 0.0) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = file
	piece.mesh = PlanetDecor.load_mesh(DIR + file + ".glb")
	PlanetClimb.paint(piece.mesh)
	add_child(piece, true)
	piece.global_transform = place * Transform3D(Basis(Vector3.UP, turn), at)
	return piece


func sun_at() -> Vector3:
	return Vector3(data["sun"][0], data["sun"][1], data["sun"][2])


## Güneş halkasının ortasındaki ışık: kuleden çıkıp göğe akan sütun
func add_orb() -> void:
	var middle := sun_at()
	var ball := SphereMesh.new()
	ball.radius = 1.9
	ball.height = 3.8
	orb_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	orb_material.albedo_color = Color(1.0, 0.93, 0.74)
	orb_material.disable_fog = true
	var orb := MeshInstance3D.new()
	orb.mesh = ball
	orb.material_override = orb_material
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(orb)
	orb.global_transform = place * Transform3D(Basis.IDENTITY, middle)
	for layer: Array in [[1.1, 0.7], [3.0, 0.22]]:
		var tall := 260.0
		var tube := CylinderMesh.new()
		tube.top_radius = layer[0] * 2.2
		tube.bottom_radius = layer[0]
		tube.height = tall
		tube.radial_segments = 32
		tube.rings = 1
		tube.cap_top = false
		tube.cap_bottom = false
		var glow := ShaderMaterial.new()
		glow.shader = FLOW_SHADER
		glow.set_shader_parameter("strength", layer[1])
		glow.set_shader_parameter("height", tall)
		glow.set_meta("full", layer[1])
		flow.append(glow)
		var column := MeshInstance3D.new()
		column.mesh = tube
		column.material_override = glow
		column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(column)
		column.global_transform = place * Transform3D(Basis.IDENTITY, middle + Vector3(0, tall / 2.0 - 1.0, 0))
	orb_light.light_color = GOLD
	orb_light.light_energy = 4.0
	orb_light.omni_range = 30.0
	orb_light.omni_attenuation = 0.7
	add_child(orb_light)
	orb_light.global_transform = place * Transform3D(Basis.IDENTITY, middle + Vector3(0, 0, 4.0))


## Bulut denizi: kürenin üstünde bir kubbe
func add_clouds() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var radius := roof.base - CLOUDS_DOWN
	var rings := 84
	var segments := 120
	for r in rings + 1:
		var reach := CLOUDS_REACH * pow(float(r) / rings, 1.6) # yakında sık
		for s in segments + 1:
			var angle := TAU * s / segments
			var up := (roof.at + (roof.x * sin(angle) + roof.z * cos(angle)) * tan(reach / radius)).normalized()
			tool.set_normal(up)
			tool.add_vertex(up * radius)
	for r in rings:
		for s in segments:
			var a := r * (segments + 1) + s
			for index: int in [a, a + segments + 1, a + 1, a + 1, a + segments + 1, a + segments + 2]:
				tool.add_index(index)
	clouds = ShaderMaterial.new()
	clouds.shader = CLOUD_SHADER
	clouds.set_shader_parameter("noise", PlanetMaterials.noise_cube())
	clouds.set_shader_parameter("up", roof.at)
	var sea := MeshInstance3D.new()
	sea.name = "Bulutlar"
	sea.mesh = tool.commit()
	sea.material_override = clouds
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sea.extra_cull_margin = 30.0
	add_child(sea)
	sea.global_transform = Transform3D.IDENTITY


## Rüzgârla döşemeyi geçen altın toz
func add_dust() -> void:
	var dust := GPUParticles3D.new()
	dust.amount = 260
	dust.lifetime = 7.0
	dust.preprocess = 7.0
	dust.local_coords = true
	dust.visibility_aabb = AABB(Vector3(-40, -4, -40), Vector3(80, 26, 80))
	var drift := ParticleProcessMaterial.new()
	drift.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	drift.emission_box_extents = Vector3(22, 6, 20)
	drift.direction = Vector3(1, 0.12, -0.25)
	drift.spread = 8.0
	drift.initial_velocity_min = 2.0
	drift.initial_velocity_max = 5.5
	drift.gravity = Vector3.ZERO
	drift.scale_min = 0.4
	drift.scale_max = 1.3
	dust.process_material = drift
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.1
	var spark := StandardMaterial3D.new()
	spark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	spark.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	spark.albedo_texture = PlanetHome.soft_spot()
	spark.albedo_color = GOLD
	quad.material = spark
	dust.draw_pass_1 = quad
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)
	dust.global_transform = place * Transform3D(Basis.IDENTITY, Vector3(-8, 4, 0))


func _process(_delta: float) -> void:
	if not here:
		return
	var wide: bool = world.camera.third_person
	var toward := PlanetMove.tangent(roof.at, world.camera.global_basis.z)
	for ray: Array in rays:
		(ray[0] as Node3D).visible = wide or (ray[1] as Vector3).dot(toward) < HIDE_FROM
	clouds.set_shader_parameter("sun_from", world.light.disc_from(roof.at))
	for key: String in CLOUD_COLORS:
		clouds.set_shader_parameter(key, CLOUD_COLORS[key][0].lerp(CLOUD_COLORS[key][1], world.light.night))
	for glow in flow:
		glow.set_shader_parameter("color", Color(1.0, 0.76, 0.34).lerp(SOUL, soul))
		glow.set_shader_parameter("strength", float(glow.get_meta("full")) * power)
		glow.set_shader_parameter("seen", world.player.global_position + roof.at * 1.1)
		glow.set_shader_parameter("window", 0.0 if wide else 1.0)
	orb_material.albedo_color = Color(1.0, 0.93, 0.74).lerp(Color(0.7, 0.87, 1.0), soul) * (0.45 + 0.55 * power)
	orb_light.light_color = GOLD.lerp(SOUL, soul)
	orb_light.light_energy = 4.0 * power


## Tepedeki kapının önünden (planet_world.gd start_act = 11)
func skip_to_summit() -> void:
	go_up()
	QuestLog.active.start(QUEST, TITLE)
