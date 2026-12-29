// Yıldızlar (planet_stars.gd): her yıldız kameraya bakan küçük bir kare. Sahneye bir gök kubbesi değil, tek tek kareler çizilir:
// gökyüzünün kendi gölgelendiricisi (planet_sky.gdshader) her değişmede yansımaları yeniden hesaplatıyor, bu hesaplatmaz.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float amount = 0.0; // 0..1: kaç yıldız yanıyor
uniform float power = 1.0;

varying flat vec4 star; // eşik, evre, renk, parlaklık

void vertex() {
	star = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float r = length(at);
	float core = exp(-r * r * 26.0) + 0.16 * exp(-r * r * 5.0);
	float cross = exp(-abs(at.x) * 26.0) * exp(-abs(at.y) * 4.5) + exp(-abs(at.y) * 26.0) * exp(-abs(at.x) * 4.5);
	float on = smoothstep(star.x, star.x + 0.05, amount);
	float born = on * (1.0 - smoothstep(star.x + 0.05, star.x + 0.16, amount)); // yeni yanan bir an daha parlak
	float twinkle = 0.78 + 0.22 * sin(TIME * (1.1 + star.y * 2.3) + star.y * 40.0);
	vec3 tint = mix(vec3(0.5, 0.72, 1.0), vec3(1.0, 0.94, 0.86), star.z);
	ALBEDO = tint * (core + cross * 0.5 * smoothstep(0.75, 1.0, star.w)) * star.w * on * (twinkle + born * 1.5) * power * smoothstep(1.0, 0.8, r);
}
