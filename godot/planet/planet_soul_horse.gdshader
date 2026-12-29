// Altından kurtulan atın ruhu (planet_gilt_horse.gd): içi boş mavi ışık; kenarları parlak, içinden duman geçer, geriye doğru dağılır.
// show: görünürlük (0..1); melt: arkadan öne dağılma (0..1).
shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_prepass_alpha, shadows_disabled, fog_disabled;

uniform sampler3D noise : filter_linear, repeat_enable;
uniform vec3 color : source_color = vec3(0.27, 0.6, 1.0);
uniform float show = 1.0;
uniform float melt = 0.0;

varying vec3 at;

void vertex() {
	at = VERTEX * 3.2; // planet_horse.gd SCALE
	VERTEX += NORMAL * (texture(noise, at * 0.7 + vec3(0.0, 0.0, TIME * 0.5)).r - 0.5) * 0.018;
}

void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.7);
	float smoke = texture(noise, at * vec3(0.9, 0.9, 0.5) + vec3(0.0, -TIME * 0.12, TIME * 0.5)).r;
	float gone = smoothstep(0.0, 0.35, melt * 1.7 - (at.z + 1.6) / 3.2 + (smoke - 0.5) * 0.9);
	float light = (0.1 + rim * 1.25) * (0.45 + smoke * 1.1);
	ALBEDO = mix(color, vec3(0.75, 0.9, 1.0), rim * 0.55) * light;
	ALPHA = show * (1.0 - gone);
}
