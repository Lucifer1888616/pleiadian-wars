class_name Store
extends RefCounted
## JSON files under user://, written atomically so a crash can't truncate a save.

static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}

## A character file: if it cannot be read, the copy from the write before is put
## back in its place and the damaged one is set aside. {} if neither will do.
static func read_save(path: String) -> Dictionary:
	var data := read(path)
	if not data.is_empty() or not FileAccess.file_exists(path):
		return data
	var before := read(path + ".bak")
	if before.is_empty():
		return {}
	DirAccess.copy_absolute(path, path + ".damaged")
	DirAccess.copy_absolute(path + ".bak", path)
	push_warning("%s could not be read; the copy before it was restored" % path)
	return before

## `keep_previous` leaves the file being replaced beside the new one.
static func write(path: String, data: Dictionary, keep_previous: bool = false) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if keep_previous and not read(path).is_empty():
		DirAccess.copy_absolute(path, path + ".bak")
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("cannot write " + path)
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	return DirAccess.rename_absolute(tmp, path) == OK
