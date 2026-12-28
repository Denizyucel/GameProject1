// Deneme parkurunun yüzeyi: açık gri taş dokusu (koyu giyimli karakter okunsun) üstünde 1 m'lik ince,
// 5 m'lik kalın çizgiler (adımın boyu gözle ölçülsün).
shader_type spatial;

uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform mat4 to_course; // dünya → parkurun kendi (x, yükseklik, z) uzayı
uniform vec3 tint : source_color = vec3(0.5, 0.49, 0.47);
uniform vec3 line_color : source_color = vec3(0.2, 0.19, 0.18);
uniform float grid = 1.0; // çizgiler çizilsin mi

varying vec3 at;
varying vec3 side;

void vertex() {
	at = (to_course * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	side = abs(mat3(to_course) * mat3(MODEL_MATRIX) * NORMAL);
}

float lines(vec2 p, float every, float wide) {
	vec2 q = abs(fract(p / every - 0.5) - 0.5) * every;
	vec2 soft = fwidth(p);
	vec2 l = 1.0 - smoothstep(vec2(wide), vec2(wide) + soft * 1.5, q);
	return max(l.x, l.y) * clamp(wide * 4.0 / max(soft.x, soft.y), 0.0, 1.0);
}

void fragment() {
	vec2 p = side.y > 0.6 ? at.xz : (side.x > side.z ? at.zy : at.xy);
	vec3 c = texture(stone, p / 3.0).rgb;
	float g = dot(c, vec3(0.333));
	c = mix(vec3(g), c, 0.35) * tint * 3.6;
	if (side.y > 0.6) {
		float l = max(lines(p, 1.0, 0.012) * 0.5, lines(p, 5.0, 0.025) * 0.75) * grid;
		c = mix(c, line_color, l);
	}
	ALBEDO = c;
	ROUGHNESS = 0.92;
}
