# 3D sahnenin çözünürlüğü (hedef: M1 iMac'te tam ekranda saniyede 60 kare). İki kat: 1) project.godot allow_hidpi = false:
# Retina'da oyun 4480 x 2520 yerine 2240 x 1260 çizilir, macOS iki katına büyütür (HUD dahil). 2) Pencere MAX_PIXELS'ten
# büyükse 3D sahne daha da az pikselle çizilip FSR ile (kenarları keskinleştiren büyütme) pencereye büyütülür, gölge dokusu yarı
# boya iner. Küçük pencerede (1280 x 720) ikisi de devreye girmez. Kenar yumuşatmaya (project.godot msaa_3d, 2 örnek) oyun sırasında
# dokunma: Godot önceden derlerken projenin ayarına bakar, farklıysa ekran kartı her şeyi çizerken yeniden derler (ilk açılışta 20 sn donuyordu).
# planet_world.gd "Cozunurluk" düğümü olarak ekler. Daha net: sınırı büyüt; daha hızlı: küçült. Ölçüm: tools/planet_speed_test.gd.

class_name PlanetResolution
extends Node

const MAX_PIXELS := 1440 * 810
const LIGHT_PIXELS := 1120 * 630 # ağır yerlerde (büyük savaş, ormanda TPS; lighten)
const FILM_PIXELS := 992 * 558 # açılış sahnesi (hacimli sis, odak bulanıklığı): küçük pencerede de; film greni yumuşaklığı örter
const MIN_SCALE := 0.33 # bundan küçükte görüntü iyice bulanıklaşır
const SHADOW_SIZE := 2048 # büyük pencerede güneşin gölge dokusu (normalde projenin ayarı, 4096)

var max_pixels := MAX_PIXELS # deneme betiği değiştirir, sonra fit()


func _ready() -> void:
	get_tree().root.size_changed.connect(fit)
	fit()


func fit() -> void:
	var window := get_tree().root
	var pixels := maxf(1.0, float(window.size.x) * window.size.y)
	use(clampf(sqrt(max_pixels / pixels), MIN_SCALE, 1.0) if pixels > MAX_PIXELS or max_pixels == FILM_PIXELS else 1.0)


func lighten(on: bool) -> void:
	max_pixels = LIGHT_PIXELS if on else MAX_PIXELS
	fit()


func film(on: bool) -> void:
	max_pixels = FILM_PIXELS if on else MAX_PIXELS
	fit()


func use(scale: float) -> void:
	var window := get_tree().root
	window.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	window.scaling_3d_scale = scale
	var full_shadow: int = ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size")
	RenderingServer.directional_shadow_atlas_set_size(mini(full_shadow, SHADOW_SIZE) if scale < 1.0 else full_shadow, true)


## Sahne kapanırken pencere eski haline döner (eski bölgeler tam çözünürlükte)
func _exit_tree() -> void:
	use(1.0)
