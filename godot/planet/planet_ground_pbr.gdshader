// Gezegenin dokulu zemini (gotik sonbahar; dokular godot/textures, tools/textures/download_textures.mjs).
// 12 zemin türünün renk / normal / pürüzlülük haritaları birer doku dizisinde (Texture2DArray; katman = planet.gd GROUND
// sırası). Her köşe kendi türünün ağırlığını taşır (CUSTOM0-2: 12 ağırlık); köşeler arasında ağırlıklar yumuşakça karışır,
// üçgenin içinde en çok 3 tür örneklenir. UV metre cinsinden (küp yüzünde köşe başına ~5.1 m); her tür kendi boyunda tekrar
// eder (scale). Köşe rengi (COLOR) yalnızca ton çarpanı: köşeden köşeye hafif fark ve su altında koyulaşma.
// Ton: doku, ortalama rengi (en küçük mipmap = 1 piksel = ortalama) editörün tür rengine (palette) yaklaşacak kadar
// boyanır (tint oranında): desen dokudan, genel renk editörün sonbahar paletinden. Üstüne dünya konumuna göre geniş
// lekeli gürültü (macro). Tekrar kırma: renk dokusu ikinci kez, 0.6 kat boyda (1.7 kat büyük) ve döndürülmüş örneklenir; ikisi dünya
// gürültüsüne göre karışır (göz dokunun düzenli tekrarını yakalamasın). Düzleştirme (flatten): dokunun içindeki büyük
// lekeler (her tekrarda aynı yerde: eğik bakışta baklava deseni) dokunun bulanık haline (mipmap 4.5, ~1/20 tekrar) bölünerek
// silinir, ince ayrıntı kalır; büyük ölçekli değişkenliği tekrar etmeyen dünya gürültüsü verir.
// Geçişler: iki tür bulanıkça karışmaz; dokunun açık yerleri (yaprak, taş, ot) "yüksek" sayılır ve üstte kalır (height blend).
// Sınır ayrıca dünya gürültüsüyle girintili çıkıntılı olur. Çimen ve kaldırımda öbek öbek düşmüş yaprak ve çıplak toprak
// (patches), taşların arasında yosun (moss) var; çukurlar koyulaşır (cavity).
shader_type spatial;
render_mode cull_disabled;
//WINDOW
#ifdef WINDOW
#include "res://planet/planet_hole.gdshaderinc" // karakterin önünü kapatan yamaç noktalı silinir (planet_window.gd)
#endif

uniform sampler2DArray albedo_layers : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_layers : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rough_layers : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float scale[12]; // tür başına dokunun bir tekrarının boyu (m)
uniform float normal_strength = 1.3;
uniform vec3 palette[12]; // tür renkleri (doğrusal; planet.gd GROUND)
uniform float tint[12]; // tür başına: 0: dokunun kendi rengi, 1: ortalaması tam tür rengi
uniform vec3 average[12]; // dokuların ortalama rengi (doğrusal)
uniform float flatten[12]; // tür başına düzleştirme (0: dokunun lekeleri kalır, 1: tamamen silinir)
uniform float patches[12]; // tür başına, üstüne düşmüş yaprak / toprak öbeklerinin gücü
uniform float moss[12]; // tür başına, aralardaki yosun
uniform float blend_depth = 0.22; // küçükse türler arasındaki sınır keskinleşir
uniform float cavity = 0.45; // çukurların koyulaşması
uniform float macro = 0.45; // geniş lekelerin gücü (renk %(1 - macro/2) - %(1 + macro/2))

varying vec4 w0;
varying vec4 w1;
varying vec4 w2;
varying vec3 world_pos;
varying vec2 facing; // yamacın baktığı yön (UV eksenlerinde); boyu dikliğin sinüsü
uniform float strata = 0.3; // kayanın yatay katmanlarının gücü

uniform sampler3D noise_cube : filter_linear, repeat_enable; // 32 x 32 x 32 rastgele sayı (PlanetMaterials.noise_cube)

// Yumuşak gürültü (0..1): 8 komşuyu elle karıştırmak yerine ekran kartının doğrusal okuması (tek okuma)
float vn(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return textureLod(noise_cube, (i + f + 0.5) / 32.0, 0.0).r;
}

void vertex() {
	w0 = CUSTOM0;
	w1 = CUSTOM1;
	w2 = CUSTOM2;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 up = normalize(VERTEX);
	vec3 across = normalize(TANGENT - up * dot(TANGENT, up));
	facing = vec2(dot(NORMAL, across), dot(NORMAL, normalize(BINORMAL - up * dot(BINORMAL, up))));
}

void fragment() {
#ifdef WINDOW
	// Yalnızca karakterin ayağından yüksekte kalan toprak: düz yerde önündeki zemin delinmesin
	if (in_hole(VERTEX, VIEW_MATRIX, INV_VIEW_MATRIX, FRAGCOORD.xy, length(world_pos) - length(hole_center) + 0.4)) {
		discard;
	}
#endif
	float w[12] = float[12](w0.x, w0.y, w0.z, w0.w, w1.x, w1.y, w1.z, w1.w, w2.x, w2.y, w2.z, w2.w);
	// Dallanmanın içinde texture() mipmap seçemez (komşu piksel farklı dala girebilir): türevleri dışarıda al.
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	const mat2 turn = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float n_big = vn(world_pos * 0.06);
	float n_mid = vn(world_pos * 0.23 + 7.0);
	float n_small = vn(world_pos * 0.9 + 3.0);
	float n_fine = vn(world_pos * 3.1);
	float mix2 = smoothstep(0.4, 0.6, vn(world_pos * 0.11));

	// Öbekler: düşmüş yaprak (tür 1) ve çıplak toprak (tür 3), altındaki türün ağırlığından
	float open_ground = 0.0;
	for (int i = 0; i < 12; i++) {
		open_ground += w[i] * patches[i];
	}
	if (open_ground > 0.02) {
		float drift = smoothstep(0.5, 0.75, n_mid * 0.55 + n_small * 0.3 + n_fine * 0.15);
		float bare = smoothstep(0.52, 0.76, vn(world_pos * 0.17 + 31.0) * 0.6 + vn(world_pos * 0.7 + 11.0) * 0.4);
		w[1] += open_ground * drift * 1.15;
		w[3] += open_ground * bare;
	}

	// Her türün "yüksekliği" = ağırlığı + dokunun o noktadaki parlaklığı (+ sınırı bozan gürültü). Payı yükseklikle üstel
	// büyür: en yüksek olan öne çıkar, ona yakın olanlar (blend_depth) karışır. Tek geçiş: ara sonuç saklanmaz (hızlı).
	vec3 albedo = vec3(0.0);
	vec3 nrm = vec3(0.0);
	float rough = 0.0;
	float total = 0.0;
	float steep = 3.0 / blend_depth;
	for (int i = 0; i < 12; i++) {
		if (w[i] > 0.05) {
			float s = 1.0 / scale[i];
			vec3 avg = average[i];
			vec3 uvw = vec3(UV * s, float(i));
			float s2 = s * 0.6;
			vec3 uvw2 = vec3(turn * UV * s2 + 0.37, float(i));
			vec3 a1 = avg;
			vec3 a2 = avg;
			vec3 n1 = vec3(0.0, 0.0, 1.0);
			vec3 n2 = n1;
			// Çoğu yerde iki örnekten yalnızca biri görünür: ötekini hiç okuma
			if (mix2 < 0.99) {
				a1 = textureGrad(albedo_layers, uvw, dx * s, dy * s).rgb;
				a1 *= mix(vec3(1.0), avg / max(textureLod(albedo_layers, uvw, 4.5).rgb, vec3(0.005)), flatten[i]);
				n1 = textureGrad(normal_layers, uvw, dx * s, dy * s).rgb * 2.0 - 1.0;
			}
			if (mix2 > 0.01) {
				vec2 dx2 = turn * dx * s2;
				vec2 dy2 = turn * dy * s2;
				a2 = textureGrad(albedo_layers, uvw2, dx2, dy2).rgb;
				a2 *= mix(vec3(1.0), avg / max(textureLod(albedo_layers, uvw2, 4.5).rgb, vec3(0.005)), flatten[i]);
				n2 = textureGrad(normal_layers, uvw2, dx2, dy2).rgb * 2.0 - 1.0;
				n2.xy = n2.xy * turn; // doku gibi geri döndür
			}
			// Dik kayada yukarıdan bakan doku aşağı doğru uzar: orada yandan bakan (yatay eksen ve yükseklik) örnek kullanılır
			float wall = i == 11 ? smoothstep(0.5, 0.72, length(facing)) : 0.0;
			if (wall > 0.01) {
				float level = length(world_pos);
				float turned = smoothstep(-0.12, 0.12, abs(facing.x) - abs(facing.y) + (n_mid - 0.5) * 0.2); // 1: x'e bakan yüz
				vec2 lx = vec2(dFdx(level), dFdy(level));
				vec3 wa = vec3(0.0);
				vec3 wn = vec3(0.0);
				if (turned > 0.01) {
					vec3 at = vec3(UV.y * s, -level * s, 11.0);
					wa += textureGrad(albedo_layers, at, vec2(dx.y, -lx.x) * s, vec2(dy.y, -lx.y) * s).rgb * turned;
					vec3 n = textureGrad(normal_layers, at, vec2(dx.y, -lx.x) * s, vec2(dy.y, -lx.y) * s).rgb * 2.0 - 1.0;
					wn += vec3(n.y * sign(facing.x), n.x, n.z) * turned;
				}
				if (turned < 0.99) {
					vec3 at = vec3(UV.x * s, -level * s, 11.0);
					wa += textureGrad(albedo_layers, at, vec2(dx.x, -lx.x) * s, vec2(dy.x, -lx.y) * s).rgb * (1.0 - turned);
					vec3 n = textureGrad(normal_layers, at, vec2(dx.x, -lx.x) * s, vec2(dy.x, -lx.y) * s).rgb * 2.0 - 1.0;
					wn += vec3(n.x, n.y * sign(facing.y), n.z) * (1.0 - turned);
				}
				a1 = mix(a1, wa, wall);
				a2 = mix(a2, wa, wall);
				n1 = mix(n1, wn, wall);
				n2 = mix(n2, wn, wall);
			}
			// Kontrastı koruyan karışım: iki örneğin ortalaması solgunlaşır, ortalama renk etrafında yeniden açılır
			vec3 blended = max(avg + (mix(a1, a2, mix2) - avg) * inversesqrt((1.0 - mix2) * (1.0 - mix2) + mix2 * mix2), vec3(0.0));
			float lum = dot(blended, vec3(0.3, 0.6, 0.1)) / max(dot(avg, vec3(0.3, 0.6, 0.1)), 0.004);
			float high = clamp(lum * 0.5, 0.0, 1.0); // 0.5 = ortalama
			if (i == 11) { // kaya: bembeyaz likenler kar gibi duruyordu
				blended /= 1.0 + max(lum - 1.4, 0.0) * 0.8;
				// Katmanlar: yüksekliğe göre açık koyu, gürültüyle dalgalı şeritler
				float level = length(world_pos) + n_big * 5.0 + n_mid * 1.6;
				blended *= 1.0 + strata * ((vn(vec3(level * 0.42, 3.0, 9.0)) - 0.5) * 1.6 + (vn(vec3(level * 1.7, 17.0, 5.0)) - 0.5));
			}
			vec3 col = blended * mix(vec3(1.0), palette[i] / max(avg, vec3(0.005)), tint[i]);
			col *= mix(1.0, smoothstep(0.0, 0.42, high), cavity);
			float green = moss[i] * smoothstep(0.52, 0.2, high - (n_mid - 0.5) * 0.7 - (n_small - 0.5) * 0.35);
			col = mix(col, vec3(0.045, 0.058, 0.018) * (0.7 + 0.8 * n_fine), green);
			float edge = 4.0 * w[i] * max(1.0 - w[i], 0.0); // yalnızca geçişte
			float h = w[i] + (high - 0.5) * 0.55 * min(edge + 0.15, 1.0) + (fract(float(i) * 0.618) - 0.5) * (n_small + n_fine - 1.0) * edge;
			float k = exp(h * steep);
			albedo += col * k;
			nrm += mix(n1, n2, mix2) * k;
			rough += textureGrad(rough_layers, uvw, dx * s, dy * s).r * k;
			total += k;
		}
	}
	total = max(total, 1e-4);
	float shade = n_big * 0.5 + n_mid * 0.3 + n_small * 0.2;
	ALBEDO = albedo / total * COLOR.rgb * (1.0 + macro * (shade - 0.5) * 2.0);
	NORMAL_MAP = normalize(nrm / total) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = rough / total;
	// Kar (köşe renginin saydamlığı = karsızlık): çukurlara ve düz yerlere tutunur
	float snow = smoothstep(0.35, 0.65, (1.0 - COLOR.a) * 1.25 - 0.25 + (n_mid - 0.5) * 0.7 + (n_small - 0.5) * 0.5) * step(0.02, 1.0 - COLOR.a);
	ALBEDO = mix(ALBEDO, vec3(0.5, 0.53, 0.56) * (0.85 + 0.3 * n_fine), snow * 0.85);
}
