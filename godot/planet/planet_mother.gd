# Saklanan Anne görevi gezegende (Coldharbour). Akışı ve sözleri quests/hidden_mother.gd'den aynen gelir; burada yalnızca
# küreye uyanlar değişir: uzaklık, konuşma (planet_story.gd converse) ve yanında dövüş varken konuşmanın beklemesi.
# Kadını ve Lorelai'ı planet_story.gd koyar (place_mother).

extends "res://quests/hidden_mother.gd"

const DANGER := 10.0 # Ruh Kıran'ın bu kadar yakınında kovalayan düşman varken konuşma başlamaz (m)

var story: PlanetStory


func converse(lines: Array) -> void:
	await story.converse(mother, lines)


func can_talk(player: Node3D) -> bool:
	if story.talking or not super.can_talk(player):
		return false
	for enemy in get_tree().get_nodes_in_group("dusman"):
		if enemy.chasing and enemy.global_position.distance_to(player.global_position) < DANGER:
			return false
	return true


func flat_distance(a: Vector3, b: Vector3) -> float:
	return a.distance_to(b)
