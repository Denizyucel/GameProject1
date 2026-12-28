// Porsuk, çalı ve kayın çitinin içi (yewCore, bushCore, beechCore): editörde düz renkli bir gövdeydi. Üstüne aynı bitkinin
// yaprak çizimi üç yönden yansıtılır (triplanar: UV yerine konumdan, dikişsiz), altta koyu bir kat, üstte açık bir kat.
shader_type spatial;

uniform sampler2D leaves : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leaves_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 inside = vec3(0.01, 0.02, 0.01); // yaprakların arasından görünen koyu iç
uniform float bright = 1.75;
uniform float size = 1.0; // çizimin ortasındaki dolu kısmın boyu (m)

varying vec3 at;
varying vec3 facing;
varying float seed;

void vertex() {
	at = VERTEX;
	facing = NORMAL;
	seed = fract(dot(floor(MODEL_MATRIX[3].xyz), vec3(0.137, 0.291, 0.553)));
}

// Çizimin yalnızca dolu orta kısmı (0.24 - 0.76), aynalanarak döşenir (yerler sin ile kaydırılır: ayna deseni göze batmasın)
vec2 inner(vec2 p) {
	return 0.24 + 0.52 * abs(fract(p * 0.5) * 2.0 - 1.0);
}

vec4 layer(vec3 p, vec3 k, vec2 dx1, vec2 dy1) {
	vec4 c = textureGrad(leaves, inner(p.zy), dx1, dy1) * k.x;
	c += textureGrad(leaves, inner(p.xz), dx1, dy1) * k.y;
	c += textureGrad(leaves, inner(p.xy), dx1, dy1) * k.z;
	return c;
}

void fragment() {
	vec3 k = pow(abs(normalize(facing)), vec3(6.0));
	k /= k.x + k.y + k.z;
	float px = max(length(dFdx(at)), length(dFdy(at))) / size * 0.52;
	vec4 back = layer(at / size + 0.37 + sin(at.yzx * 1.9) * 0.22, k, vec2(px, 0.0), vec2(0.0, px));
	vec4 front = layer(at.zyx / size * 0.83 + 0.11 + sin(at.xzy * 2.3 + 1.0) * 0.25, k.zyx, vec2(px, 0.0), vec2(0.0, px));
	vec3 col = mix(inside, back.rgb * 0.8, smoothstep(0.3, 0.6, back.a));
	float top = smoothstep(0.35, 0.65, front.a);
	col = mix(col, front.rgb * bright, top);
	col *= mix(0.5, 1.1, smoothstep(-0.8, 0.8, normalize(facing).y)) * (0.85 + 0.3 * seed);
	ALBEDO = col;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	AO = mix(0.65, 1.0, max(top, smoothstep(0.3, 0.6, back.a) * 0.5));
	AO_LIGHT_AFFECT = 0.6;
}
