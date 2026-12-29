// Ebediyet Kulesi'nin göğe çıkan ışığı (planet_tower.gd): kenarları ve yukarısı söner, sis örtmez
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

void fragment() {
	float middle = pow(abs(dot(normalize(NORMAL), VIEW)), 1.6);
	float rise = clamp(UV.y * 2.0, 0.0, 1.0); // yan yüzde 0 üst, 0.5 alt
	ALBEDO = vec3(1.0, 0.74, 0.32) * middle * rise * 0.75;
}
