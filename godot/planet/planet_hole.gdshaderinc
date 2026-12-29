// Görüş penceresi (materials/koy.gdshader'daki gibi): karakterle kamera arasındaki taş, karakterin çevresinde noktalı silinir
uniform vec3 hole_center = vec3(0.0); // karakterin göğsü (dünyada)
uniform float hole_strength = 0.0;
uniform float hole_radius = 3.0; // ekranda (m)
uniform float hole_faded = 0.85; // ortasında silinen piksel oranı
uniform float hole_perspective = 0.0; // 1: TPS (ağaçlar): pencere karakterin uzaklığında ölçülür, kameranın dibindekiler de silinir
uniform vec3 camera_back = vec3(0.0, 1.0, 0.0); // kameraya doğru

float bayer4(vec2 pixel) {
	ivec2 p = ivec2(mod(pixel, 4.0));
	const float m[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[p.x + p.y * 4] + 0.5) / 16.0;
}

// Bu piksel silinsin mi (fragment'te; low: tabandan yükseklik)
bool in_hole(vec3 vertex, mat4 view, mat4 inv_view, vec2 pixel, float height) {
	// Gölge çiziminde (ışığın gözünden) pencere açılmaz: gölgeler delinmesin
	if (hole_strength <= 0.0 || height <= 0.4 || dot(inv_view[2].xyz, camera_back) <= 0.99) {
		return false;
	}
	vec3 middle = (view * vec4(hole_center, 1.0)).xyz;
	vec2 seen = vertex.xy;
	if (hole_perspective > 0.5) {
		if (vertex.z > -2.2 && smoothstep(-2.2, -0.9, vertex.z) * 1.05 > bayer4(pixel)) {
			return true;
		}
		seen *= middle.z / min(vertex.z, -0.05);
	}
	float reach = length(seen - middle.xy) / hole_radius;
	return reach < 1.0 && vertex.z > middle.z + 0.3 && hole_strength * hole_faded * (1.0 - smoothstep(0.6, 1.0, reach)) > bayer4(pixel);
}
