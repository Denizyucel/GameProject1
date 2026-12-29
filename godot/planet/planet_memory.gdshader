// Hafıza Mahzeni'nin donmuş anıları ve uyanan gölgeler (planet_memory.gd, planet_shade.gd): buz gibi koyu bir yüzey, kenarları
// ışır (fresnel: yüzey bize yan döndükçe parlar). life 0: donmuş, içinde buz damarları; 1: zaman akıyor, içi aydınlık.
// Silinen yerler gürültüyle noktalı erir: fade (belirme / dağılma), faint (hep yarı görünür), mist (ayakları sise karışır).
shader_type spatial;
render_mode cull_disabled;

uniform vec3 body : source_color = vec3(0.24, 0.38, 0.58);
uniform vec3 rim : source_color = vec3(0.45, 0.72, 1.0);
uniform float rim_power = 2.2;
uniform float rim_glow = 1.0;
uniform float veins = 1.0;
uniform float life = 0.0;
uniform float faint = 0.0;
uniform float mist = 0.0; // modelin kendi ölçüsüyle bu yüksekliğin altı erir
uniform float noise_scale = 0.4; // küçük = iri lekeler
uniform float skin_mix = 0.0; // modelin kendi dokusunun koyu / açık yerleri ne kadar görünsün (Ayna Tayfı: yüzü seçilsin)
uniform sampler2D skin : source_color, filter_linear_mipmap, hint_default_white;
uniform sampler3D noise : filter_linear, repeat_enable;
instance uniform float fade : hint_range(0.0, 1.0) = 0.0;

varying vec3 spot;

void vertex() {
	spot = VERTEX;
}

void fragment() {
	float cloud = texture(noise, spot * noise_scale + vec3(0.0, -TIME * 0.12 * max(life, step(0.001, mist)), 0.0)).r;
	float gone = max(fade, faint);
	if (mist > 0.0) {
		gone = max(gone, 0.85 * (1.0 - smoothstep(0.0, mist, spot.y)));
	}
	float edge = 0.0;
	if (gone > 0.0) {
		float grain = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
		float left = mix(clamp((cloud - 0.5) * 2.2 + 0.5, 0.0, 1.0), grain, 0.55) - gone * 1.02;
		if (left < 0.0) {
			discard;
		}
		edge = (1.0 - smoothstep(0.0, 0.18, left)) * step(0.001, fade);
	}
	float facing = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float glance = pow(1.0 - facing, rim_power);
	float ice = 1.0 - smoothstep(0.0, 0.035, abs(texture(noise, spot * noise_scale * 2.3).r - 0.5));
	float tone = mix(1.0, 0.25 + 2.6 * dot(texture(skin, UV).rgb, vec3(0.333)), skin_mix);
	ALBEDO = body * mix(1.0, 1.7, life) * tone;
	ROUGHNESS = mix(0.22, 0.55, life);
	EMISSION = rim * (glance * rim_glow * mix(1.0, 1.5, life) + ice * veins * 0.35 * (1.0 - life) + life * 0.16 * tone + edge * 1.5);
}
