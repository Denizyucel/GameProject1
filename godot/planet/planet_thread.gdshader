// Mühürden X'in göğsüne akan ışık ipliği (planet_seals.gd): düz bir şerit; uçları from ve to (dünyada), ortası kabarır ve burgu gibi
// kıvrılır, yüzü hep kameraya döner. Işık boncukları göğse doğru akar. phase: aynı mührün iplikleri birbirine dolansın.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform;

uniform vec3 near_color : source_color = vec3(1.0, 0.2, 0.08); // mühürden yana
uniform vec3 far_color : source_color = vec3(1.0, 0.74, 0.3); // göğüsten yana
uniform vec3 from = vec3(0.0);
uniform vec3 to = vec3(0.0, 1.0, 0.0);
uniform float strength = 0.0;
uniform float phase = 0.0;
uniform float width = 0.06; // m
varying float along;

vec3 place(float v) {
	vec3 up = normalize(from);
	vec3 way = to - from;
	vec3 side = normalize(cross(way, up) + vec3(0.0001));
	vec3 high = normalize(cross(side, way));
	float free = v * (1.0 - v) * 4.0; // uçları bağlı
	float slow = v * (3.0 + sin(phase * 2.3) * 1.6) - TIME * (1.6 + sin(phase) * 0.7) + phase;
	float quick = v * 11.0 - TIME * 4.3 + phase * 3.1;
	float reach = 0.13 + 0.07 * sin(phase * 5.1);
	vec3 sway = side * (cos(slow) * reach + cos(quick) * 0.022) + high * (sin(slow) * reach + sin(quick * 0.8) * 0.022);
	return mix(from, to, v) + sway * free + up * free * 0.14;
}

void vertex() {
	along = VERTEX.y + 0.5;
	vec3 p = place(along);
	vec3 view = normalize(INV_VIEW_MATRIX[3].xyz - p);
	vec3 way = normalize(place(min(along + 0.02, 1.02)) - place(along - 0.02));
	p += normalize(cross(way, view)) * VERTEX.x * width;
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float u = UV.x * 2.0 - 1.0;
	float core = exp(-u * u * 90.0);
	float haze = exp(-u * u * 7.0) * (1.0 - u * u);
	float beads = pow(0.5 + 0.5 * sin(along * 24.0 - TIME * 15.0 + phase * 2.0), 6.0);
	vec3 color = mix(near_color, far_color, smoothstep(0.0, 0.5, along));
	ALBEDO = (color * (haze * (0.12 + 0.45 * beads)) + mix(color, vec3(1.0, 0.92, 0.75), 0.6) * core * (0.35 + 1.5 * beads)) * strength;
}
