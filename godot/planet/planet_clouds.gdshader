// Zirvenin altındaki bulut denizi (planet_summit.gd): küreye oturan bir kubbe, gürültüyle kabartılır ve ağır ağır kayar. Işığı
// kendisi hesaplar: güneşe bakan tepeler altın, çukurlar mor-gri; ufka doğru göğün rengine karışır.
shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_disabled;

uniform sampler3D noise : filter_linear, repeat_enable;
uniform vec3 sun_from = vec3(0.0, 1.0, 0.0); // dünya
uniform vec3 up = vec3(0.0, 1.0, 0.0);
uniform vec3 lit : source_color = vec3(1.0, 0.7, 0.4);
uniform vec3 body : source_color = vec3(0.5, 0.34, 0.27);
uniform vec3 hollow : source_color = vec3(0.13, 0.12, 0.18);
uniform vec3 haze : source_color = vec3(0.55, 0.37, 0.24); // ufuk
uniform float swell = 17.0; // kabarıklık (m)
uniform float middle = 150.0; // bu uzaklıkta sis başlar (m)
uniform float far = 540.0;
varying vec3 spot;
varying float lump;

float billow(vec3 p) { // yuvarlak kabarıklar: gürültünün mutlak değeri
	float sum = 0.0, strength = 0.55;
	for (int i = 0; i < 4; i++) {
		sum += (1.0 - abs(textureLod(noise, p, 0.0).r * 2.0 - 1.0)) * strength;
		p = p * 2.1 + vec3(0.31, 0.17, 0.53);
		strength *= 0.5;
	}
	return sum;
}

vec3 where(vec3 p) {
	return p * 0.0008 + vec3(TIME * 0.0003, TIME * 0.0001, 0.0); // gürültünün bir karesi ~40 m
}

void vertex() {
	lump = billow(where(VERTEX));
	VERTEX += NORMAL * (lump - 0.6) * swell;
	spot = VERTEX;
}

void fragment() {
	vec3 p = where(spot);
	float here = billow(p);
	vec3 s = normalize(sun_from + up * 0.55);
	float toward = billow(p + s * 0.012);
	float light = clamp(0.5 + (here - toward) * 3.4, 0.0, 1.0);
	float top = smoothstep(0.35, 0.85, here);
	vec3 color = mix(hollow, body, top);
	color = mix(color, lit, light * light * (0.35 + 0.65 * top));
	float distance_in = length(spot - CAMERA_POSITION_WORLD);
	if (PROJECTION_MATRIX[3][3] == 1.0) { distance_in = max(distance_in - 90.0, 0.0); }
	ALBEDO = mix(color, haze, smoothstep(middle, far, distance_in));
}
