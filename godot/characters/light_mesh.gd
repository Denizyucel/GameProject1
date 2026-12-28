# Karakterin ağır modelini, kemikleri aynı kalan hafif haliyle değiştirir (planet/army/, tools/build_army.gd üretir;
# dosya yoksa asıl model kalır). Mixamo iskeleti 278 bin, ceset 296 bin üçgendi: birkaçı yan yana gelince ekran kartını dolduruyordu.

class_name LightMesh

const DIR := "res://planet/army/"


static func swap(model: Node3D, file: String, skinned := true) -> void:
	if not ResourceLoader.exists(DIR + file):
		return
	for piece: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if piece.skin or not skinned:
			piece.mesh = load(DIR + file)
			return
