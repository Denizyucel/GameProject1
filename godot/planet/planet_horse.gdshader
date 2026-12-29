// Köz atının yüzeyi: simsiyah post, demir takımlar, çatlaklarda yanan köz. Köz dokuda kırmızıyla boyalı (mavisi ve yeşili az olan yerler):
// orası ışır, korda gezen sıcaklık gibi ağır ağır parlayıp söner (noise). heat: ne kadar yandığı (koşarken harlanır, sönükken 0).
// Yele, kuyruk ve yırtık örtü rüzgârda oynar: köşe renginin kırmızısı ne kadar serbest olduğu (tools/planet/ember_horse.mjs loose);
// gust rüzgârın gücü, wind geçen zamanı (hızla hızlanır; planet_horse.gd verir). İki yüzü de çizilir: örtü ve yele tek katlı.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_map : filter_linear_mipmap; // yeşil: pürüz, mavi: metal
uniform sampler3D noise : repeat_enable, filter_linear;
uniform float heat = 1.0;
uniform float wind = 0.0;
uniform float gust = 0.15;
uniform float light = 2.7; // dokusu çok koyu: gri göğün altında kasları seçilsin
uniform float bone_light = 1.0; // yüzündeki kemik bembeyaz
uniform vec3 ember_low : source_color = vec3(0.85, 0.09, 0.02);
uniform vec3 ember_high : source_color = vec3(1.0, 0.5, 0.14);

varying vec3 body; // modelin kendi içindeki yeri: gürültü atla birlikte gider

void vertex() {
	body = VERTEX;
	float loose = COLOR.r;
	float wave = sin(wind * 2.0 + VERTEX.z * 13.0 + VERTEX.y * 7.0) + 0.5 * sin(wind * 3.7 + VERTEX.z * 23.0 - VERTEX.y * 11.0);
	VERTEX += vec3(wave * 0.022, sin(wind * 2.6 + VERTEX.z * 17.0) * 0.014, 0.0) * loose * loose * gust;
}

void fragment() {
	vec3 color = texture(albedo_map, UV).rgb;
	vec3 orm = texture(orm_map, UV).rgb;
	float ember = smoothstep(0.02, 0.3, color.r - max(color.g, color.b) * 1.25);
	float flow = texture(noise, body * 1.9 + vec3(0.0, -TIME * 0.035, TIME * 0.02)).r;
	float glow = ember * heat * mix(0.35, 1.5, smoothstep(0.3, 0.72, flow));
	float pale = smoothstep(0.25, 0.6, min(color.g, color.b));
	ALBEDO = color * mix(light, bone_light, pale) * mix(1.0, 0.25, ember);
	EMISSION = mix(ember_low, ember_high, clamp(glow * color.r * 1.3, 0.0, 1.0)) * glow * 2.2;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	ROUGHNESS = clamp(orm.g, 0.35, 1.0);
	METALLIC = orm.b * 0.7;
	SPECULAR = 0.45;
}
