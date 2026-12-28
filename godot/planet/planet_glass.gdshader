// Pencere camları (PlanetMaterials.GLASS takar): kurşun çizgilerle bölünmüş küçük camlar. Her camın eğimi biraz farklıdır, göğü
// ayrı ayrı yansıtır; aydınlık pencerede içerinin ışığı görünür (bakış açısıyla kayar: içerisi boş bir duvar değil, derinliği var).
// Biçimi modelden gelir (tools/planet/facades.mjs): UV = metre (x ortadan, y pencerenin altından yukarı), UV2.x = -1..1 (sol / sağ
// kenar), UV2.y = 0..1 (alt / üst) + pencerenin numarası.
//   LIT  içerisi aydınlık    HOLY  vitray (kiliseler): renkli camlar, ortada madalyonlar, kenarda şerit
shader_type spatial;
render_mode cull_back;
//MODE

uniform vec3 lamp : source_color = vec3(1.0, 0.72, 0.36); // içerideki ışığın çevresi
uniform vec3 room : source_color = vec3(0.93, 0.5, 0.2); // odanın geri kalanı
uniform float glow = 1.15;
uniform vec3 lead = vec3(0.018, 0.018, 0.02); // kurşun çizgiler

varying vec3 side; // pencerenin sağı ve yukarısı (bakış uzayında)
varying vec3 upward;
varying float low;
varying flat float own;

#ifdef WINDOW
#include "res://planet/planet_hole.gdshaderinc"
#endif

void vertex() {
	vec3 across = cross(vec3(0.0, 1.0, 0.0), NORMAL);
	side = MODELVIEW_NORMAL_MATRIX * across;
	upward = MODELVIEW_NORMAL_MATRIX * cross(NORMAL, across);
	low = VERTEX.y;
	own = floor(fract(dot(floor(MODEL_MATRIX[3].xyz), vec3(0.137, 0.291, 0.553))) * 211.0);
}

vec3 hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

// Çizginin örttüğü pay: yakında keskin, uzakta (piksel gözden büyükken) ortalamasına döner
float bars(float d, float width, float cell, float pixel) {
	float sharp = 1.0 - smoothstep(width - pixel * 0.7, width + pixel * 0.7, d);
	return mix(sharp, 2.0 * width / cell, smoothstep(0.25, 0.6, pixel / cell));
}

vec3 colour(float pick) { // vitrayın camları
	if (pick < 0.24) return vec3(0.62, 0.035, 0.03);
	if (pick < 0.5) return vec3(0.035, 0.11, 0.55);
	if (pick < 0.68) return vec3(0.85, 0.44, 0.06);
	if (pick < 0.82) return vec3(0.05, 0.32, 0.12);
	if (pick < 0.92) return vec3(0.28, 0.06, 0.36);
	return vec3(0.75, 0.68, 0.5);
}

void fragment() {
#ifdef WINDOW
	if (in_hole(VERTEX, VIEW_MATRIX, INV_VIEW_MATRIX, FRAGCOORD.xy, low)) {
		discard;
	}
#endif
	float no = floor(UV2.y) + own * 3.0;
	vec2 at = vec2(UV2.x, fract(UV2.y)); // pencerenin içindeki yer
	vec3 self = hash3(vec3(no, 7.0, 3.0));
	float pixel = max(length(dFdx(UV)), length(dFdy(UV)));
	bool diamond = fract(own * 0.37) < 0.55;
#ifdef HOLY
	diamond = true;
#endif
	// Camların ızgarası
	vec2 size = diamond ? vec2(0.17, 0.25) : vec2(0.17, 0.23);
	vec2 grid = UV / size;
	if (diamond) {
		grid = vec2(grid.x + grid.y, grid.y - grid.x);
	}
	vec2 f = abs(fract(grid) - 0.5);
	float cell = diamond ? 0.14 : 0.18;
	float line = bars((0.5 - max(f.x, f.y)) * cell, 0.0065, cell, pixel);
	vec3 pane = hash3(vec3(floor(grid), no));

	vec3 n = normalize(NORMAL);
	vec3 s = normalize(side);
	vec3 u = normalize(upward);
	vec3 look = vec3(dot(VIEW, s), dot(VIEW, u), max(dot(VIEW, n), 0.15)); // kameraya doğru, pencerenin kendi yönleriyle
	float near = 1.0 - smoothstep(0.02, 0.09, pixel);
	NORMAL = normalize(n + (s * (pane.x - 0.5) + u * (pane.y - 0.5)) * mix(0.03, 0.16, near));

	float height = max(length(vec2(dFdx(UV.y), dFdy(UV.y))) / max(length(vec2(dFdx(UV2.y), dFdy(UV2.y))), 1e-6), 0.3);
	vec3 tint = vec3(1.0);
#ifdef HOLY
	// Üst üste madalyonlar, kenarda iki renkli şerit, arası soluk camlar
	float wide = length(vec2(dFdx(UV.x), dFdy(UV.x))) / max(length(vec2(dFdx(UV2.x), dFdy(UV2.x))), 1e-6); // yarı genişlik (m)
	float step_y = height / max(1.0, round(height / max(wide * 1.75, 0.5)));
	float level = floor(UV.y / step_y);
	vec2 m = vec2(UV.x, mod(UV.y, step_y) - step_y * 0.5) / (max(wide, 0.28) * 0.74);
	float r = length(m);
	float turn = floor((atan(m.y, m.x) / 6.2832 + 0.5) * 8.0);
	vec3 main_c = colour(fract(self.x + level * 0.31));
	vec3 second = colour(fract(self.x + 0.27 + level * 0.31));
	float ring = 1.0 - smoothstep(0.012, 0.012 + pixel, min(abs(r - 0.87), abs(r - 0.4)) * max(wide, 0.28) * 0.74);
	if (r < 0.4) {
		tint = mix(vec3(0.9, 0.62, 0.2), second, step(0.5, pane.z));
	} else if (r < 0.87) {
		tint = mod(turn, 2.0) < 1.0 ? main_c : second;
	} else if (abs(UV2.x) > 0.84) {
		tint = mod(floor(UV.y / 0.22), 2.0) < 1.0 ? main_c : vec3(0.8, 0.5, 0.12);
	} else {
		tint = mix(vec3(0.42, 0.45, 0.32), colour(pane.z), 0.45 * step(0.6, pane.x));
	}
	line = max(line * (r < 0.87 ? 0.5 : 1.0), ring * near);
	tint *= 0.65 + 0.7 * pane.y;
	float mean = dot(tint, vec3(0.3, 0.6, 0.1));
	tint = mix(vec3(mean), tint, 0.95);
#endif

	vec2 deep = UV - look.xy / look.z * 0.9; // bakış ışınının 0.9 m arkadaki duvara değdiği yer
	// Perde: iki yanda, aşağı doğru açılır; kıvrımları dikey çizgiler
	float drape = 0.0;
#ifndef HOLY
	if (self.z > 0.35) {
		float edge = mix(0.42, 0.78, smoothstep(0.75, 0.1, at.y)) + 0.05 * sin(at.y * 9.0 + self.x * 6.0);
		drape = smoothstep(edge - 0.03, edge + 0.03, abs(UV2.x));
	}
	float folds = 0.72 + 0.28 * sin(UV.x * 62.0 + sin(UV.y * 3.0) * 1.5);
#endif

#ifdef LIT
	vec2 from = vec2(deep.x - (self.y - 0.5) * 0.5, deep.y - height * (0.42 + self.x * 0.2));
	float spot = exp(-dot(from, from) * 2.2);
	vec3 light = mix(room * 0.42, lamp, spot) * (0.55 + 0.75 * spot);
	light *= mix(0.62, 1.0, smoothstep(1.0, 0.55, at.y)); // kemerin içi loş
#ifdef HOLY
	light = tint * (0.42 + 0.6 * spot);
#else
	light *= mix(1.0, 0.0, smoothstep(height * 0.04, 0.0, abs(deep.y - height * 0.16)) * 0.4); // içerideki pervaz
	light = mix(light, vec3(0.82, 0.38, 0.14) * folds * (0.35 + 0.4 * spot), drape);
#endif
	light *= 0.82 + 0.36 * pane.z;
	EMISSION = light * glow * (0.7 + 0.45 * self.z) * (1.0 - line);
	ALBEDO = mix(tint * 0.06, lead, line);
	METALLIC = 0.0;
	SPECULAR = 0.6;
	ROUGHNESS = mix(0.12, 0.7, line);
#else
	vec3 glass = mix(vec3(0.17, 0.2, 0.235), vec3(0.24, 0.27, 0.29), pane.z);
#ifdef HOLY
	glass = tint * 0.3 + 0.02;
#else
	glass = mix(glass, vec3(0.3, 0.27, 0.23) * folds, drape * 0.55);
#endif
	ALBEDO = mix(glass, lead, line);
	METALLIC = mix(0.6, 0.0, max(line, drape * 0.5));
	ROUGHNESS = mix(0.14 + 0.12 * pane.x, 0.7, line);
#endif
}
