// X'in zırhı, pelerini ve halesi (planet_x.gd): insan hali koyu çelik ve lacivert kumaş; altın, göğsünden (chest) dışa doğru
// reach metreye kadar yayılır. Kenarı düzensiz ve köz gibi parlar. Bütünüyle altınken Işık Tiranı'yla aynı görünür
// (planet_enemy.gd GOLD_*, planet_tyrant.gd dress). Hale yalnızca altınla var olur: altın değmeyen yeri çizilmez.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D metal : filter_linear_mipmap_anisotropic;
uniform sampler3D noise : filter_linear, repeat_enable;
uniform vec3 plain : source_color = vec3(0.5, 0.54, 0.6); // insan halinin rengi
uniform float plain_light = 2.6;
uniform float cloak = 0.0; // 1: bütün kumaş plain renginde (pelerin altın sarısı boyalı)
uniform float later = 0.0; // altın buraya bu kadar geç varır (m): hale en son
uniform float plain_metal = 1.0;
uniform vec3 tint = vec3(1.4, 1.34, 1.2);
uniform vec3 glow_tint = vec3(1.0);
uniform float glow = 0.07;
uniform vec3 ember : source_color = vec3(1.0, 0.66, 0.24);
uniform vec3 chest = vec3(0.0); // dünyada
uniform float reach = -1.0; // m; eksi: hiç altın yok
uniform float heat = 0.0; // altın yeni döküldü: kor gibi ışır, sonra soğur
uniform bool halo = false;

// Diz çökünce kumaş yere serilir: pelerin ve etek baldır kemiklerine bağlı, dizler bükülünce arkada dik kalıyorlardı
uniform float drape = 0.0; // 0..1
uniform vec3 hips = vec3(0.0); // dünyada
uniform vec3 back = vec3(0.0, 0.0, 1.0); // arkası
uniform float ground = 0.0; // yerin gezegenin merkezine uzaklığı (m)

#include "res://planet/planet_cape.gdshaderinc"

varying vec3 at;

void vertex() {
	if (cloth) {
		cape_place(UV2, CUSTOM0.xyz, VERTEX, NORMAL, TANGENT);
		BINORMAL = cross(NORMAL, TANGENT);
	}
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (drape > 0.0 && !halo && !cloth) {
		float fabric = mix(1.0 - smoothstep(0.3, 0.6, textureLod(metal, UV, 2.0).b), 1.0, cloak);
		float behind = smoothstep(-0.12, 0.16, dot(at - hips, back));
		float high = max(length(at) - ground, 0.0);
		float low = 1.0 - smoothstep(0.5, 0.72, high); // kolları ve sırtı değil
		float aside = abs(dot(at - hips, cross(normalize(at), back)));
		low *= 1.0 - smoothstep(0.28, 0.42, aside);
		at -= normalize(at) * high * 0.86 * behind * low * fabric * drape;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	}
}

void fragment() {
	vec4 base = texture(skin, UV);
	vec3 rough = texture(metal, UV).rgb;
	NORMAL_MAP = texture(bumps, UV).rgb;
	vec3 local = at - chest;
	float lumps = texture(noise, local * 0.9 + 0.37).r - 0.5;
	float veins = abs(texture(noise, local * 2.3 + 0.71).r - 0.5); // altın önce damarlardan yürür
	float fine = texture(noise, local * 7.0).r - 0.5;
	float cover = reach - length(local) - later + lumps * 0.45 - veins * 0.4 + fine * 0.05; // artı: altın (m)
	float gilded = smoothstep(0.0, 0.02, cover);
	float edge = smoothstep(-0.035, 0.0, cover) * (1.0 - smoothstep(0.0, 0.055, cover));
	if (halo && gilded < 0.5) {
		discard;
	}
	float tone = dot(base.rgb, vec3(0.3, 0.55, 0.15));
	float gold = smoothstep(0.0, 0.12, (base.r - base.b) / max(base.r, 0.02) - 0.15); // altın işlemeler çelik olur, kumaş kendi renginde
	vec3 human = mix(base.rgb * 0.8, plain * (0.1 + tone * plain_light), max(gold, cloak));
	ALBEDO = mix(human, base.rgb * tint, gilded);
	METALLIC = rough.b * mix(plain_metal, 1.0, gilded);
	ROUGHNESS = mix(clamp(rough.g * 1.1, 0.25, 1.0), rough.g, gilded);
	EMISSION = base.rgb * glow_tint * glow * gilded + ember * edge * 1.5 + ember * (0.03 + tone * tone * 1.7) * heat * gilded;
}
