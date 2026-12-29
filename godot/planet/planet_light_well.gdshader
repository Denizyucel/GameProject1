// Kulenin ortasında göğe akan ışık (planet_climb.gd): ucu olmayan bir sütun; içinde yukarı kayan damarlar
shader_type spatial;
render_mode unshaded, blend_add, cull_back, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.76, 0.34);
uniform float strength = 1.0;
uniform float height = 61.0;
uniform vec3 seen = vec3(0.0); // oyuncunun göğsü (dünya): izometrikte ışık önüne girince orası açılır
uniform float window = 0.0; // 1: izometrik
varying vec3 spot;

void vertex() {
	spot = VERTEX;
}

void fragment() {
	float core = pow(clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 1.8);
	float angle = atan(spot.x, spot.z);
	float flow = 0.0;
	for (int i = 0; i < 3; i++) {
		float n = float(i);
		flow += sin(angle * (3.0 + n * 2.0) + spot.y * (0.35 + n * 0.23) - TIME * (3.2 + n * 1.7) + n * 2.1);
	}
	float veins = 0.72 + 0.28 * smoothstep(-0.6, 1.8, flow);
	float ends = smoothstep(0.0, 3.0, height * 0.5 - abs(spot.y));
	vec3 him = (VIEW_MATRIX * vec4(seen, 1.0)).xyz;
	float open = window * step(him.z, VERTEX.z) * (1.0 - smoothstep(1.6, 3.4, distance(him.xy, VERTEX.xy)));
	ALBEDO = (1.0 - 0.88 * open) * mix(color, vec3(1.0, 0.93, 0.74), core * 0.55) * core * veins * ends * strength;
}
