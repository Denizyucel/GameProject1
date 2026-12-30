// Dünya haritası (planet_map.gd): masanın üstünde pirinç ayaklı bir küre, üstünde elle çizilmiş eski harita. Hepsi tek düz resim:
//  1) masa (harita/masa.jpg): Blender'da çizilmiş arka plan; küre büyüdükçe onunla birlikte büyür.
//  2) küre: her pikselin küredeki yönü bulunur; mürekkep küp dokudan (harita/murekkep.png, tools/textures/make_map.mjs), kâğıdın rengi arazi
//     verisinden (kara koyu, deniz açık sarı) ve gürültüden (leke, lif, kırışık), ışığı harita/isik.png'den.
//  3) halka (harita/halka.png): kürenin önünden geçen yatay halka; yakınlaşınca kaybolur (ring).
shader_type canvas_item;

uniform samplerCube ink : filter_linear_mipmap; // 0 kâğıt, 1 mürekkep; yukarısı kuzey
uniform sampler2DArray heights : filter_nearest, repeat_disable; // m, deniz seviyesi 0 (Planet.data_textures)
uniform sampler3D noise : filter_linear_mipmap, repeat_enable; // PlanetMaterials.noise_cube
uniform sampler2D desk : filter_linear_mipmap, repeat_disable;
uniform sampler2D ring_layer : filter_linear_mipmap, repeat_disable;
uniform sampler2D light_layer : filter_linear, repeat_disable; // 2 x 2: üst ışık, alt parıltı; sol halkasız, sağ halkalı
uniform vec4 desk_frame = vec4(-6.0, 6.0, 1.7, -3.5); // masa resminin sol, sağ, üst, alt kenarı (kürenin yarıçapı cinsinden)
uniform vec2 area = vec2(1280.0, 720.0); // haritanın ekrandaki boyutu (px)
uniform vec2 globe_at = vec2(640.0, 360.0); // kürenin ortası (px)
uniform float globe_px = 300.0; // yarıçapı (px)
uniform mat3 view = mat3(1.0); // ekran (sağ, yukarı, bize doğru) → gezegende yön
uniform float ring : hint_range(0.0, 1.0) = 1.0; // yatay halka ne kadar görünür
uniform float reading : hint_range(0.0, 1.0) = 0.0; // 0: masadaki küre, 1: harita okunuyor (ışık düzgün, parıltı az, çevre karanlık)
uniform vec3 sea_paper : source_color = vec3(0.93, 0.74, 0.41);
uniform vec3 land_paper : source_color = vec3(0.83, 0.60, 0.25);
uniform vec3 stain : source_color = vec3(0.52, 0.29, 0.10);
uniform vec3 ink_color : source_color = vec3(0.13, 0.065, 0.035);
uniform float exposure = 1.75;

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

// make_desk_images.py tone() ile aynı: küre ile masa aynı ışıkta dursun
vec3 tone(vec3 c) {
	c = clamp(c * (1.0 + c / 16.0) / (1.0 + c) * 1.25, 0.0, 1.0);
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}

// Planet.height_at'ın aynısı
float height_at(vec3 d) {
	float grid = float(textureSize(heights, 0).x - 1);
	vec3 a = abs(d);
	int face;
	vec2 t;
	if (a.x >= a.y && a.x >= a.z) {
		face = d.x > 0.0 ? 0 : 1;
		t = vec2(d.x > 0.0 ? -d.z : d.z, d.y) / a.x;
	} else if (a.y >= a.z) {
		face = d.y > 0.0 ? 2 : 3;
		t = vec2(d.x, d.y > 0.0 ? -d.z : d.z) / a.y;
	} else {
		face = d.z > 0.0 ? 4 : 5;
		t = vec2(d.z > 0.0 ? d.x : -d.x, d.y) / a.z;
	}
	vec2 g = clamp((atan(t) * 4.0 / PI + 1.0) * 0.5 * grid, 0.0, grid - 0.001);
	ivec3 o = ivec3(ivec2(g), face);
	vec2 f = fract(g);
	return mix(
		mix(texelFetch(heights, o, 0).r, texelFetch(heights, o + ivec3(1, 0, 0), 0).r, f.x),
		mix(texelFetch(heights, o + ivec3(0, 1, 0), 0).r, texelFetch(heights, o + ivec3(1, 1, 0), 0).r, f.x), f.y);
}

vec3 light_tile(vec2 p, vec2 tile) {
	return to_linear(texture(light_layer, (p * 0.49 + 0.5 + tile) * 0.5).rgb) * 4.0;
}

void fragment() {
	vec2 p = (UV * area - globe_at) / globe_px; // y aşağı
	float r = length(p);
	vec3 color = texture(desk, vec2((p.x - desk_frame.x) / (desk_frame.y - desk_frame.x), (desk_frame.z + p.y) / (desk_frame.z - desk_frame.w))).rgb;
	color *= mix(1.0, 0.4, reading);

	float z = sqrt(max(1.0 - r * r, 0.0)); // kürenin dışında da hesaplanır: kenarı yumuşak karışsın
	vec3 d = normalize(view * vec3(p.x, -p.y, z));
	float h = height_at(d);
	float cloud = texture(noise, d * 0.35).r * 0.6 + texture(noise, d * 0.9 + 0.3).r * 0.4;
	float fibre = texture(noise, d * 5.0).r * 0.55 + texture(noise, d * vec3(19.0, 23.0, 17.0)).r * 0.45;
	float fold = 1.0 - smoothstep(0.0, 0.035, abs(texture(noise, d * 0.7 + 0.6).r - 0.5)); // eski kırışıklar
	vec3 paper = mix(to_linear(sea_paper), to_linear(land_paper), smoothstep(-0.6, 0.6, h));
	paper *= 1.0 - (h < 0.0 ? 0.3 * exp(h * 0.16) : 0.22 * exp(-h * 0.35)); // kıyıda suluboya gibi koyulaşır
	paper = mix(paper, to_linear(stain), smoothstep(0.5, 0.85, cloud) * 0.55);
	paper *= mix(0.86, 1.1, fibre) * (1.0 - 0.06 * fold);
	float line = texture(ink, d).r;
	line = 1.0 - pow(1.0 - line, mix(3.2, 1.7, reading)); // uzaktan ince çizgiler solmasın
	// Göze göre karışır (karekök): ışığa göre karışınca ince çizgiler kâğıtta kayboluyordu
	paper = mix(sqrt(paper), sqrt(to_linear(ink_color)), line * mix(0.86, 1.0, fibre));
	paper *= paper;

	vec2 at = p * min(1.0, 0.985 / max(r, 1e-4));
	vec3 lamp = mix(light_tile(at, vec2(0.0)), light_tile(at, vec2(1.0, 0.0)), ring);
	vec3 shine = mix(light_tile(at, vec2(0.0, 1.0)), light_tile(at, vec2(1.0)), ring);
	vec3 even = vec3(1.0, 0.89, 0.72) * mix(0.32, 0.78, smoothstep(0.0, 0.75, z)) * (1.0 - 0.16 * p.x - 0.1 * p.y); // okurken: soldan yumuşak mum ışığı
	lamp = mix(lamp, even, reading * 0.85);
	vec3 globe = tone(paper * lamp * exposure + shine * mix(0.8, 0.12, reading));
	color = mix(globe, color, smoothstep(-0.8, 0.8, (r - 1.0) * globe_px));

	if (ring > 0.0) {
		vec4 brass = texture(ring_layer, p / 3.0 + 0.5);
		color = mix(color, brass.rgb, brass.a * ring);
	}
	vec2 corner = UV - 0.5;
	color *= 1.0 - 0.75 * smoothstep(0.18, 0.62, dot(corner, corner)); // ekranın köşeleri kararır
	COLOR = vec4(color, 1.0);
}
