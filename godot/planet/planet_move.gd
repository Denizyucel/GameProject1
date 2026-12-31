# Küre gezegende yürüyen her şeyin (oyuncu, düşman) ortak hareket kuralları. Yer bir "yön" ile tutulur (gezegenin
# merkezinden birim vektör); "yukarı" = o yön. Adım yüzeye teğet atılır, sonra küreye yeniden oturtulur.
# Engel: deniz (zemin SEA_LEVEL'dan alçak), MAX_SLOPE'tan dik yamaç, uçurum (CLIFF), ağaç gövdesi (PlanetDecor), yapı (PlanetObjects).
# Efektler (kıvılcım, mühür kırılması) +Y'yi yukarı sayar: orient_effect onları yere göre döndürür.

class_name PlanetMove
extends RefCounted

const SEA_LEVEL := 0.15 # zemin bundan alçaksa deniz/kıyı: yürünmez
const MAX_SLOPE := 1.0 # adım başına yükselme / yatay mesafe (1 = 45°)
const CLIFF := 1.2 # zeminin kendisi bundan dikse (50°) uçurumdur: çapraz yürüyüp zikzakla da tırmanılmaz (tools/planet/mountains.mjs ile aynı tut)
const PROBE := 0.5 # diklik adımın kendisiyle değil bu kadar ileriyle ölçülür (küçük adımlarda gürültü olmasın)
const DETOURS := [0.0, 0.6, -0.6, 1.2, -1.2] # önü kapalıysa denenen sapmalar (radyan: 0, ±35°, ±70°)


## v'nin up'a dik (yere paralel) kısmı, birim; up'a paralelse başka bir yön
static func tangent(up: Vector3, v: Vector3) -> Vector3:
	var t := v - up * v.dot(up)
	if t.length() < 1e-4:
		t = Vector3.RIGHT - up * Vector3.RIGHT.dot(up)
	return t.normalized()


## Yerde duran bir şeyin dönüşü: yukarısı up, önü (+z) facing
static func surface_basis(up: Vector3, facing: Vector3) -> Basis:
	var forward := tangent(up, facing)
	return Basis(up.cross(forward), up, forward)


## Bir noktada durulabilir mi: deniz değil, gövde / yapı yok
static func open_at(planet: Planet, objects: PlanetObjects, decor: PlanetDecor, at: Vector3) -> bool:
	if planet.height_at(at) < SEA_LEVEL:
		return false
	return not ((decor and decor.blocked(at)) or (objects and objects.blocked(at)))


## to uçurum mu. Bir yolla uçurumun üstünde kalan (itilen, eski kayıttan gelen) aşağı doğru inebilir
static func cliff(planet: Planet, from: Vector3, to: Vector3) -> bool:
	return planet.steepness(to) > CLIFF and not (planet.steepness(from) > CLIFF and planet.height_at(to) < planet.height_at(from))


## from'dan heading yönünde length metre adım. Önü kapalıysa DETOURS sapmalarını dener.
## Döndürür: [yeni yön, atılan adımın yönü]; hiçbiri olmazsa [from, ZERO].
static func step(planet: Planet, objects: PlanetObjects, decor: PlanetDecor, from: Vector3, heading: Vector3, length: float) -> Array:
	for angle: float in DETOURS:
		var h := heading.rotated(from, angle)
		var next := (from * planet.radius + h * length).normalized()
		var probe := (from * planet.radius + h * PROBE).normalized()
		if (planet.height_at(probe) - planet.height_at(from)) / PROBE > MAX_SLOPE:
			continue
		# Hem 0.5 m ilerisi hem adımın vardığı yer boş olmalı (yan yan sıyırırken ilerisi boş olsa da adım engele girebilir)
		if open_at(planet, objects, decor, probe) and open_at(planet, objects, decor, next) and not cliff(planet, from, probe):
			return [next, h]
	return [from, Vector3.ZERO]


## Bir efekti (+Y'yi yukarı sayan sahne) küredeki bir noktaya koy: parent'a ekler, yukarısı yerel yukarı olacak şekilde
## döndürür. Parçacıklar efektin kendi yönünde uçsun diye (yerçekimi ve saçılma dünyanın -Y'si değil, efektin aşağısı)
## local_coords eklemeden ÖNCE açılır: efektler eklendikleri anda (_ready) parçacıklarını fırlatıyor.
static func add_effect(parent: Node, effect: Node3D, at: Vector3, up: Vector3, forward := Vector3.ZERO) -> void:
	for particles in effect.find_children("*", "GPUParticles3D", true, false):
		(particles as GPUParticles3D).local_coords = true
	parent.add_child(effect)
	effect.global_basis = surface_basis(up, forward if forward != Vector3.ZERO else Vector3.FORWARD)
	effect.global_position = at


## Yatan bir bedeni zeminin eğimine yatıran dönüş (karakterin kendi uzayında); duvar / uçurum kenarında dönmez
static func lie(planet: Planet, at: Vector3, facing: Vector3, reach := 0.6) -> Quaternion:
	var side := at.cross(facing).normalized()
	var ground := func(offset: Vector3) -> float: return maxf(planet.height_at((at * planet.radius + offset * reach).normalized()), 0.0)
	var ahead: float = ground.call(facing) - ground.call(-facing)
	var beside: float = ground.call(side) - ground.call(-side)
	var normal := Vector3(-beside, 2.0 * reach, -ahead).normalized()
	return Quaternion(Vector3.UP, normal) if normal.y >= 0.7 else Quaternion.IDENTITY


## Teğet bir yönde sapmadan kay (atılma, itilme): önü kapalıysa olduğu yerde kalır
static func slide(planet: Planet, objects: PlanetObjects, decor: PlanetDecor, from: Vector3, by: Vector3) -> Vector3:
	if by.length() < 1e-5:
		return from
	var next := (from * planet.radius + by).normalized()
	var probe := (from * planet.radius + by.normalized() * PROBE).normalized()
	if (planet.height_at(probe) - planet.height_at(from)) / PROBE > MAX_SLOPE or not open_at(planet, objects, decor, next) or cliff(planet, from, probe):
		return from
	return next


## İki yer arasında dümdüz gidilebilir mi (sıçrama, atılma)
static func clear_way(planet: Planet, objects: PlanetObjects, decor: PlanetDecor, from: Vector3, to: Vector3) -> bool:
	var steps := maxi(int(from.distance_to(to) * planet.radius / PROBE), 1)
	var before := planet.height_at(from)
	for i in range(1, steps + 1):
		var at := from.slerp(to, float(i) / steps)
		var high := planet.height_at(at)
		if absf(high - before) / PROBE > MAX_SLOPE or not open_at(planet, objects, decor, at):
			return false
		before = high
	return true
