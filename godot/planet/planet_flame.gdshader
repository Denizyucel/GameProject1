// Alev kartı (effects/fire.gd): hesaplanmış alevin film kareleri (tools/textures/make_fire.mjs → textures/ates/alev.png; 8 x 8 kare; R tek alev, G geniş
// yangın, B duman). Kart hep ayakta durur, yalnızca yukarının çevresinde kameraya döner. Renk sıcaklıktan: tabanı sarı-beyaz, ortası turuncu, uçları koyu kızıl.
// Aynı ateşin kartları birbirinden farklı görünsün diye: başlama anı, hız, sağ-sol aynası ve boy kopyadan kopyaya değişir (INSTANCE_CUSTOM).
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled; // sis alevsiz yerleri de dolduruyordu: kartın dört köşesi görünüyordu

uniform sampler2D film : filter_linear_mipmap, repeat_disable;
uniform float speed = 30.0; // kare / sn
uniform float energy = 1.9;
uniform float cover = 0.8; // alevin arkasını kapatması (0: yalnızca ışık)
uniform bool smoke = false;
uniform vec3 smoke_color : source_color = vec3(0.05, 0.045, 0.05);
uniform vec3 smoke_glow : source_color = vec3(0.9, 0.32, 0.08); // alttan vuran ateş ışığı

instance uniform float burning = 1.0; // 0 sönük, 1 tam

varying flat vec4 kind; // x: başlama anı (0..1), y: hız payı, z: ayna (-1 / 1), w: kanal (0 tek, 1 geniş)
varying float high; // kartın tabanından ucuna 0..1

void vertex() {
	kind = INSTANCE_CUSTOM;
	vec3 up = normalize(MODEL_MATRIX[1].xyz);
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec3 right = normalize(cross(up, CAMERA_POSITION_WORLD - foot));
	float grow = smoothstep(0.0, 1.0, burning);
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz) * mix(0.35, 1.0, grow), length(MODEL_MATRIX[1].xyz) * mix(0.15, 1.0, grow));
	high = VERTEX.y;
	vec3 at = foot + right * VERTEX.x * size.x + up * VERTEX.y * size.y;
	// Alev dümdüz bir kart gibi durmasın: ucu ağır ağır yana gider gelir
	at += right * sin(TIME * 1.9 + kind.x * 40.0) * 0.06 * size.x * VERTEX.y * VERTEX.y;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

float frame(vec2 uv, float number) {
	vec2 cell = vec2(mod(number, 8.0), floor(number / 8.0));
	vec3 value = texture(film, (cell + clamp(uv, 0.004, 0.996)) / 8.0).rgb;
	return smoke ? value.b : mix(value.r, value.g, step(0.5, kind.w));
}

void fragment() {
	vec2 uv = vec2(kind.z > 0.0 ? UV.x : 1.0 - UV.x, UV.y);
	float clock = fract(kind.x + TIME * speed * kind.y / 64.0) * 64.0;
	float number = floor(clock);
	float heat = mix(frame(uv, number), frame(uv, mod(number + 1.0, 64.0)), fract(clock)) * 1.1;
	// Tabanı düz çizgiyle kesilmesin: kase gibi yuvarlak erir (rafların, pencerelerin üstündeki ateşlerin altı havada)
	float away = abs(uv.x - 0.5) * 2.0;
	heat *= smoothstep(0.02, 0.2, high - 0.16 * away * away + 0.02 * sin(uv.x * 23.0 + kind.x * 50.0));
	heat = max(0.0, heat - (1.0 - burning) * 0.3) * smoothstep(0.0, 0.25, burning);
	if (smoke) {
		float thick = heat * heat * (1.0 - smoothstep(0.45, 1.0, high)) * smoothstep(0.0, 0.3, high) * 0.55;
		ALBEDO = (smoke_color + smoke_glow * 0.16 * (1.0 - smoothstep(0.0, 0.55, high))) * thick;
		ALPHA = thick;
	} else {
		vec3 color = vec3(pow(heat, 1.3), pow(heat, 2.7) * 0.58, pow(heat, 6.0) * 0.26);
		ALBEDO = color * energy;
		ALPHA = smoothstep(0.0, 0.55, heat) * cover;
	}
}
