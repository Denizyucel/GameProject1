// Gezegenin gökyüzü: soluk, külrengi bulutlu sonbahar. TPS kamerasında görünür (izometrikte ekranı zemin doldurur).
// Kürede "yukarı" her yerde başka: up'ı planet_world.gd oyuncunun yerine göre verir. Ufuk rengi = sisin rengi.
shader_type sky;

uniform vec3 up = vec3(0.0, 1.0, 0.0);
uniform vec3 horizon : source_color = vec3(0.56, 0.55, 0.52);
uniform vec3 zenith : source_color = vec3(0.2, 0.23, 0.28);
uniform vec3 cloud_dark : source_color = vec3(0.16, 0.17, 0.2);
uniform vec3 cloud_light : source_color = vec3(0.68, 0.64, 0.57);
uniform vec3 sun_from = vec3(0.0, 1.0, 0.0); // güneşe doğru
uniform vec3 sun_tint : source_color = vec3(1.0, 0.82, 0.5);
uniform float sun_glow = 0.0; // 0: güneş bulutların ardında; 1: Güneş Krallığı (planet_light.gd)
uniform float cover = 0.5; // bulutluluk: büyüdükçe açık gök azalır

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y),
		f.z);
}

float fbm(vec3 p) {
	float sum = 0.0;
	float strength = 0.5;
	for (int i = 0; i < 5; i++) {
		sum += noise(p) * strength;
		p = p * 2.03 + 17.1;
		strength *= 0.5;
	}
	return sum;
}

void sky() {
	float height = dot(EYEDIR, up);
	vec3 color = mix(horizon, zenith, smoothstep(0.0, 0.7, height));
	if (!AT_CUBEMAP_PASS && height > 0.0) { // yansımalarda yalnızca renk geçişi yeter
		vec3 p = (EYEDIR - up * height) / (height + 0.18) * 1.6 + up * 4.0; // düz bir bulut tavanı: ufka doğru sıkışır
		float thick = fbm(p + fbm(p * 0.7) * 1.4);
		float light = fbm(p * 1.7 + 9.0);
		vec3 cloud = mix(cloud_dark, cloud_light, smoothstep(0.3, 0.7, light));
		float amount = smoothstep(1.0 - cover - 0.16, 1.0 - cover + 0.2, thick);
		color = mix(color, cloud, amount * smoothstep(0.02, 0.3, height) * 0.85);
	}
	if (sun_glow > 0.0) {
		float near = max(dot(EYEDIR, sun_from), 0.0);
		color += sun_tint * sun_glow * (pow(near, 6.0) * 0.18 + pow(near, 60.0) * 0.4);
		color = mix(color, vec3(1.6, 1.4, 1.05), smoothstep(0.9988, 0.9992, near) * sun_glow);
	}
	COLOR = color;
}
