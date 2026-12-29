# Ana menü (projenin başlangıç sahnesi). Kayıt varsa "Devam Et" ve altında nerede kalındığı; "Yeni Oyun" kaydın üstüne yazmadan önce
# sorar. Oyunun kendisi planet/planet_walk.tscn; kayıt planet/planet_save.gd. Görünüş menu_theme.tres'te (duraklatma menüsüyle ortak).
# Arka planın resmi oyundan: tools/menu_picture.gd.

extends Control

@onready var go_on: Button = $Sutun/Devam
@onready var details: Control = $Sutun/Kayit
@onready var fresh: Button = $Sutun/Yeni
@onready var screen: Button = $Sutun/Ekran
@onready var question: Control = $Soru
@onready var controls: Control = $Kontroller
@onready var first_time: Control = $Yukleniyor/Duzen/IlkAcilis

var saved := {}
var leaving := false


func _ready() -> void:
	ScreenSetting.restore()
	Language.restore()
	saved = PlanetSave.read()
	go_on.visible = not saved.is_empty()
	details.visible = go_on.visible
	show_details()
	go_on.pressed.connect(func() -> void: play(saved))
	fresh.pressed.connect(ask_or_start)
	$Sutun/Tuslar.pressed.connect(func() -> void: open(controls))
	screen.pressed.connect(ScreenSetting.toggle)
	$Sutun/Dil.pressed.connect(Language.toggle)
	$Sutun/Cik.pressed.connect(func() -> void: PlanetPrepare.quit(get_tree()))
	$Soru/Duzen/Vazgec.pressed.connect(func() -> void: close(question, fresh))
	$Soru/Duzen/Basla.pressed.connect(func() -> void: play({}))
	controls.closed.connect(func() -> void: close(controls, $Sutun/Tuslar))
	(go_on if saved else fresh).grab_focus()
	PlanetPrepare.begin()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		show_details()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		PlanetPrepare.quit(get_tree())


## "Devam Et"in altı: nerede kalındı
func show_details() -> void:
	if saved:
		$Sutun/Kayit/Satirlar/Yer.text = PlanetSave.place_name(saved)
		$Sutun/Kayit/Satirlar/Gorev.text = saved["goal"]
		$Sutun/Kayit/Satirlar/Gorev.visible = saved["goal"] != ""
		$Sutun/Kayit/Satirlar/Zaman.text = PlanetSave.when(saved)


func _process(_delta: float) -> void:
	screen.text = ScreenSetting.label() # pencerenin yeşil düğmesiyle de değişebilir


func ask_or_start() -> void:
	if saved:
		open(question)
		$Soru/Duzen/Vazgec.grab_focus()
	else:
		play({})


func open(panel: Control) -> void:
	$Ortu.visible = true
	panel.visible = true


func close(panel: Control, back_to: Button) -> void:
	$Ortu.visible = false
	panel.visible = false
	back_to.grab_focus()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and (event as InputEventKey).keycode == KEY_ESCAPE:
		if question.visible:
			close(question, fresh)
		elif controls.visible:
			controls.close()


## Dünyanın kurulması ~5 sn sürer ve o sırada ekran donar: önce "Yükleniyor" çizilsin
func play(data: Dictionary) -> void:
	if leaving:
		return
	leaving = true
	$Yukleniyor.visible = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if not PlanetWarm.finished:
		await prepare()
	PlanetSave.play(get_tree(), data)


## İlk açılışta ~25 sn sürer: ilerlemesi görünsün. Sonraki açılışlarda bir saniyeden kısa: çubuk hiç çıkmaz
func prepare() -> void:
	var work := PlanetPrepare.new()
	add_child(work)
	var start := Time.get_ticks_msec()
	work.progress.connect(func(part: float) -> void:
		first_time.visible = first_time.visible or Time.get_ticks_msec() - start > 1500
		$Yukleniyor/Duzen/IlkAcilis/Cubuk.value = part)
	await work.run()
	first_time.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
