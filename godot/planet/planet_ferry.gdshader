// Kayıkçı ve kayığı (planet_boat.gd; modeli tools/planet/ferry.mjs, tek parça ve iskeletsiz). Kayıkçı burada canlanır: ayakları
// yerinde, bedeni ve feneri ağır ağır sallanır, cüppesi dalgalanır, başı look kadar yana döner. Fenerin camları köz gibi yanar.
// Yerler kayığın ölçüsüyle (m): pruva +z, su y = 0.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_map : filter_linear_mipmap_anisotropic, repeat_enable; // G: pürüz, B: metal
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float bright = 1.35; // dokusu gece gibi koyu
uniform float glow = 5.0; // fenerin camı
uniform vec3 lamp_at = vec3(-0.08, 1.5, 2.6);
uniform vec3 ember : source_color = vec3(1.0, 0.45, 0.16);
uniform float look = 0.0; // başın dönüşü (radyan, + sola)
uniform float lit = 0.0; // fener yanıyor mu (su üstüne çıkınca)
uniform float reach = 2.2; // fenerin kayıkta aydınlattığı uzaklık (m)
varying vec3 at;
varying vec3 side; // yüzeyin baktığı yön (kayığın ekseninde)

const float FEET = 0.75; // küpeştenin üstü: bunun altı kayık
const vec2 NECK = vec2(0.02, 2.2); // boynun yeri (x, z)

void vertex() {
	at = VERTEX;
	side = NORMAL;
	float man = smoothstep(1.35, 1.55, VERTEX.z) * smoothstep(FEET, FEET + 0.35, VERTEX.y);
	if (man > 0.0) {
		float turn = look * smoothstep(1.95, 2.25, VERTEX.y);
		vec2 arm = VERTEX.xz - NECK;
		float s = sin(turn);
		float c = cos(turn);
		VERTEX.xz = NECK + vec2(c * arm.x + s * arm.y, c * arm.y - s * arm.x);
		NORMAL.xz = vec2(c * NORMAL.x + s * NORMAL.z, c * NORMAL.z - s * NORMAL.x);
		float high = VERTEX.y - FEET;
		VERTEX.x += (sin(TIME * 0.8) * 0.022 * high + sin(TIME * 1.7 + VERTEX.y * 3.5) * 0.008) * man;
		VERTEX.z += sin(TIME * 0.6 + 1.0) * 0.014 * high * man;
		float lamp = 1.0 - smoothstep(0.2, 0.34, distance(at, lamp_at)); // fener elinden sarkar: kendi başına da sallanır
		VERTEX.x += sin(TIME * 1.5) * 0.03 * lamp * clamp((1.85 - at.y) * 2.0, 0.0, 1.0);
	}
}

void fragment() {
	vec3 color = texture(color_map, UV).rgb;
	vec3 rough = texture(rough_map, UV).rgb;
	float pane = smoothstep(0.12, 0.35, color.r - color.b) * smoothstep(0.35, 0.7, color.r) * (1.0 - smoothstep(0.24, 0.3, distance(at, lamp_at)));
	float wet = 1.0 - smoothstep(0.02, 0.2, at.y); // su çizgisinin üstü ıslak
	ALBEDO = color * bright * mix(1.0, 0.55, wet);
	ROUGHNESS = mix(clamp(rough.g, 0.5, 1.0), 0.5, wet);
	METALLIC = rough.b * 0.5;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	// Fenerin ışığı: kayıkçının sırtına ve arkasındaki kemerlere geçmez
	vec3 way = lamp_at - at;
	float near = length(way);
	float fall = 1.0 - smoothstep(0.0, reach, near);
	float behind = smoothstep(1.7, 2.35, at.z + max(0.0, 0.75 - at.y) * 1.2);
	EMISSION = color * bright * ember * (0.25 + 0.75 * max(dot(normalize(side), way / max(near, 0.01)), 0.0)) * fall * fall * behind * 5.0 * lit;
	EMISSION += ember * pane * glow * mix(0.25, 1.0, lit) * (0.88 + 0.12 * sin(TIME * 9.0) * sin(TIME * 5.3 + 1.0));
}
