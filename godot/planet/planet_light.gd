# Güneş Krallığı'nın ışığı (Act II; Hikaye.md: "güneşin batmadığı, kusursuz ama ürpertici altın şehirler"). Başkent
# Ravensgate'e yaklaştıkça gri sonbahar göğü altına döner: güneş alçakta asılı kalır ve hiç kıpırdamaz (gezegene sabit;
# başka yerlerde güneş kamerayla birlikte döner), bulutlar seyrelir, sis ve gölgeler ısınır. Oran yalnızca oyuncunun yerine
# bağlı (golden: 0 gri .. 1 altın), yani karadan yürüyerek gelince de yavaşça değişir. planet_world.gd "Isik" olarak ekler.
# Act III'ün sisi de burada (mist: 0..1; planet_act3.gd verir): önce uzaklıkla artan ince sis söner, sonra yerine belli bir
# uzaklıkta başlayıp her şeyi yutan sis gelir. İzometrikte kamera 104 m uzakta: sis odağın hemen arkasından başlar.
# Act I'in Sisli Orman'ında (tools/planet/forest.mjs) aynı sisin seyreği: yalnızca oyuncunun yerine bağlı (forest_at).

class_name PlanetLight
extends Node

const CENTER := "Ravensgate"
const FULL := 420.0 # başkente bu kadar yakınken bütünüyle altın (m); Sisli Koy ve Nettlecombe içinde
const NONE := 760.0
# Ebediyet Kulesi (planet_tower.gd) ayaktayken onun çevresi de altın (Ravensgate'inki o zamana dek sönmüş olur)
const TOWER_FULL := 50.0 # avlunun ortasına uzaklık (m)
const TOWER_NONE := 185.0
const STEP := 0.01 # oran bu kadar değişmeden yenileme: gökyüzü yansımaları yeniden hesaplanmasın
const SUN_HEIGHT := 0.6 # ışığın geldiği yükseklik (radyan, ~34°): uzun gölgeler; daha alçakta izometrikte zemin karanlık kalıyordu
const DISC_HEIGHT := 0.12 # gökte görünen güneş ışığın geldiği yerden alçakta (~7°): TPS kamerası ufkun ancak 10° üstünü görüyor
const SUN_SIDE := "Nettlecombe" # güneş başkentten bakınca bu yanda durur
const SUN_COLOR := Color(1.0, 0.83, 0.57)
const SUN_ENERGY := 1.55
# Ortam: ad → altın değeri (gri değerler planet_env.tres'ten). Gölgeler serin kalır: her şey turuncuya boyanınca düz sepya
# bir fotoğraf gibi oluyordu, altın yalnızca güneşin değdiği yerde
const ENV := {
	"ambient_light_color": Color(0.7, 0.76, 0.8), "ambient_light_energy": 0.52,
	"fog_light_color": Color(0.72, 0.62, 0.45), "fog_density": 0.0006, # izometrikte kamera 104 m uzakta: sık sis her şeyi kahverengi örtüyordu
	"adjustment_saturation": 1.0, "adjustment_contrast": 1.08,
}
# Gökyüzü: ad → [gri (planet_sky.gdshader'daki değer), altın]
const SKY := {
	"horizon": [Color(0.56, 0.55, 0.52), Color(0.82, 0.64, 0.4)], "zenith": [Color(0.2, 0.23, 0.28), Color(0.2, 0.33, 0.4)],
	"cloud_dark": [Color(0.16, 0.17, 0.2), Color(0.42, 0.32, 0.26)], "cloud_light": [Color(0.68, 0.64, 0.57), Color(0.98, 0.78, 0.5)],
	"cover": [0.5, 0.47], "sun_glow": [0.0, 1.0],
}
# Zirve (planet_summit.gd): bulutların üstünde hava ince: ufuk bakır, tepe koyu mavi. Aşağıdaki sarı göğün önünde altın her şey kayboluyordu
const SUMMIT_SKY := {"horizon": Color(0.55, 0.37, 0.24), "zenith": Color(0.03, 0.08, 0.16), "cloud_dark": Color(0.16, 0.12, 0.15),
	"cloud_light": Color(0.78, 0.46, 0.27), "cover": 0.4}
# Veda (planet_broken_seal.gd): kulenin ışığı sönünce gece iner; ruhlar karanlıkta görünür
const NIGHT_SKY := {"horizon": Color(0.1, 0.15, 0.24), "zenith": Color(0.008, 0.016, 0.04), "cloud_dark": Color(0.02, 0.03, 0.055),
	"cloud_light": Color(0.13, 0.18, 0.27), "cover": 0.36, "sun_glow": 0.0}
const NIGHT_AMBIENT := Color(0.42, 0.55, 0.82)
const NIGHT_SUN := Color(0.55, 0.7, 1.0) # ay ışığı
const NIGHT_SUN_ENERGY := 0.4
const MOON := [0.62, 0.62] # ay sabitken ışığının ve ortamın gücü: ağır ağır yürünen sahne okunsun
const NIGHT_FOG := Color(0.05, 0.08, 0.14)
# Deniz: [gri, altın] derin ve sığ suyun rengi
const SEA := {"deep": [Color("#101c20"), Color("#0d2527")], "shallow": [Color("#3c4f4a"), Color("#4a6350")]}

const MIST_SWITCH := 0.2 # mist'in bu değerine kadar eski sis söner, sonra yenisi belirir
# near / far: sisin başladığı ve en sık olduğu uzaklık (kameradan, m), amount: en sık yerinde ne kadar kapatır; hepsi [izometrik, TPS].
# sun: güneşten kalan, lift: ortam ışığı kaç katına çıkar (sis ışığı her yere dağıtır), sky: gök ne kadar sise karışır
const MIST := {"color": Color(0.33, 0.37, 0.41), "ambient": Color(0.6, 0.72, 0.9), "near": [102.0, 4.0], "far": [131.0, 62.0],
	"amount": [0.96, 0.96], "sun": [0.35, 0.35], "lift": [1.0, 1.0], "sky": 1.0}
const FOREST_MIST := {"color": Color(0.36, 0.385, 0.39), "ambient": Color(0.62, 0.7, 0.76), "near": [101.0, 7.0], "far": [150.0, 85.0],
	"amount": [0.5, 0.9], "sun": [1.0, 0.8], "lift": [1.12, 1.5], "sky": 0.75}
# Sisli Orman: iki yer arasındaki yolun çevresi. [köyden kaç m sonra başlar, tam olur], [manastıra kala], [yolun yanında]
const FOREST := ["Coldharbour", "Sessizlik Manastırı"]
const FOREST_IN := [45.0, 95.0]
const FOREST_OUT := [-45.0, 0.0] # manastır da sisin içinde
const FOREST_SIDE := [70.0, 105.0]
# Hafıza Mahzeni (vault): gökyüzü yok, her şey koyu mavi bir karanlığa gömülür; ışık şamdanlardan
const VAULT_FOG := Color(0.012, 0.022, 0.045)
const VAULT_NEAR := [104.0, 9.0] # [izometrik, TPS]
const VAULT_FAR := [150.0, 58.0]
const VAULT_AMBIENT := Color(0.56, 0.64, 0.84)
const VAULT_AMBIENT_ENERGY := 0.5
const VAULT_SUN := Color(0.68, 0.78, 1.0)
const VAULT_SUN_ENERGY := 0.3

var world: Node3D # planet_world.gd
var mist := 0.0
var mist_shown := 0.0
var mist_kind := MIST
var forest_from := Vector3.UP
var forest_to := Vector3.UP
var vault := false # oyuncu mahzende (planet_act3.gd verir)
var vault_shown := false
var mist_third_person := false
var mist_farther := 0.0 # sis hangi kamera uzaklığına göre ayarlı (planet_camera.gd farther)
var golden := -1.0
var freed := 0.0 # Altın Engizisyoncu'nun mührü kırılınca 1'e gider: altın söner, gri sonbahar döner (planet_inquisition.gd)
var tower := 0.0 # kule ayakta mı (0..1)
var summit := false # oyuncu kulenin tepesinde
var night := 0.0 # veda sahnesinde 1'e gider
var night_shown := 0.0
var moon := Vector3.ZERO # epilog: ay gökte sabit (ışığın geldiği yön); ZERO: ışık kamerayla döner
var tower_at := Vector3.UP
var center := Vector3.UP
var sun_way := Vector3.FORWARD # başkentte güneşin olduğu yan (teğet)
var env: Environment
var sky: ShaderMaterial
var base := {}


func _ready() -> void:
	var places := PlanetStory.load_places()
	center = places[CENTER]
	forest_from = places[FOREST[0]]
	forest_to = places[FOREST[1]]
	sun_way = PlanetMove.tangent(center, places[SUN_SIDE] - center)
	var ortam: WorldEnvironment = world.get_node("Ortam")
	env = ortam.environment.duplicate(true) # dosyadaki (paylaşılan) ortam değişmesin
	ortam.environment = env
	sky = env.sky.sky_material
	world.sky = sky
	for key: String in ENV:
		base[key] = env.get(key)
	base["sun_color"] = world.sun.light_color
	base["sun_energy"] = world.sun.light_energy
	update()


## Güneşin geldiği yön: grilikte verilen (kameraya bağlı) yön, altında gezegene sabit
func sun_from(up: Vector3, gray: Vector3) -> Vector3:
	if moon != Vector3.ZERO:
		return moon
	if golden <= 0.0:
		return gray
	var side := PlanetMove.tangent(up, sun_way)
	var fixed := side * cos(SUN_HEIGHT) + up * sin(SUN_HEIGHT)
	return gray.slerp(fixed, golden).normalized()


## Gökte çizilen güneşin yönü
func disc_from(up: Vector3) -> Vector3:
	return PlanetMove.tangent(up, sun_way) * cos(DISC_HEIGHT) + up * sin(DISC_HEIGHT)


## Oyuncunun yerine göre oran; değiştiyse ortamı, gökyüzünü ve güneşi yenile (planet_world.gd her karede çağırır)
func update() -> void:
	if vault:
		if not vault_shown or mist_third_person != world.camera.third_person:
			apply_vault()
		return
	if vault_shown:
		vault_shown = false
		golden = -1.0 # dışarı çıkıldı: hepsi yeniden kurulsun
	var distance: float = world.player.direction.distance_to(center) * world.planet.radius
	var now := (1.0 - smoothstep(FULL, NONE, distance)) * (1.0 - freed)
	if tower > 0.0:
		var away: float = world.player.direction.distance_to(tower_at) * world.planet.radius
		now = maxf(now, tower * (1.0 - smoothstep(TOWER_FULL, TOWER_NONE, away)))
	var fog := maxf(mist, 0.0)
	if fog == 0.0:
		fog = forest_at(world.player.direction)
		if fog > 0.0:
			mist_kind = FOREST_MIST
	else:
		mist_kind = MIST
	var same := absf(now - golden) < STEP and not (now != golden and now in [0.0, 1.0])
	var same_mist: bool = absf(fog - mist_shown) < STEP * 0.5 and not (fog != mist_shown and fog in [0.0, 1.0]) \
			and (fog == 0.0 or mist_third_person == world.camera.third_person) and mist_farther == world.camera.farther
	var same_night := absf(night - night_shown) < STEP and not (night != night_shown and night in [0.0, 1.0])
	if same and same_mist and same_night:
		return
	golden = now
	for key: String in ENV:
		env.set(key, lerp(base[key], ENV[key], golden))
	for key: String in SKY:
		sky.set_shader_parameter(key, lerp(SKY[key][0], SUMMIT_SKY.get(key, SKY[key][1]) if summit else SKY[key][1], golden))
	var sea: ShaderMaterial = (world.planet.get_node("Deniz") as MeshInstance3D).material_override
	for key: String in SEA:
		sea.set_shader_parameter(key, SEA[key][0].lerp(SEA[key][1], golden))
	world.sun.light_color = base["sun_color"].lerp(SUN_COLOR, golden)
	world.sun.light_energy = lerpf(base["sun_energy"], SUN_ENERGY, golden)
	apply_mist(fog)
	night_shown = night
	if night > 0.0:
		for key: String in NIGHT_SKY:
			sky.set_shader_parameter(key, lerp(sky.get_shader_parameter(key), NIGHT_SKY[key], night))
		env.ambient_light_color = env.ambient_light_color.lerp(NIGHT_AMBIENT, night)
		env.fog_light_color = env.fog_light_color.lerp(NIGHT_FOG, night)
		world.sun.light_color = world.sun.light_color.lerp(NIGHT_SUN, night)
		world.sun.light_energy = lerpf(world.sun.light_energy, MOON[0] if moon != Vector3.ZERO else NIGHT_SUN_ENERGY, night)
		if moon != Vector3.ZERO:
			env.ambient_light_energy = MOON[1]


## Yolun neresinde: 0 dışarıda, 1 Sisli Orman'ın içinde
func forest_at(at: Vector3) -> float:
	var r: float = world.planet.radius
	if at.dot(forest_from) < 0.8:
		return 0.0
	var across := forest_from.cross(forest_to).normalized()
	var along := atan2(at.dot(across.cross(forest_from)), at.dot(forest_from)) * r
	var left := forest_from.angle_to(forest_to) * r - along
	return smoothstep(FOREST_IN[0], FOREST_IN[1], along) * smoothstep(FOREST_OUT[0], FOREST_OUT[1], left) \
			* (1.0 - smoothstep(FOREST_SIDE[0], FOREST_SIDE[1], absf(at.dot(across)) * r))


## golden'a göre ayarlanmış ortamın üstüne sis (amount: 0..1; mist_kind: Act III'ün sisi ya da Sisli Orman'ınki)
func apply_mist(amount: float) -> void:
	mist_shown = amount
	mist_third_person = world.camera.third_person
	mist_farther = world.camera.farther
	var away: float = mist_farther * sqrt(3.0) # kamera dağın dışına çekildiyse aradaki hava sisi koyulaştırmasın
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL if amount < MIST_SWITCH else Environment.FOG_MODE_DEPTH
	env.fog_density = lerpf(base["fog_density"], ENV["fog_density"], maxf(golden, 0.0)) * 104.0 / (104.0 + away) # Godot, sisin türü değişince yoğunluğu 0.01 yapıyor
	env.fog_sky_affect = 0.0
	if amount == 0.0:
		return
	if amount < MIST_SWITCH:
		env.fog_density *= 1.0 - amount / MIST_SWITCH
	else:
		var thick := (amount - MIST_SWITCH) / (1.0 - MIST_SWITCH)
		var kind := 1 if mist_third_person else 0
		env.fog_density = thick * float(mist_kind["amount"][kind])
		env.fog_depth_begin = mist_kind["near"][kind] + away
		env.fog_depth_end = mist_kind["far"][kind] + away
		env.fog_depth_curve = 1.0
		env.fog_light_color = mist_kind["color"]
		env.fog_sky_affect = thick * float(mist_kind["sky"])
	for key: String in ["horizon", "zenith", "cloud_dark", "cloud_light"]:
		sky.set_shader_parameter(key, lerp(SKY[key][0], SKY[key][1], golden).lerp(mist_kind["color"], amount * float(mist_kind["sky"])))
	env.ambient_light_color = env.ambient_light_color.lerp(mist_kind["ambient"], amount)
	env.ambient_light_energy *= lerpf(1.0, mist_kind["lift"][1 if mist_third_person else 0], amount)
	world.sun.light_energy *= lerpf(1.0, mist_kind["sun"][1 if mist_third_person else 0], amount)


func apply_vault() -> void:
	vault_shown = true
	mist_third_person = world.camera.third_person
	var kind := 1 if mist_third_person else 0
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_density = 1.0
	env.fog_depth_begin = VAULT_NEAR[kind]
	env.fog_depth_end = VAULT_FAR[kind]
	env.fog_depth_curve = 1.0
	env.fog_light_color = VAULT_FOG
	env.fog_sky_affect = 1.0
	for key: String in ["horizon", "zenith", "cloud_dark", "cloud_light"]:
		sky.set_shader_parameter(key, VAULT_FOG)
	sky.set_shader_parameter("sun_glow", 0.0)
	env.ambient_light_color = VAULT_AMBIENT
	env.ambient_light_energy = VAULT_AMBIENT_ENERGY
	world.sun.light_color = VAULT_SUN
	world.sun.light_energy = VAULT_SUN_ENERGY
