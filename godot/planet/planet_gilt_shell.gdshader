// Altın atın kabuğu (planet_gilt_horse.gd; modeli tools/planet/gilt_horse.mjs). Vuruldukça parçaların arası çatlar (crack), çatlaklardan mavi
// ruh sızar. broken: kırılalı kaç saniye oldu (eksi: sağlam): her parça dışarı savrulur, döner, yere düşer, orada küçülüp yok olur.
// Köşenin UV'si ile UV2'si: parçasının ortası (x, y, z) ve parçanın kenarına uzaklığı (m). Rengi: açıklığı (girintide 0'a iner).
shader_type spatial;
render_mode cull_disabled;

uniform sampler3D noise : filter_linear, repeat_enable;
uniform vec3 gold : source_color = vec3(0.93, 0.66, 0.27);
uniform vec3 deep : source_color = vec3(0.5, 0.27, 0.08); // çukurlar ve iç yüz
uniform vec3 soul : source_color = vec3(0.27, 0.6, 1.0);
uniform float crack = 0.0; // 0..1
uniform float flash = 0.0; // vurulunca
uniform float broken = -1.0; // sn
uniform vec3 blow = vec3(0.0, 0.6, 1.0); // son vuruşun değdiği yer (modelde)
uniform float ground = -1.188;

varying vec3 at;
varying float piece;
varying float open_air; // girintide 0, açıkta 1

float dice(vec3 p, float k) {
	return fract(sin(dot(floor(p * 512.0), vec3(12.9898, 78.233, 37.719)) + k * 17.13) * 43758.5453);
}

mat3 spin(vec3 axis, float angle) {
	float s = sin(angle), c = cos(angle), o = 1.0 - c;
	return mat3(
		vec3(o * axis.x * axis.x + c, o * axis.x * axis.y + axis.z * s, o * axis.z * axis.x - axis.y * s),
		vec3(o * axis.x * axis.y - axis.z * s, o * axis.y * axis.y + c, o * axis.y * axis.z + axis.x * s),
		vec3(o * axis.z * axis.x + axis.y * s, o * axis.y * axis.z - axis.x * s, o * axis.z * axis.z + c));
}

void vertex() {
	at = VERTEX;
	open_air = COLOR.r * (0.72 + 0.28 * NORMAL.y);
	vec3 middle = vec3(UV, UV2.x);
	piece = dice(middle, 0.0);
	if (broken >= 0.0) {
		float a = dice(middle, 1.0), b = dice(middle, 2.0);
		float high = middle.y - ground;
		float t = max(broken - distance(middle, blow) * 0.07 - a * 0.05, 0.0); // vurulan yerden yayılır
		vec3 out_way = normalize(vec3(middle.x * 3.0, 0.25, middle.z - blow.z) + (vec3(a, b, piece) - 0.5) * 0.9);
		float strong = high < 0.12 ? 0.25 : 1.0; // yerdeki göl yerinde dağılır
		vec3 speed = (out_way * (0.9 + 1.9 * b) + vec3(0.0, 0.5 + 1.5 * a, 0.0)) * strong;
		float land = (speed.y + sqrt(speed.y * speed.y + 19.6 * max(high - 0.03, 0.0))) / 9.8; // yere değdiği an
		float air = min(t, land);
		vec3 moved = middle + speed * air - vec3(0.0, 4.9 * air * air, 0.0);
		mat3 turned = spin(normalize(vec3(a - 0.5, 0.2, b - 0.5)), air * (3.0 + 7.0 * piece) * strong);
		float left = 1.0 - smoothstep(land + 1.0 + a, land + 2.0 + a, t);
		VERTEX = moved + turned * (VERTEX - middle) * left;
		NORMAL = turned * NORMAL;
	}
}

void fragment() {
	float lumps = texture(noise, at * vec3(1.6, 0.55, 1.6)).r - 0.5; // aşağı akmış altının izleri
	float fine = texture(noise, at * vec3(5.0, 1.8, 5.0) + 0.31).r - 0.5;
	vec3 slope = vec3(
		texture(noise, at * vec3(3.0, 1.0, 3.0) + 0.13).r - 0.5,
		texture(noise, at * vec3(3.0, 1.0, 3.0) + 0.57).r - 0.5,
		texture(noise, at * vec3(3.0, 1.0, 3.0) + 0.83).r - 0.5);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(slope * 0.55, 0.0)).xyz);
	float hollow = 1.0 - smoothstep(0.2, 0.75, open_air);
	ALBEDO = mix(gold, deep, clamp(0.05 - lumps * 0.7 - fine * 0.45 + hollow * 0.75, 0.0, 0.92)) * mix(1.0, 0.45, hollow);
	AO = mix(1.0, 0.35, hollow);
	METALLIC = 0.85;
	ROUGHNESS = clamp(0.34 + fine * 0.35 - lumps * 0.2, 0.2, 0.6);
	EMISSION = gold * gold * (0.05 * (1.0 - hollow) + flash * 0.5);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		ALBEDO = deep * 0.7;
		METALLIC = 0.3;
	}
	if (broken < 0.0 && crack > 0.0) {
		// Önce vurulan yerin çevresi çatlar
		float open = smoothstep(0.0, 0.25, crack * 1.9 - distance(at, blow) * 0.62 - piece * 0.25);
		float gap = UV2.y + fine * 0.012;
		float wide = 0.009 * open;
		float line = (1.0 - smoothstep(wide * 0.5, wide + 0.0015, gap)) * step(0.01, open);
		ALBEDO = mix(ALBEDO, vec3(0.02), line);
		METALLIC *= 1.0 - line;
		EMISSION += soul * (line * 1.5 + (1.0 - smoothstep(0.0, 0.05, gap)) * open * 0.12) * (0.8 + 0.2 * sin(TIME * 5.0));
	}
}
