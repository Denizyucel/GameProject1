// Meydan çeşmesinin suyu (planet_materials.gd fountain_water; şekli tools/planet/landmarks.mjs). Havuz: koyu, göğü yansıtan durgun su;
// dört oluğun döküldüğü yerden halkalar yayılır. FALLING: oluktan dökülen su, saydam ve aşağı akan çizgili.
shader_type spatial;
render_mode cull_back;
//MODE
#include "res://planet/planet_hole.gdshaderinc"

uniform sampler3D noise_cube : filter_linear, repeat_enable;
uniform vec3 deep : source_color = vec3(0.17, 0.22, 0.2);
uniform float fall = 0.98; // suyun döküldüğü yerin ortaya uzaklığı (m; statues.mjs FOUNTAIN)

varying vec3 at;

float vn(vec3 x) {
	return textureLod(noise_cube, (x + 0.5) / 32.0, 0.0).r;
}

void vertex() {
	at = VERTEX;
}

#ifndef FALLING
// Yüzeyin yüksekliği: dört dökülme yerinden yayılan halkalar + hafif kıpırtı
float wave(vec2 p) {
	float h = 0.0;
	vec2 q = abs(p.x) > abs(p.y) ? vec2(abs(p.x), p.y) : vec2(abs(p.y), p.x); // dört oluk eşit: en yakınınki yeter
	float d = length(q - vec2(fall, 0.0));
	h += sin(d * 46.0 - TIME * 13.0) * exp(-d * 4.5) * 0.008;
	h += (vn(vec3(p * 5.0, TIME * 1.3)) - 0.5) * 0.008;
	return h;
}
#endif

void fragment() {
	if (in_hole(VERTEX, VIEW_MATRIX, INV_VIEW_MATRIX, FRAGCOORD.xy, at.y)) {
		discard;
	}
#ifdef FALLING
	float flow = vn(vec3(UV.x * 9.0, UV.y * 7.0 - TIME * 16.0, 3.0));
	ALBEDO = vec3(0.62, 0.68, 0.7);
	ALPHA = 0.16 + 0.45 * smoothstep(0.35, 0.75, flow);
	ROUGHNESS = 0.12;
#else
	float e = 0.02;
	float h = wave(at.xz);
	vec3 n = normalize(vec3(h - wave(at.xz + vec2(e, 0.0)), e, h - wave(at.xz + vec2(0.0, e))));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	vec2 q = abs(at.x) > abs(at.z) ? vec2(abs(at.x), at.z) : vec2(abs(at.z), at.x);
	float foam = smoothstep(0.17, 0.03, length(q - vec2(fall, 0.0))) * smoothstep(0.35, 0.7, vn(vec3(at.xz * 22.0, TIME * 9.0)));
	ALBEDO = mix(deep, vec3(0.6, 0.65, 0.66), foam * 0.7);
	ROUGHNESS = mix(0.06, 0.6, foam);
	SPECULAR = 0.3;
#endif
}
