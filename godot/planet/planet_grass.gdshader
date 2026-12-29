// Gezegenin ot tutamları (planet_grass.gd). Her tutam iki çapraz karttır; yeri işlemcide değil burada bulunur: kopyanın
// numarasından (INSTANCE_ID) küp yüzündeki hücresi, arazi verisinden (planet.gd data_textures) o hücrenin zemin türü ve
// yüksekliği okunur. Hücreler gezegene sabit: karakter yürüyünce otlar kaymaz, yalnızca halkanın kenarında belirip kaybolur.
// Türün yoğunluğu (density) 0 ise tutam çizilmez. Rüzgâr gürültüyle dalga dalga geçer, karakterin yanındakiler dışa eğilir.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D tufts : source_color, filter_linear_mipmap_anisotropic, repeat_disable; // yan yana 4 tutam
uniform sampler2DArray kinds : filter_nearest, repeat_disable;
uniform sampler2DArray heights : filter_nearest, repeat_disable;
uniform sampler3D noise_cube : filter_linear, repeat_enable;
uniform float radius = 1250.0;
uniform float grid = 384.0;
uniform float per_cell = 10.0; // arazi hücresinin (~5.1 m) bir kenarına düşen tutam
uniform int side = 20; // öbeğin bir kenarındaki tutam
uniform int face = 0; // karakterin küp yüzü
uniform vec3 focus = vec3(0.0); // karakter
uniform float reach = 44.0; // m; bundan uzakta ot yok
uniform float density[12]; // zemin türü başına (planet.gd GROUND sırası)
uniform float tall[12]; // m
uniform vec3 ground_color[12]; // zeminin o türdeki ortalama rengi: tutamın dibi buna karışır
uniform float bright = 0.95;
instance uniform vec2 patch_at = vec2(0.0); // öbeğin sırası (öbek = side x side tutam)

varying float tone;
varying vec3 root;
varying float blend;
varying float leafy; // tutamın dibinden yüksekliği (0..1)

float vn(vec3 x) {
	vec3 f = fract(x);
	return textureLod(noise_cube, (floor(x) + f * f * (3.0 - 2.0 * f) + 0.5) / 32.0, 0.0).r;
}

vec4 random(vec2 c) { // hücreye özgü dört rastgele sayı
	uvec2 u = uvec2(ivec2(c) + 60000);
	uint h = u.x * 1664525u + u.y * 22695477u + uint(face) * 977u;
	h = (h ^ (h >> 15u)) * 2246822519u;
	uint k = (h ^ (h >> 13u)) * 3266489917u;
	k ^= k >> 16u;
	uint m = k * 747796405u + 2891336453u;
	m ^= m >> 15u;
	return vec4(float(k & 1023u), float((k >> 10u) & 1023u), float(m & 1023u), float((m >> 10u) & 1023u)) / 1024.0;
}

// planet.gd cube_dir / grid_pos'un aynısı
vec3 cube_dir(vec2 g) {
	vec2 t = tan((g / grid * 2.0 - 1.0) * PI / 4.0);
	vec3 v = vec3(-t.x, t.y, -1.0);
	if (face == 0) { v = vec3(1.0, t.y, -t.x); }
	else if (face == 1) { v = vec3(-1.0, t.y, t.x); }
	else if (face == 2) { v = vec3(t.x, 1.0, -t.y); }
	else if (face == 3) { v = vec3(t.x, -1.0, t.y); }
	else if (face == 4) { v = vec3(t.x, t.y, 1.0); }
	return normalize(v);
}

ivec3 cell_of(vec3 d) {
	vec3 a = abs(d);
	int f;
	vec2 t;
	if (a.x >= a.y && a.x >= a.z) {
		f = d.x > 0.0 ? 0 : 1;
		t = vec2(d.x > 0.0 ? -d.z : d.z, d.y) / a.x;
	} else if (a.y >= a.z) {
		f = d.y > 0.0 ? 2 : 3;
		t = vec2(d.x, d.y > 0.0 ? -d.z : d.z) / a.y;
	} else {
		f = d.z > 0.0 ? 4 : 5;
		t = vec2(d.z > 0.0 ? d.x : -d.x, d.y) / a.z;
	}
	return ivec3(ivec2(clamp(round((atan(t) * 4.0 / PI + 1.0) * 0.5 * grid), vec2(0.0), vec2(grid))), f);
}

// Arazi köşesi: xyz dünya konumu, w zemin türü. Köşe yüzün dışındaysa komşu yüzden okunur.
vec4 corner(vec2 g) {
	vec3 d = cube_dir(g);
	ivec3 at = ivec3(ivec2(g), face);
	if (g.x < 0.0 || g.y < 0.0 || g.x > grid || g.y > grid) {
		at = cell_of(d);
	}
	return vec4(d * (radius + texelFetch(heights, at, 0).r), floor(texelFetch(kinds, at, 0).r * 255.0 + 0.5));
}

void vertex() {
	vec2 cell = patch_at * float(side) + vec2(float(INSTANCE_ID % side), float(INSTANCE_ID / side));
	vec4 rnd = random(cell);
	vec4 rnd2 = random(cell + 7919.0);
	vec2 g = (cell + rnd.xy) / per_cell;
	leafy = VERTEX.y;
	// Halkanın dışındaysa hesabın gerisini hiç yapma (tutam tek noktaya iner, çizilmez)
	vec3 rough_at = cube_dir(g) * length(focus);
	float away = distance(rough_at, focus);
	float shown = smoothstep(reach, reach * 0.72, away + rnd2.x * reach * 0.12);
	// Uzakta tutamların yarısı yeter: ekranda zaten üst üste biniyorlar, kalanlar biraz büyür
	float far = smoothstep(16.0, 26.0, away);
	bool drawn = shown > 0.0 && fract(rnd2.x * 7.0) > far * 0.5;
	vec3 at = rough_at;
	if (drawn) {
		vec2 base = floor(g);
		vec2 f = g - base;
		// Arazi karesinin hangi üçgenindeyiz (zemin mesh'iyle aynı köşegen: ot havada ya da gömülü kalmasın)
		vec4 p10 = corner(base + vec2(1.0, 0.0));
		vec4 p01 = corner(base + vec2(0.0, 1.0));
		vec4 p = f.x + f.y < 1.0 ? corner(base) : corner(base + 1.0);
		vec3 w = f.x + f.y < 1.0 ? vec3(1.0 - f.x - f.y, f.x, f.y) : vec3(f.x + f.y - 1.0, 1.0 - f.y, 1.0 - f.x);
		at = p.xyz * w.x + p10.xyz * w.y + p01.xyz * w.z;
		vec3 up = normalize(at);
		vec3 slope = normalize(cross(p10.xyz - p.xyz, p01.xyz - p.xyz));
		slope *= sign(dot(slope, up));
		// Tür: üç köşeden biri, ağırlığıyla orantılı şansla (yola yaklaştıkça ot kendiliğinden seyrelir)
		int kind = int(rnd.z < w.x ? p.w : (rnd.z < w.x + w.y ? p10.w : p01.w));

		float n_mid = vn(at * 0.23 + 7.0);
		float n_small = vn(at * 0.9 + 3.0);
		float drift = smoothstep(0.52, 0.66, n_mid * 0.6 + n_small * 0.4); // zemindeki yaprak öbekleri (planet_ground_pbr)
		float bare = smoothstep(0.55, 0.7, vn(at * 0.17 + 31.0) * 0.6 + vn(at * 0.7 + 11.0) * 0.4); // çıplak toprak
		float clumpy = smoothstep(0.3, 0.68, vn(at * 0.13 + 17.0) * 0.6 + vn(at * 0.55 + 5.0) * 0.4); // sık çayır / seyrek alan
		float chance = density[kind] * (1.0 - 0.8 * drift) * (1.0 - 0.9 * bare) * mix(0.22, 1.1, clumpy);
		float size = tall[kind] * mix(0.6, 1.3, rnd.w) * mix(0.65, 1.2, clumpy) * shown * (1.0 + far * 0.25);
		if (rnd2.y > chance || length(at) < radius + 0.25 || dot(slope, up) < 0.75) {
			size = 0.0;
		}
		if (size > 0.0) {
			// Tutamın çizimi: çoğu kuru / yeşil ot, arada başaklı; fundada çoğu funda
			float tile = rnd2.z < 0.42 ? 0.0 : (rnd2.z < 0.94 ? 1.0 : 2.0);
			if (kind == 8 && rnd2.z < 0.75) { tile = 3.0; }
			if (kind == 7) { tile = rnd2.z < 0.5 ? 2.0 : 0.0; }
			UV = vec2((tile + UV.x) / 4.0, UV.y);

			vec3 east = normalize(cross(vec3(0.31, 0.95, 0.05), up));
			vec3 north = cross(up, east);
			float turn = rnd2.w * TAU;
			vec3 x = east * cos(turn) + north * sin(turn);
			vec3 z = cross(up, x);
			vec3 local = (x * VERTEX.x + z * VERTEX.z) * size * 1.5 + up * (VERTEX.y - 0.04) * size;
			// Rüzgâr: esinti dalga dalga ilerler
			float gust = vn(at * 0.16 + (east + north) * TIME * 0.55);
			float flutter = sin(TIME * 3.3 + rnd.w * 20.0) * 0.05;
			local += (east + north * 0.4) * ((gust - 0.35) * 0.45 + flutter) * leafy * leafy * size;
			// Karakterin bacaklarından kaçar
			vec3 from = at - focus;
			from -= up * dot(from, up);
			float near = length(from);
			float push = smoothstep(0.9, 0.2, near);
			local += (from / max(near, 0.05) * 0.8 - up * 0.45) * push * leafy * size;
			VERTEX = at + local;
			root = ground_color[kind];
			blend = density[kind] < 0.5 ? 0.6 : 0.25; // ormanda tek tük otlar zeminden parlamasın
			NORMAL = slope; // zeminle aynı ışık: tutamlar zeminden kopuk durmasın
			float shade = vn(at * 0.06) * 0.5 + n_mid * 0.3 + n_small * 0.2;
			tone = (1.0 + 0.45 * (shade - 0.5) * 2.0) * mix(0.85, 1.15, rnd.w);
		} else {
			VERTEX = at;
		}
	} else {
		VERTEX = at;
	}
}

void fragment() {
	vec4 tuft = texture(tufts, UV);
	float level = textureQueryLod(tufts, UV).x;
	ALPHA = clamp(tuft.a * (1.0 + level * 0.25), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ALBEDO = mix(root * 0.8, mix(tuft.rgb * bright, root, blend), smoothstep(0.0, 0.55, leafy)) * tone;
	BACKLIGHT = tuft.rgb * 0.2 * leafy;
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
