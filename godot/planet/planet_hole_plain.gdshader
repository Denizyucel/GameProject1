// Düz malzemeli parçalar (cam, lamba, altın, sarmaşık) için görüş penceresi: StandardMaterial3D'nin sade karşılığı, yalnızca
// pencere açıkken takılır (planet_window.gd). Yoksa duvar silinince camlar havada kalırdı.
shader_type spatial;
render_mode cull_disabled;

#include "res://planet/planet_hole.gdshaderinc"

uniform vec4 color : source_color = vec4(1.0);
uniform sampler2D albedo_map : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 emission : source_color = vec3(0.0);
uniform sampler2D emission_map : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float emission_energy = 0.0;
uniform float metallic = 0.0;
uniform float roughness = 0.6;
uniform float cutoff = 0.0;

varying float low;

void vertex() {
	low = VERTEX.y;
}

void fragment() {
	vec4 tex = texture(albedo_map, UV) * color;
	if (tex.a < cutoff || in_hole(VERTEX, VIEW_MATRIX, INV_VIEW_MATRIX, FRAGCOORD.xy, low)) {
		discard;
	}
	ALBEDO = tex.rgb;
	EMISSION = emission * emission_energy * texture(emission_map, UV).rgb;
	METALLIC = metallic;
	ROUGHNESS = roughness;
}
