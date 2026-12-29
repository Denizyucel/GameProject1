# Açılış sahnesinin üç gümüş mührü ve X'in gücü alışı (planet_opening.gd sırayla çağırır; planet_library_whole.gd kurar):
#   turn: kaideden yükselir, döner; kızıl elmasları ortadan dışa altına döner (planet_seal.gdshader)
#   circle: X'in çevresinde dönmeye başlar; her birinden göğsüne ışık iplikleri akar (planet_thread.gdshader)
#   enter(i): i. mühür göğsüne girer; sonuncusunda wave: altın dalga salonu süpürür (planet_power_wave.gdshader), değdiği mum söner
#   (planet_library_whole.gd), değdiği raftan kitaplar ve sayfalar savrulur.
# Model: assets/kit/muhur.glb (Meshy, kullanıcının görselinden; asılı public/models/kit). Ölçüler kütüphaneye göre (x, yükseklik, z) m.

class_name PlanetSeals
extends Node3D

const FILE := "res://assets/kit/muhur.glb"
const SEAL_SHADER := preload("res://planet/planet_seal.gdshader")
const THREAD_SHADER := preload("res://planet/planet_thread.gdshader")
const WAVE_SHADER := preload("res://planet/planet_power_wave.gdshader")
const RUBY := Color(1.0, 0.5, 0.42)
const GOLD := Color(1.0, 0.72, 0.28)
const CALM := [0.55, 3.2] # kaidede dururken ışıkları: gücü, menzili (m)
const LAYER := 4 # ortalarındaki ışık kendi yüzlerini bembeyaz yapmasın
const TALL := 0.6 # m (model 1.9 birim)
const CUT := -0.04 # modelin düz arkası buradan kesilir (planet_seal.gdshader cut_z)
const SINK := 0.07 # alt ucu oyuğa bu kadar gömülü (m)
## Kaidenin üstündeki üç oyuk: [x, z] kaidenin ortasından (m), mührün döndüğü yan (radyan)
const NESTS := [[Vector2(-0.4, -0.15), 0.32], [Vector2(0.42, -0.34), -0.35], [Vector2(0.14, 0.4), 0.05]]
const RISE := 0.75
const ORBIT := 0.85 # X'in çevresinde dönerken uzaklığı (m)
const ORBIT_LEAN := 1.1 # kaideden yana bu kadar yüksekten geçer (m)
const ORBIT_SPEED := 2.3 # radyan/sn
const STRANDS := 3 # bir mührün iplikleri
const WAVE_REACH := 15.0
const WAVE_SPEED := 11.0 # m/sn
const BOOKS := 120
const PAGES := 130
const CLEAR := [Vector2(1.15, 3.75), Vector2(0.0, 5.9), 0.8] # X'in doğrulduğu çekimde kamerayla yüzünün arası: sayfalar buraya girmez (uçları, genişliği)

var library: PlanetLibrary
var chest := Callable() # X'in göğsünün dünyadaki yeri
var middle := Vector3.ZERO # kaidenin üstünde, mühürlerin ortası
var bodies: Array[MeshInstance3D] = []
var materials: Array[ShaderMaterial] = []
var threads: Array[ShaderMaterial] = [] # STRANDS'ı bir mührün
var thread_nodes: Array[MeshInstance3D] = []
var power: Array[float] = [0.0, 0.0, 0.0] # ipliklerin gücü
var inside: Array[bool] = [false, false, false]
var spots: Array[Vector3] = [] # her mührün kütüphanedeki yeri
var spins: Array[float] = [0.0, 0.0, 0.0]
var light := OmniLight3D.new()
var spin := 0.0
var circling := 0.0 # 0 kaidenin üstünde, 1 X'in çevresinde
var angle := 0.0
var time := 0.0
var flying := [] # savrulan kitap ve sayfalar: [küme, sıra, çıktığı an, yer, hız, dönme ekseni, dönme hızı, yerdeki duruşu, sayfa mı]
var wave_time := -1.0
var wave_from := Vector3.ZERO
var piles: Array[MultiMesh] = []


func _ready() -> void:
	var height: float = library.tops[PlanetLetter.DAIS] + TALL / 2.0 - SINK
	for item: Array in PlanetObjects.library_details()["furniture"]:
		if item[0] == PlanetLetter.DAIS:
			middle = Vector3(item[1], height, item[2])
	var model := (load(FILE) as PackedScene).instantiate()
	var source: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
	var own: BaseMaterial3D = source.mesh.surface_get_material(0)
	for i in NESTS.size():
		var material := ShaderMaterial.new()
		material.shader = SEAL_SHADER
		material.set_shader_parameter("skin", own.albedo_texture)
		material.set_shader_parameter("bumps", own.normal_texture)
		material.set_shader_parameter("metal", own.roughness_texture)
		material.set_shader_parameter("noise", PlanetMaterials.noise_cube())
		materials.append(material)
		var body := MeshInstance3D.new()
		body.mesh = source.mesh
		body.material_override = material
		body.layers = LAYER
		add_child(body)
		bodies.append(body)
		var other := body.duplicate() as MeshInstance3D # arka yüzü: ön yüzün aynası
		other.transform = Transform3D(Basis.IDENTITY.scaled(Vector3(1, 1, -1)), Vector3(0, 0, 2.0 * CUT))
		body.add_child(other)
		spots.append(middle + Vector3(NESTS[i][0].x, 0, NESTS[i][0].y))
		spins[i] = NESTS[i][1]
		for k in STRANDS:
			add_thread(i * 1.7 + k * TAU / STRANDS)
	model.free()
	light.light_cull_mask = 0xFFFFF & ~LAYER
	light.light_color = RUBY
	light.light_energy = CALM[0]
	light.omni_range = CALM[1]
	add_child(light)
	add_flying()
	put()


func add_thread(phase: float) -> void:
	var strip := PlaneMesh.new()
	strip.orientation = PlaneMesh.FACE_Z
	strip.size = Vector2.ONE
	strip.subdivide_depth = 40
	var material := ShaderMaterial.new()
	material.shader = THREAD_SHADER
	material.set_shader_parameter("phase", phase)
	var node := MeshInstance3D.new()
	node.mesh = strip
	node.material_override = material
	node.custom_aabb = AABB(Vector3.ONE * -9000, Vector3.ONE * 18000) # yerini gölgelendirici verir
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	add_child(node)
	threads.append(material)
	thread_nodes.append(node)


func _process(delta: float) -> void:
	time += delta
	angle += ORBIT_SPEED * circling * delta
	put()
	if wave_time >= 0.0:
		wave_time += delta
		fly()


## Mühürleri, iplikleri ve ışığı yerlerine koy
func put() -> void:
	var center := Vector3.ZERO
	var heart := to_hall(chest.call()) if chest.is_valid() else middle
	var left := 0
	for i in bodies.size():
		var body := bodies[i]
		if not inside[i]:
			var hover := Vector3(0, sin(time * 1.7 + i * 2.1) * 0.03 * minf(spin, 1.0), 0)
			var way := angle + i * TAU / 3.0
			var around := heart + Vector3(sin(way) * ORBIT, 0.12 + maxf(-cos(way), 0.0) * ORBIT_LEAN, cos(way) * ORBIT)
			var at := (spots[i] + hover).lerp(around, circling)
			spins[i] += spin * get_process_delta_time() * (1.0 if i != 1 else -1.0)
			body.global_transform = Transform3D(library.place.basis * Basis(Vector3.UP, spins[i]) * Basis(Vector3.RIGHT, circling * 0.25), library.on_floor(at)).scaled_local(Vector3.ONE * TALL / 1.9)
		if body.visible:
			center += body.global_position
			left += 1
		for k in STRANDS:
			var node := thread_nodes[i * STRANDS + k]
			node.visible = power[i] > 0.01
			if node.visible:
				var material := threads[i * STRANDS + k]
				material.set_shader_parameter("from", body.global_position)
				material.set_shader_parameter("to", chest.call())
				material.set_shader_parameter("strength", power[i])
	light.global_position = center / left if left else (chest.call() as Vector3) + library.place.basis.y * 0.7


## Dünyadaki yerin kütüphanedeki karşılığı (x, yerden yükseklik, z)
func to_hall(at: Vector3) -> Vector3:
	var local := library.place.affine_inverse() * at
	return Vector3(local.x, (library.place.basis.y).dot(at - library.on_floor(Vector3(local.x, 0, local.z))), local.z)


## Kaideden yükselir, hızlanarak döner, taşları kızıldan altına döner
func turn(seconds: float) -> void:
	var tween := create_tween().set_parallel()
	for i in spots.size():
		tween.tween_method(func(t: float) -> void: spots[i].y = middle.y + RISE * t, 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_method(func(t: float) -> void: materials[i].set_shader_parameter("turned", t), 0.0, 1.0, seconds * 0.6).set_delay(seconds * (0.22 + 0.08 * i))
	tween.tween_property(self, "spin", 3.4, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(light, "light_color", GOLD, seconds * 0.5).set_delay(seconds * 0.4)
	tween.tween_property(light, "omni_range", 5.0, seconds * 0.6).set_delay(seconds * 0.4)
	tween.tween_property(light, "light_energy", 2.6, seconds * 0.6).set_delay(seconds * 0.4)


## X'in çevresine iner, dönmeye başlar; iplikler bağlanır
func circle(seconds: float) -> void:
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "spin", 1.5, seconds)
	tween.tween_property(self, "circling", 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for i in power.size():
		tween.tween_method(func(value: float) -> void: power[i] = value, 0.0, 1.0, seconds * 0.6).set_delay(seconds * 0.35 + i * 0.12)


## i. mühür göğsüne girer
func enter(i: int, seconds: float) -> void:
	inside[i] = true
	var body := bodies[i]
	var from := body.global_transform
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		var goal: Vector3 = chest.call()
		var out := library.place.basis.y * 0.35 * sin(t * PI)
		body.global_transform = Transform3D(from.basis * Basis(Vector3.UP, t * 5.0) * lerpf(1.0, 0.12, t * t * t), from.origin.lerp(goal, t) + out), 0.0, 1.0, seconds) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_method(func(t: float) -> void: materials[i].set_shader_parameter("glow", 1.0 + t * 3.0), 0.0, 1.0, seconds)
	tween.tween_callback(func() -> void:
		body.visible = false
		flash(0.8 + 0.5 * i))
	tween.tween_method(func(value: float) -> void: power[i] = value, 1.6, 0.0, 0.22)


## Göğsünde ışık patlar, altın kıvılcımlar saçılır
func flash(force: float) -> void:
	light.light_energy = 3.0 + 4.0 * force
	create_tween().tween_property(light, "light_energy", 1.4, 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	var sparks := GPUParticles3D.new()
	sparks.amount = int(46 * force)
	sparks.lifetime = 1.1
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.local_coords = true # yerçekimi salonun aşağısına
	sparks.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	var fly_out := ParticleProcessMaterial.new()
	fly_out.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	fly_out.emission_sphere_radius = 0.1
	fly_out.direction = Vector3(0, 0.35, 0)
	fly_out.spread = 180.0
	fly_out.initial_velocity_min = 1.0
	fly_out.initial_velocity_max = 3.2 + 2.4 * force
	fly_out.gravity = Vector3(0, -3.0, 0)
	fly_out.damping_min = 1.5
	fly_out.damping_max = 3.0
	fly_out.scale_min = 0.4
	fly_out.scale_max = 1.2
	sparks.process_material = fly_out
	var streak := QuadMesh.new()
	streak.size = Vector2(0.007, 0.055)
	var shine := StandardMaterial3D.new()
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	shine.cull_mode = BaseMaterial3D.CULL_DISABLED
	shine.albedo_color = Color(1.0, 0.6, 0.18) * 1.5
	streak.material = shine
	sparks.draw_pass_1 = streak
	add_child(sparks)
	sparks.global_transform = Transform3D(library.place.basis, chest.call())
	sparks.emitting = true
	get_tree().create_timer(2.0).timeout.connect(sparks.queue_free)


## Altın dalga salonu süpürür
func wave() -> void:
	wave_from = to_hall(chest.call())
	wave_time = 0.0
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 64
	ball.rings = 32
	var material := ShaderMaterial.new()
	material.shader = WAVE_SHADER
	material.set_shader_parameter("noise", PlanetMaterials.noise_cube())
	var shell := MeshInstance3D.new()
	shell.mesh = ball
	shell.material_override = material
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shell)
	var ring := Decal.new() # yerde koşan ışık halkası
	ring.texture_emission = PlanetBoss.ring_texture(0.86, Color(0.05, 0.035, 0.012), Color(1.0, 0.72, 0.3), Color.BLACK)
	ring.texture_albedo = ring.texture_emission
	ring.albedo_mix = 0.0
	ring.emission_energy = 0.0
	ring.cull_mask = 1
	add_child(ring)
	ring.global_transform = Transform3D(library.place.basis, library.on_floor(Vector3(wave_from.x, 0, wave_from.z)))
	var seconds := WAVE_REACH / WAVE_SPEED
	var at: Vector3 = chest.call()
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		shell.global_transform = Transform3D(library.place.basis * maxf(WAVE_REACH * t, 0.05), at)
		ring.size = Vector3(WAVE_REACH * 2.0 * maxf(t, 0.01), 2.0, WAVE_REACH * 2.0 * maxf(t, 0.01))
		ring.emission_energy = 2.6 * (1.0 - t) * minf(t * 12.0, 1.0)
		material.set_shader_parameter("life", t), 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void:
		shell.queue_free()
		ring.queue_free())
	light.omni_range = 13.0
	light.light_energy = 34.0
	var fade := create_tween()
	fade.tween_property(light, "light_energy", 1.5, 1.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	fade.parallel().tween_property(light, "omni_range", 7.0, 1.8)


## Dalga bu yere (x, z) ne zaman varır (sn)
func arrival(at: Vector2) -> float:
	return at.distance_to(Vector2(wave_from.x, wave_from.z)) / WAVE_SPEED


## Raflardan savrulacak kitaplar ve sayfalar; dalgaya kadar görünmez
func add_flying() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 1837
	for kind in 5:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = PlanetVault.loose("vault_kitap_%d" % kind if kind < 4 else "vault_yaprak") 
		many.instance_count = BOOKS / 4 if kind < 4 else PAGES
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		var paper := many.mesh.surface_get_material(0) as BaseMaterial3D
		if paper: # yalnızca kameraya değecek kadar yakındaki silinir
			paper = paper.duplicate()
			paper.distance_fade_min_distance = 0.35
			paper.distance_fade_max_distance = 0.8
			node.material_override = paper
		node.custom_aabb = AABB(Vector3(-8, -1, -11), Vector3(16, 9, 22))
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		node.global_transform = library.place
		piles.append(many)
		for i in many.instance_count:
			var side := -1.0 if random.randf() < 0.5 else 1.0
			var page := kind == 4
			var at := Vector3(side * random.randf_range(5.9, 6.2), random.randf_range(0.7, 3.6), random.randf_range(-7.0, 9.4))
			var speed := Vector3(-side * random.randf_range(1.6, 6.0), random.randf_range(0.8, 4.0), random.randf_range(-1.2, 1.2))
			flying.append([many, i, 0.0, at, speed, Vector3(random.randf_range(-1, 1), random.randf_range(-0.4, 0.4), random.randf_range(-1, 1)).normalized(),
					random.randf_range(3.0, 9.0), Basis(Vector3.UP, random.randf() * TAU), page])
	hide_flying()


func hide_flying() -> void:
	for many in piles:
		for i in many.instance_count:
			many.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001), Vector3(0, -0.5, 0)))


func fly() -> void:
	for one: Array in flying:
		var start: Vector3 = one[3]
		var t := wave_time - arrival(Vector2(start.x, start.z)) - float(one[1] % 7) * 0.03
		if t < 0.0:
			continue
		var speed: Vector3 = one[4]
		var floor_high := 0.045
		var at: Vector3
		var landed: float # yere varalı (sn; eksi: havada)
		if one[8]: # sayfa: savrulur, sonra salınarak iner
			var slow := 1.0 - exp(-1.6 * t)
			at = start + Vector3(speed.x * 0.95, speed.y * 0.9, speed.z) * slow - Vector3(0, 0.42 * maxf(t - 0.5, 0.0), 0)
			at += Vector3(sin(t * 2.1 + start.z * 3.0), 0, cos(t * 1.7 + start.z)) * 0.16 * minf(t, 1.0)
			var near := Geometry2D.get_closest_point_to_segment(Vector2(at.x, at.z), CLEAR[0], CLEAR[1])
			var aside := Vector2(at.x, at.z) - near
			if aside.length() < CLEAR[2]:
				near += (aside.normalized() if aside.length() > 0.001 else Vector2.RIGHT) * CLEAR[2]
				at = Vector3(near.x, at.y, near.y)
			landed = 0.012 - at.y
			floor_high = 0.012
		else:
			var down := (speed.y + sqrt(speed.y * speed.y + 2.0 * 9.8 * (start.y - floor_high))) / 9.8
			var run := minf(t, down) + (1.0 - exp(-5.0 * maxf(t - down, 0.0))) * 0.09 # düşünce biraz kayar
			at = Vector3(start.x + speed.x * run, start.y + speed.y * t - 4.9 * t * t, start.z + speed.z * run)
			landed = t - down
		at.y = maxf(at.y, floor_high)
		at.x = clampf(at.x, -6.1, 6.1)
		var tumble := Basis(one[5], (one[6] as float) * t * (0.35 if one[8] else 1.0)) * (one[7] as Basis)
		var lying := clampf((landed + 0.08) / 0.16, 0.0, 1.0)
		var turned := Basis(tumble.get_rotation_quaternion().slerp((one[7] as Basis).get_rotation_quaternion(), lying))
		var sunk := library.place.affine_inverse() * library.on_floor(at) # zemin kürenin üstünde
		(one[0] as MultiMesh).set_instance_transform(one[1], Transform3D(turned, sunk))


## Isınma (planet_opening.gd warm_up): iplikler, kıvılcım, dalga ve kitaplar ekran karanlıkken bir kez çizilir; reset geri alır
func rehearse() -> void:
	power = [1.0, 1.0, 1.0]
	put()
	flash(0.2)
	wave()


func reset() -> void:
	power = [0.0, 0.0, 0.0]
	wave_time = -1.0
	light.light_energy = CALM[0]
	light.omni_range = CALM[1]
	hide_flying()
	put()
