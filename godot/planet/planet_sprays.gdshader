// Ağaçların sürgün kartları (tools/planet/trees.mjs; çizimler tools/textures/make_leaves.mjs dl*; planet_materials.gd takar).
// planet_leaves.gdshader'dan (çalı, çit, yerdeki yaprak) farkları:
//   derinlik: UV2.x sürgünün taçtaki yeri (0 içi, 1 dış yüzü): içerisi koyu, dışı aydınlık; taç dolgun görünür
//   kart yandan bakınca bir çizgiye dönüyordu: yandan görünen kart silinir (faded_edge)
//   rüzgâr: sürgünün sapı durur, ucu oynar
//   görüş penceresi (planet_hole.gdshaderinc): karakterle kamera arasındaki yapraklar noktalı silinir; TPS'te kameranın dibindekiler de
// FAR (planet_materials.gd FAR): 34 m'den uzaktaki sade ağaçlar; pencere, kabartma ve arkadan gelen ışık yok (sık ormanda 2 ms)
shader_type spatial;
render_mode cull_disabled;
//MODE

#ifdef FAR
uniform sampler2D leaves : source_color, filter_linear_mipmap, repeat_disable;
#else
uniform sampler2D leaves : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D leaves_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
#include "res://planet/planet_hole.gdshaderinc"
#endif
uniform float sway = 0.09; // sürgünün ucunda (m)
uniform float bright = 1.7;
uniform float vary = 0.4; // ağaçtan ağaca ton farkı
uniform float inside = 0.34; // tacın içinin parlaklığı
uniform float cutoff = 0.45;

varying float seed;
varying float outer;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	seed = fract(sin(dot(floor(origin), vec3(12.99, 78.23, 37.72))) * 4375.85);
	outer = NORMAL.y;
	float t = TIME * 1.3 + seed * 30.0 + UV2.y * 6.0;
	float tip = 1.0 - UV.y;
	float gust = 0.6 + 0.4 * sin(TIME * 0.37 + seed * 9.0);
	VERTEX += vec3(sin(t), 0.5 * sin(t * 1.7 + 1.0), cos(t * 0.83)) * sway * gust * (0.25 + tip) * smoothstep(0.4, 3.0, VERTEX.y);
}

void fragment() {
	vec4 leaf = texture(leaves, UV);
	float level = textureQueryLod(leaves, UV).x;
	// Kartın gerçek yüzü (komşu piksellerden) bakış yönüne ne kadar dik
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	float edge = abs(dot(face, PROJECTION_MATRIX[3][3] > 0.5 ? vec3(0.0, 0.0, 1.0) : VIEW));
	ALPHA = clamp(leaf.a * (1.0 + level * 0.16), 0.0, 1.0) * smoothstep(0.06, 0.24, edge);
	ALPHA_SCISSOR_THRESHOLD = cutoff;
#ifndef FAR
	if (in_hole(VERTEX, VIEW_MATRIX, INV_VIEW_MATRIX, FRAGCOORD.xy, 1.0)) {
		discard;
	}
#endif
	vec3 col = leaf.rgb * bright;
	col *= mix(vec3(1.0), mix(vec3(0.7, 0.8, 0.85), vec3(1.2, 1.12, 0.95), fract(seed * 7.3)), vary);
	col.g *= 1.0 + (seed - 0.5) * vary * 0.6;
	col *= 0.84 + 0.3 * UV2.y;
	col *= mix(inside, 1.05, smoothstep(0.25, 0.95, UV2.x)) * mix(0.66, 1.08, smoothstep(-0.7, 0.7, outer));
	col = mix(vec3(dot(col, vec3(0.3, 0.6, 0.1))), col, 0.85); // biraz soluk: sisli sonbahar
	ALBEDO = col;
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL; // normaller taçtan dışa bakar: Godot'nun çevirmesini geri al
	}
#ifdef FAR
	ALBEDO *= 1.12; // arkadan geçen ışığın yerine
#else
	BACKLIGHT = col * 0.55 * UV2.x;
	NORMAL_MAP = texture(leaves_normal, UV).rgb;
	NORMAL_MAP_DEPTH = 0.8;
#endif
}
