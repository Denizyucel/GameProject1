# Lorelai: Saklanan Anne'nin kızı (görev: quests/hidden_mother.gd; planet_story.gd place_mother koyar). Ötekiler gibi dövüşür ama
# zırhlı şövalye değil, altına dönmüş köylü bir genç kadın: elbisesi, önlüğü, omzundaki örgüsü altın; yalnızca mavi kuşağı dönmemiş.
# Model: assets/enemies/lorelai.glb (Meshy, 21 kredi; altına boyayan: tools/planet/lorelai.mjs).
# Eteği bacak kemiklerine bağlı: beklerken ve vururken bacaklar dik tutulur (freeze_legs), yoksa kumaş açılıp bozuluyor.

class_name PlanetLorelai
extends PlanetEnemy

const FILE := "res://assets/enemies/lorelai.glb"
const FALL_FILE := "res://assets/animations/necromancer/hareketler.scn" # Ruh Kıran'ın yıkılışı: canavarınki ona yakışmıyordu


func _ready() -> void:
	own_animations = true
	fit_animations = true
	var first := not kits.has(FILE)
	super._ready()
	if first:
		for clip: String in ["idle", "pence"]:
			RigAnimations.freeze_legs(animation_player.get_animation("hareket/" + clip), skeleton)
		RigAnimations.keep_grounded(animation_player.get_animation("hareket/olum"), animation_player, skeleton, "hareket/olum")


## Ötekilerin canavar bekleyişleri, kas gösterisi ve yıkılışı yok
func animation_list() -> Array:
	var list := super().filter(func(spec: Array) -> bool: return spec[0] not in ["idle2", "idle3", "gosteri", "olum"])
	list.append(["olum", FALL_FILE, "olum", false])
	return list


## Bükülür, sendeler; ama yere savrulmaz: o bir düşman değil, Saklanan Anne'nin kızı
func reactions() -> Array:
	return PlanetReaction.STANDING


func hardens() -> bool:
	return false


func model_file() -> String:
	return FILE


func gold_tint() -> Color:
	return Color(1.12, 1.1, 1.06) # boyası zaten altın
