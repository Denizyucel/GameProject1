# Duraklatma menüsü (Esc). Oyunu bütünüyle dondurur: ağaç durur (paused) ve oyun hızı 0 olur; hikâyenin beklemeleri (create_timer)
# yalnızca ağaç durunca sayılmaya devam ediyordu, konuşmalar menünün altında başlayabilirdi.
# Konuşma kutusu, mektup ya da dünya haritası açıkken Esc onlarındır; açılış sahnesi ve biten epilog da kendi tuşlarını dinler.
# planet_world.gd ekler. Görünüş menu_theme.tres'te (ana menüyle ortak).

extends CanvasLayer

const RIGHT_HERE := "Çıkarsan tam buradan sürer (%s)."
const LAST_STOP := "Çıkarsan son duraktan sürer: %s."
const NOT_SAVED := "Bu oyun kaydedilmiyor (ana menüden başlatılmadı)."

@onready var menu: Control = $Menu
@onready var controls: Control = $Kontroller
@onready var screen: Button = $Menu/Duzen/Ekran

var world: Node3D # planet_world.gd
var free := false # tam olduğu yerden sürebilir mi
var was_paused := false
var speed := 1.0


func _ready() -> void:
	$Menu/Duzen/Devam.pressed.connect(close)
	$Menu/Duzen/Tuslar.pressed.connect(func() -> void:
		menu.visible = false
		controls.visible = true)
	controls.closed.connect(func() -> void:
		menu.visible = true
		$Menu/Duzen/Tuslar.grab_focus())
	screen.pressed.connect(ScreenSetting.toggle)
	$Menu/Duzen/Dil.pressed.connect(func() -> void:
		Language.toggle()
		show_place())
	$Menu/Duzen/AnaMenu.pressed.connect(func() -> void:
		world.get_node("Kayit").save()
		PlanetSave.leave(get_tree()))
	$Menu/Duzen/Cik.pressed.connect(func() -> void:
		world.get_node("Kayit").save()
		PlanetPrepare.quit(get_tree()))


func _process(_delta: float) -> void:
	if visible:
		screen.text = ScreenSetting.label()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.keycode != KEY_ESCAPE:
		return
	if visible:
		get_viewport().set_input_as_handled()
		if controls.visible:
			controls.close()
		else:
			close()
	elif can_open():
		get_viewport().set_input_as_handled()
		open()


func can_open() -> bool:
	return not (world.has_node("Acilis") or world.hud.talk_open or world.hud.note_open or (world.get_node("DunyaHaritasi") as PlanetMap).visible or (world.get_node("Perde4") as PlanetActFour).epilogue.over)


func open() -> void:
	free = (world.get_node("Kayit") as PlanetSave).is_free() # oyun durunca hep "hayır" der: önce sorulur
	show_place()
	was_paused = get_tree().paused
	speed = HitStop.normal
	HitStop.normal = 0.0
	Engine.time_scale = 0.0
	get_tree().paused = true
	menu.visible = true
	controls.visible = false
	visible = true
	$Menu/Duzen/Devam.grab_focus()


## Çıkınca nereden süreceği
func show_place() -> void:
	var save: PlanetSave = world.get_node("Kayit")
	$Menu/Duzen/Kayit.text = tr(RIGHT_HERE if free else LAST_STOP) % PlanetSave.place_name(save.state()) if PlanetSave.recording else NOT_SAVED


func close() -> void:
	visible = false
	HitStop.normal = speed
	Engine.time_scale = speed
	get_tree().paused = was_paused
