# Oyunu İLK KEZ açan birinde neler donuyor: Act I'de sonradan görünen her şeyi sırayla sahneye getirir, ilk çizildiği karelerin süresini yazar.
# Ekran kartı bir görünüşü ilk kez çizerken onu derler; macOS sonucu saklar, bu yüzden ikinci açılışta hiçbir şey görünmez: boş önbellek ister.
# Onu veren tools/cold.sh (Godot'nun kopyasını yeni bir kimlikle, boş bir ev klasöründe açar; senin kaydına ve önbelleğine dokunmaz).
# Çalıştırma: godot/tools/cold.sh <klasör> <ad> 200 --disable-vsync --resolution 1280x720 -s tools/planet_first_test.gd [-- tps]
# Uzun süren bir şey çıkarsa görünüşlerin katalogunu yenile (tools/looks.sh; planet/planet_warm.gd).

extends SceneTree

const LIMIT := 60.0 # ms: bundan uzun kare "DONDU" diye işaretlenir

var world: Node3D
var player: PlanetPlayer
var up: Vector3
var ahead: Vector3
var frozen := 0
var total := 0.0


func _initialize() -> void:
	GameCamera.third_person = "tps" in OS.get_cmdline_user_args()
	var start := Time.get_ticks_msec()
	world = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	await process_frame
	print("ILK açılış %.1f sn" % ((Time.get_ticks_msec() - start) / 1000.0))
	player = world.player
	var story: PlanetStory = world.get_node("Hikaye")
	var quest: PlanetHorseQuest = world.get_node("AltinAtGorevi")
	var champion: PlanetChampion = world.get_node("Sampiyon")
	for node: Node in [story, quest, champion, world.get_node("IsimSayfalari")]:
		node.set_process(false) # kendileri koymasın, sırayla biz getirelim
	up = quest.spot.global_position.normalized()
	ahead = quest.facing
	player.place((up * world.planet.radius - ahead * 60.0).normalized())
	player.facing = ahead
	player.apply_transform()
	up = player.direction
	await settle(50.0)
	print("ILK yer hazır %.1f sn" % ((Time.get_ticks_msec() - start) / 1000.0))
	await step("(hiçbir şey)", func() -> void: pass)
	var enemies := []
	await step("düşman", func() -> void: enemies.append(still(world.add_enemy(spot(4.0)))))
	await step("kılıç vuruşu", func() -> void: player.combat.click(enemies[0], false, null), 1.5)
	await step("mührü kırılınca", func() -> void: enemies[0].hit(player.global_position, 999.0), 5.0)
	await step("iskelet kaldırma", func() -> void: world.raise_dead(), 4.0)
	await step("iskelet serbest", func() -> void: world.release_minion(world.minions[0]) if not world.minions.is_empty() else print("ILK iskelet kalkmadı"), 3.0)
	await step("kemik mızrağı", func() -> void: player.start_spear(up * world.planet.radius + ahead * 8.0), 2.5)
	await step("can iksiri", func() -> void: world.drop_potion(spot(3.0)), 1.5)
	await step("karşılama parıltısı", func() -> void: 
		enemies.append(still(world.add_enemy(spot(4.0, 1.5))))
		PlanetGlint.show_on(enemies[1]), 1.0)
	await step("kurt", func() -> void: enemies.append(still(world.add_enemy(spot(4.0, -1.5), PlanetStory.WOLF))))
	await step("kurdun mührü", func() -> void: enemies[2].hit(player.global_position, 999.0), 3.0)
	await step("isim sayfası", func() -> void: world.get_node("IsimSayfalari").place_page(spot(5.0), 0))
	await step("köylü kadın", func() -> void:
		var mother: PlanetVillager = PlanetStory.VILLAGER.instantiate()
		mother.planet = world.planet
		mother.place(spot(5.0, 2.0), player.global_position)
		world.add_child(mother))
	await step("Lorelai", func() -> void: enemies.append(still(world.add_enemy(spot(5.0, -2.0), PlanetStory.LORELAI, func(one: PlanetEnemy) -> void:
		one.custom_style = PlanetStory.MOTHER_QUEST.DAUGHTER_STYLE
		one.soul_rises = true))))
	await step("Lorelai'ın mührü", func() -> void: enemies[3].hit(player.global_position, 999.0), 5.0)
	var gilt := PlanetGiltHorse.new()
	gilt.planet = world.planet
	gilt.direction = spot(7.0, 2.0)
	gilt.facing = ahead
	var horse := []
	await step("altın at", func() -> void: world.add_child(gilt))
	await step("köz atı", func() -> void:
		horse.append(world.make_horse())
		horse[0].rise(spot(6.0, -2.0), ahead)
		horse[0].hold())
	await step("atın mührü", func() -> void:
		gilt.hit(player.global_position, 10.0)
		gilt.shatter()
		gilt.run_free(), 7.0)
	await step("Altın Şampiyon", func() -> void: enemies.append(still(world.add_enemy(spot(5.0), world.ENEMY_SCENE, func(one: PlanetEnemy) -> void: one.champion = true))))
	await step("altın anahtar", func() -> void:
		var key: GoldenKey = PlanetChampion.GOLDEN_KEY.new()
		key.basis = PlanetMove.surface_basis(spot(4.0, 2.0), ahead)
		world.add_child(key)
		key.drop(world.planet.surface_point(spot(4.0)) + up * 0.8, world.planet.surface_point(spot(4.0, 2.0))))
	await step("rün halkası", func() -> void:
		champion.circle.basis = PlanetMove.surface_basis(spot(3.0), Vector3.FORWARD)
		champion.circle.position = world.planet.surface_point(spot(3.0)))
	await step("rün halkası açılır", func() -> void: champion.circle.open(), 3.0)
	await step("golem", func() -> void: world.spawn_golem(spot(4.0)), 4.0)
	var captain := []
	await step("Yüzbaşı", func() -> void: captain.append(world.add_enemy(spot(6.0), PlanetStory.CAPTAIN)))
	await step("Yüzbaşı dövüşü", func() -> void: captain[0].begin(), 10.0)
	await step("Yüzbaşı'nın mührü", func() -> void: captain[0].hit(player.global_position, 9999.0), 5.0)
	print("ILK sonuç: %d yerde dondu, gecikmelerin toplamı %.1f sn" % [frozen, total / 1000.0])
	quit()


func spot(far: float, side := 0.0) -> Vector3:
	return (up * world.planet.radius + ahead * far + ahead.cross(up) * side).normalized()


## Kıpırdamasın, saldırmasın: ölçülen yalnızca görünüşü
func still(enemy: PlanetEnemy) -> PlanetEnemy:
	enemy.stun_time = 999.0
	return enemy


## Kareler sakinleşene kadar (arkadaki derlemeler bitsin)
func settle(most := 15.0) -> void:
	var calm := 0
	var start := Time.get_ticks_msec()
	while calm < 50 and Time.get_ticks_msec() - start < most * 1000.0:
		var before := Time.get_ticks_usec()
		await process_frame
		calm = calm + 1 if Time.get_ticks_usec() - before < 35000 else 0


func step(title: String, work: Callable, seconds := 0.7) -> void:
	await settle()
	player.health = player.max_health
	player.mana = player.max_mana
	var start := Time.get_ticks_usec()
	var before := start
	work.call()
	var worst := 0.0
	var worst_at := 0.0
	var lost := 0.0
	while Time.get_ticks_usec() - start < seconds * 1000000.0:
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - before) / 1000.0
		before = now
		lost += maxf(ms - 25.0, 0.0)
		if ms > worst:
			worst = ms
			worst_at = (now - start) / 1000000.0
	total += lost
	if worst > LIMIT:
		frozen += 1
	print("ILK %-22s en uzun kare %6.0f ms (%.1f. sn), gecikme %6.0f ms %s" % [title, worst, worst_at, lost, "  DONDU" if worst > LIMIT else ""])
