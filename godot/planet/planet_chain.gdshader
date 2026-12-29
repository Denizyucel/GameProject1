// Kutsayan'dan kutsadığı düşmana uzanan altın ışık zinciri (planet_blesser.gd). Düz bir şerit: ortası sarkar, hep kameraya
// döner; halkalar (bir yandan, bir önden görünen) burada çizilir ve düşmana doğru akar.
// Şerit modelin y'si boyunca -0.5 (Kutsayan) .. 0.5 (düşman).
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform;

uniform vec3 color : source_color = vec3(1.0, 0.74, 0.27);
uniform float width = 0.2; // m
uniform float link = 0.24; // bir halkanın boyu (m)
uniform float sag = 0.45; // ortasının sarkması (m)
instance uniform float strength = 1.0;
varying float along;
varying float span;

void vertex() {
	vec3 a = (MODEL_MATRIX * vec4(0.0, -0.5, 0.0, 1.0)).xyz;
	vec3 b = (MODEL_MATRIX * vec4(0.0, 0.5, 0.0, 1.0)).xyz;
	float v = VERTEX.y + 0.5;
	vec3 p = mix(a, b, v);
	p -= normalize(p) * sag * 4.0 * v * (1.0 - v); // aşağısı gezegenin merkezi
	vec3 view = PROJECTION_MATRIX[3][3] == 1.0 ? INV_VIEW_MATRIX[2].xyz : normalize(INV_VIEW_MATRIX[3].xyz - p);
	p += normalize(cross(normalize(b - a), view)) * VERTEX.x * width;
	span = length(b - a);
	along = v * span;
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float u = UV.x * 2.0 - 1.0;
	float w = along / link - TIME * 1.6;
	float f = fract(w) * 2.0 - 1.0;
	float ring = smoothstep(0.32, 0.05, abs(length(vec2(u / 0.78, f * 0.92)) - 0.78));
	float edge = smoothstep(0.34, 0.08, abs(u)) * smoothstep(1.0, 0.8, abs(f));
	float shape = mod(floor(w), 2.0) < 1.0 ? ring : edge;
	float haze = exp(-u * u * 5.0) * 0.18;
	float pulse = 0.75 + 0.25 * sin(along * 1.4 - TIME * 5.0);
	float ends = smoothstep(0.0, 0.5, along) * smoothstep(0.0, 0.4, span - along);
	ALBEDO = color * (shape * pulse + haze) * ends * strength;
}
