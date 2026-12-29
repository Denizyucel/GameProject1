// Gotik sokak lambası (assets/kit/fener.glb; tools/planet/lamp.mjs hazırlar): dökme demir gövde, içten yanan kurşunlu camlar.
// Cam dokunun sarısından tanınır; kurşun çizgiler koyu kaldığı için ışık baklava desenli görünür. Feneri dışındaki sarı lekeler demire döner.
shader_type spatial;
render_mode cull_disabled;
//WALL (planet_materials.gd evlerin kapı fenerlerinde bu satırı #define WALL yapar: camlar u < 2, görüş penceresi açılır)
#include "res://planet/planet_hole.gdshaderinc"

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable; // g: pürüzlülük, b: metal
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 iron : source_color = vec3(0.17, 0.17, 0.18);
uniform vec3 light : source_color = vec3(1.0, 0.56, 0.2);
uniform vec3 core : source_color = vec3(1.0, 0.75, 0.4); // alevin çevresi
uniform float glow = 0.95;
uniform vec2 pane = vec2(2.88, 3.62); // camların alt ve üst kenarı (tabandan, m)

varying float high;

void vertex() {
	high = VERTEX.y;
}

void fragment() {
	vec3 tex = texture(albedo_map, UV).rgb;
	vec3 orm = texture(orm_map, UV).rgb;
	float yellow = smoothstep(0.12, 0.4, tex.r - tex.b);
#ifdef WALL
	if (in_hole(VERTEX, VIEW_MATRIX, INV_VIEW_MATRIX, FRAGCOORD.xy, high)) {
		discard;
	}
	float inside = UV.x < 1.5 ? 1.0 : 0.0;
	float flame = 0.6;
#else
	float inside = smoothstep(pane.x - 0.03, pane.x, high) * (1.0 - smoothstep(pane.y, pane.y + 0.03, high));
	float flame = exp(-pow((high - mix(pane.x, pane.y, 0.42)) / 0.2, 2.0));
#endif
	float glass = yellow * inside;
	ALBEDO = mix(mix(tex * 1.5, iron, yellow), light * 0.25, glass);
	METALLIC = mix(0.35, 0.0, glass);
	ROUGHNESS = mix(clamp(orm.g, 0.45, 0.9), 0.25, glass);
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = 0.8;
	EMISSION = glass * mix(light, core, flame) * glow * (0.55 + 0.75 * flame);
}
