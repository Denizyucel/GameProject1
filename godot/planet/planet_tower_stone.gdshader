// Ebediyet Kulesi'nin yaldızlı taşı (planet_tower.gd): büyük, pürüzsüz bloklar, ince derzler. Renk yüksekliğe göre koyu
// bronzdan altına açılır; uzaktan da seçilsin diye biraz kendinden ışır. Derzler ve taşın dokusu uzaklaşınca silinir (titremesin).
shader_type spatial;

uniform float height = 262.0; // bütün kulenin boyu
uniform float lift = 0.0; // parçanın tabanı kulenin tabanından bu kadar yukarıda
uniform vec3 dark : source_color = vec3(0.19, 0.14, 0.09);
uniform vec3 gold : source_color = vec3(0.6, 0.45, 0.24);
uniform vec3 blessed : source_color = vec3(0.95, 0.74, 0.42); // kenarlardaki parıltı
uniform float light = 1.0; // 0: kule yıkılmış, altının ışığı sönmüş (epilog)
uniform vec2 block = vec2(3.0, 1.55); // m
uniform sampler2D stone_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 spot;
varying vec3 side;

void vertex() {
	spot = VERTEX + vec3(0.0, lift, 0.0);
	side = NORMAL;
	vec3 along = abs(NORMAL.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL));
	TANGENT = along;
	BINORMAL = cross(NORMAL, along);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec3 n = normalize(side);
	vec2 uv = abs(n.y) > 0.9 ? spot.xz : vec2(dot(spot, normalize(cross(vec3(0.0, 1.0, 0.0), n))), spot.y);
	vec2 cell = uv / block;
	vec2 wide = fwidth(cell); // kaydırmadan önce: sıra değişen yerde sıçrayıp derzleri noktalıyordu
	cell.x += 0.5 * mod(floor(cell.y), 2.0);
	float near = 1.0 - smoothstep(0.12, 0.5, max(wide.x, wide.y)); // 1: bloklar seçiliyor
	vec2 edge = min(fract(cell), 1.0 - fract(cell)) * block; // derze uzaklık (m)
	float joint = 1.0 - smoothstep(0.02, 0.05 + 0.7 * max(wide.x * block.x, wide.y * block.y), min(edge.x, edge.y));
	float tone = mix(1.0, 0.86 + 0.28 * hash(floor(cell)), near);
	vec3 stone = texture(stone_map, uv / 2.4).rgb;
	float grain = mix(1.0, clamp(dot(stone, vec3(0.333)) / 0.42, 0.55, 1.35), 0.75);

	float high = clamp(spot.y / height, 0.0, 1.0);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float grime = 1.0 - smoothstep(0.0, 5.0, spot.y); // dibi kararmış
	vec3 color = mix(dark, gold, 0.34 + 0.5 * sqrt(high)) * tone * grain;
	color *= 1.0 - 0.5 * joint * near;
	color *= 1.0 - (0.15 + 0.3 * light) * grime;
	ALBEDO = color;
	METALLIC = 0.05 + 0.5 * light;
	ROUGHNESS = clamp(0.38 + 0.25 * grime + 0.2 * (1.0 - grain), 0.2, 0.9);
	NORMAL_MAP = texture(stone_normal, uv / 2.4).rgb;
	NORMAL_MAP_DEPTH = 0.7 * near;
	EMISSION = (color * (0.1 + 0.55 * high) + blessed * rim * 0.09) * light;
}
