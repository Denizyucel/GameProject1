# Uygulamanın simgesi: açılıştaki mühür (gümüş sarmal, kızıl elmas) koyu taş bir karonun üstünde. Oyunun kendi modelinden çizilir.
# Çalıştırma (proje kökünden, ~10 sn; pencere kısa süre açılır):
#   godot --path godot --resolution 400x300 -s tools/app_icon.gd -- <boş klasör>
#   iconutil -c icns -o godot/icon/simge.icns <boş klasör>/simge.iconset
# İki çizim vardır: büyük (çerçeveli) ve 64 piksellik sade olanı (mühür daha büyük, çerçevesiz, daha parlak); macOS listelerdeki küçük
# simgeyi ondan küçültür. 16 ve 32 piksellik ayrı çizim KOYMA: macOS 27 onları gri bir kutunun içine alıyor.

extends SceneTree

const SIZE := 2048 # bu boyda çizilir, sonra küçültülür
const SMALL := 64 # bu boya kadar sade çizim
const FILES := [[64, "32x32@2x"], [128, "128x128"], [256, "128x128@2x"], [256, "256x256"], [512, "256x256@2x"],
	[512, "512x512"], [1024, "512x512@2x"]]
const STONE := "res://textures/tas_duvar/color.jpg"
const TILE_SHADER := """
shader_type canvas_item;
uniform sampler2D seal : source_color, filter_linear_mipmap;
uniform sampler2D stone : source_color, filter_linear_mipmap, repeat_enable;
uniform float seal_size = 0.80; // mühür karonun ne kadarını kaplar
uniform float rim = 1.0; // bronz çerçeve
uniform float light = 1.0;
const float HALF = 0.4024; // karonun yarısı: Apple'ın ölçüsü, 1024'te 824 piksel; tutmazsa macOS simgeyi gri kutuya koyar
const float CORNER = 0.262;

float tile(vec2 p, float grow) { // köşeleri Apple'ınki gibi yumuşak dönen kare: içeride eksi
	vec2 q = max(abs(p) - (HALF + grow - CORNER), 0.0);
	return pow(pow(q.x, 2.8) + pow(q.y, 2.8), 1.0 / 2.8) - CORNER + min(max(abs(p.x), abs(p.y)) - (HALF + grow - CORNER), 0.0);
}
vec4 stamp(vec2 p, float lod) {
	vec2 uv = p / (HALF * 2.0 * seal_size) + 0.5;
	return any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0))) ? vec4(0.0) : textureLod(seal, uv, lod);
}
vec4 soft(vec2 p, float reach, float lod) { // bulanık mühür
	vec4 sum = vec4(0.0);
	for (int i = 0; i < 48; i++) {
		float a = float(i) * 2.39996;
		vec4 c = stamp(p + vec2(cos(a), sin(a)) * reach * sqrt((float(i) + 0.5) / 48.0), lod);
		sum += vec4(c.rgb * c.a, c.a);
	}
	return sum / 48.0;
}
void fragment() {
	vec2 p = UV - 0.5;
	float edge = fwidth(UV.x);
	float d = tile(p, 0.0);
	float shape = 1.0 - smoothstep(-edge, edge, d);

	// Taş: köz ortadan aydınlatır, kenarlar karanlık
	vec3 rock = texture(stone, UV * 1.15 + vec2(0.07, 0.21)).rgb;
	float grain = dot(rock, vec3(0.33));
	float far = length(p * vec2(1.0, 0.94)) / HALF;
	vec3 color = mix(vec3(0.115, 0.125, 0.165), vec3(0.022, 0.024, 0.038), smoothstep(-0.42, 0.40, p.y)) * (0.25 + grain * 3.0);
	color += vec3(0.50, 0.052, 0.022) * exp(-far * far * 4.6) * (0.2 + grain * 2.2) * light;
	color *= 1.0 - 0.55 * smoothstep(0.7, 1.35, far);

	// Mührün taşa düşen gölgesi ve közü
	color *= 1.0 - 0.85 * soft(p - vec2(0.0, 0.022), 0.035, 3.0).a;
	vec4 halo = soft(p, 0.16, 5.0);
	color += vec3(1.0, 0.13, 0.05) * halo.r * 0.26 * light;

	vec4 top = stamp(p, 0.0);
	color = mix(color, top.rgb * (0.96 + 0.1 * light), top.a);
	vec3 bright = max(soft(p, 0.05, 4.0).rgb - 0.42, 0.0);
	color += bright * vec3(1.0, 0.42, 0.26) * 0.4 * light; // közün parıltısı
	color += vec3(1.0, 0.55, 0.3) * pow(max(0.0, 1.0 - length(p - vec2(0.0, 0.004)) / 0.10), 3.0) * 0.5 * light;

	// Bronz çerçeve: üstten ışık alan ince pah
	float band = 0.0125;
	float inside = -d;
	float bar = smoothstep(0.0, edge * 1.5, inside) * (1.0 - smoothstep(band, band + edge * 1.5, inside));
	float up = clamp(-p.y / HALF, -1.0, 1.0);
	float bevel = sin(clamp(inside / band, 0.0, 1.0) * PI);
	vec3 bronze = mix(vec3(0.16, 0.085, 0.04), vec3(0.86, 0.6, 0.34), clamp(0.28 + 0.42 * up + 0.4 * (bevel - 0.4), 0.0, 1.0));
	color = mix(color, bronze, bar * rim);
	color *= 1.0 - 0.6 * rim * smoothstep(band, band + 0.002, inside) * (1.0 - smoothstep(band + 0.002, band + 0.03, inside));
	color += vec3(0.5, 0.42, 0.4) * (1.0 - rim) * (1.0 - smoothstep(0.0, 0.014, inside)) * max(up, 0.0) * 0.5;

	float shadow = (1.0 - smoothstep(-0.012, 0.03, tile(p - vec2(0.0, 0.009), 0.0))) * 0.42;
	COLOR = vec4(mix(vec3(0.0), color, shape), max(shape, shadow));
}
"""


func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var seal := await draw_seal()
	seal.generate_mipmaps()
	var set_dir := out + "/simge.iconset"
	DirAccess.make_dir_recursive_absolute(set_dir)
	var big := await draw_tile(seal, 0.95, 1.0, 1.0)
	var small := await draw_tile(seal, 1.12, 0.0, 1.3)
	for file: Array in FILES:
		var picture := (small if file[0] <= SMALL else big).duplicate() as Image
		shrink(picture, file[0])
		picture.save_png(set_dir + "/icon_" + file[1] + ".png")
	shrink(big, 1024)
	big.save_png(out + "/buyuk.png")
	shrink(big, 512)
	big.save_png("res://icon/simge.png") # editörün proje listesi ve Godot'dan çalıştırılınca pencerenin simgesi
	quit()


## Her adımda en çok yarıya: tek seferde küçültmek ince gümüşü kırıyordu
func shrink(picture: Image, size: int) -> void:
	while picture.get_width() > size:
		var next := maxi(size, picture.get_width() / 2)
		picture.resize(next, next, Image.INTERPOLATE_LANCZOS if next == size else Image.INTERPOLATE_BILINEAR)


func draw_seal() -> Image:
	var view := SubViewport.new()
	view.size = Vector2i(SIZE, SIZE)
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_8X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var around := WorldEnvironment.new()
	around.environment = Environment.new()
	around.environment.background_mode = Environment.BG_COLOR
	around.environment.background_color = Color.BLACK
	around.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	around.environment.ambient_light_color = Color(0.5, 0.55, 0.75)
	around.environment.ambient_light_energy = 0.25
	around.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	view.add_child(around)
	var model := (load(PlanetSeals.FILE) as PackedScene).instantiate()
	view.add_child(model)
	var body: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
	var own: BaseMaterial3D = body.mesh.surface_get_material(0)
	var material := ShaderMaterial.new()
	material.shader = PlanetSeals.SEAL_SHADER
	material.set_shader_parameter("skin", own.albedo_texture)
	material.set_shader_parameter("bumps", own.normal_texture)
	material.set_shader_parameter("metal", own.roughness_texture)
	material.set_shader_parameter("noise", PlanetMaterials.noise_cube())
	material.set_shader_parameter("glow", 1.6)
	body.set_surface_override_material(0, material)
	for lamp: Array in [[Vector3(-40, -35, 0), Color(0.85, 0.92, 1.0), 1.6], [Vector3(-10, 140, 0), Color(1.0, 0.35, 0.2), 1.4]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = lamp[0]
		sun.light_color = lamp[1]
		sun.light_energy = lamp[2]
		view.add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 22.0
	view.add_child(camera)
	camera.look_at_from_position(Vector3(0.5, 0.25, 5.2), Vector3(0.0, 0.0, 0.0))
	return await picture_of(view)


func draw_tile(seal: Image, seal_size: float, rim: float, light: float) -> Image:
	var view := SubViewport.new()
	view.size = Vector2i(SIZE, SIZE)
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var tile := ColorRect.new()
	tile.size = Vector2(SIZE, SIZE)
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = TILE_SHADER
	material.set_shader_parameter("seal", ImageTexture.create_from_image(seal))
	material.set_shader_parameter("stone", load(STONE))
	material.set_shader_parameter("seal_size", seal_size)
	material.set_shader_parameter("rim", rim)
	material.set_shader_parameter("light", light)
	tile.material = material
	view.add_child(tile)
	return await picture_of(view)


func picture_of(view: SubViewport) -> Image:
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var picture := view.get_texture().get_image()
	view.queue_free()
	picture.convert(Image.FORMAT_RGBA8)
	return picture
