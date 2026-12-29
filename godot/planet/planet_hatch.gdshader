// Bodrum kapağının altı: karanlığa inen basamakların resmi (planet_home.gd). strength 0: karanlık, 1: dipten mavi ışık.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 color : source_color = vec3(0.35, 0.62, 1.0);
uniform float strength = 0.0;

void fragment() {
	float down = 1.0 - UV.y; // 0: ağız, 1: dip (evin duvarı)
	float depth = down / (1.55 - down * 0.75) * 1.25; // derine indikçe sıklaşan basamaklar
	float step_at = fract(depth * 8.0);
	float narrow = depth * 0.2; // iki yan duvar içeri yaklaşır
	float side = smoothstep(narrow - 0.01, narrow + 0.02, min(UV.x, 1.0 - UV.x));
	float tread = mix(0.28, 1.0, smoothstep(0.0, 0.55, step_at)) * smoothstep(1.0, 0.93, step_at);
	float glow = pow(depth, 1.7) * 2.4 + 0.05;
	ALBEDO = mix(vec3(0.004, 0.006, 0.01), color * glow * mix(0.35, tread, side), strength * 0.92 + 0.02);
}
