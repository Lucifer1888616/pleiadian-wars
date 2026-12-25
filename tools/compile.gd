extends SceneTree
## Loads every script under src/, so one that will not compile cannot slip by.

func _init() -> void:
	var queue: Array[String] = ["res://src"]
	while not queue.is_empty():
		var folder: String = queue.pop_back()
		for sub in DirAccess.get_directories_at(folder):
			queue.append(folder + "/" + sub)
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".gd"):
				load(folder + "/" + file)
	quit()
