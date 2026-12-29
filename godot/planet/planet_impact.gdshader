// Kılıcın değdiği yer (planet_impact.gd): kameraya dönük kare, kılıcın gittiği yöne (way) çevrili. Önce beyaz bir çakış ve ışınlar, ardından ince,
// kavisli kesik: kemik beyazından köze söner (Ruh Kıran'ın renkleri). Ağır darbede (power) bir de açılan halka.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

instance uniform float time = 1.0;
instance uniform vec3 way = vec3(1.0, 0.0, 0.0);
instance uniform float power = 0.0;
instance uniform float width = 1.0;
instance uniform float chance = 0.0;

void vertex() {
	mat3 eye = mat3(INV_VIEW_MATRIX);
	vec2 along = vec2(dot(way, eye[0]), dot(way, eye[1]));
	along = length(along) > 0.05 ? normalize(along) : vec2(1.0, 0.0);
	vec2 corner = (along * VERTEX.x + vec2(-along.y, along.x) * VERTEX.y) * width;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(1, 0, 0, 0), vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), MODEL_MATRIX[3]);
	VERTEX = time < 1.0 ? eye[0] * corner.x + eye[1] * corner.y : vec3(0.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p), turn = atan(p.y, p.x);
	// Kesik: kılıcın gittiği yönde hızla uzar, sonra arkadan incelerek söner
	float head = smoothstep(0.0, 0.16, time) * 2.0 - 1.0;
	float tail = smoothstep(0.35, 1.0, time) * 1.7 - 1.0;
	float body = max(1.0 - p.x * p.x / 0.86, 0.0);
	float thick = 0.055 * body * sqrt(body) * (1.0 - time * 0.75) * (0.8 + 0.5 * power);
	float off = abs(p.y + 0.16 * p.x * p.x - 0.03);
	float shown = smoothstep(head + 0.08, head - 0.08, p.x) * smoothstep(tail - 0.15, tail + 0.15, p.x);
	float cut = smoothstep(thick, thick * 0.35, off) * shown;
	float halo = exp(-off * off * 260.0) * body * shown * (1.0 - time);
	// Çakış: ilk anda tam, hemen söner
	float flash = pow(max(1.0 - time * 3.2, 0.0), 1.4);
	float rays = pow(abs(cos(turn * 3.5 + chance * 6.28)), 22.0) + 0.7 * pow(abs(cos(turn * 2.5 + chance * 17.0)), 34.0);
	float star = flash * (exp(-r * r * 30.0) * 1.3 + rays * exp(-r * (6.5 - 2.0 * power)) * 0.9);
	float edge = 0.18 + 0.7 * sqrt(min(time * 2.4, 1.0));
	float ring = max(power - 0.6, 0.0) * exp(-pow((r - edge) * 20.0, 2.0)) * pow(max(1.0 - time * 2.6, 0.0), 1.5) * (0.35 + rays); // kopuk kopuk
	float rim = 1.0 - smoothstep(0.86, 1.0, r);
	vec3 white = vec3(1.0, 0.95, 0.84), ember = vec3(1.0, 0.34, 0.07);
	vec3 light = white * star * 1.5 + mix(white * 1.3, ember, smoothstep(0.2, 0.75, time)) * cut + ember * halo * 0.55 + mix(white, ember, 0.45) * ring;
	ALBEDO = light * rim;
	ALPHA = clamp(cut * 0.9 + star * 0.5 + ring * 0.3, 0.0, 1.0) * rim;
}
