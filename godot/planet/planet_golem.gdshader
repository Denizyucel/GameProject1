// Kemik goleminin yüzeyi: Meshy'nin dokuları olduğu gibi, üstüne üç dokunuş: çatlaklar koyulaşır (contrast), kemik
// hafif sararır (tint) ve dokudaki mavi yerler (göz çukurları) ışır. planet_golem.gd modelin malzemesinden kurar.
shader_type spatial;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D roughness_map : filter_linear_mipmap;
uniform float contrast = 1.45;
uniform vec3 tint : source_color = vec3(1.0, 0.96, 0.88);
uniform vec3 soul : source_color = vec3(0.35, 0.68, 1.0);
uniform float eye_glow = 1.7;
uniform float ghost = 0.0; // 0..1: TPS'te kamerayla oyuncunun arasına girince noktalı silinir (gölgesi durur)

void fragment() {
	if (ghost > 0.0 && !IN_SHADOW_PASS) {
		// Aralıklı gürültü: noktalar düzenli bir ızgara gibi görünmez
		float grain = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
		if (grain < ghost) {
			discard;
		}
	}
	vec3 bone = texture(albedo_map, UV).rgb;
	float blue = smoothstep(0.02, 0.12, bone.b - bone.r);
	float light = dot(bone, vec3(0.3, 0.6, 0.1));
	// 0.22: kemiğin orta tonu yerinde kalır, altındakiler koyulaşır, üstündekiler biraz açılır
	ALBEDO = bone * tint * pow(clamp(light / 0.22, 0.02, 1.7), contrast - 1.0) * (1.0 - blue);
	EMISSION = soul * blue * eye_glow;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = 1.3;
	ROUGHNESS = max(texture(roughness_map, UV).g, 0.55);
	METALLIC = 0.0;
}
