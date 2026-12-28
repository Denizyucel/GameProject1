// Darbe kıvılcımı ve altın kıymık (planet_blows.gd): her kopya bir parça. Uçuşu burada hesaplanır; kopyanın dönüşümü sayı taşır:
// x sütunu fırlama hızı (m/sn), y sütunu yukarı, z sütunu (doğduğu an, ömrü, boyu), yeri çıktığı nokta. INSTANCE_CUSTOM: r 1 kıymık, g rastgele.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, skip_vertex_transform, shadows_disabled, fog_disabled;

uniform float now;
uniform float gravity = 11.0;
uniform float drop = 1.2; // çıktığı noktanın yerden yüksekliği (m): orada seker

varying float age;
varying float shard;
varying float shine;

void vertex() {
	vec3 throw = MODEL_MATRIX[0].xyz, up = MODEL_MATRIX[1].xyz, facts = MODEL_MATRIX[2].xyz;
	float t = now - facts.x;
	age = facts.y > 0.0 ? t / facts.y : 2.0;
	shard = INSTANCE_CUSTOM.r;
	float rise = dot(throw, up);
	vec3 flat_way = throw - up * rise;
	float landing = (rise + sqrt(rise * rise + 2.0 * gravity * drop)) / gravity;
	float high = rise * t - 0.5 * gravity * t * t, climb = rise - gravity * t, far = t;
	if (t > landing) { // yere değdi: alçak bir sekme
		float later = t - landing;
		far = landing + later * 0.35;
		climb = 1.6 - gravity * later;
		high = -drop + max(1.6 * later - 0.5 * gravity * later * later, 0.0);
		flat_way *= 0.35;
	}
	vec3 at = MODEL_MATRIX[3].xyz + (throw - up * rise) * far + up * high;
	vec3 way = flat_way + up * climb;
	vec3 to_eye = mat3(INV_VIEW_MATRIX) * vec3(0.0, 0.0, 1.0);
	float speed = length(way);
	vec3 line = speed > 0.3 ? way / speed : mat3(INV_VIEW_MATRIX) * vec3(1.0, 0.0, 0.0);
	vec3 across = normalize(cross(line, to_eye) + vec3(1e-5));
	float spin = (INSTANCE_CUSTOM.g * 2.0 - 1.0) * 22.0 * t + INSTANCE_CUSTOM.g * 6.28;
	vec2 size = vec2(0.022, 0.05 + speed * 0.028);
	if (shard > 0.5) { // kıymık havada döner, dönerken parlayıp söner
		size = vec2(0.06 * max(abs(cos(spin)), 0.25), 0.095);
		vec3 a = line * cos(spin * 0.4) + across * sin(spin * 0.4);
		across = across * cos(spin * 0.4) - line * sin(spin * 0.4);
		line = a;
	}
	shine = 0.55 + 0.45 * abs(cos(spin));
	float shrink = facts.z * (1.0 - age * age * 0.6);
	at += (line * VERTEX.y * size.y + across * VERTEX.x * size.x) * shrink;
	VERTEX = age >= 0.0 && age < 1.0 ? (VIEW_MATRIX * vec4(at, 1.0)).xyz : vec3(0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec3 hot = mix(vec3(1.0, 0.93, 0.72), vec3(1.0, 0.5, 0.1), smoothstep(0.05, 0.5, age));
	hot = mix(hot, vec3(0.6, 0.1, 0.01), smoothstep(0.5, 1.0, age));
	vec3 gold = vec3(0.95, 0.66, 0.22) * shine * 1.1;
	vec2 p = abs(UV * 2.0 - 1.0);
	float streak = 1.0 - smoothstep(0.5, 1.0, length(p));
	float chip = 1.0 - smoothstep(0.92, 1.0, p.x * (0.55 + p.y * 0.45) + p.y * 0.35); // köşeli
	ALBEDO = mix(hot, gold, shard);
	ALPHA = mix(streak, chip, shard) * (1.0 - smoothstep(0.8, 1.0, age));
}
