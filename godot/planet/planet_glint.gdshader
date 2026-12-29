// Pençedeki parıltı (planet_glint.gd): kameraya dönük dört kollu altın yıldız; büyüyüp söner, her şeyin önünde görünür.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

instance uniform float time = 0.0;

void vertex() {
	float grow = sin(clamp(time, 0.0, 1.0) * 3.14159);
	float turn = time * 0.9;
	mat3 eye = mat3(INV_VIEW_MATRIX);
	vec2 corner = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy * (0.35 + 0.65 * grow);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), MODEL_MATRIX[3]);
	VERTEX = eye[0] * corner.x + eye[1] * corner.y;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float arms = max(exp(-abs(p.x) * 26.0) * exp(-abs(p.y) * 2.6), exp(-abs(p.y) * 26.0) * exp(-abs(p.x) * 2.6));
	float core = exp(-dot(p, p) * 26.0);
	float rim = 1.0 - smoothstep(0.75, 1.0, length(p));
	float light = clamp(arms * 1.2 + core, 0.0, 1.0) * rim * sin(clamp(time, 0.0, 1.0) * 3.14159);
	ALBEDO = mix(vec3(1.0, 0.62, 0.12), vec3(1.0, 0.96, 0.8), smoothstep(0.35, 0.9, light));
	ALPHA = light;
}
