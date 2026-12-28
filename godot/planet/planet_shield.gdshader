// Işık Tiranı'nın kalkanı (planet_tyrant.gd): kenarı parlayan, üstünde altın bir ağ dolaşan küre. strength: görünürlüğü,
// struck: vurulunca bir an parlar.
shader_type spatial;
render_mode unshaded, blend_add, cull_back, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.76, 0.32);
instance uniform float strength = 1.0;
instance uniform float struck = 0.0;
varying vec3 spot;

void vertex() {
	spot = normalize(VERTEX);
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.2);
	float around = atan(spot.x, spot.z);
	float net = 0.0;
	net = max(net, smoothstep(0.93, 1.0, cos(around * 9.0 + spot.y * 7.0 + TIME * 0.7)));
	net = max(net, smoothstep(0.93, 1.0, cos(around * 9.0 - spot.y * 7.0 - TIME * 0.7)));
	net *= 1.0 - smoothstep(0.7, 0.98, abs(spot.y));
	float wave = 0.8 + 0.2 * sin(spot.y * 10.0 - TIME * 4.0);
	ALBEDO = mix(color, vec3(1.0, 0.95, 0.8), struck * 0.6) * (rim * 1.1 + net * 0.35 + 0.05 + struck * 0.5) * wave * strength;
}
