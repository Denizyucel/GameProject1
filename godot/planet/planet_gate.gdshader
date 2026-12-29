// Zirvenin kapısındaki ışık perdesi (planet_climb.gd): ortası ak, kenarlara doğru altın; içinde yukarı akan çizgiler
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 edge : source_color = vec3(0.86, 0.5, 0.16);
uniform vec3 middle : source_color = vec3(1.0, 0.95, 0.8);
uniform vec2 size = vec2(2.5, 9.0); // yarı eni, boyu (m)
varying vec3 spot;

void vertex() {
	spot = VERTEX;
}

void fragment() {
	float x = spot.x / size.x;
	float y = spot.y / size.y;
	float heart = exp(-(x * x * 2.6 + (y - 0.42) * (y - 0.42) * 3.2));
	float rays = 0.0;
	for (int i = 0; i < 4; i++) {
		float n = float(i);
		rays += sin(x * (7.0 + n * 6.0) + n * 1.7 + 0.5 * sin(y * 3.0 - TIME * (0.9 + n * 0.3)));
	}
	rays = 0.86 + 0.07 * rays;
	float rise = 0.94 + 0.06 * sin(y * 16.0 - TIME * 3.4 + x * 2.0);
	ALBEDO = mix(edge, middle, smoothstep(0.1, 0.85, heart)) * rays * rise;
}
