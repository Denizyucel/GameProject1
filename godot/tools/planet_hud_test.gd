# Gezegende HUD'u dener: can ve mana küreleri, hasar, mana harcama ve dolma, ölüm ("Öldün") ve yeniden doğuş.
# Beceri çubuğu, düşman barı, küçük harita ve kamera düğmesi gezegende henüz gizli olmalı.
# Çalıştırma:  godot --path godot --resolution 1280x720 -s tools/planet_hud_test.gd -- <klasör>

extends SceneTree

var out_dir: String


func _initialize() -> void:
	out_dir = OS.get_cmdline_user_args()[0]
	var scene: Node3D = (load("res://planet/planet_walk.tscn") as PackedScene).instantiate()
	scene.arena = true
	root.add_child(scene)
	await process_frame
	var player: PlanetPlayer = scene.get_node("Oyuncu")
	var hud: CanvasLayer = scene.get_node("HUD")
	for i in 20:
		await process_frame
	await shot("1-acilis")
	var shown := []
	for part in ["Beceriler", "DusmanCani", "Harita", "KameraSecimi"]:
		shown.append("%s %s" % [part, "gizli" if not (hud.get_node(part) as CanvasItem).visible else "GÖRÜNÜYOR"])
	print("1. Açılış: can %.0f / %.0f, mana %.0f / %.0f; %s" % [player.health, player.max_health, player.mana, player.max_mana, ", ".join(shown)])

	player.take_damage(30)
	var spent := player.spend_mana(40)
	await create_timer(1.0).timeout
	await shot("2-hasar-mana")
	print("2. 30 hasar, 40 mana: can %.0f, mana %.1f (harcandı mı %s; 1 sn'de ~5 dolmalı)" % [player.health, player.mana, spent])
	var not_enough := [false]
	player.not_enough_mana.connect(func() -> void: not_enough[0] = true)
	print("   200 mana harcanabilir mi %s, yetmiyor sinyali geldi mi %s" % [player.spend_mana(200), not_enough[0]])

	player.take_damage(999)
	await create_timer(0.5).timeout
	await shot("3-oldun")
	print("3. Ölüm: yaşıyor mu %s, 'Öldün' görünüyor mu %s" % [player.alive, (hud.get_node("OlumYazisi") as Label).visible])
	await create_timer(4.0).timeout
	print("4. 4.5 sn sonra: yaşıyor mu %s, can %.0f, mana %.0f, 'Öldün' görünüyor mu %s" % [
		player.alive, player.health, player.mana, (hud.get_node("OlumYazisi") as Label).visible])
	await shot("4-dogus")
	quit()


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
