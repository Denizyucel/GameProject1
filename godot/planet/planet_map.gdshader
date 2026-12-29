// Dünya haritasının zemini (planet_map.gd): gezegenin haritaya bakan yarısını düz bir resim gibi çizer. Her piksel için
// küredeki yön bulunur, o yönün zemin türü ve yüksekliği okunur (planet_terrain.bin'in kendisi, 6 yüz = 6 katman).
// Renk = türün harita rengi (palette) + tepe gölgesi (ışık sol üstten); deniz derinleştikçe koyulaşır, kıyı ince çizgi.
shader_type canvas_item;

uniform sampler2DArray heights : filter_nearest, repeat_disable; // m, deniz seviyesi 0
uniform sampler2DArray types : filter_nearest, repeat_disable; // zemin türü (0..1 arası; x 255 = GROUND sırası)
uniform vec3 palette[12];
uniform float planet_radius = 1250.0; // m
uniform vec2 area = vec2(1280.0, 720.0); // haritanın ekrandaki boyutu (px)
uniform float globe_px = 300.0; // gezegenin ekrandaki yarıçapı (px)
// Bakış: center haritanın ortasındaki yön, right_dir / up_dir ekranın sağı ve yukarısı (yüzeye teğet)
uniform vec3 center = vec3(0.0, 0.0, 1.0);
uniform vec3 right_dir = vec3(1.0, 0.0, 0.0);
uniform vec3 up_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 shallow_sea : source_color = vec3(0.16, 0.23, 0.25);
uniform vec3 deep_sea : source_color = vec3(0.07, 0.1, 0.12);
uniform vec3 coast : source_color = vec3(0.07, 0.05, 0.04);
uniform vec3 space : source_color = vec3(0.035, 0.028, 0.03);
uniform float relief = 1.2; // tepelerin gölgesi ne kadar abartılsın

const float QUARTER_PI = 0.7853981634;

// Yönün ızgaradaki yeri (Planet.grid_pos): xy = sütun, satır (kesirli), z = yüz
vec3 grid_pos(vec3 d, float grid) {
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
	vec2 c = atan(t) / QUARTER_PI;
	return vec3(clamp((c + 1.0) * 0.5 * grid, 0.0, grid - 0.001), face);
}

float height_at(vec3 d, float grid) {
	vec3 g = grid_pos(d, grid);
	ivec3 o = ivec3(ivec2(g.xy), int(g.z));
	vec2 f = fract(g.xy);
	return mix(
		mix(texelFetch(heights, o, 0).r, texelFetch(heights, o + ivec3(1, 0, 0), 0).r, f.x),
		mix(texelFetch(heights, o + ivec3(0, 1, 0), 0).r, texelFetch(heights, o + ivec3(1, 1, 0), 0).r, f.x), f.y);
}

vec3 type_color(ivec3 at) {
	return palette[int(texelFetch(types, at, 0).r * 255.0 + 0.5)];
}

// Dört köşenin rengi karışır: yakınlaşınca 5 m'lik kareler görünmesin
vec3 ground_color(vec3 d, float grid) {
	vec3 g = grid_pos(d, grid);
	ivec3 o = ivec3(ivec2(g.xy), int(g.z));
	vec2 f = fract(g.xy);
	return mix(
		mix(type_color(o), type_color(o + ivec3(1, 0, 0)), f.x),
		mix(type_color(o + ivec3(0, 1, 0)), type_color(o + ivec3(1, 1, 0)), f.x), f.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * area / globe_px;
	float r = length(p);
	// Kürenin dışında da hesaplanır (kenarın rengiyle), sonra uzay rengine karışır: kenar yumuşak olsun
	float z = sqrt(max(1.0 - r * r, 0.0));
	vec3 d = normalize(right_dir * p.x - up_dir * p.y + center * z);
	float grid = float(textureSize(heights, 0).x - 1);
	float h = height_at(d, grid);
	float reach = max(8.0, planet_radius / globe_px); // komşu örnek: en az 8 m, uzaktan bakınca bir piksel
	vec2 slope = vec2(height_at(normalize(d + right_dir * reach / planet_radius), grid) - h,
		height_at(normalize(d + up_dir * reach / planet_radius), grid) - h) / reach;
	vec3 color;
	if (h > 0.0) {
		vec3 normal = normalize(vec3(-slope * relief, 1.0));
		float light = dot(normal, normalize(vec3(-0.6, 0.6, 0.8))) / 0.686; // düz yerde 1
		color = ground_color(d, grid) * clamp(light, 0.5, 1.35);
	} else {
		color = mix(shallow_sea, deep_sea, clamp(-h / 30.0, 0.0, 1.0));
	}
	float edge = max(length(slope) * planet_radius / globe_px, 0.02); // bir pikselde yükselti kaç m değişir
	color = mix(coast, color, clamp(smoothstep(0.0, 1.6, abs(h) / edge), 0.25, 1.0));
	color *= mix(0.45, 1.0, smoothstep(0.0, 0.55, z)); // kürenin kenarı karanlığa döner
	COLOR = vec4(mix(color, space, smoothstep(-1.0, 1.0, (r - 1.0) * globe_px)), 1.0);
}
