// X'in başı (planet_tyrant.gd, planet_broken.gd): kendi yüzü ve saçı, üstünde boynundan yukarı tırmanan altın yaldız.
// gilt: yaldızın ne kadarı duruyor (0 hiç, 1 bütün baş); azaldıkça parça parça dökülür, kenarı közlenir. eyes: gözlerdeki altın
// ışık. tears: yanaklardaki ıslak izler. cracks: yaldızın içindeki parlak çatlaklar. ghost: sonda ışığa karışması (0..1).
// Köşe rengi başın dinlenme halindeki yerini tutar (tools/planet/x_head.mjs: FACE_FROM, FACE_SIZE).
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D metal : filter_linear_mipmap_anisotropic;
uniform sampler3D noise : filter_linear, repeat_enable;
uniform vec3 gold : source_color = vec3(0.95, 0.62, 0.2);
uniform vec3 ember : source_color = vec3(1.0, 0.72, 0.3);
uniform vec3 eye_left = vec3(-0.0219, 0.7895, 0.055);
uniform vec3 eye_right = vec3(0.0130, 0.7900, 0.055);
uniform float gilt = 0.0;
uniform float eyes = 0.0;
uniform float tears = 0.0;
uniform float cracks = 0.0;
uniform float ghost = 0.0;

const vec3 FACE_FROM = vec3(-0.14, 0.68, -0.14);
const float FACE_SIZE = 0.28;

varying vec3 spot;

void vertex() {
	spot = FACE_FROM + COLOR.rgb * FACE_SIZE;
}

// Gözün altından çeneye inen ıslak iz
float tear(vec3 eye, float side) {
	float down = (eye.y - 0.004) - spot.y; // gözün altından aşağı (artı)
	float across = spot.x - eye.x - side * 0.05 * down - 0.0012 * sin(down * 260.0);
	float line = 1.0 - smoothstep(0.0011, 0.0026, abs(across));
	return line * smoothstep(0.0, 0.004, down) * (1.0 - smoothstep(0.034 * tears, 0.042 * tears + 0.0001, down)) * step(0.02, spot.z);
}

void fragment() {
	vec4 base = texture(skin, UV);
	vec3 rough = texture(metal, UV).rgb;
	vec3 color = base.rgb;
	NORMAL_MAP = texture(bumps, UV).rgb;
	ROUGHNESS = rough.g;
	METALLIC = rough.b;

	// Yaldız: boyundan yukarı, sağ yanağından şakağına
	float lumps = texture(noise, spot * 5.5 + 0.13).r;
	float fine = texture(noise, spot * 34.0 + 0.4).r;
	float reach = clamp((spot.y - 0.725) / 0.13, 0.0, 1.0) * 0.75 + clamp((spot.x + 0.045) / 0.09, 0.0, 1.0) * 0.5;
	float field = reach + (lumps - 0.5) * 1.1 + (fine - 0.5) * 0.12;
	float cover = gilt * 2.6 - 0.75 - field; // artı: yaldızlı
	float gilded = smoothstep(0.0, 0.03, cover);
	float edge = smoothstep(-0.05, 0.0, cover) * (1.0 - smoothstep(0.0, 0.1, cover)) * step(0.001, gilt);
	float tone = dot(color, vec3(0.35, 0.5, 0.15));
	color = mix(color, gold * (0.45 + tone), gilded);
	METALLIC = mix(METALLIC, 0.85, gilded);
	ROUGHNESS = mix(ROUGHNESS, 0.32 + fine * 0.2, gilded);
	float vein = 1.0 - smoothstep(0.0, 0.03, abs(texture(noise, spot * 14.0 + 3.7).r - 0.5));

	float wet = max(tear(eye_left, -1.0), tear(eye_right, 1.0)) * step(0.001, tears) * (1.0 - gilded * 0.6);
	color = mix(color, color * 0.8 + vec3(0.12, 0.145, 0.175), wet);
	ROUGHNESS = mix(ROUGHNESS, 0.04, wet);
	float front = step(0.03, spot.z);
	float near_eye = min(length((spot - eye_left).xy * vec2(1.0, 1.7)), length((spot - eye_right).xy * vec2(1.0, 1.7)));
	float iris = (1.0 - smoothstep(0.0015, 0.0052, near_eye)) * front;

	ALBEDO = color;
	EMISSION = ember * (edge * 0.8 + vein * gilded * cracks * 2.2 + iris * eyes * 1.6) + gold * gilded * 0.06;
	if (ghost > 0.0) {
		float grain = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
		float left = mix(clamp((lumps - 0.5) * 2.0 + 0.5, 0.0, 1.0), grain, 0.3) - ghost * 1.02;
		if (left < 0.0) {
			discard;
		}
		EMISSION += vec3(0.5, 0.76, 1.0) * (ghost * 0.12 + 0.55 * (1.0 - smoothstep(0.0, 0.08, left)));
	}
}
