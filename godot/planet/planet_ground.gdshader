// Gezegenin zemini: editörün (Neogotik Gezegen) groundMat'ının aynısı.
// Köşe rengi (zemin türü) üstüne dünya konumuna göre 3 katlı gürültü (renk %80-120), arnavut kaldırımında sık ve
// taş döşemede seyrek taş derzleri, yapraklı zeminlerde turuncu yaprak benekleri. UV2.x = döşeme deseni (1 kaldırım,
// 2 taş döşeme), UV2.y = yaprak beneği oranı (planet.gd GROUND).
shader_type spatial;
render_mode cull_disabled;

varying vec3 world_pos;
varying float paving;
varying float leaves;

float h3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vn(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	paving = UV2.x;
	leaves = UV2.y;
}

void fragment() {
	vec3 color = to_linear(COLOR.rgb);
	float nz = vn(world_pos * 0.3) * 0.5 + vn(world_pos * 1.25) * 0.3 + vn(world_pos * 4.0) * 0.2;
	color *= 0.8 + 0.4 * nz;
	float cob = clamp(1.0 - abs(paving - 1.0), 0.0, 1.0);
	float flag = clamp(paving - 1.0, 0.0, 1.0);
	if (cob > 0.02) {
		vec3 q = fract(world_pos * 1.7) - 0.5;
		float g = smoothstep(0.33, 0.47, max(abs(q.x), max(abs(q.y), abs(q.z))));
		color *= 1.0 - g * 0.55 * cob;
	}
	if (flag > 0.02) {
		vec3 q = fract(world_pos * 0.62) - 0.5;
		float g = smoothstep(0.43, 0.49, max(abs(q.x), max(abs(q.y), abs(q.z))));
		color *= 1.0 - g * 0.5 * flag;
	}
	float speck = step(0.8, h3(floor(world_pos * 2.6))) * leaves;
	color = mix(color, vec3(0.62, 0.27, 0.08) + 0.18 * h3(floor(world_pos * 2.6) + 3.0), speck * 0.75);
	ALBEDO = color;
	ROUGHNESS = 0.95;
}
