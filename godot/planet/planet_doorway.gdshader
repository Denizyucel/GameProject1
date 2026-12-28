// Altın Kule'nin açılan kapısının içi (planet_tower.gd): arkasında gerçek bir oda yok. Bakış ışını kapının ötesinde sürdürülür;
// çarptığı yer (yukarı çıkan basamaklar, yan duvarlar) hesaplanıp boyanır, derinlik altın ışığa karışır.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;

uniform float half_width = 3.75; // m
uniform float slope = 0.62; // merdivenin eğimi
uniform float tread = 0.62; // basamağın derinliği (m)
uniform vec3 light : source_color = vec3(1.0, 0.86, 0.55);
uniform vec3 stone : source_color = vec3(0.34, 0.2, 0.085);
varying vec3 spot;
varying vec3 eye;

void vertex() {
	spot = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec3 way = normalize(spot - eye);
	way.z = min(way.z, -0.02);
	float foot = spot.y + 0.6;
	float stairs = foot / max(-slope * way.z - way.y, 0.0001); // merdivenin eğik düzlemine kadar
	float wall = abs(way.x) < 0.001 ? 1e6 : (sign(way.x) * half_width - spot.x) / way.x;
	float t = min(stairs, wall);
	float deep = -way.z * t;
	vec3 hit = spot + way * t;
	vec3 color;
	if (stairs < wall) {
		float at = fract(deep / tread);
		float soft = clamp(fwidth(deep / tread), 0.0, 1.0);
		float nose = mix(smoothstep(0.62, 0.74, at), 0.4, soft); // basamağın burnu ışığı tutar
		color = mix(stone * 0.75, light * 0.8, nose);
	} else {
		float rib = smoothstep(0.0, 0.08, abs(fract(deep / 3.2) - 0.5) - 0.38); // duvardaki payandalar
		color = stone * mix(1.0, 1.7, rib) * (0.7 + 0.05 * clamp(hit.y, 0.0, 9.0));
	}
	float haze = 1.0 - exp(-deep / 15.0);
	ALBEDO = mix(color, light, haze);
}
