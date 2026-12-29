# tools/looks.sh'nin son adımı: denemelerin bulduğu görünüşleri tek katalogda birleştirir (planet/isinma.scn).

extends SceneTree

const OUT := "res://planet/isinma.scn"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var files: Array[String] = []
	for file in DirAccess.get_files_at(args[0]):
		if file.ends_with(".scn"):
			files.append(args[0].path_join(file))
	files.sort()
	if args[1] == "1" and ResourceLoader.exists(OUT):
		files.push_front(OUT)
	var book := Node3D.new()
	book.name = "Gorunusler"
	var seen := {}
	for file in files:
		var part: Node = (ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene).instantiate()
		for sample in part.get_children():
			var key: String = sample.get_meta("look")
			if seen.has(key):
				continue
			seen[key] = true
			for one: Node in [sample] + sample.find_children("*", "", true, false):
				one.owner = null
			part.remove_child(sample)
			sample.name = "g%03d" % book.get_child_count()
			book.add_child(sample)
			for one: Node in [sample] + sample.find_children("*", "", true, false):
				one.owner = book
		part.free()
	var scene := PackedScene.new()
	scene.pack(book)
	var done := ResourceSaver.save(scene, OUT, ResourceSaver.FLAG_COMPRESS)
	print("Katalog: %d dosyadan %d görünüş, %s (%d KB)" % [files.size(), book.get_child_count(), error_string(done), FileAccess.get_file_as_bytes(OUT).size() / 1024])
	book.free()
	quit()
