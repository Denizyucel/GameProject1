# Sisli Orman'da (tools/planet/forest.mjs) karakterin çevresinde yerde ağır ağır süzülen sis. Her leke zemine göre konur (orman
# yamaçta), belirir, sürüklenir, söner, sonra başka bir yerde yeniden belirir. Hepsi tek MultiMesh; ne kadar olduğu
# planet_light.gd forest_at'ten (ormanın dışında hiç çizilmez). planet_world.gd "OrmanSisi" diye ekler.
# TPS'te sık orman tam ekranda 18 ms sürüyordu: ormandayken 3D görüntü biraz daha az pikselle çizilir (planet_resolution.gd lighten;
# yapraklar ve sis arasında fark görünmüyor, 2 ms kazandırıyor).

class_name PlanetForestMist
extends MultiMeshInstance3D

const COUNT := 46
const NEAR := 5.0 # karaktere uzaklık (m)
const FAR := 38.0
const LIFE := [9.0, 17.0] # sn
const SIZE := [Vector2(4.5, 1.3), Vector2(9.5, 2.6)] # yarı en, yarı boy (m)
const HEIGHT := 0.9 # ortası zeminden (m)
const SPEED := 0.35 # m/sn
const THICK := 0.5
const LIGHTEN_AT := [0.5, 0.25] # ormanın içine bu kadar girince / bunun altına inince

var world: Node3D # planet_world.gd
var puffs: Array = [] # [yön, kalan süre, bütün süre, boy, sürüklenme yönü, rastgele sayı]
var random := RandomNumberGenerator.new()
var lightened := false


func _ready() -> void:
	random.seed = 1837
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var material := ShaderMaterial.new()
	material.shader = preload("res://planet/planet_forest_mist.gdshader")
	material.set_shader_parameter("noise_cube", PlanetMaterials.noise_cube())
	quad.material = material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = COUNT
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	visible = false


func start(puff: Array) -> void:
	var up: Vector3 = world.player.direction
	var away := PlanetMove.tangent(up, Vector3(random.randf() - 0.5, random.randf() - 0.5, random.randf() - 0.5))
	puff[0] = (up * world.planet.radius + away * lerpf(NEAR, FAR, sqrt(random.randf()))).normalized()
	puff[2] = random.randf_range(LIFE[0], LIFE[1])
	puff[1] = puff[2]
	puff[3] = (SIZE[0] as Vector2).lerp(SIZE[1], random.randf())
	puff[4] = PlanetMove.tangent(up, Vector3(1.0, 0.2, random.randf() - 0.5))
	puff[5] = random.randf()


func _process(delta: float) -> void:
	var amount: float = 0.0 if world.light.vault else world.light.forest_at(world.player.direction)
	var light_picture: bool = world.camera.third_person and amount > LIGHTEN_AT[1 if lightened else 0]
	if light_picture != lightened:
		lightened = light_picture
		world.get_node("Cozunurluk").lighten(lightened)
	visible = amount > 0.02
	if not visible:
		puffs.clear()
		return
	while puffs.size() < COUNT: # ormana girince: hepsi ömrünün başka yerinde başlar
		var puff := [Vector3.UP, 0.0, 1.0, Vector2.ONE, Vector3.ZERO, 0.0]
		start(puff)
		puff[1] *= random.randf()
		puffs.append(puff)
	var middle: Vector3 = world.player.global_position
	custom_aabb = AABB(middle - Vector3.ONE * 60.0, Vector3.ONE * 120.0)
	for i in COUNT:
		var puff: Array = puffs[i]
		puff[1] -= delta
		var at: Vector3 = puff[0]
		if puff[1] <= 0.0 or at.distance_to(world.player.direction) * world.planet.radius > FAR + 12.0:
			start(puff)
			at = puff[0]
		at = (at * world.planet.radius + puff[4] * SPEED * delta).normalized()
		puff[0] = at
		var part: float = 1.0 - puff[1] / puff[2]
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, at * (world.planet.radius + world.planet.height_at(at) + HEIGHT)))
		multimesh.set_instance_color(i, Color(1, 1, 1, THICK * amount * smoothstep(0.0, 0.3, part) * (1.0 - smoothstep(0.65, 1.0, part))))
		multimesh.set_instance_custom_data(i, Color(puff[5], puff[3].x, puff[3].y, 0))
