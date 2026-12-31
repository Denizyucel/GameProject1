# Gezegende yürüme sahnesinin betiği (projenin başlangıç sahnesi): oyuncuyu hikâyenin başladığı yerde (PlanetStory.START)
# doğurur, kamerayı, güneşi ve gökyüzünü ona göre ayarlar; Act I'in durakları ve düşmanları planet_story.gd'de.
# arena = true: deneme alanı (tools/planet_*_test.gd): Ashford meydanı ve çevresinde 5 düşman (ENEMY_RING), hikâye yok;
# mührü kırılanın yerinde altın kırılma efekti (effects/seal_break.tscn) oynar; düşen düşmandan ceset kalır, 1 tuşu en
# yakın cesetten iskelet kaldırır (eski main.gd'nin kuralları). Beceri çubuğu (hud/skill_bar.gd) durumu buradan okur:
# player, nearest_corpse, has_golem, golem, golem_cooldown, GOLEM_COOLDOWN, GOLEM_MANA.
# Güneş gezegene sabit değil: hep oyuncunun yerel gökyüzünde öğleden sonra açısında durur (gezegenin karanlık
# yüzüne yürüyünce gece olmasın; gün/gece döngüsü sonra).

extends Node3D

@onready var planet: Planet = $Arazi
@onready var player: PlanetPlayer = $Oyuncu
@onready var camera: PlanetCamera = $Kamera
@onready var sun: DirectionalLight3D = $Gunes
@onready var decor: PlanetDecor = $Dekor
@onready var objects: PlanetObjects = $Yapilar
@onready var hud: CanvasLayer = $HUD

const ARENA_TOWN := "Ashford" # deneme alanının kasabası
const START_DISTANCE := 14.5 # doğuşun kütüphanenin ortasına uzaklığı (m): yıkık arka duvarının önü
const SKY_STEP := 0.004 # gökyüzünün yukarısı bu kadar (radyan, ~5 m) kayınca yenilenir: yansımalar her karede hesaplanmasın
const SPAWN_SEARCH := 30.0 # meydanın ortası (çeşme) doluysa bu kadar çevresinde boş yer aranır (m)
const ENEMY_SCENE := preload("res://planet/planet_enemy.tscn")
const SEAL_BREAK := preload("res://effects/seal_break.tscn")
# Deneme alanında: doğuşun çevresinde, eşit aralıklı yönlerde bu uzaklıklarda (m) birer düşman
const ENEMY_RING := [26.0, 34.0, 42.0, 30.0, 38.0]
const CORPSE := preload("res://minions/corpse.tscn")
const POTION := preload("res://items/health_potion.tscn")
# Can iksiri (eski main.gd ile aynı)
const POTION_CHANCE := 0.2 # ölen düşmanın iksir düşürme olasılığı (0..1)
const POTION_GAP := 2 # bir iksirden sonra en az bu kadar ölümde iksir düşmez
const WOLF_POTION := 0.08 # kurtta (ceset bırakmaz, sayacı da işletmez)
const POTION_DISTANCE := 1.0 # cesedin bu kadar yanına düşer (m)
const MINION := preload("res://planet/planet_minion.tscn")
# İskelet kaldırma (eski main.gd ile aynı)
const RAISE_KEYS := [KEY_1, KEY_KP_1] # üst sıradaki 1 ve sayı tuş takımındaki 1 (fiziksel tuş)
const RAISE_RANGE := 8.0 # oyuncudan en fazla bu uzaklıktaki ceset kaldırılabilir (m)
const RAISE_MOMENT := 0.5 # iskelet büyünün bu anında (0..1) kalkar
const MAX_MINIONS := 5 # fazlasında rastgele biri serbest kalır
const GOLDEN_ANGLE := PI * (3.0 - sqrt(5.0)) # iskeletlerin efendisinin çevresindeki yerleri birbirinden uzak düşsün
# Kemik golemi (eski main.gd ile aynı): hak rün halkasında kazanılır (planet_champion.gd); aynı anda tek golem, iskeletlerin
# 5'lik sınırından ayrı. Canı bitince ruhu serbest kalır; hak kaybolmaz, GOLEM_COOLDOWN dolunca yeniden çağrılır.
const GOLEM := preload("res://planet/planet_golem.tscn")
const GOLEM_KEYS := [KEY_2, KEY_KP_2]
const GOLEM_COOLDOWN := 20.0 # saniye
const GOLEM_MANA := 50.0
const GOLEM_DISTANCE := 3.0 # oyuncunun bu kadar önünde kalkar (m)
const HORSE := preload("res://planet/planet_horse.tscn")
const HORSE_KEY := KEY_X # köz atı: çağır / gönder (planet_ride.gd)
const CITY_FOOT := 118.0 # Ravensgate'in ortasına bu kadar kala at girmez (m): ana caddenin başı
const TOWER_FOOT := 44.0 # Altın Kule'nin avlusu ve kapısının önü
const CITY_LINE := "Toynak sesi bütün şehri uyandırır. Yürüyeceğim."
const VAULT_LINE := "Bu merdivenlerden o inemez."
const TOWER_LINE := "Buradan sonrasını yürüyeceğim."
const HORSE_HINT := "Köz atı (X tuşu)"
const PAUSE_MENU := preload("res://menu/pause_menu.tscn")
const GOLEM_HERE_LINE := "Golem zaten ayakta."
const GOLEM_WAIT_LINE := "Kemikler henüz toplanmadı."

## Deneme alanı kipi: sahneye eklenmeden önce verilir
@export var arena := false
## Hangi perdeden başlasın (denemek için). 2: Yüzbaşı yenilmiş, golem kazanılmış, Son Işık Feneri'ndeki teknenin yanında
## 3: Nettlecombe kurtarılmış, taşlanma bitmiş, Ravensgate yolunun başında
## 4: Ravensgate'in mühürleri kırılmış, meydanda; Altın Engizisyoncu katedralden çıkmak üzere
## 5: Altın Engizisyoncu da yenilmiş, Act III başlıyor
## 6: Sis Kulübesi'nin izleri bulunmuş, Hafıza Mahzeni'nin kapağının önünde
## 7: mahzende, üç anı da hatırlanmış; salonun ortasında Ayna Tayfı
## 8: Act III bitmiş, kule yükselmiş; Sis Kulübesi'nin kumsalında, Act IV'ün başı
## 9: Altın Kule'nin kapısında, büyük savaşın başı
## 10: kapı açılmış, tırmanışın başı
## 11: zirvede, Işık Tiranı'nın önü
## 12: Işık Tiranı yenilmiş, Kırılan Mühür'ün başı
## 13: epilog
@export_range(1, 13) var start_act := 1
## Açılış sahnesi (planet_opening.gd) oynasın mı: Yeni Oyun'da kendiliğinden oynar; F6 ile görmek için burayı işaretle
@export var opening := false
## Coldharbour'dan çıkan yolda, köz atını çağırmaya hazır başla (denemek için: planet/planet_ride.tscn). Hikâyede at kütüphanenin yanında bekler: planet_waiting_horse.gd
@export var with_horse := false

var loaded := {} # menüden yüklenen kayıt (planet_save.gd); yeni oyunda ve denemelerde boş
var quests: QuestLog # görev kaydı; deneme alanında null
var light: PlanetLight
var alone := false # kuleye yalnız girdi: iskelet ve golem çağıramaz (planet_climb.gd)
var sky: ShaderMaterial
var sky_up := Vector3.ZERO
var minions: Array[Node3D] = []
var raised_count := 0
var kills_since_potion := POTION_GAP # ilk ölümde düşebilir
var cast_target: Node3D # bu büyüyle kalkacak ceset; kalkınca null
var has_golem := false
var golem: Node3D
var golem_cooldown := 0.0
var golem_at := Vector3.ZERO # golem büyüsü sürüyor: yarısında bu yönde kalkar; ZERO ise büyü yok


func _ready() -> void:
	Language.restore() # F6 ile açılınca menüden geçilmiyor
	if not arena and PlanetSave.pending:
		loaded = PlanetSave.pending
		PlanetSave.pending = {}
		start_act = int(loaded["act"])
	elif PlanetSave.recording:
		opening = true
	opening = opening and start_act == 1 and not arena
	player.planet = planet
	planet.focus = player
	player.place(start_direction())
	decor.focus = player
	player.decor = decor
	objects.focus = player
	var resolution := PlanetResolution.new()
	resolution.name = "Cozunurluk"
	add_child(resolution)
	player.objects = objects
	# Yapılar ve ağaçlar odağın çevresinde kurulur: önce kur, sonra meydanda boş yer ara (çeşmenin içinde doğmasın)
	decor.build_now()
	objects.build_now()
	var center := player.direction
	if arena:
		player.place(free_spot(center))
	else:
		# Harabenin yıkık arka duvarının önünde doğ (izometrik kamera da o yandan bakar), harabeye bak. İki kamerada aynı yer: köz atı yanında bekler
		var side := PlanetMove.tangent(center, -objects.library_at.basis.z)
		player.place(free_spot((center * planet.radius + side * START_DISTANCE).normalized()))
		player.facing = PlanetMove.tangent(player.direction, center)
		player.apply_transform()
	camera.snap()
	planet.refine_now()
	var crowd := PlanetCrowd.new()
	crowd.name = "Kalabalik"
	crowd.world = self
	add_child(crowd)
	add_child(PlanetBlows.new()) # dövüşün kıvılcımı ve tozu
	preload("res://minions/corpse.gd").keep()
	var window := PlanetWindow.new()
	window.name = "Pencere"
	window.world = self
	add_child(window)
	light = PlanetLight.new()
	light.name = "Isik"
	light.world = self
	add_child(light) # sky'ı da verir
	var forest_mist := PlanetForestMist.new()
	forest_mist.name = "OrmanSisi"
	forest_mist.world = self
	add_child(forest_mist)
	var navigator := PlanetNavigator.new() # haritadaki işaret ve kırmızı rota
	navigator.name = "Navigasyon"
	navigator.world = self
	add_child(navigator)
	if arena:
		place_enemies()
		return
	quests = QuestLog.new()
	quests.name = "Gorevler"
	add_child(quests)
	quests.changed.connect(func() -> void: hud.show_quests(quests.lines()))
	var story := PlanetStory.new()
	story.name = "Hikaye"
	story.world = self
	add_child(story)
	var act_two := PlanetActTwo.new()
	act_two.name = "Perde2"
	act_two.world = self
	act_two.story = story
	add_child(act_two)
	var sail := PlanetSail.new()
	sail.name = "Kayik"
	sail.world = self
	add_child(sail)
	var names := PlanetNames.new()
	names.name = "IsimSayfalari"
	names.world = self
	names.story = story
	add_child(names)
	var champion := PlanetChampion.new()
	champion.name = "Sampiyon"
	champion.world = self
	champion.story = story
	add_child(champion)
	var waiting := PlanetWaitingHorse.new()
	waiting.name = "BekleyenAt"
	waiting.world = self
	waiting.story = story
	add_child(waiting)
	var act_three := PlanetActThree.new()
	act_three.name = "Perde3"
	act_three.world = self
	act_three.story = story
	add_child(act_three)
	var act_four := PlanetActFour.new()
	act_four.name = "Perde4"
	act_four.world = self
	act_four.story = story
	add_child(act_four)
	act_three.tower_risen.connect(act_four.begin)
	if start_act < 6:
		act_two.capital.inquisition.ended.connect(act_three.begin)
	if start_act >= 2:
		skip_act_one(story, act_two)
	if start_act == 3:
		act_two.skip_town()
		stand(act_two.town_spot(PlanetStoning.STREET[-1]), story.places[PlanetCapital.CITY])
	elif start_act >= 4:
		stand(act_two.capital.spot(Vector2(4.5, -12)), act_two.capital.spot(PlanetInquisition.DOOR) - act_two.capital.spot(Vector2(4.5, -12)))
		act_two.skip_town(true, start_act >= 5)
	if start_act == 6:
		act_three.skip_to_hatch()
	elif start_act == 7:
		act_three.skip_to_mirror()
	elif start_act == 8 and not loaded.get("tower", true):
		act_four.skip_to_rise(act_three)
	elif start_act == 8:
		act_four.skip_to_start(act_three)
	elif start_act == 9:
		act_four.skip_to_battle(act_three)
	elif start_act == 10:
		act_four.skip_to_climb(act_three)
	elif start_act == 11:
		act_four.skip_to_summit(act_three)
	elif start_act == 12:
		act_four.skip_to_seal(act_three)
	elif start_act == 13:
		act_four.skip_to_epilogue(act_three)
	if start_act >= 2:
		waiting.skip()
	if with_horse:
		start_on_road(story)
	var save := PlanetSave.new()
	save.name = "Kayit"
	save.world = self
	add_child(save)
	if loaded:
		save.restore(loaded)
	save.start()
	var menu: CanvasLayer = PAUSE_MENU.instantiate()
	menu.world = self
	add_child(menu) # en sonda: Esc'i ötekilerden önce duyar
	var warm := PlanetWarm.new()
	warm.name = "Isinma"
	warm.world = self
	add_child(warm)
	if opening:
		hud.blackout.color.a = 1.0
		var film := PlanetOpening.new()
		film.name = "Acilis"
		film.world = self
		add_child(film)
	elif PlanetSave.recording and start_act < 12: # menüden gelince karanlıktan açılır (12 ve 13 kendi karanlığıyla başlar)
		hud.blackout.color.a = 1.0
		hud.fade(0.0, 1.2)


## Act II'den başla: Act I bitmiş sayılır (start_act = 2)
func skip_act_one(story: PlanetStory, act_two: PlanetActTwo) -> void:
	quests.drop(story.quest_id())
	story.stop = PlanetStory.STOPS.size()
	quests.start(PlanetStory.CAPTAIN_QUEST, "Yüzbaşı'nın mührünü kır")
	quests.finish(PlanetStory.CAPTAIN_QUEST)
	has_golem = true
	story.waiting.clear()
	act_two.free_time = PlanetActTwo.BOAT_WAIT
	var shore: Dictionary = act_two.shores[PlanetActTwo.HOME]
	stand((shore["land"] * planet.radius - shore["out"] * 12.0).normalized(), shore["out"] * 1000.0)


## Oyuncuyu buraya koy, oraya baktır; çevresi hemen kurulsun
func stand(at: Vector3, toward: Vector3) -> void:
	player.place(at)
	decor.build_now()
	objects.build_now()
	player.place(free_spot(at))
	player.facing = PlanetMove.tangent(player.direction, toward)
	player.apply_transform()
	planet.refine_now()
	camera.ahead = player.facing
	camera.snap()


## Hikâyenin başladığı yer (arena'da Ashford); bulunamazsa rastgele düz bir çimen
func start_direction() -> Vector3:
	var place_name := ARENA_TOWN if arena else PlanetStory.START
	var places := PlanetStory.load_places()
	if places.has(place_name):
		return places[place_name]
	push_warning("Doğuş yeri bulunamadı: " + place_name)
	return planet.find_spawn()


## Doğuşun çevresine ENEMY_RING düşmanları (her biri kendi yönünde en yakın boş yere)
func place_enemies() -> void:
	var here := player.direction
	var east := PlanetMove.tangent(here, Vector3.UP)
	var north := here.cross(east)
	for i in ENEMY_RING.size():
		var angle := TAU * i / ENEMY_RING.size() + 0.4
		var at := (here * planet.radius + (east * cos(angle) + north * sin(angle)) * float(ENEMY_RING[i])).normalized()
		add_enemy(at)


## Bir düşman (ya da scene: Yüzbaşı) koy (en yakın boş yere) ve mühür / ceset sinyallerini bağla.
## prepare: sahneye eklenmeden önce düşmanla çağrılır (Lorelai'ın kendi tarzı, şampiyon)
func add_enemy(at: Vector3, scene := ENEMY_SCENE, prepare := Callable()) -> PlanetEnemy:
	var enemy: PlanetEnemy = scene.instantiate()
	enemy.planet = planet
	enemy.objects = objects
	enemy.decor = decor
	enemy.place(free_spot(at))
	if prepare.is_valid():
		prepare.call(enemy)
	$Dusmanlar.add_child(enemy)
	enemy.seal_broken.connect(on_seal_broken)
	enemy.buried.connect(func(_flat: Vector3) -> void: on_buried(enemy))
	return enemy


## Mührü kırıldı: yerinde altın kırılma (ruh yükselmez; adı olan düşmanlarda soul_rises), ekran sarsılır
func on_seal_broken(enemy: Node3D) -> void:
	var effect := SEAL_BREAK.instantiate()
	var power: float = enemy.break_power if enemy is PlanetEnemy else 1.0
	effect.release = not enemy.sealed
	effect.power = power
	effect.with_soul = enemy.soul_rises or not enemy.sealed
	var up := enemy.global_position.normalized()
	var lying: bool = enemy is PlanetEnemy and enemy.reaction.is_down() # yerde yatanın göğsü alçakta
	PlanetMove.add_effect(self, effect, enemy.global_position - (up * 0.75 if lying else Vector3.ZERO), up)
	PlanetCamera.shake(0.6 * power)


## Düşmanın bedeni yere vardı: yerinde ceset (minions/corpse.tscn). Ceset kodu +Y'yi yukarı sayar (rastgele dönüş,
## gömülme): yere göre döndürülmüş bir taşıyıcının içine konur; ceset silinince taşıyıcı da silinir.
func on_buried(enemy: Node3D) -> void:
	var up: Vector3 = enemy.global_position.normalized()
	if not enemy.sealed:
		return
	if not enemy.leaves_body: # kurt: ceset yok; arada bir iksir
		if randf() < WOLF_POTION:
			drop_potion(up)
		return
	var holder := Node3D.new()
	holder.name = "Ceset"
	add_child(holder)
	holder.global_basis = PlanetMove.surface_basis(up, Vector3.FORWARD)
	holder.global_position = up * (planet.radius + maxf(planet.height_at(up), 0.0))
	var corpse := CORPSE.instantiate()
	holder.add_child(corpse)
	corpse.tree_exited.connect(holder.queue_free)
	if not enemy.soul_rises and potion_falls(): # Lorelai, Yüzbaşı: vedanın ortasında eşya düşmesin
		drop_potion(up)


## Bu ölümde iksir düşer mi (her ölümde bir kez sorulur)
func potion_falls() -> bool:
	if kills_since_potion >= POTION_GAP and randf() < POTION_CHANCE:
		kills_since_potion = 0
		return true
	kills_since_potion += 1
	return false


## at'in (yön) yanındaki boş bir yere can iksiri sıçrat
func drop_potion(at: Vector3) -> Node3D:
	var aside := PlanetMove.tangent(at, Vector3.UP).rotated(at, randf() * TAU) * POTION_DISTANCE
	var landing := free_spot((at * planet.radius + aside).normalized())
	var potion := POTION.instantiate()
	add_child(potion)
	potion.global_basis = PlanetMove.surface_basis(landing, aside)
	potion.drop(planet.surface_point(at) + at * 0.5, planet.surface_point(landing))
	return potion


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if player.bowed or alone:
		return # taşlanma sahnesi ve kulenin içi: iskelet / golem yok
	if key and key.pressed and not key.echo and key.physical_keycode in RAISE_KEYS:
		raise_dead()
	elif key and key.pressed and not key.echo and key.physical_keycode in GOLEM_KEYS:
		summon_golem()
	elif key and key.pressed and not key.echo and key.physical_keycode == HORSE_KEY:
		player.ride.toggle()


## Köz atı, toprağın altında; henüz kimsenin değil
func make_horse() -> PlanetHorse:
	var horse: PlanetHorse = HORSE.instantiate()
	horse.planet = planet
	horse.objects = objects
	horse.decor = decor
	horse.place(player.direction)
	horse.sink(true)
	add_child(horse)
	return horse


## Köz atı artık oyuncunun: çağrılana kadar toprakta bekler (hikâyede planet_waiting_horse.gd verir)
func give_horse(horse := make_horse()) -> void:
	player.ride.world = self
	player.ride.horse = horse


## At buraya giremiyorsa Ruh Kıran'ın sözü; girebiliyorsa boş. Kurtarılmamış Ravensgate, Hafıza Mahzeni ve Altın Kule'nin avlusu
func no_ride_line(at: Vector3) -> String:
	if arena:
		return ""
	if (get_node("Perde3") as PlanetActThree).inside:
		return VAULT_LINE
	var story: PlanetStory = get_node("Hikaye")
	if light.freed < 0.5 and at.distance_to(story.places[PlanetCapital.CITY]) * planet.radius < CITY_FOOT:
		return CITY_LINE
	var tower: PlanetTower = (get_node("Perde4") as PlanetActFour).tower
	if tower and at.distance_to(tower.spot(Vector2.ZERO)) * planet.radius < TOWER_FOOT:
		return TOWER_LINE
	return ""


## Deneme sahnesi: Coldharbour'un çıkışındaki yolda, at çağrılmayı bekliyor
func start_on_road(story: PlanetStory) -> void:
	var way := func(t: float) -> Vector3: return story.route_spot(PlanetStory.MOTHER_PLACE, PlanetStory.STOPS[1][0], t, Vector2.ZERO)
	stand(way.call(0.08), way.call(0.11) - way.call(0.08))
	(get_node("BekleyenAt") as PlanetWaitingHorse).skip()
	hud.whisper(HORSE_HINT)


## 1 tuşu: en yakın cesede büyü yapmaya başla (yarısında iskelet kalkar, _process izler)
func raise_dead() -> bool:
	if player.ride.get_off() or player.is_busy():
		return false
	var corpse := nearest_corpse()
	if corpse == null:
		return false
	if player.mana < player.RAISE_MANA:
		player.not_enough_mana.emit()
		return false
	if player.start_cast(corpse.global_position) < 0:
		return false
	player.spend_mana(player.RAISE_MANA)
	cast_target = corpse
	return true


func nearest_corpse() -> Node3D:
	var best: Node3D = null
	var best_distance := RAISE_RANGE
	for corpse in get_tree().get_nodes_in_group("ceset"):
		var distance: float = corpse.global_position.distance_to(player.global_position)
		if distance <= best_distance:
			best = corpse
			best_distance = distance
	return best


## Büyü sürerken ceset ilk yarıda giderek parlar; yarısında iskelet kalkar
func update_raise() -> void:
	if cast_target == null:
		return
	var progress: float = player.cast_progress()
	if progress < 0 or not is_instance_valid(cast_target):
		if is_instance_valid(cast_target):
			cast_target.set_glow(0.0) # büyü yarıda kaldı (oyuncu öldü)
		cast_target = null
		return
	cast_target.set_glow(progress / RAISE_MOMENT)
	if progress >= RAISE_MOMENT:
		raise_skeleton(cast_target)
		cast_target = null


func raise_skeleton(corpse: Node3D) -> void:
	if minions.size() >= MAX_MINIONS:
		release_minion(minions.pick_random())
	corpse.sink()
	add_minion(corpse.global_position.normalized())


## at yönünde topraktan bir iskelet kalkar
func add_minion(at: Vector3) -> void:
	var minion: PlanetMinion = MINION.instantiate()
	minion.planet = planet
	minion.objects = objects
	minion.decor = decor
	minion.leader = player
	minion.slot_angle = raised_count * GOLDEN_ANGLE
	raised_count += 1
	minion.place(at, player.global_position) # efendisine dönük kalksın
	$Iskeletler.add_child(minion)
	minion.fell.connect(release_minion) # canı biterse ruhu serbest kalır
	minions.append(minion)
	hud.set_minions(minions.size())


## İskeleti serbest bırak: ruhu mavi ışıkla yükselir, kemikleri yok olur
func release_minion(minion: Node3D) -> void:
	var effect := SEAL_BREAK.instantiate()
	effect.release = true
	PlanetMove.add_effect(self, effect, minion.global_position, minion.global_position.normalized())
	minions.erase(minion)
	minion.queue_free()
	hud.set_minions(minions.size())


## 2 tuşu: kemik golemini çağır (hak kazanıldıysa ve ayakta golem yoksa). Oyuncunun önünde, büyünün yarısında kalkar.
func summon_golem() -> bool:
	if not has_golem or player.ride.get_off() or player.is_busy():
		return false
	if is_instance_valid(golem):
		hud.say(GOLEM_HERE_LINE)
		return false
	if golem_cooldown > 0:
		hud.say(GOLEM_WAIT_LINE)
		return false
	if player.mana < GOLEM_MANA:
		player.not_enough_mana.emit()
		return false
	var spot := free_spot((player.global_position + player.facing * GOLEM_DISTANCE).normalized())
	if player.start_cast(planet.surface_point(spot)) < 0:
		return false
	player.spend_mana(GOLEM_MANA)
	golem_at = spot
	return true


func update_golem(delta: float) -> void:
	golem_cooldown = maxf(0.0, golem_cooldown - delta)
	if golem_at == Vector3.ZERO:
		return
	var progress: float = player.cast_progress()
	if progress >= RAISE_MOMENT:
		spawn_golem(golem_at)
	if progress < 0 or progress >= RAISE_MOMENT: # eksi: büyü yarıda kaldı (oyuncu öldü)
		golem_at = Vector3.ZERO


## Golem at yönünde yerden yükselir (iskelet gibi mavi parıltıyla, ama daha yavaş ve ekranı sarsarak)
func spawn_golem(at: Vector3) -> void:
	if is_instance_valid(golem):
		return
	golem = GOLEM.instantiate()
	golem.planet = planet
	golem.objects = objects
	golem.decor = decor
	golem.leader = player
	golem.slot_angle = raised_count * GOLDEN_ANGLE + PI # iskeletlerin arasına denk gelmesin
	golem.place(at, player.global_position)
	$Iskeletler.add_child(golem)
	golem.fell.connect(on_golem_fell)
	PlanetCamera.shake(0.45)


func on_golem_fell(fallen: Node3D) -> void:
	var effect := SEAL_BREAK.instantiate()
	effect.release = true
	PlanetMove.add_effect(self, effect, fallen.global_position, fallen.global_position.normalized())
	fallen.queue_free()
	golem = null
	golem_cooldown = GOLEM_COOLDOWN


## near'a en yakın, yapı / gövde / deniz olmayan yer (halka halka genişleyerek)
func free_spot(near: Vector3) -> Vector3:
	var east := Vector3.UP.cross(near).normalized()
	var north := near.cross(east)
	var r := 0.0
	while r <= SPAWN_SEARCH:
		for a in 16:
			var angle := a / 16.0 * TAU
			var d := (near * planet.radius + (east * cos(angle) + north * sin(angle)) * r).normalized()
			if planet.height_at(d) > PlanetPlayer.SEA_LEVEL and not objects.blocked_far(d) and not decor.blocked_far(d):
				return d
		r += 1.0
	return near


func _process(delta: float) -> void:
	update_raise()
	update_golem(delta)
	var up := player.global_position.normalized()
	var north := camera.north
	var east := north.cross(up)
	# Işığın geldiği yön: yukarıdan ~50°, kameranın sağ arkasından (gölgeler karakterin önüne düşsün)
	light.update()
	var from := light.sun_from(up, (up * 1.2 + east * 0.8 - north * 0.4).normalized())
	if up.distance_to(sky_up) > SKY_STEP:
		sky_up = up
		sky.set_shader_parameter("up", up)
		sky.set_shader_parameter("sun_from", light.disc_from(up))
	sun.look_at_from_position(player.global_position + from * 50, player.global_position, north)
