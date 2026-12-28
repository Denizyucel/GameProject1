// Altın Engizisyoncu'nun ışığı: gökten inen sütun ve yere paralel ışın (planet_inquisitor.gd). Silindirin ortası parlak,
// kenarları yumuşak; boyunca (modelin y'si) fade_from'dan sonra söner.
shader_type spatial;
render_mode unshaded, blend_add, cull_back, shadows_disabled, depth_draw_never;

uniform vec3 color : source_color = vec3(1.0, 0.76, 0.32);
uniform float height = 1.0; // silindirin boyu (m)
uniform float fade_from = 0.5; // 0..1
instance uniform float strength = 1.0;
varying float along;

void vertex() {
	along = VERTEX.y / height + 0.5;
}

void fragment() {
	float core = pow(clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.6);
	float streaks = 0.82 + 0.18 * sin(along * 26.0 - TIME * 22.0);
	float ends = smoothstep(1.0, fade_from, along);
	ALBEDO = mix(color, vec3(1.0, 0.95, 0.82), core * 0.5) * core * streaks * ends * strength;
}
