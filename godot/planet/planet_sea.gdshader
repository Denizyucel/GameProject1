// Deniz. Yüzey düz bir küredir; dalgalar yalnızca ışığın kırıldığı eğimlerdir (textures/su/dalga.png, tools/textures/make_water.mjs):
// iki boyda, ayrı yönlere kayan dalga + geniş alanlarda sakin ve çırpıntılı yerler. Renk derinlikle değişir: kıyıda kumu gösteren
// açık su, derinde koyu ve örtücü; eğik bakınca (ufka doğru) gökyüzünü yansıtır (Fresnel). Kıyıda karaya doğru yürüyen köpük
// çizgileri, ıslak kum; teknenin çevresinde ve arkasında köpüklü iz (planet_boat.gd boat_* değerlerini verir).
// Derinlik arazi verisinden: ekranın derinlik kaydını okumak bütün sahneyi yavaşlatıyordu.
// Zemin ~5 m'lik üçgenlerden: düz kesilen su çizgisi köşeli görünmesin diye çizgi gürültüyle kaydırılır.
// Renkler planet_light.gd'den (gri deniz / Güneş Krallığı'nın altın göğü altındaki deniz).
shader_type spatial;
render_mode blend_mix;

uniform sampler2DArray heights : filter_nearest, repeat_disable; // küp yüzü başına yükseklik (m)
uniform float grid = 384.0;
uniform float cell = 5.11; // bir ızgara hücresi (m)
uniform float level = -0.25; // deniz yüzeyi (m)
uniform sampler2D waves : filter_linear_mipmap_anisotropic, repeat_enable; // R, G: eğim; B: yükseklik
uniform sampler2D foam_net : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 deep : source_color = vec3(0.045, 0.085, 0.1);
uniform vec3 shallow : source_color = vec3(0.16, 0.27, 0.26);
uniform float strength = 0.34; // dalgaların dikliği
uniform vec3 boat_at = vec3(0.0); // teknenin yeri (m, gezegenin merkezinden)
uniform vec3 boat_way = vec3(0.0, 0.0, 1.0); // pruvası
uniform float boat_speed = 0.0; // m/sn
uniform float boat_lift = 0.0; // 1: yüzüyor, 0: suyun altında
varying vec3 at;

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

float height_at(vec3 d) {
	vec3 g = grid_pos(d);
	ivec2 c = ivec2(g.yz);
	vec2 f = fract(g.yz);
	int face = int(g.x);
	return mix(
		mix(texelFetch(heights, ivec3(c, face), 0).r, texelFetch(heights, ivec3(c + ivec2(1, 0), face), 0).r, f.x),
		mix(texelFetch(heights, ivec3(c + ivec2(0, 1), face), 0).r, texelFetch(heights, ivec3(c + ivec2(1, 1), face), 0).r, f.x), f.y);
}

// Küp yüzünün yüzeydeki yatay ve dikey ekseni (grid_pos'taki sütun ve satır yönleri)
void face_axes(int face, out vec3 u, out vec3 v) {
	v = vec3(0.0, 1.0, 0.0);
	if (face == 0) { u = vec3(0.0, 0.0, -1.0); }
	else if (face == 1) { u = vec3(0.0, 0.0, 1.0); }
	else if (face == 2) { u = vec3(1.0, 0.0, 0.0); v = vec3(0.0, 0.0, -1.0); }
	else if (face == 3) { u = vec3(1.0, 0.0, 0.0); v = vec3(0.0, 0.0, 1.0); }
	else if (face == 4) { u = vec3(1.0, 0.0, 0.0); }
	else { u = vec3(-1.0, 0.0, 0.0); }
}

vec2 turned(vec2 p, float angle) {
	return mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * p;
}

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec3 up = normalize(at);
	vec3 g = grid_pos(up);
	vec2 m = g.yz * cell; // yüzeyde metre
	float away = -VERTEX.z;
	float depth = level - height_at(up);

	// Dalgalar: büyük kabarma, orta dalga, çırpıntı. Her örnek kendi yönüne kayar
	vec4 swell = texture(waves, turned(m, 0.5) / 34.0 + TIME * vec2(0.011, 0.004));
	vec4 mid = texture(waves, m / 11.0 + TIME * vec2(-0.018, 0.026));
	vec4 fine = texture(waves, turned(m, 2.1) / 3.7 + TIME * vec2(0.05, 0.034));
	float calm = 0.55 + 0.9 * smoothstep(0.35, 0.65, texture(waves, m / 260.0 + TIME * 0.0012).b); // rüzgârın değdiği yerler
	float shoal = smoothstep(0.0, 1.6, depth); // sığda dalga ufalır
	vec2 slope = turned(swell.rg - 0.5, -0.5) * 0.7 + (mid.rg - 0.5) + turned(fine.rg - 0.5, -2.1) * 0.75;
	slope *= strength * calm * mix(0.45, 1.0, shoal);
	float crest = swell.b * 0.5 + mid.b * 0.5;

	// Kıyı: su çizgisini gürültü kaydırır, su yavaşça gidip gelir; köpük çizgileri karaya yürür
	float shore = depth;
	float foam = 0.0;
	if (depth < 2.5) {
		float wander = texture(waves, m / 23.0).b - 0.5;
		shore += wander * 0.9 + (mid.b - 0.5) * 0.35 + sin(TIME * 0.55 + wander * 9.0) * 0.08;
		float net = texture(foam_net, m / 2.6 + slope * 0.25 + vec2(TIME * 0.012)).r;
		float lace = texture(foam_net, turned(m, 1.0) / 5.3 - slope * 0.2).r;
		float lip = smoothstep(0.08, 0.16, shore) * (1.0 - smoothstep(0.18, 0.5, shore)); // suyun ucu
		float roll = pow(0.5 + 0.5 * sin(shore * 7.0 + TIME * 0.8 + wander * 7.0), 9.0) * (1.0 - smoothstep(0.3, 1.1, shore)) * smoothstep(0.2, 0.4, shore) * (1.0 - smoothstep(0.5, 1.2, depth));
		foam = lip * smoothstep(0.08, 0.55, net + lace * 0.4) + roll * smoothstep(0.2, 0.75, net + lace * 0.6) * 0.8;
	}

	float inside = 0.0; // kayığın içi: deniz orada çizilmez, yoksa tabanını su basmış görünür
	// Teknenin izi: gövdenin çevresinde köpük, arkasında açılan iki kol ve çalkantı
	vec3 to_boat = at - boat_at;
	if (dot(to_boat, to_boat) < 900.0) {
		float ahead = dot(to_boat, boat_way);
		float side = dot(to_boat, cross(up, boat_way));
		float hull = length(vec2(ahead / 2.45, side / 0.86));
		float speed = clamp(boat_speed / 5.0, 0.0, 1.0);
		// İki boyda ağ + dalga yüksekliği: tek ağ petek gibi görünüyordu
		float net = texture(foam_net, m / 3.1 + slope * 0.9).r * 0.6 + texture(foam_net, turned(m, 0.8) / 1.3 - slope * 0.7).r * 0.5
			+ (fine.b - 0.5) * 0.9 + (mid.b - 0.5) * 0.5;
		float ring = (1.0 - smoothstep(1.0, 1.18 + 0.3 * speed, hull)) * step(0.9, hull);
		float behind = -ahead - 1.6;
		float fade = smoothstep(0.0, 1.0, behind) * (1.0 - smoothstep(3.0, 20.0, behind)) * speed;
		float arm = abs(abs(side) - 0.45 - behind * 0.3);
		float trail = (1.0 - smoothstep(0.1, 0.35 + behind * 0.05, arm)) * fade;
		float churn = (1.0 - smoothstep(0.1, 0.75 + behind * 0.1, abs(side))) * fade * (1.0 - smoothstep(2.0, 11.0, behind));
		inside = (1.0 - smoothstep(0.8, 0.86, hull)) * smoothstep(0.93, 1.0, boat_lift);
		foam += ring * smoothstep(0.55, 0.9, boat_lift) * (0.2 + 0.6 * speed) * smoothstep(0.0, 0.7, net + 0.1) + (trail * 0.7 + churn * 0.75) * smoothstep(0.05, 0.75, net);
	}
	foam = clamp(foam, 0.0, 1.0);

	vec3 u;
	vec3 v;
	face_axes(int(g.x), u, v);
	u = normalize(u - up * dot(u, up));
	v = normalize(v - up * dot(v, up));
	vec3 bent = normalize(up - u * slope.x - v * slope.y);
	NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz);

	float murk = 1.0 - exp(-max(shore, 0.0) * 1.15); // ne kadar derin, o kadar az görünür dip
	float glance = pow(1.0 - clamp(dot(normalize(VIEW), NORMAL), 0.0, 1.0), 5.0);
	vec3 water = mix(shallow, deep, smoothstep(0.2, 3.2, depth));
	water += shallow * smoothstep(0.52, 0.8, crest) * 0.3 * shoal; // tepelerin içinden geçen ışık
	ALBEDO = mix(water, vec3(0.74, 0.75, 0.72), foam);
	float wet = smoothstep(-0.02, 0.12, shore); // suyun ucu
	ALPHA = max(max(murk * 0.97, glance * 0.9), foam * 0.85) * wet * smoothstep(0.0, 0.08, depth) * (1.0 - inside);
	ROUGHNESS = mix(mix(0.07, 0.24, smoothstep(15.0, 160.0, away)), 0.8, foam); // uzakta dalgalar piksele sığmaz: pürüz sayılır
	METALLIC = 0.0;
	SPECULAR = 0.5 * (1.0 - foam);
}
