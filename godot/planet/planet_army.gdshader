// Büyük savaşın kalabalığı (planet_army.gd): hareketi iskeletle değil dokudan okur (tools/build_army.gd). Dokunun her satırı
// bir kare, her sütunu bir köşe. Figür başına (INSTANCE_CUSTOM): x hareketin sırası, y başladığı an (TICK'te bir, 2048'de
// başa döner: ekran kartı bu sayıları yarım duyarlıkta saklar, büyük sayının küsuratı kaybolur), z bir önceki
// hareketten donmuş satır (yumuşak geçiş için; eksi: yok), w parıltı.
shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D places : filter_nearest, repeat_disable;
uniform sampler2D ways : filter_nearest, repeat_disable;
uniform vec4 clips[4]; // ilk satır, kare sayısı, süre (sn), döngü mü
uniform float clock = 0.0; // aynı birimde
const float TICK = 60.0;
uniform float blend = 0.18; // sn
uniform sampler2D albedo_map : source_color, filter_linear_mipmap;
uniform sampler2D rough_map : filter_linear_mipmap, hint_default_white;
uniform vec3 tint = vec3(1.0);
uniform float metallic = 0.0;
uniform float roughness = 1.0;
uniform float glow = 0.0; // kendi renginde ışıma
uniform vec3 flash : source_color = vec3(0.49, 0.77, 1.0);
varying float shine;

void vertex() {
	int column = int(UV2.x * float(textureSize(places, 0).x));
	vec4 clip = clips[int(INSTANCE_CUSTOM.x + 0.5)];
	float since = mod(clock - INSTANCE_CUSTOM.y + 2048.0, 2048.0) / TICK;
	float at = since / clip.z;
	float frame = clip.w > 0.5 ? fract(at) * clip.y : min(at, 1.0) * (clip.y - 1.0);
	float low = floor(frame);
	float high = clip.w > 0.5 ? mod(low + 1.0, clip.y) : min(low + 1.0, clip.y - 1.0);
	ivec2 a = ivec2(column, int(clip.x + low));
	ivec2 b = ivec2(column, int(clip.x + high));
	vec3 p = mix(texelFetch(places, a, 0).xyz, texelFetch(places, b, 0).xyz, frame - low);
	vec3 n = mix(texelFetch(ways, a, 0).xyz, texelFetch(ways, b, 0).xyz, frame - low) * 2.0 - 1.0;
	if (INSTANCE_CUSTOM.z >= 0.0 && since < blend) {
		ivec2 old = ivec2(column, int(INSTANCE_CUSTOM.z));
		float t = smoothstep(0.0, blend, since);
		p = mix(texelFetch(places, old, 0).xyz, p, t);
		n = mix(texelFetch(ways, old, 0).xyz * 2.0 - 1.0, n, t);
	}
	VERTEX = p;
	NORMAL = normalize(n);
	shine = INSTANCE_CUSTOM.w;
}

void fragment() {
	vec3 color = texture(albedo_map, UV).rgb * tint;
	ALBEDO = color;
	METALLIC = metallic;
	ROUGHNESS = roughness * texture(rough_map, UV).g;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	EMISSION = color * glow + flash * shine * (0.25 + rim);
}
