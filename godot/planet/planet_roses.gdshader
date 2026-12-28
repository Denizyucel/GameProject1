// Evlerin duvarına tırmanan gül (tools/planet/roses.mjs; çizimler tools/textures/make_roses.mjs). Görüş penceresi içinde
// (planet_window.gd yalnızca ayarını verir): ev silinirken sarmaşık havada kalmasın.
shader_type spatial;
render_mode cull_disabled;

#include "res://planet/planet_hole.gdshaderinc"

uniform sampler2D drawing : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D drawing_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float leaf_bright = 1.25;
uniform float rose_bright = 1.5;

varying float low;

void vertex() {
	low = VERTEX.y;
	// Yaprakların uçları rüzgârda hafifçe kalkar (karenin ortası durur)
	vec2 tip = abs(fract(UV * 2.0) - 0.5) * 2.0;
	float free = UV.y < 0.5 ? max(tip.x, tip.y) : 0.0;
	VERTEX += NORMAL * sin(TIME * 1.4 + VERTEX.y * 2.0 + VERTEX.x * 1.3 + VERTEX.z * 1.7) * 0.012 * free;
}

void fragment() {
	vec4 tex = texture(drawing, UV);
	float level = textureQueryLod(drawing, UV).x;
	if (tex.a * (1.0 + level * 0.14) < 0.45 || in_hole(VERTEX, VIEW_MATRIX, INV_VIEW_MATRIX, FRAGCOORD.xy, low)) {
		discard;
	}
	bool leaf = UV.y < 0.5;
	ALBEDO = tex.rgb * (leaf ? leaf_bright : rose_bright);
	BACKLIGHT = leaf ? tex.rgb * 0.4 : vec3(0.0);
	ROUGHNESS = leaf ? 0.6 : 0.75;
	SPECULAR = 0.3;
	NORMAL_MAP = texture(drawing_normal, UV).rgb;
	NORMAL_MAP_DEPTH = 0.9;
}
