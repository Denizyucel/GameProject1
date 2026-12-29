// Pelerinin kumaş hali (planet_cape.gd): köşenin yeri kemiklerden değil, hesaplanan seyrek ağdan (net: COLUMNS x ROWS nokta, metre) okunur. Ağın
// noktaları arasından yumuşak bir eğri geçer (B-spline); köşe o eğrinin çerçevesinde (yana, aşağı, dışa) CUSTOM0 kadar sapar: kıvrımlar durur.
// Kullanımı: vertex() içinde cape_place(UV2, CUSTOM0.xyz, VERTEX, NORMAL, TANGENT); düğümün uzayı ağın uzayıdır.
uniform bool cloth = false;
uniform sampler2D net : filter_nearest, repeat_disable;

void cape_place(vec2 where, vec3 off, inout vec3 at, inout vec3 normal, inout vec3 tangent) {
	ivec2 size = textureSize(net, 0);
	vec2 p = where * vec2(size - ivec2(1));
	ivec2 cell = min(ivec2(p), size - ivec2(2));
	vec2 t = p - vec2(cell), s = 1.0 - t;
	vec4 ax = vec4(s.x * s.x * s.x, 3.0 * t.x * t.x * t.x - 6.0 * t.x * t.x + 4.0, -3.0 * t.x * t.x * t.x + 3.0 * t.x * t.x + 3.0 * t.x + 1.0, t.x * t.x * t.x) / 6.0;
	vec4 ay = vec4(s.y * s.y * s.y, 3.0 * t.y * t.y * t.y - 6.0 * t.y * t.y + 4.0, -3.0 * t.y * t.y * t.y + 3.0 * t.y * t.y + 3.0 * t.y + 1.0, t.y * t.y * t.y) / 6.0;
	vec4 dx = vec4(-0.5 * s.x * s.x, 1.5 * t.x * t.x - 2.0 * t.x, -1.5 * t.x * t.x + t.x + 0.5, 0.5 * t.x * t.x);
	vec4 dy = vec4(-0.5 * s.y * s.y, 1.5 * t.y * t.y - 2.0 * t.y, -1.5 * t.y * t.y + t.y + 0.5, 0.5 * t.y * t.y);
	vec3 middle = vec3(0.0), side = vec3(0.0), down = vec3(0.0);
	for (int n = 0; n < 4; n++) {
		for (int m = 0; m < 4; m++) {
			vec3 q = texelFetch(net, clamp(cell + ivec2(m - 1, n - 1), ivec2(0), size - ivec2(1)), 0).xyz;
			middle += q * ax[m] * ay[n];
			side += q * dx[m] * ay[n];
			down += q * ax[m] * dy[n];
		}
	}
	side = normalize(side);
	vec3 out_way = normalize(cross(down, side));
	down = -normalize(cross(out_way, side));
	at = middle + side * off.x + down * off.y + out_way * off.z;
	normal = normalize(side * normal.x + down * normal.y + out_way * normal.z);
	tangent = normalize(side * tangent.x + down * tangent.y + out_way * tangent.z);
}
