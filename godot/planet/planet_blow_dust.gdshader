// Darbe tozu (planet_blows.gd): her kopya bir toz öbeği; açılır, yavaşlar, söner. Kopyanın dönüşümü sayı taşır (planet_blow_sparks.gdshader'daki gibi).
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, skip_vertex_transform, shadows_disabled;

uniform float now;
uniform vec3 color : source_color = vec3(0.47, 0.42, 0.35);

varying float age;
varying float seed;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5);
}

float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	vec3 throw = MODEL_MATRIX[0].xyz, up = MODEL_MATRIX[1].xyz, facts = MODEL_MATRIX[2].xyz;
	age = facts.y > 0.0 ? (now - facts.x) / facts.y : 2.0;
	seed = INSTANCE_CUSTOM.r;
	float gone = 1.0 - pow(1.0 - clamp(age, 0.0, 1.0), 3.0); // hızlı açılır, sonra durur
	vec3 at = MODEL_MATRIX[3].xyz + throw * gone + up * 0.25 * age;
	float size = facts.z * mix(0.35, 1.25, gone);
	float turn = seed * 6.28 + age * (INSTANCE_CUSTOM.g - 0.5) * 1.5;
	vec2 corner = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy;
	vec3 eye = (VIEW_MATRIX * vec4(at, 1.0)).xyz + vec3(corner * size, 0.0);
	VERTEX = age >= 0.0 && age < 1.0 ? eye : vec3(0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float puff = 1.0 - smoothstep(0.25, 1.0, length(p));
	float grain = noise(UV * 4.0 + seed * 37.0) * 0.65 + noise(UV * 9.0 + seed * 71.0) * 0.35;
	ALBEDO = color * (0.85 + grain * 0.35);
	ALPHA = clamp(puff * smoothstep(0.2, 0.75, grain + puff * 0.35), 0.0, 1.0) * 0.5 * (1.0 - smoothstep(0.35, 1.0, age));
}
