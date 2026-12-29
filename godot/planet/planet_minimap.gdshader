// Gezegenin küçük haritasının zemini (planet_minimap.gd). Her piksel karakterin çevresindeki bir noktadır: haritanın
// sağı / ilerisi boyunca metre olarak kaydırılır, küreye geri oturtulur ve arazi verisinden (zemin türü, yükseklik)
// boyanır. Hesap ekran kartında yapıldığı için her karede yenilenir, önceden resim hazırlamak gerekmez.
shader_type canvas_item;

uniform sampler2DArray kinds : filter_nearest, repeat_disable; // küp yüzü başına zemin türü (planet.gd types)
uniform sampler2DArray heights : filter_nearest, repeat_disable; // küp yüzü başına yükseklik (m)
uniform vec3 palette[12];
uniform vec3 sea_color = vec3(0.09, 0.14, 0.18);
uniform vec3 up = vec3(0.0, 1.0, 0.0);
uniform vec3 right = vec3(1.0, 0.0, 0.0);
uniform vec3 ahead = vec3(0.0, 0.0, 1.0);
uniform float radius = 1250.0;
uniform float grid = 384.0;
uniform float metres = 110.0; // haritanın çapı
uniform float opacity = 0.92;

// planet.gd grid_pos'un aynısı: yön → (yüz, sütun, satır)
vec3 grid_pos(vec3 d) {
	vec3 a = abs(d);
	float face;
	vec2 t;
	if (a.x >= a.y && a.x >= a.z) {
		face = d.x > 0.0 ? 0.0 : 1.0;
		t = vec2(d.x > 0.0 ? -d.z : d.z, d.y) / a.x;
	} else if (a.y >= a.z) {
		face = d.y > 0.0 ? 2.0 : 3.0;
		t = vec2(d.x, d.y > 0.0 ? -d.z : d.z) / a.y;
	} else {
		face = d.z > 0.0 ? 4.0 : 5.0;
		t = vec2(d.z > 0.0 ? d.x : -d.x, d.y) / a.z;
	}
	return vec3(face, clamp((atan(t) * 4.0 / PI + 1.0) * 0.5 * grid, vec2(0.0), vec2(grid - 0.001)));
}

float height_at(vec2 m) {
	vec3 g = grid_pos(normalize(up * radius + right * m.x + ahead * m.y));
	ivec2 c = ivec2(g.yz);
	vec2 f = fract(g.yz);
	int face = int(g.x);
	return mix(
		mix(texelFetch(heights, ivec3(c, face), 0).r, texelFetch(heights, ivec3(c + ivec2(1, 0), face), 0).r, f.x),
		mix(texelFetch(heights, ivec3(c + ivec2(0, 1), face), 0).r, texelFetch(heights, ivec3(c + ivec2(1, 1), face), 0).r, f.x), f.y);
}

vec3 kind_color(ivec3 at) {
	return palette[clamp(int(texelFetch(kinds, at, 0).r * 255.0 + 0.5), 0, 11)];
}

uniform float cave = 0.0; // 1: Hafıza Mahzeni, zemin yerine düz karanlık
uniform vec3 cave_color = vec3(0.07, 0.09, 0.14);

void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.0, -1.0); // yukarı = ileri
	float away = length(p) * 2.0;
	vec2 m = p * metres;
	vec3 g = grid_pos(normalize(up * radius + right * m.x + ahead * m.y));
	ivec2 c = ivec2(g.yz);
	vec2 f = fract(g.yz);
	int face = int(g.x);
	vec3 color = mix(
		mix(kind_color(ivec3(c, face)), kind_color(ivec3(c + ivec2(1, 0), face)), f.x),
		mix(kind_color(ivec3(c + ivec2(0, 1), face)), kind_color(ivec3(c + ivec2(1, 1), face)), f.x), f.y);
	// Yamaç gölgesi: ışık haritanın sol üstünden
	float h = height_at(m);
	float slope = (h - height_at(m + vec2(-4.0, 4.0))) / 5.66;
	color *= clamp(1.0 - slope * 1.1, 0.55, 1.45);
	color = mix(sea_color, color, smoothstep(0.0, 0.3, h));
	color *= 1.0 - 0.35 * smoothstep(0.7, 1.0, away); // kenara doğru kararır
	color = mix(color, cave_color, cave);
	COLOR = vec4(color, opacity * (1.0 - smoothstep(0.975, 0.99, away)));
}
