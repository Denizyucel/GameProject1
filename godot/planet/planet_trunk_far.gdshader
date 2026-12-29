// 34 m'den uzaktaki sade ağaçların gövdesi (planet_materials.gd FAR): planet_surface.gdshader'ın renk ve kir payı, dokunun dışında
// her şeyi köşede hesaplanmış. Yakındaki ağaç planet_surface.gdshader ile çizilir.
shader_type spatial;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 color = vec3(1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform float grime = 0.6;
uniform float grime_height = 1.6; // m
varying float tone;

void vertex() {
	float seed = fract(dot(floor(MODEL_MATRIX[3].xyz), vec3(0.137, 0.291, 0.553)));
	tone = (0.86 + 0.28 * seed) * mix(1.0, 0.5, grime * smoothstep(grime_height, 0.0, VERTEX.y));
}

void fragment() {
	ALBEDO = texture(albedo_map, UV * uv_scale).rgb * color * tone;
	ROUGHNESS = 0.92;
	SPECULAR = 0.3;
}
