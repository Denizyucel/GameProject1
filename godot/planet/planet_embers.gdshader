// Köz kıvılcımı (planet_embers.gd): her kopya bir kıvılcım. Uçuşu burada hesaplanır (fırlama hızı, yerçekimi, yere düşünce bir kez sekmesi); kod yalnızca
// fırladığı anı ve hızını yazar. Kopyanın dönüşümü sayı taşır: x sütunu hız (m/sn), y sütunu yukarı, z sütunu (doğduğu an, ömrü, boyu), yeri çıktığı nokta.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, skip_vertex_transform, shadows_disabled, fog_disabled;

uniform float now;
uniform float gravity = 9.0;
uniform vec2 size = vec2(0.03, 0.05); // eni, boyu (m); hızla uzar
uniform float bright = 1.15; // toplamalı (blend_add) çizim ya da daha parlağı: üst üste binince beyaza dönüyor

varying float age;

void vertex() {
	vec3 throw = MODEL_MATRIX[0].xyz, up = MODEL_MATRIX[1].xyz, facts = MODEL_MATRIX[2].xyz;
	float t = now - facts.x;
	age = facts.y > 0.0 ? t / facts.y : 2.0;
	float rise = dot(throw, up), landing = 2.0 * rise / gravity;
	vec3 along = throw - up * rise;
	float high = rise * t - 0.5 * gravity * t * t, climb = rise - gravity * t, far = t;
	if (t > landing) { // sekti: alçak ve yavaş
		float later = t - landing;
		far = landing + later * 0.4;
		climb = rise * 0.4 - gravity * later;
		high = max(rise * 0.4 * later - 0.5 * gravity * later * later, 0.0);
		climb = high > 0.0 ? climb : 0.0;
		along *= 0.4;
	}
	vec3 at = MODEL_MATRIX[3].xyz + (throw - up * rise) * far + up * high;
	vec3 way = along + up * climb;
	vec3 to_eye = mat3(INV_VIEW_MATRIX) * vec3(0.0, 0.0, 1.0);
	float speed = length(way);
	vec3 line = speed > 0.3 ? way / speed : mat3(INV_VIEW_MATRIX) * vec3(1.0, 0.0, 0.0);
	vec3 across = normalize(cross(line, to_eye) + vec3(1e-5));
	float shrink = facts.z * (1.0 - age * 0.5);
	at += (line * VERTEX.y * (size.y + speed * 0.032) + across * VERTEX.x * size.x) * shrink;
	VERTEX = age >= 0.0 && age < 1.0 ? (VIEW_MATRIX * vec4(at, 1.0)).xyz : vec3(0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec3 hot = mix(vec3(1.0, 0.3, 0.035), vec3(0.95, 0.12, 0.008), smoothstep(0.0, 0.3, age));
	hot = mix(hot, vec3(0.45, 0.02, 0.003), smoothstep(0.4, 1.0, age));
	float soft = 1.0 - smoothstep(0.55, 1.0, length(UV * 2.0 - 1.0));
	ALBEDO = hot * bright;
	ALPHA = soft * (1.0 - smoothstep(0.75, 1.0, age));
}
