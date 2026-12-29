// Ara sahnenin sinema görünümü (ekranın tamamını kaplayan bir ColorRect'e takılır): ekranın o anki görüntüsünü
// okur ve üstüne renk ayarı (gölgeler soğuk mavi, parlak yerler sıcak: karanlık fantastik), kenar kararması
// (vignette) ve ince film greni ekler.
shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float vignette = 0.6; // köşeler ne kadar kararsın (0: hiç)
uniform float grain = 0.035; // film greninin gücü
uniform float shadow_cool = 0.3; // koyu yerleri maviye çekme
uniform float highlight_warm = 0.25; // parlak yerleri sıcağa çekme

// Pikselden rastgele sayı (sin'li kısa formül büyük ekran koordinatlarında çapraz çizgiler yapıyordu)
float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec3 color = texture(screen, SCREEN_UV).rgb;
	float luma = dot(color, vec3(0.299, 0.587, 0.114));
	color = mix(color, color * vec3(0.82, 0.93, 1.18), (1.0 - smoothstep(0.0, 0.4, luma)) * shadow_cool);
	color = mix(color, color * vec3(1.12, 1.0, 0.84), smoothstep(0.4, 1.0, luma) * highlight_warm);
	float corner = distance(SCREEN_UV, vec2(0.5)) * 1.414; // ortada 0, köşede 1
	color *= 1.0 - vignette * smoothstep(0.3, 1.05, corner);
	// Gren: her piksele saniyede 24 kez değişen küçük rastgele ışık farkı (film gibi)
	float noise = hash(FRAGCOORD.xy + floor(TIME * 24.0) * vec2(17.0, 31.0)) - 0.5;
	color += noise * grain;
	COLOR = vec4(color, 1.0);
}
