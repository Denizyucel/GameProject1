# İşaret ve rota (GPS): dünya haritasında konan işaret (planet_map.gd) ve oyuncudan ona giden kırmızı şerit. İki harita da buradan
# okuyup çizer (planet_map.gd, planet_minimap.gd). Rotayı planet_route.gd arka planda arar: oyun beklemez, harita açıkken (oyun durmuşken) de sürer.
# Oyuncu ilerledikçe şeridin arkada kalan kısmı silinir (follow); OFF_ROUTE'tan çok saparsa bulunduğu yerden yeniden aranır; işarete
# varınca işaret kendiliğinden kalkar. Yol yoksa işaret kalır, küçük haritada yalnızca yönü görünür; oyuncu başka yere gidince yeniden denenir.
# Mahzende ve kulenin içinde (indoors) rota beklemede: orası gezegenin başka bir köşesi. planet_world.gd "Navigasyon" diye ekler; işaret kayda girer.

class_name PlanetNavigator
extends Node

const ARRIVED := 12.0 # işarete bu kadar kalınca varılmış sayılır (m)
const END_REACH := 5.0 # işaret bir yapının içindeyse: rotanın yürünebilen son noktasına bu kadar kalınca
const OFF_ROUTE := 16.0 # rotadan bu kadar uzaklaşınca yeniden aranır (m)
const OFF_SEA := 40.0 # denizde sapma payı
const RETRY_STEP := 40.0 # yol bulunamadıysa oyuncu bu kadar yer değiştirince yeniden denenir (m)
const SEARCH_GAP := 1000 # iki arama arasında en az (ms, gerçek saat)
const LOOK_EVERY := 150 # rota bu sıklıkta oyuncuya göre kısaltılır (ms)
const AHEAD := 40 # oyuncunun yeri rotanın bu kadar parçasında aranır
const ROUTE_COLOR := Color(0.93, 0.11, 0.09) # kırmızı şerit ve işaret (oyuncunun oku ve görev halkası köz turuncusu)
const ROUTE_EDGE := Color(0.1, 0.02, 0.02, 0.9)
const ARRIVED_LINE := "İşaretlediğin yere vardın."

enum { NONE, SEARCHING, READY, NO_WAY }

static var active: PlanetNavigator

var world: Node3D # planet_world.gd
var pin := Vector3.ZERO # işaretin yönü (gezegenin merkezinden); ZERO: işaret yok
var state := NONE
var points := PackedVector3Array() # oyuncudan işarete rotanın kalanı (yönler)
var wet := PackedByteArray() # points ile aynı boyda: 1 ise sonraki noktaya tekneyle geçilir
var sea := -1 # tekneyle geçilen ilk parçanın sırası; -1: tekne yok
var driven := false # denizi oyuncu kendisi sürerek geçer (planet_sail.gd): yolu da sayılır
var left := 0.0 # gidilecek yol (m)
var route: PlanetRoute
var task := -1 # süren arama; -1: yok
var found := {} # aramanın sonucu (arka plan yazar, bitince okunur)
var asked := Vector3.ZERO # süren / son aramanın işareti
var asked_from := Vector3.ZERO
var asked_at := -SEARCH_GAP
var looked_at := 0


func _enter_tree() -> void:
	active = self
	process_mode = Node.PROCESS_MODE_ALWAYS # harita açıkken de arasın


func _exit_tree() -> void:
	if task >= 0:
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1
	if active == self:
		active = null


func set_pin(at: Vector3) -> void:
	pin = at.normalized()
	forget_route()
	state = SEARCHING
	asked_at = -SEARCH_GAP


func clear_pin() -> void:
	pin = Vector3.ZERO
	forget_route()
	state = NONE


func forget_route() -> void:
	points = PackedVector3Array()
	wet = PackedByteArray()
	sea = -1
	left = 0.0


## Oyuncu Hafıza Mahzeni'nde ya da kulenin içinde
func indoors() -> bool:
	return world.planet.spiral != null or world.hud.get_node("Harita").cave


func _process(_delta: float) -> void:
	if task >= 0 and WorkerThreadPool.is_task_completed(task):
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1
		take_result()
	if pin == Vector3.ZERO or indoors() or sailing():
		return
	var here: Vector3 = world.player.direction
	var now := Time.get_ticks_msec()
	if not get_tree().paused and now - looked_at >= LOOK_EVERY:
		looked_at = now
		if has_arrived(here):
			world.hud.whisper(ARRIVED_LINE)
			clear_pin()
			return
		if state == READY and follow(here) > (OFF_SEA if afloat() else OFF_ROUTE):
			state = SEARCHING # eski şerit yenisi gelene kadar durur
		elif state == NO_WAY and metres(here, asked_from) > RETRY_STEP:
			state = SEARCHING
	if state == SEARCHING and task < 0 and now - asked_at >= SEARCH_GAP:
		search(here)


func sailing() -> bool:
	return world.has_node("Perde2") and (world.get_node("Perde2") as PlanetActTwo).sailing


## Oyuncu kayığı sürüyor
func afloat() -> bool:
	return world.player.sail != null and world.player.sail.driving()


func has_arrived(here: Vector3) -> bool:
	return metres(here, pin) < ARRIVED or (state == READY and points.size() <= 3 and metres(here, points[-2]) < END_REACH)


func metres(a: Vector3, b: Vector3) -> float:
	return a.distance_to(b) * world.planet.radius


func search(from: Vector3) -> void:
	if route == null:
		var story: PlanetStory = world.get_node_or_null("Hikaye")
		route = PlanetRoute.new(world.planet, world.objects, [story.places[PlanetStory.START], story.places[PlanetStory.MOTHER_PLACE]] if story else [])
	asked = pin
	asked_from = from
	asked_at = Time.get_ticks_msec()
	var to := pin
	var ferry := ferry_way()
	var on_sea := afloat()
	driven = world.player.sail != null and world.player.sail.unlocked()
	var free := driven
	task = WorkerThreadPool.add_task(func() -> void: found = route.find(from, to, ferry, free, on_sea), true, "rota")


## Teknenin bağlı olduğu kıyıdan ötekine: [binilen yer, inilen yer]
func ferry_way() -> Array:
	if not world.has_node("Perde2"):
		return []
	var act_two: PlanetActTwo = world.get_node("Perde2")
	return [act_two.shores[act_two.side]["land"], act_two.shores[1 - act_two.side]["land"]]


func take_result() -> void:
	if asked != pin: # arama sürerken işaret taşındı ya da kalktı
		return
	points = found["points"]
	wet = found["wet"]
	sea = wet.find(1)
	state = READY if points else NO_WAY
	if state == READY:
		measure()


## Rotanın arkada kalan kısmını sil, başını oyuncuya bağla. Döndürür: oyuncu rotadan kaç m uzakta
func follow(here: Vector3) -> float:
	var best := INF
	var at := 0
	for i in mini(points.size() - 1, AHEAD):
		var off := metres(here, Geometry3D.get_closest_point_to_segment(here, points[i], points[i + 1]))
		if off < best - 0.01:
			best = off
			at = i
	if best > (OFF_SEA if afloat() else OFF_ROUTE):
		return best
	# at: oyuncunun yanındaki parça. Parçanın sonu ona parçanın kendisinden yakınsa o da geride kalmış sayılır
	while at < points.size() - 2 and metres(here, points[at + 1]) < best + 1.0:
		at += 1
	points = points.slice(at)
	points[0] = here
	wet = wet.slice(at)
	sea = wet.find(1)
	measure()
	return best


func measure() -> void:
	left = 0.0
	for i in points.size() - 1:
		if driven or not wet[i]:
			left += metres(points[i], points[i + 1])


## Rota çizilecek parçalar halinde: [[noktalar, denizde mi], ...]. Uzun deniz parçası küreye oturan ara noktalarla gelir
func strips() -> Array:
	var list := []
	for i in points.size() - 1:
		var at_sea := wet[i] == 1
		if list.is_empty() or list[-1][1] != at_sea:
			list.append([PackedVector3Array([points[i]]), at_sea])
		var line: PackedVector3Array = list[-1][0]
		var steps := maxi(ceili(metres(points[i], points[i + 1]) / 20.0), 1) if at_sea else 1
		for k in range(1, steps + 1):
			line.append(points[i].slerp(points[i + 1], float(k) / steps) if k < steps else points[i + 1])
		list[-1][0] = line
	return list


## Harita iğnesi: sivri ucu at'te duran damla (iki harita da bunu çizer)
static func draw_pin(on: CanvasItem, at: Vector2, scale: float) -> void:
	for layer: Array in [[2.0, ROUTE_EDGE], [0.0, ROUTE_COLOR]]: # koyu kenar, sonra kendisi
		var head: float = 8.5 * scale + layer[0]
		var middle := at + Vector2(0, -20) * scale
		var shape := PackedVector2Array([at + Vector2(0, layer[0] * 1.6)])
		for i in 17: # başın yuvarlağı, sol alttan sağ alta
			shape.append(middle + Vector2.from_angle(lerpf(PI * 0.86, PI * 2.14, i / 16.0)) * head)
		on.draw_colored_polygon(shape, layer[1])
	on.draw_circle(at + Vector2(0, -20) * scale, 3.4 * scale, Color(1.0, 0.93, 0.86), true, -1.0, true)


## Kayıt için: işaretin yönü; yoksa boş
func progress() -> Array:
	return [pin.x, pin.y, pin.z] if pin != Vector3.ZERO else []


func restore(saved: Array) -> void:
	if saved.size() == 3:
		set_pin(Vector3(saved[0], saved[1], saved[2]))
