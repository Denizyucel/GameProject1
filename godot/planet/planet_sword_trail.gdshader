// Kılıç izi (planet_sword_trail.gd). UV.x: 1 bıçağın şimdiki yeri, 0 izin sönen ucu; UV.y: 0 kabzaya yakın, 1 bıçağın ucu.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float strength = 1.0;
uniform vec3 fresh_color : source_color = vec3(1.0, 0.95, 0.88);
uniform vec3 old_color : source_color = vec3(0.93, 0.2, 0.07);

void fragment() {
	float edge = smoothstep(0.35, 0.96, UV.y) * (1.0 - smoothstep(0.985, 1.0, UV.y) * 0.4);
	ALBEDO = mix(old_color, fresh_color, smoothstep(0.35, 1.0, UV.x) * smoothstep(0.4, 1.0, UV.y));
	ALPHA = clamp(edge * UV.x * UV.x * 0.85 * strength, 0.0, 1.0);
}
