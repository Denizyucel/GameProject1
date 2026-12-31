# Act II: Altın Prangalar (Hikaye.md). Yüzbaşı'dan sonra Son Işık Feneri'nin kıyısından kayıkçıyla Sisli Koy'a geçilir, oradan
# sınır kasabası Nettlecombe'a yürünür. Kasaba dövüşü: yolda devriye, girişte nöbetçiler, meydanda Kutsayan (planet_blesser.gd)
# ve kutsadıkları; hepsinin mührü kırılınca görev biter. Son mühürden
# sonra taşlanma sahnesi (planet_stoning.gd), başkent Ravensgate (planet_capital.gd) ve boss Altın Engizisyoncu (planet_inquisition.gd).
# Kıyıya yaklaşınca (BOARD_RANGE) Ruh Kıran kayıkçıyı kendiliğinden çağırır; Yüzbaşı'nın mührü kırılmadan çağırmaz. Yalnızca bu ilk geçiş böyle:
# sonra (ve isterse daha önce) her kıyıdan B ile çağırıp kendisi sürer (planet_sail.gd); o yolla altın kıyıya varırsa hikâye oradan sürer (landed).
# Yolculuk (sail): çağrı, kayığın denizden yükselip yanaşması, biniş, açılma, kararma, öteki kıyı, karaya adım; kayık suya gömülür.
# İskeletler ve golem de geçer.

class_name PlanetActTwo
extends Node3D

const HOME := 0
const GOLD := 1
# Kıyılar: [fener, fenerden bakılan yer, kıyının o yöne göre açısı (derece)]. Açılar ölçülerek seçildi: en yakın, yolu açık kıyı
const SHORES := [["Son Işık Feneri", "Sessizlik Manastırı", 300.0], ["Sisli Koy Feneri", "Nettlecombe", 165.0]]
const BOAT_OUT := 1.9 # kayığın ortası su çizgisinden bu kadar açıkta (m)
const LAND_IN := 1.2 # inilen yer su çizgisinin bu kadar içinde (m)
const BOARD_RANGE := 5.0 # kayığın yanaştığı yere bu kadar yaklaşınca çağırır (m; kıyıya tıklayan bazen 4 m kala duruyor)
const REARM := 7.0
const GET_OFF := 3.0 # atın üstündeyse tekneye bu kadar daha uzakta iner (m), kalanını yürür
const PICK := 1.6 # teknenin ortasına bu kadar yakın tık (ekranda, m) tekneye gider: kıyıdaki tümsek tıkı önüne düşürüyordu
const ENEMY_NEAR := 14.0 # bu kadar yakında kovalayan düşman varken binilmez (m)
const SAIL := 26.0 # görünen yolculuk, her kıyıda (m)
const SAIL_TIME := 5.0
const TURN_AFTER := 1.8 # yanaşırken bu kadar sonra yan dönmeye başlar (sn)
const HOP_TIME := 1.2 # kıyıyla kayık arasındaki adım en az bu kadar sürer (sn)
const HOP_SPEED := 2.4 # uzaktaysa bu hızla (m/sn)
const CALL_OUT := 21.0 # kayıkçı kıyının bu kadar açığında denizden yükselir (m)
const CALL_OUT_ISO := 12.0 # izometrikte ekran daha yakını gösterir
const CALL_TIME := 6.0 # oradan kıyıya gelişi (sn)
const CALL_AT := 0.45 # büyü hareketinin bu anında (0..1) deniz karşılık verir
const LEAVE_OUT := 16.0
const LEAVE_TIME := 5.5
const BOAT_QUEST := "tekne"
const BOAT_TITLE := "Son Işık Feneri'nin kıyısından kayıkçıyı çağır"
const BOAT_LINE := "X bu denizin öte yakasında. Kıyıya inmeliyim… Kayıkçı sesimi tanır."
const CALL_LINE := "Kayıkçı! Sana çok ruh getirdim. Bu kez yolcu benim." # yalnızca ilk çağrıda
const BOAT_WAIT := 9.0 # Yüzbaşı'dan sonra görevin açılması (sn): son sözler bitsin
const LOCKED_LINE := "Yüzbaşı'yı burada böyle bırakamam."
const TITLE := ["Act II", "Altın Prangalar"]
const ARRIVAL_LINE := "Güneş… hiç kıpırdamıyor. Kuşlar da susmuş."
const TOWN := "Nettlecombe"
const TOWN_QUEST := "act2-kasaba"
const TOWN_TITLE := "Sınır kasabası Nettlecombe'a yürü"
const TOWN_LINE := "Bacalar tütmüyor, kapılar açık. Kimse korkmuyor… asıl korkutucu olan bu."
# Kasaba dövüşü. Yerler kasabanın ortasından, tekneden gelen rotaya göre (sağ, ileri) m; oyuncu 140 m'ye gelince konur
const SHORE := "Sisli Koy Feneri"
const BLESSER := preload("res://planet/planet_blesser.tscn")
const PATROL_AT := 0.45 # iki devriye rotanın burasında (0..1)
const PATROL := 2
const GATE_AT := Vector2(11, -38) # sokağın ortası (sokak rotaya göre sola kıvrılır)
const GATE := 3
const SQUARE_AT := Vector2(-5, 4)
const FLOCK := 5 # Kutsayan'ın çevresindekiler
const SEAL_QUEST := "act2-muhurler"
const SEAL_TITLE := "Nettlecombe'daki mühürleri kır"
const SAVED_LINE := "Mührü kırılmıyor… Zinciri o rahip tutuyor. Önce onu durdurmalıyım."
const BLESSER_LINE := "Zincirler koptu. Artık uyanabilirler."
const FREED_LINE := "Bitti. Kapılar aralanıyor… İçeridekiler bana bakıyor."
const FREED_WAIT := 3.0 # son mühürden sonra (sn)
const FREED_HOLD := 4.0 # o sözden sonra kasabalılar çıkar (sn)
const GOLD_NEAR := 420.0 # Sisli Koy Feneri'ne ya da Nettlecombe'a bu kadar yakın inilirse Act II'ye varılmıştır (m)
const TITLE_FONT := preload("res://fonts/baslik.tres")
const TITLE_COLOR := Color(1.0, 0.82, 0.48)

var world: Node3D # planet_world.gd
var story: PlanetStory
var boat := PlanetBoat.new()
# Kıyı başına {"land": inilen yön, "sea": onun açığı, "out": denize doğru (teğet), "berth": kayığın ortası, "along": yanaşınca pruvası}:
# kayık kıyıya yan durur, kıçı (yolcunun yeri) inilen yerin karşısına gelir
var shores: Array = []
var side := HOME # oyuncunun olduğu kıyı: kayıkçı buraya gelir
var sailing := false
var on_the_way := false # tekneye binmek için attan iniyor
var armed := true
var called := false # CALL_LINE söylendi mi
var told := false # "bırakamam" bu gelişte söylendi mi
var free_time := 0.0 # Yüzbaşı'nın mührü kırılalı kaç saniye oldu
var titled := false
var town := Node3D.new()
var patrol_placed := false
var blesser: PlanetBlesser
var seals := 0 # kasabada kırılan mühür
var stoning := PlanetStoning.new()
var capital := PlanetCapital.new()
var warned := false # SAVED_LINE söylendi mi


func _ready() -> void:
	for shore: Array in SHORES:
		shores.append(find_shore(world.planet, story.places, shore))
	boat.name = "Tekne"
	boat.planet = world.planet
	moor()
	add_child(boat)
	town.name = "Kasaba"
	add_child(town)
	stoning.name = "Taslanma"
	stoning.world = world
	stoning.story = story
	stoning.spot = town_spot
	add_child(stoning)
	capital.name = "Baskent"
	capital.world = world
	capital.story = story
	add_child(capital)
	stoning.finished.connect(capital.begin)
	stoning.dark.connect(capital.inquisition.prepare)
	carry(false)
	town.global_position = world.planet.surface_point(story.places[TOWN])


## Fenerden verilen yöne yürüyünce denizin başladığı yer
static func find_shore(planet: Planet, places: Dictionary, shore: Array) -> Dictionary:
	var tower: Vector3 = places[shore[0]]
	var way := PlanetMove.tangent(tower, places[shore[1]] - tower).rotated(tower, deg_to_rad(shore[2]))
	var s := 5.0
	while s < 150.0 and planet.height_at((tower * planet.radius + way * s).normalized()) >= PlanetMove.SEA_LEVEL:
		s += 0.25
	var land := (tower * planet.radius + way * (s - LAND_IN)).normalized()
	var out := PlanetMove.tangent(land, way)
	var sea := (tower * planet.radius + way * (s + BOAT_OUT)).normalized()
	var along := out.cross(land) # iki yandan suyu derin olan
	if planet.height_at((sea * planet.radius - along * 4.5).normalized()) < planet.height_at((sea * planet.radius + along * 4.5).normalized()):
		along = -along
	return {"land": land, "sea": sea, "out": out, "berth": (sea * planet.radius - along * PlanetBoat.DECK.z).normalized(), "along": along}


## Nettlecombe bitmiş gibi: taşlanmanın bittiği yerden Ravensgate'e (planet_world.gd start_act = 3; 4 ise başkent de bitmiş)
func skip_town(city_too := false, boss_too := false) -> void:
	side = GOLD
	moor()
	armed = false
	titled = true
	patrol_placed = true
	seals = town_count()
	for quest: Array in [[BOAT_QUEST, BOAT_TITLE], [TOWN_QUEST, TOWN_TITLE], [SEAL_QUEST, SEAL_TITLE], [PlanetStoning.QUEST, PlanetStoning.TITLE]]:
		QuestLog.active.start(quest[0], quest[1])
		QuestLog.active.finish(quest[0])
	if city_too:
		capital.skip_city(boss_too)
	else:
		capital.begin()


## Kayıttan (planet_save.gd): oyuncu altın kıyıda mı, öteki kıyıda mı
func restore(on_gold: bool, chapter: int) -> void:
	side = GOLD if on_gold else HOME
	armed = false # teknenin dibinde dönülürse kendiliğinden kalkmasın
	moor()
	if chapter == 2 and on_gold: # Nettlecombe'a varıldıysa görev orada kendiliğinden biter
		titled = true
		QuestLog.active.start(BOAT_QUEST, BOAT_TITLE)
		QuestLog.active.finish(BOAT_QUEST)
		QuestLog.active.start(TOWN_QUEST, TOWN_TITLE)


## Kayık görünmeden bu kıyının önünde bekler (görev hedefi ve tık orayı gösterir)
func moor() -> void:
	var shore: Dictionary = shores[side]
	boat.stop()
	boat.set_lift(0.0)
	boat.place(shore["berth"], shore["along"])


func _physics_process(delta: float) -> void:
	if sailing:
		return
	var player: PlanetPlayer = world.player
	var open := QuestLog.active.is_done(PlanetStory.CAPTAIN_QUEST)
	if open and not QuestLog.active.is_done(BOAT_QUEST):
		free_time += delta
		if free_time >= BOAT_WAIT and not QuestLog.active.is_open(BOAT_QUEST):
			QuestLog.active.start(BOAT_QUEST, BOAT_TITLE)
			world.hud.say(BOAT_LINE)
	story.set_target(boat, QuestLog.active.is_open(BOAT_QUEST) and not player.sail.aboard())
	update_town()
	place_enemies()
	if is_instance_valid(blesser):
		story.set_target(blesser, blesser.alive and QuestLog.active.is_open(SEAL_QUEST))
	if QuestLog.active.is_done(BOAT_QUEST) or player.sail.aboard(): # ilk geçişten sonra kendiliğinden çağrılmaz
		return
	if open and minf(player.direction.distance_to(story.places[SHORE]), player.direction.distance_to(story.places[TOWN])) * world.planet.radius < GOLD_NEAR:
		landed() # kendi sürdüğü kayıktan uzağa inmişti, yürüyerek geldi
		return
	var distance: float = player.direction.distance_to(shores[side]["sea"]) * world.planet.radius
	if distance > REARM:
		armed = true
		told = false
	var riding := player.ride.mounted()
	if on_the_way and not riding and not player.is_busy(): # attan indi
		on_the_way = false
		player.go_to(shores[side]["land"])
	if distance > BOARD_RANGE + (GET_OFF if riding else 0.0) or not armed or not player.alive or player.is_busy() or player.bowed or story.talking:
		return
	if not open:
		if not told:
			told = true
			world.hud.say(LOCKED_LINE)
	elif riding:
		on_the_way = true
		player.ride.send_away() # at kayığa binmez: öteki kıyıda yeniden çağrılır
	elif not enemy_near():
		sail()


## Kayığın geleceği yere tık: kıyısına yürü (oyuncunun kendi tıklamasından önce çalışır)
func _unhandled_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if sailing or QuestLog.active.is_done(BOAT_QUEST) or world.player.is_busy() or not click or click.button_index != MOUSE_BUTTON_LEFT or not click.pressed or click.shift_pressed or click.ctrl_pressed:
		return
	var camera: Camera3D = world.camera
	var at := shore_height(shores[side]["sea"]) + boat.direction * 0.5
	var player: PlanetPlayer = world.player
	if not player.alive or at.distance_to(player.global_position) > 60.0 or camera.is_position_behind(at):
		return
	var spot := camera.unproject_position(at)
	if spot.distance_to(click.position) > camera.unproject_position(at + camera.global_basis.x * PICK).distance_to(spot):
		return
	get_viewport().set_input_as_handled()
	player.attack_target = null
	player.holding = false
	player.go_to(shores[side]["land"])
	PlanetClickRing.spawn(world, shore_height(shores[side]["land"]))


func enemy_near() -> bool:
	for enemy: Node3D in get_tree().get_nodes_in_group("dusman"):
		if enemy.chasing and enemy.global_position.distance_to(world.player.global_position) < ENEMY_NEAR:
			return true
	return false


func update_town() -> void:
	var here := QuestLog.active.is_open(TOWN_QUEST)
	story.set_target(town, here)
	if not here:
		return
	QuestLog.active.retitle(TOWN_QUEST, TOWN_TITLE + story.way_to(story.places[TOWN]))
	if world.player.direction.distance_to(story.places[TOWN]) * world.planet.radius < PlanetStory.ARRIVED:
		QuestLog.active.retitle(TOWN_QUEST, TOWN_TITLE)
		QuestLog.active.finish(TOWN_QUEST)
		world.player.spawn_direction = world.player.direction
		world.hud.say(TOWN_LINE)
		QuestLog.active.start(SEAL_QUEST, SEAL_TITLE, town_count())
		for i in seals: # görev açılmadan uzaktan kırılanlar
			QuestLog.active.advance(SEAL_QUEST)


func town_spot(offset: Vector2) -> Vector3:
	return story.route_spot(SHORE, TOWN, 1.0, offset)


## Devriye ve kasabadakiler, oyuncu bu kıyıdayken ve yaklaşınca (ufkun ötesinde belirirler)
func place_enemies() -> void:
	if side != GOLD:
		return
	var here: Vector3 = world.player.direction
	var road := story.route_spot(SHORE, TOWN, PATROL_AT, Vector2.ZERO)
	if not patrol_placed and here.distance_to(road) * world.planet.radius < PlanetStory.GROUP_RANGE:
		patrol_placed = true
		PlanetWolf.place_pack(world, road, PlanetStory.wolves_for(PATROL), story.place_group(road, PATROL)) # kasabada yok: orada mühür sayılır
	if blesser == null and seals == 0 and here.distance_to(story.places[TOWN]) * world.planet.radius < PlanetStory.GROUP_RANGE:
		blesser = world.add_enemy(town_spot(SQUARE_AT), BLESSER)
		blesser.saved.connect(on_saved)
		var enemies: Array[PlanetEnemy] = [blesser]
		enemies.append_array(story.place_group(blesser.direction, FLOCK))
		enemies.append_array(story.place_group(town_spot(GATE_AT), GATE))
		for enemy in enemies:
			enemy.seal_broken.connect(on_seal_broken)


func on_saved(_enemy: PlanetEnemy) -> void:
	if not warned:
		warned = true
		world.hud.say(SAVED_LINE)


func on_seal_broken(enemy: Node3D) -> void:
	seals += 1
	if enemy == blesser and seals < town_count():
		world.hud.say(BLESSER_LINE)
	QuestLog.active.advance(SEAL_QUEST)
	if seals == town_count():
		world.player.spawn_direction = world.player.direction
		await get_tree().create_timer(FREED_WAIT).timeout
		world.hud.say(FREED_LINE)
		await get_tree().create_timer(FREED_HOLD).timeout
		while not world.player.alive or world.player.is_busy() or enemy_near():
			await get_tree().create_timer(0.3).timeout
		stoning.begin()


func town_count() -> int:
	return 1 + FLOCK + GATE


func sail() -> void:
	sailing = true
	var player: PlanetPlayer = world.player
	control(false)
	QuestLog.active.start(BOAT_QUEST, BOAT_TITLE)
	QuestLog.active.finish(BOAT_QUEST)
	await call_ferryman(shores[side], CALL_OUT, CALL_TIME)
	var ground := player.global_position
	player.set_walking(true)
	await hop(func(t: float) -> Vector3: return ground.lerp(boat.deck(), t))
	player.set_walking(false)
	boat.watch = null
	# Açıl
	var out: Vector3 = shores[side]["out"]
	carry(true)
	boat.glide(out, SAIL, SAIL_TIME, Tween.EASE_IN, out)
	await get_tree().create_timer(SAIL_TIME - 1.0).timeout
	await world.hud.fade(1.0, 1.0)
	# Karanlıkta öteki kıyının açığına geç
	side = GOLD if side == HOME else HOME
	var shore: Dictionary = shores[side]
	boat.stop()
	var from: Vector3 = (shore["berth"] * world.planet.radius + shore["out"] * SAIL).normalized()
	boat.place(from, -shore["out"])
	ride()
	world.camera.ahead = boat.facing
	world.decor.build_now()
	world.objects.build_now()
	world.planet.refine_now()
	world.camera.snap()
	await get_tree().process_frame
	world.hud.fade(0.0, 1.2)
	if side == GOLD:
		show_act()
	await boat.glide(-shore["out"], SAIL, SAIL_TIME, Tween.EASE_OUT, shore["along"], TURN_AFTER)
	# Karaya adım
	boat.watch = player
	carry(false)
	player.direction = shore["land"]
	player.set_walking(true)
	var start := boat.deck()
	await hop(func(t: float) -> Vector3: return start.lerp(shore_height(shore["land"]), t))
	player.set_walking(false)
	player.place(shore["land"])
	land_minions()
	control(true)
	armed = false
	sailing = false
	send_off(shore["out"], LEAVE_OUT)
	if side == GOLD:
		arrive()


func show_act() -> void:
	if not titled:
		titled = true
		show_title(world.hud, TITLE, TITLE_COLOR)


## Altın kıyıya ilk ayak basış
func arrive() -> void:
	if QuestLog.active.is_open(TOWN_QUEST) or QuestLog.active.is_done(TOWN_QUEST):
		return
	QuestLog.active.start(TOWN_QUEST, TOWN_TITLE)
	world.hud.say(ARRIVAL_LINE)
	await get_tree().create_timer(6.0).timeout
	world.hud.whisper(PlanetSail.LEARN_HINT, 6.0)


## Kendi sürdüğü kayıktan indi (planet_sail.gd): hangi kıyıda, hikâye ilerledi mi
func landed() -> void:
	var here: Vector3 = world.player.direction
	var to_gold := minf(here.distance_to(story.places[SHORE]), here.distance_to(story.places[TOWN]))
	if not QuestLog.active.is_done(BOAT_QUEST):
		if to_gold * world.planet.radius > GOLD_NEAR:
			return
		QuestLog.active.start(BOAT_QUEST, BOAT_TITLE)
		QuestLog.active.finish(BOAT_QUEST)
	side = GOLD if to_gold < here.distance_to(story.places[SHORES[HOME][0]]) else HOME
	if side == GOLD:
		show_act()
		arrive()


## Ruh Kıran denize döner, elini kaldırır; kayıkçı açıkta denizden yükselir, yanaşır, yolcusuna bakar
func call_ferryman(shore: Dictionary, from_out: float, coming: float) -> void:
	var player: PlanetPlayer = world.player
	if GameCamera.third_person:
		var from: Vector3 = world.camera.ahead
		var angle := PlanetMove.tangent(player.direction, from).signed_angle_to(shore["out"], player.direction)
		create_tween().tween_method(func(turned: float) -> void: world.camera.ahead = from.rotated(player.direction, turned),
				0.0, angle, 1.4).set_trans(Tween.TRANS_SINE)
	else:
		world.camera.face_ahead(shore["out"])
	if not called:
		called = true
		world.hud.say(CALL_LINE)
	var time := player.start_cast(player.global_position + shore["out"] * 10.0)
	await get_tree().create_timer(time * CALL_AT).timeout
	boat.watch = player
	var arrived := boat.come(shore["berth"], shore["out"], from_out if GameCamera.third_person else minf(from_out, CALL_OUT_ISO), coming, shore["along"])
	get_tree().create_timer(time * (1.0 - CALL_AT)).timeout.connect(func() -> void: # büyüyü normalde oyuncunun kendi adımı bitirir, o şimdi durdurulmuş
		player.cast_time = -1.0
		player.animation_player.play("hareket/idle", 0.4)
		player.animation_player.speed_scale = 1.0)
	await arrived


## Kayıkçı yolcusunu bıraktı: açılır, suya gömülür; sonra bu kıyıda yeniden çağrılabilir
func send_off(out: Vector3, length: float) -> void:
	get_tree().create_timer(1.5).timeout.connect(func() -> void: boat.watch = null)
	await boat.leave(out, length, LEAVE_TIME)
	if not sailing and not world.player.sail.aboard():
		moor()


func shore_height(at: Vector3) -> Vector3:
	return at * (world.planet.radius + maxf(world.planet.height_at(at), 0.0))


## Kıyı ile tekne arasında yürüme: at(0..1) her karedeki yer; adımın yönüne bakar
func hop(at: Callable, bump := 0.25) -> void:
	var player: PlanetPlayer = world.player
	var way: Vector3 = at.call(1.0) - at.call(0.0)
	player.facing = PlanetMove.tangent(player.direction, way)
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		var spot: Vector3 = at.call(t)
		player.global_position = spot + spot.normalized() * sin(t * PI) * bump
		player.global_basis = PlanetMove.surface_basis(spot.normalized(), player.facing), 0.0, 1.0, maxf(HOP_TIME, way.length() / HOP_SPEED))
	await tween.finished


## Oyuncu kayıkla birlikte gider
func carry(on: bool) -> void:
	set_process(on)


func _process(_delta: float) -> void:
	if sailing:
		ride()


func ride() -> void:
	var player: PlanetPlayer = world.player
	player.global_position = boat.deck()
	player.direction = player.global_position.normalized()
	player.facing = PlanetMove.tangent(player.direction, boat.facing)
	player.global_basis = PlanetMove.surface_basis(player.direction, player.facing)


## Yolculukta oyuncunun elinden kontrolü al, iskeletleri beklet; on = true geri verir
func control(on: bool) -> void:
	var player: PlanetPlayer = world.player
	player.target = Vector3.ZERO
	player.path.clear()
	player.attack_target = null
	player.holding = false
	player.end_roll()
	player.set_physics_process(on)
	player.set_process_unhandled_input(on)
	world.set_process_unhandled_input(on)
	world.get_node("Kalabalik").set_physics_process(on)
	for minion in get_tree().get_nodes_in_group("iskelet"):
		minion.set_physics_process(on)
		if not on:
			minion.play("hareket/idle")
			minion.animation_player.speed_scale = 1.0


func land_minions() -> void:
	for minion: PlanetMinion in get_tree().get_nodes_in_group("iskelet"):
		minion.target = null
		minion.attack = {}
		minion.place(world.free_spot(minion.slot_direction()), minion.leader.global_position)


## "Act II / Altın Prangalar": ekranın üst ortasında belirir, kalır, söner
static func show_title(hud: CanvasLayer, lines: Array, color: Color) -> void:
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.offset_top = 170
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in lines.size():
		var label := Label.new()
		label.text = lines[i]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font", TITLE_FONT)
		label.add_theme_font_size_override("font_size", [30, 68][i])
		label.add_theme_color_override("font_color", color)
		label.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.02, 0.75))
		label.add_theme_constant_override("outline_size", 8)
		box.add_child(label)
	hud.add_child(box)
	box.modulate.a = 0.0
	var tween := box.create_tween()
	tween.tween_interval(0.8)
	tween.tween_property(box, "modulate:a", 1.0, 1.0)
	tween.tween_interval(2.6)
	tween.tween_property(box, "modulate:a", 0.0, 1.2)
	tween.tween_callback(box.queue_free)
