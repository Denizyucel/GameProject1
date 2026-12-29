// Sisli Orman'da yerde süzülen sis (planet_forest_mist.gd): kameraya dönük büyük, yumuşak lekeler. COLOR.a: o anki koyuluğu.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(0.42, 0.45, 0.46);
uniform sampler3D noise_cube : filter_linear, repeat_enable;
varying float turn;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	turn = INSTANCE_CUSTOM.x;
	vec2 size = INSTANCE_CUSTOM.yz;
	vec4 view = VIEW_MATRIX * vec4(at, 1.0);
	view.xy += VERTEX.xy * size;
	POSITION = PROJECTION_MATRIX * view;
	// Derinliği biraz öne al: leke zemine batıp keskin bir çizgiyle kesilmesin (ekrandaki yeri değişmez)
	vec4 nearer = PROJECTION_MATRIX * vec4(view.xy, min(view.z + size.y * 1.2, -0.2), 1.0);
	POSITION.z = nearer.z / nearer.w * POSITION.w;
	// TPS'te kameranın yanından geçerken ekranı kaplamasın
	COLOR.a *= PROJECTION_MATRIX[3][3] > 0.5 ? 1.0 : smoothstep(3.0, 11.0, -view.z);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float puff = textureLod(noise_cube, vec3(UV * vec2(0.2, 0.09) + turn, turn + TIME * 0.004), 0.0).r * 0.65
			+ textureLod(noise_cube, vec3(UV * vec2(0.42, 0.2) - turn, turn - TIME * 0.007), 0.0).r * 0.35;
	ALBEDO = color;
	ALPHA = COLOR.a * smoothstep(1.0, 0.15, length(p)) * smoothstep(0.2, 0.75, puff);
}
