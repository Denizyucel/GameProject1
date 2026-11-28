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
shader_type spatial;
render_mode cull_disabled;

uniform sampler2DArray albedo_layers : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_layers : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rough_layers : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float scale[12]; // tür başına dokunun bir tekrarının boyu (m)
uniform float normal_strength = 1.0;
uniform float sharpness = 2.0; // >1: türler arası geçiş daha dar (ağırlıklar bu üsle keskinleşir)
uniform vec3 palette[12]; // tür renkleri (doğrusal; planet.gd GROUND)
uniform float tint = 0.5; // 0: dokunun kendi rengi, 1: ortalaması tam tür rengi
uniform float flatten[12]; // tür başına düzleştirme (0: dokunun lekeleri kalır, 1: tamamen silinir)
uniform float macro = 0.35; // geniş lekelerin gücü (renk %(1 - macro/2) - %(1 + macro/2))

varying vec4 w0;
varying vec4 w1;
varying vec4 w2;
varying vec3 world_pos;

float h3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vn(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	w0 = CUSTOM0;
	w1 = CUSTOM1;
	w2 = CUSTOM2;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float w[12] = float[12](w0.x, w0.y, w0.z, w0.w, w1.x, w1.y, w1.z, w1.w, w2.x, w2.y, w2.z, w2.w);
	// Dallanmanın içinde texture() mipmap seçemez (komşu piksel farklı dala girebilir): türevleri dışarıda al.
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	const mat2 turn = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float mix2 = smoothstep(0.3, 0.7, vn(world_pos * 0.11));
	vec3 albedo = vec3(0.0);
	vec3 nrm = vec3(0.0);
	float rough = 0.0;
	float total = 0.0;
	for (int i = 0; i < 12; i++) {
		if (w[i] > 0.004) {
			float k = pow(w[i], sharpness);
			float s = 1.0 / scale[i];
			vec3 uvw = vec3(UV * s, float(i));
			vec3 avg = textureLod(albedo_layers, vec3(0.5, 0.5, float(i)), 20.0).rgb;
			vec3 toward = palette[i] / max(avg, vec3(0.005));
			vec3 a1 = textureGrad(albedo_layers, uvw, dx * s, dy * s).rgb;
			a1 *= mix(vec3(1.0), avg / max(textureLod(albedo_layers, uvw, 4.5).rgb, vec3(0.005)), flatten[i]);
			float s2 = s * 0.6;
			vec3 uvw2 = vec3(turn * UV * s2 + 0.37, float(i));
			vec3 a2 = textureGrad(albedo_layers, uvw2, turn * dx * s2, turn * dy * s2).rgb;
			a2 *= mix(vec3(1.0), avg / max(textureLod(albedo_layers, uvw2, 4.5).rgb, vec3(0.005)), flatten[i]);
			// Kontrastı koruyan karışım: iki örneğin ortalaması solgunlaşır, ortalama renk etrafında yeniden açılır
			vec3 blended = avg + (mix(a1, a2, mix2) - avg) * inversesqrt((1.0 - mix2) * (1.0 - mix2) + mix2 * mix2);
			albedo += max(blended, vec3(0.0)) * mix(vec3(1.0), toward, tint) * k;
			nrm += textureGrad(normal_layers, uvw, dx * s, dy * s).rgb * k;
			rough += textureGrad(rough_layers, uvw, dx * s, dy * s).r * k;
			total += k;
		}
	}
	total = max(total, 1e-4);
	float nz = vn(world_pos * 0.06) * 0.6 + vn(world_pos * 0.23) * 0.4;
	ALBEDO = albedo / total * COLOR.rgb * (1.0 + macro * (nz - 0.5));
	NORMAL_MAP = nrm / total;
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = rough / total;
}
