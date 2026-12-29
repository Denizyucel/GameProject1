// Yapıların, kayaların ve ağaç gövdelerinin kaplaması (planet_materials.gd takar). StandardMaterial3D'den farkı: doku her
// yerde aynı temizlikte durmaz. Dünya ve model konumuna göre (UV'den bağımsız, tekrar etmez) dört şey eklenir:
// geniş lekeler (macro), yere yakın kir (grime), yukarı bakan yüzlerde ve diplerde yosun (moss), duvarlardan aşağı süzülen
// is izleri (streaks). Modellerin tabanı y = 0, yukarısı +y: yükseklik modelin kendi konumundan okunur.
// Dokunun kendisi de tekrar etmez (PlanetMaterials.BREAK seçer):
//   ROWS  (tuğla, kesme taş, arduvaz, tahta): duvardaki her sıra, dokunun rastgele bir sırasını rastgele kaydırarak kullanır. Dikiş
//         hep derz çizgisine denk geldiği için görünmez. rows: dokudaki sıra sayısı, row_phase: ilk derzin yeri (sıra kesri).
//   GRAIN (Meshy'nin heykelleri): kendi dokusunun üstüne şehrin taşının pürüzü; en çok baktığı eksenden, dünya ölçüsünde (grain_map).
//   BLEND (moloz taş, sıva): duvar öbek öbek dokunun başka yerlerini gösterir; öbekler taşların kabartmasına göre birleşir.
//   ROCK  (kayalar): dokunun sarı-yeşil liken lekeleri kamuflaj gibi duruyordu: soldurulur, kontrastı kısılır.
//   CARVED (mezar taşları): UV2'si olan yüzlere yazıt oyması (carve_map: 4 x 3 göz; hangisi, mezarın yerinden seçilir).
shader_type spatial;
render_mode cull_back;
//MODE

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ao_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 color = vec3(1.0);
uniform vec3 average = vec3(0.2); // dokunun ortalama rengi (doğrusal)
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 normal_scale = vec2(1.0); // kabartma ayrı boyda (huş: kendi rengi, meşenin kabartması)
uniform float metallic = 0.0;
uniform float normal_strength = 1.2;
uniform float macro = 0.4;
uniform float moss = 0.5;
uniform float grime = 0.6;
uniform float grime_height = 1.6; // m
uniform float streaks = 0.4;

uniform float rows = 1.0;
uniform float row_phase = 0.0;
uniform float row_tint = 0.0; // sıradan sıraya, tuğladan tuğlaya renk farkı
uniform sampler2D grain_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 grain_mean = vec3(0.3); // grain_map'in ortalama rengi (doğrusal)
uniform float grain = 0.75;
uniform float patch_size = 1.3; // BLEND öbeğinin boyu (doku tekrarı)
#ifdef CARVED
uniform sampler2D carve_map : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable; // tools/textures/make_graves.mjs: eğim (rg), oyuğun kiri (b)
uniform float carve_dirt = 0.88;
varying vec2 carve; // carve_map'teki yer; oymasız yüzde eksi
varying flat vec3 hue; // taştan taşa renk: gri kireç taşı, mavimsi arduvaz, sarımsı kumtaşı
#endif

varying vec3 at; // modelin kendi konumu (m) + kopyaya özgü kayma: aynı ev iki yerde aynı lekeli olmasın
varying float low; // tabandan yükseklik (m)
varying vec3 facing;
varying float tone; // kopyadan kopyaya küçük parlaklık farkı
varying flat float own; // kopyanın kendi sayısı: iki evde aynı taş aynı yerde durmasın

uniform sampler3D noise_cube : filter_linear, repeat_enable; // 32 x 32 x 32 rastgele sayı (PlanetMaterials.noise_cube)

// Yumuşak gürültü (0..1): 8 komşuyu elle karıştırmak yerine ekran kartının doğrusal okuması (tek okuma)
float vn(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return textureLod(noise_cube, (i + f + 0.5) / 32.0, 0.0).r;
}

#ifdef WINDOW
#include "res://planet/planet_hole.gdshaderinc"
#endif

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float seed = fract(dot(floor(origin), vec3(0.137, 0.291, 0.553)));
	at = VERTEX + vec3(seed * 40.0 + 60.0, 60.0, 60.0 - seed * 25.0);
	low = VERTEX.y;
	facing = NORMAL;
	tone = 0.86 + 0.28 * seed;
	own = floor(seed * 211.0);
#ifdef CARVED
	float pick_one = fract(sin(dot(floor(origin * 2.0), vec3(12.99, 78.23, 37.72))) * 4375.85); // yan yana mezarlar ayrı yazıt alsın
	float cell = floor(pick_one * 12.0);
	carve = UV2.x < -0.5 ? vec2(-1.0) : (vec2(mod(cell, 4.0), floor(cell / 4.0)) + clamp(UV2, 0.0, 1.0)) / vec2(4.0, 3.0);
	hue = mix(vec3(0.86, 0.95, 1.06), vec3(1.12, 1.0, 0.84), fract(pick_one * 91.7)) * (0.82 + 0.4 * fract(pick_one * 37.1));
#endif
}

vec3 hash3(float n) {
	return fract(sin(vec3(n, n + 57.3, n + 113.9) * vec3(12.9898, 78.233, 39.425)) * vec3(4375.85, 2843.12, 1758.54));
}

void fragment() {
#ifdef WINDOW
	if (in_hole(VERTEX, VIEW_MATRIX, INV_VIEW_MATRIX, FRAGCOORD.xy, low)) {
		discard;
	}
#endif
	vec2 uv = UV * uv_scale;
	vec2 uv_x = dFdx(uv);
	vec2 uv_y = dFdy(uv);
	vec3 brick = vec3(1.0);
#ifdef ROWS
	float line = uv.y * rows - row_phase;
	float row = floor(line);
	vec3 pick = hash3(mod(row, 997.0) + own * 7.0);
	uv = vec2(uv.x + pick.x, (floor(pick.y * rows) + line - row + row_phase) / rows);
	float warm = vn(vec3(uv.x * 4.3 + pick.z * 30.0, row * 3.7, own)) - 0.5;
	brick = (1.0 + (pick.z - 0.5) * row_tint) * mix(vec3(1.0), vec3(1.0 + warm * 0.5, 1.0 + warm * 0.1, 1.0 - warm * 0.45) * (1.0 + warm * 0.5), row_tint * 2.0);
#endif
	vec3 tex;
	vec3 bump;
	float rough;
	float shade;
#ifdef BLEND
	// Öbek numarası yavaş değişen gürültüden: ardışık iki öbek, arada dar bir geçit
	float patch_at = vn(vec3(uv / patch_size + own, own * 0.37)) * 5.0 + vn(vec3(uv * 2.2 / patch_size, own + 9.5)) * 1.4;
	float patch_no = floor(patch_at);
	float mixing = patch_at - patch_no;
	vec2 uv_a = uv + hash3(patch_no + own * 7.0).xy;
	vec2 uv_b = uv + hash3(patch_no + 1.0 + own * 7.0).xy;
	float share = 0.0;
	if (mixing > 0.66) {
		float high_a = textureGrad(ao_map, uv_a, uv_x, uv_y).r;
		float high_b = textureGrad(ao_map, uv_b, uv_x, uv_y).r;
		share = smoothstep(-0.1, 0.1, (mixing - 0.83) * 4.0 + (high_b - high_a));
		share *= smoothstep(0.66, 0.7, mixing);
		share = max(share, smoothstep(0.96, 1.0, mixing));
	}
	tex = textureGrad(albedo_map, uv_a, uv_x, uv_y).rgb;
	bump = textureGrad(normal_map, uv_a, uv_x, uv_y).rgb;
	rough = textureGrad(rough_map, uv_a, uv_x, uv_y).r;
	shade = textureGrad(ao_map, uv_a, uv_x, uv_y).r;
	if (share > 0.0) {
		tex = mix(tex, textureGrad(albedo_map, uv_b, uv_x, uv_y).rgb, share);
		bump = mix(bump, textureGrad(normal_map, uv_b, uv_x, uv_y).rgb, share);
		rough = mix(rough, textureGrad(rough_map, uv_b, uv_x, uv_y).r, share);
		shade = mix(shade, textureGrad(ao_map, uv_b, uv_x, uv_y).r, share);
	}
#else
	tex = textureGrad(albedo_map, uv, uv_x, uv_y).rgb;
	rough = textureGrad(rough_map, uv, uv_x, uv_y).r;
	shade = textureGrad(ao_map, uv, uv_x, uv_y).r;
#ifdef ROWS
	bump = textureGrad(normal_map, uv, uv_x, uv_y).rgb;
#else
	bump = texture(normal_map, UV * normal_scale).rgb;
#endif
#endif
#ifdef GRAIN
	vec3 side_of = abs(facing);
	vec2 g = (side_of.y > side_of.x && side_of.y > side_of.z ? at.xz : side_of.x > side_of.z ? at.zy : at.xy) / 1.5;
	tex *= mix(vec3(1.0), clamp(texture(grain_map, vec2(g.x, -g.y)).rgb / grain_mean, 0.2, 1.6), grain);
#endif
#ifdef ROCK
	tex = mix(vec3(dot(tex, vec3(0.3, 0.6, 0.1))), tex, 0.4);
	tex = average * pow(tex / average, vec3(0.42));
#endif
#ifdef CARVED
	tex = average * pow(tex / average, vec3(0.55)); // lekeler yazıyı boğmasın
	float cut = 0.0;
	vec2 carve_x = dFdx(carve);
	vec2 carve_y = dFdy(carve);
	if (carve.x >= 0.0) {
		vec3 engraved = textureGrad(carve_map, carve, carve_x, carve_y).rgb;
		cut = engraved.b;
		bump.xy = clamp(bump.xy + (engraved.rg - 0.5) * 1.7, 0.0, 1.0);
	}
	brick *= hue;
#endif
	// Tek tek çok parlak taşlar her tekrarda göze batıyordu: ortalamanın 2 katından sonrasını yumuşat
	float lum = dot(tex, vec3(0.3, 0.6, 0.1));
	float mean = dot(average, vec3(0.3, 0.6, 0.1));
	float over = max(lum / max(mean, 0.003) - 1.8, 0.0);
	tex /= 1.0 + over * 0.7;
	float high = clamp(lum / max(mean, 0.003) * 0.5, 0.0, 1.0);

	float n_big = vn(at * 0.35);
	float n_mid = vn(at * 1.3 + 5.0);
	float n_fine = vn(at * 6.0);
	vec3 up_face = normalize(facing);
	float wall = 1.0 - smoothstep(0.25, 0.7, abs(up_face.y));
	float flat_top = smoothstep(0.3, 0.9, up_face.y);
	float foot = smoothstep(grime_height * (0.5 + n_mid), 0.0, low);
	// Süzülme izi: yatayda sık, dikeyde uzun gürültü
	float run = smoothstep(0.5, 0.8, vn(vec3(at.x * 3.2, at.y * 0.28, at.z * 3.2)) * 0.7 + n_big * 0.3) * wall;

	vec3 col = tex * color * brick * tone * (1.0 + macro * ((n_big * 0.65 + n_mid * 0.35) - 0.5) * 2.0);
	col *= mix(1.0, 0.42, run * streaks);
	vec3 dirt = vec3(0.05, 0.038, 0.026) * (0.7 + 0.6 * n_fine);
	col = mix(col, mix(col * 0.45, dirt, 0.45), foot * grime);
	// Yosun: önce çukurlara (derz, taş arası) ve gürültünün yüksek olduğu yerlere yerleşir
	float place = max(flat_top * 0.85, foot * 0.75) + run * 0.25;
	float cover = smoothstep(0.62, 0.95, place * 0.75 + n_mid * 0.4 + n_big * 0.25 - high * 0.35) * moss;
	vec3 green = mix(vec3(0.035, 0.045, 0.014), vec3(0.1, 0.105, 0.034), n_fine * 0.6 + high * 0.4);
	col = mix(col, green, cover);

#ifdef CARVED
	col *= 1.0 - cut * carve_dirt;
#endif

	ALBEDO = col;
	METALLIC = metallic;
	ROUGHNESS = mix(rough, 0.95, max(cover, foot * grime * 0.6));
	NORMAL_MAP = bump;
	NORMAL_MAP_DEPTH = normal_strength * (1.0 - cover * 0.4);
	AO = shade;
	AO_LIGHT_AFFECT = 0.35;
}
