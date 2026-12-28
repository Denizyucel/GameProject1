// Yaprak kartları (planet_materials.gd takar; çizimler tools/textures/make_leaves.mjs). Yaprağın arkasından gelen ışık
// geçer (BACKLIGHT), taç alta ve içe doğru koyulaşır, her ağacın tonu biraz farklıdır, rüzgârda hafifçe oynar.
// Uzakta yapraklar küçülünce saydamlık ortalaması düşer ve taç seyrelirdi: saydamlık mipmap'e göre büyütülür.
shader_type spatial;
render_mode cull_disabled; // alpha_to_coverage (yumuşak kenar) ormanda kareye 1.7 ms ekliyordu

uniform sampler2D leaves : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D leaves_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float sway = 0.05; // m
uniform float bright = 1.75;
uniform float vary = 0.35; // ağaçtan ağaca ton farkı

varying float seed;
varying float outer; // yaprağın taçtaki yönü: 1 yukarı, -1 aşağı
varying vec3 at;

float hash(vec3 p) {
	return fract(sin(dot(floor(p), vec3(12.99, 78.23, 37.72))) * 4375.85);
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	seed = hash(origin);
	outer = NORMAL.y;
	at = VERTEX;
	float t = TIME * 1.1 + seed * 30.0;
	float height = smoothstep(0.3, 4.0, VERTEX.y);
	VERTEX.x += (sin(t + VERTEX.y * 0.6) + 0.4 * sin(t * 2.7 + VERTEX.z * 2.0 + UV.x * 3.0)) * sway * height;
	VERTEX.z += (cos(t * 0.8 + VERTEX.x * 0.5) + 0.4 * sin(t * 3.1 + VERTEX.x * 2.0 + UV.y * 3.0)) * sway * height;
}

void fragment() {
	vec4 leaf = texture(leaves, UV);
	float level = textureQueryLod(leaves, UV).x;
	ALPHA = clamp(leaf.a * (1.0 + level * 0.14), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	vec3 col = leaf.rgb * bright;
	// Ton: ağaç başına biraz daha sarı / kızıl, koyu / açık
	col *= mix(vec3(1.0), mix(vec3(0.72, 0.8, 0.85), vec3(1.2, 1.12, 0.95), fract(seed * 7.3)), vary);
	col.g *= 1.0 + (seed - 0.5) * vary * 0.6;
	float clump = fract(sin(dot(floor(at * 1.4 + 20.0), vec3(3.1, 7.7, 5.3))) * 91.7);
	col *= 0.86 + 0.24 * clump;
	col *= mix(0.62, 1.08, smoothstep(-0.7, 0.7, outer)); // taç altı gölgede
	col = mix(vec3(dot(col, vec3(0.3, 0.6, 0.1))), col, 0.85); // biraz soluk: sisli sonbahar
	ALBEDO = col;
	BACKLIGHT = col * 0.6;
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
	// Editörün normalleri taçtan dışa bakar: kartın arkasından bakınca Godot'nun çevirmesini geri al (yumuşak hacim)
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	NORMAL_MAP = texture(leaves_normal, UV).rgb;
	NORMAL_MAP_DEPTH = 0.7;
}
