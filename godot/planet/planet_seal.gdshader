// Gümüş mühür (açılış sahnesi, planet_library_whole.gd; model assets/kit/muhur.glb, Meshy; kullanıcının görselinden): dışı sarmal
// gümüş, içi kızıl elmas. Taş dokunun kırmızı yerlerinden bulunur; yüzeyi kesilmiş elmas gibi düz yüzlere bölünür (facet), içinde
// ikinci bir kat yüz ve ortadan yayılan köz görünür. turned: X mührü tersine çevirdikçe altın, taşın ortasından dışa yürür.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D metal : filter_linear_mipmap_anisotropic;
uniform sampler3D noise : filter_linear, repeat_enable;
uniform float turned : hint_range(0.0, 1.0) = 0.0;
uniform float glow = 1.0; // taşın içindeki ışık
uniform vec3 ruby : source_color = vec3(0.86, 0.01, 0.06);
uniform vec3 fire : source_color = vec3(1.0, 0.16, 0.06); // taşın ortasındaki köz
uniform vec3 gold : source_color = vec3(1.0, 0.7, 0.26);

uniform float cut_z = -0.04; // modelin düz arkası buradan kesilir (planet_seals.gd CUT)

varying vec3 at;
varying vec3 eye;
varying vec3 out_way;

void vertex() {
	VERTEX.z = max(VERTEX.z, cut_z); // modelin arkası düz: yalnızca kabartmalı yarısı, öteki yanda aynası (planet_seals.gd)
	at = VERTEX;
	out_way = NORMAL;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

// Elmas kesimi: taş, düzlemlerle yontulmuş bir tepe; p'de en alttaki düzlem görünen yüzdür. Sekiz dilim birbirinin aynası
// (fold): xy yüzün eğimi, z kenarına uzaklığı, w yüzün numarası.
vec4 cut_face(vec2 p, vec4 slopes, vec4 heights, float turns) {
	float slice = TAU / turns;
	float angle = atan(p.y, p.x);
	float which = floor(angle / slice + 0.5);
	float local = angle - which * slice;
	float mirror = local < 0.0 ? -1.0 : 1.0;
	local = abs(local);
	float r = length(p);
	vec4 ways = vec4(0.0, slice * 0.5, 0.0, slice * 0.27); // tabla, yıldız, ana yüz, kenar üçgenleri
	vec4 high = heights - slopes * r * cos(vec4(local) - ways);
	float low = 9.0;
	float second = 9.0;
	int face = 0;
	for (int i = 0; i < 4; i++) {
		if (high[i] < low) {
			second = low;
			low = high[i];
			face = i;
		} else if (high[i] < second) {
			second = high[i];
		}
	}
	float way = which * slice + ways[face] * mirror;
	vec2 lean = vec2(cos(way), sin(way));
	float number = float(face) * 1.7 + floor(lean.x * 40.0 + 0.5) * 0.37 + floor(lean.y * 40.0 + 0.5) * 0.61; // aynı yüzün iki yarısı aynı sayı
	return vec4(lean * slopes[face], second - low, number);
}

// Cilalı gümüş ve taş, karanlık salonda yansıtacak ışık bulamıyordu: yönü verilen bakışın gördüğü sahte stüdyo (mum, pencere, karanlık)
float studio(vec3 way) {
	float band = smoothstep(0.25, 0.5, way.y) * (1.0 - smoothstep(0.62, 0.8, way.y));
	float window = smoothstep(0.5, 0.75, way.x) * smoothstep(-0.5, 0.1, way.y);
	float candle = pow(clamp(dot(way, normalize(vec3(-0.7, 0.25, 0.45))), 0.0, 1.0), 18.0);
	float low = smoothstep(0.35, 0.8, -way.y) * 0.25;
	return band * 0.9 + window * 0.55 + candle * 1.4 + low;
}

void fragment() {
	vec4 base = texture(skin, UV);
	vec3 rough = texture(metal, UV).rgb;
	float red = (base.r - max(base.g, base.b)) / max(base.r, 0.02);
	float stone = smoothstep(0.3, 0.55, red) * smoothstep(0.03, 0.08, base.r);
	float side = out_way.z < 0.0 ? -1.0 : 1.0;
	vec3 view = normalize(eye - at);
	float middle = length(at.xy);

	// Altın ortadan dışa yürür
	float lumps = texture(noise, at * 0.55).r - 0.5;
	float fine = texture(noise, at * 1.7 + 0.3).r - 0.5;
	float cover = turned * 1.75 - 0.3 - middle + lumps * 0.6 + fine * 0.12;
	float gilded = smoothstep(0.0, 0.05, cover);
	float edge = smoothstep(-0.05, 0.0, cover) * (1.0 - smoothstep(0.0, 0.14, cover));

	float pixel = length(fwidth(at.xy));
	vec3 top_way = vec3(0.0, 0.0, side);
	vec2 tilt = vec2(0.0);
	float tone = 0.0;
	float sparkle = 0.0; // taşın yüzlerinden dönen ışık
	float star = 0.0;
	float middle_glow = 0.0;
	float veins = 0.0;
	if (stone > 0.01) { // gümüş yerlerde hesaplanmaz
		// Taş: üst yüzleri ve içinden görünen, dibindeki yüzler (bakış açısıyla kayar)
		vec4 top = cut_face(at.xy, vec4(0.0, 0.34, 0.62, 0.86), vec4(0.0, 0.085, 0.215, 0.34), 8.0);
		top_way = normalize(vec3(top.xy, 1.0) * vec3(1.0, 1.0, side));
		vec2 inside = at.xy - (view.xy / max(abs(view.z), 0.4) + top.xy * 0.45) * 0.3;
		vec4 deep = cut_face(inside.yx, vec4(0.9, 0.95, 1.1, 1.3), vec4(0.0, 0.02, 0.1, 0.24), 8.0);
		vec3 deep_way = normalize(vec3(-deep.yx, side));
		vec3 back = reflect(-view, deep_way); // dipten dönen bakış: hangi yöne bakarsa oranın ışığını taşır
		float shine = pow(clamp(dot(back, normalize(vec3(0.5, 0.75, side * 0.45))), 0.0, 1.0), 5.0) + 0.7 * pow(clamp(dot(back, normalize(vec3(-0.8, -0.15, side * 0.6))), 0.0, 1.0), 7.0);
		tone = fract(sin(deep.w * 12.9898 + 4.1) * 43758.5453);
		float flash = fract(sin(top.w * 7.13 + deep.w * 3.71 + 0.6) * 24634.6345); // yüzden yüze sıçrayan parıltı
		vec4 small = cut_face(inside * 2.3 + deep.yx * 0.5, vec4(0.7, 0.95, 1.2, 1.5), vec4(0.0, 0.05, 0.2, 0.42), 8.0); // içten içe yansıyan ufak yüzler
		vec3 small_way = normalize(vec3(-small.yx, side * 0.9));
		float inner = studio(reflect(-view, small_way)) * (0.35 + 0.65 * tone);
		float line = (1.0 - smoothstep(0.0, max(0.0022, pixel), top.z)) * 0.16; // bir pikselden ince olmasın: noktalı çıkıyordu
		float depth = mix(0.35, 1.0, smoothstep(0.0, 0.09, deep.z)); // yüzler kenarına doğru kararır: vitray gibi dümdüz durmasın
		star = pow(clamp(dot(reflect(-view, top_way), normalize(vec3(0.45, 0.6, side * 0.7))), 0.0, 1.0), 60.0) + pow(clamp(dot(back, normalize(vec3(-0.35, 0.55, side * 0.75))), 0.0, 1.0), 40.0) * flash;
		star *= 0.12 + 0.88 * smoothstep(0.35, 0.95, fract(small.w * 3.17 + tone)) * smoothstep(0.0, 0.05, small.z); // parıltı ufak yüzlere bölünür: bütün yüz düz bir karo gibi yanmasın
		sparkle = 0.008 + (tone * tone * 0.10 + smoothstep(0.6, 1.0, flash) * 0.30 + shine * (0.1 + 0.5 * flash) + inner * 0.55) * depth + line;
		tilt = small.xy;
		veins = smoothstep(0.5, 1.0, base.r) * 0.5 + smoothstep(0.12, 0.5, base.g) * 0.7; // dokudaki parlak damarlar
		middle_glow = exp(-middle * middle * 90.0) + 0.07 * exp(-middle * middle * 8.0);
	}
	vec3 stone_color = mix(ruby, gold * vec3(1.0, 0.8, 0.5), gilded);
	vec3 fire_color = mix(fire, gold * 1.3, gilded);

	vec3 silver = vec3(dot(base.rgb, vec3(0.35, 0.5, 0.15))) * vec3(1.02, 1.04, 1.1) * 1.25;
	vec3 frame = mix(silver, silver * silver * gold * 2.2, gilded);
	ALBEDO = mix(frame, stone_color * (0.05 + 0.12 * tone), stone);
	METALLIC = mix(0.85, 0.0, stone);
	ROUGHNESS = mix(clamp(rough.g, 0.16, 0.6), 0.22, stone);
	SPECULAR = mix(0.5, 0.35, stone);
	if (stone > 0.5) {
		NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(normalize(top_way + vec3(tilt, 0.0) * 0.25), 0.0)).xyz);
	} else {
		NORMAL_MAP = texture(bumps, UV).rgb;
	}
	vec3 grain = texture(bumps, UV).rgb * 2.0 - 1.0; // yaklaşık: kabartma dokusunu yüzeye ekle
	vec3 polish = normalize(out_way + vec3(grain.x, grain.y, 0.0) * 0.45);
	vec3 lit = stone_color * sparkle + fire_color * (veins * 0.22 + middle_glow * 1.1) + mix(stone_color, vec3(1.0, 0.8, 0.72), 0.35) * star * 1.5;
	float mirror = studio(reflect(-view, polish));
	EMISSION = lit * stone * glow + frame * (0.03 + 0.12 * gilded + mirror * mix(0.75, 0.6, gilded)) * (1.0 - stone) * min(glow, 1.6) + gold * edge * 1.1;
}
