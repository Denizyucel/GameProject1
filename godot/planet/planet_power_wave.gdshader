// Mühürler X'in içine girince salonu süpüren altın dalga (planet_seals.gd): göğsünden büyüyen ince bir ışık küresi. Yalnızca
// kenarı görünür; değdiği duvarda ve yerde ince bir ışık çizgisi gezer. life: 0 başı, 1 sönmüş.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;

uniform sampler3D noise : filter_linear, repeat_enable;
uniform vec3 color : source_color = vec3(1.0, 0.68, 0.26);
uniform float life = 0.0;
varying vec3 way;

void vertex() {
	way = normalize(VERTEX);
}

void fragment() {
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float lumps = texture(noise, way * 0.3 + vec3(0.0, life * 0.25, 0.0)).r;
	float fine = texture(noise, way * 1.3 - life * 0.4).r;
	float torn = smoothstep(0.2, 0.85, lumps * 0.65 + fine * 0.35); // kenarı düzensiz: sabun köpüğü gibi durmasın
	float left = pow(1.0 - life, 1.5) * smoothstep(0.0, 0.05, life);
	ALBEDO = color * (pow(rim, 2.6) * (1.0 - pow(rim, 9.0)) * (0.1 + 1.7 * torn) + 0.05 * torn) * left;
}
