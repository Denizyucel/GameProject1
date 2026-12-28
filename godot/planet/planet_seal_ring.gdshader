// Ana mühürden taşan ışık halkası (planet_broken.gd): iki yerinde boşluk olan, genişleyen ışık perdesi. flat_ring 0: ayakta duran
// perde (silindir, yarıçapı 1), 1: yerdeki izi (2 x 2 m düz kare). Boyu düğümün ölçeğiyle verilir. gap: boşluğun yönü (radyan),
// gap_half: yarı genişliği.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform float flat_ring = 0.0;
uniform vec3 color : source_color = vec3(1.0, 0.74, 0.3);
instance uniform float gap = 0.0;
instance uniform float gap_half = 0.5;
instance uniform float strength = 1.0;
varying vec3 spot;

void vertex() {
	spot = VERTEX;
}

void fragment() {
	float angle = atan(spot.x, spot.z);
	float off = abs(mod(angle - gap + PI * 0.5, PI) - PI * 0.5); // iki boşluk karşılıklı
	float wall = smoothstep(gap_half, gap_half + 0.05, off);
	float rim = 1.0 - smoothstep(0.0, 0.06, abs(off - gap_half - 0.04)); // boşluğun kenarı parlak
	float light;
	if (flat_ring > 0.5) {
		float r = length(spot.xz);
		light = smoothstep(0.72, 0.985, r) * (1.0 - smoothstep(0.985, 1.0, r)) * 0.8;
	} else {
		float high = spot.y + 0.5;
		float flame = 0.75 + 0.25 * sin(angle * 37.0 + TIME * 9.0) * sin(angle * 23.0 - TIME * 7.0);
		light = pow(1.0 - high, 1.4) * flame + (1.0 - smoothstep(0.0, 0.08, high)) * 0.8;
	}
	ALBEDO = mix(color, vec3(1.0, 0.95, 0.8), rim * 0.5) * light * (wall + rim * 0.7) * strength;
}
