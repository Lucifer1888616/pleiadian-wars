class_name DB
extends RefCounted
## Static game data from res://data, with mods layered on top.
##
## A mod is a folder under user://mods (or res://mods) holding data/<table>.json.
## Entries replace or add to the base table by id. Server and players must run
## the same mods.

const MOD_ROOTS := ["res://mods", "user://mods"]

static var _cache := {}

static func table(name: String) -> Dictionary:
	if not _cache.has(name):
		var base = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % name))
		assert(base is Dictionary, "bad data file: " + name)
		for root in MOD_ROOTS:
			merge_mods(base, root, name)
		_cache[name] = base
	return _cache[name]

static func merge_mods(into: Dictionary, root: String, name: String) -> void:
	var dir := DirAccess.open(root)
	if dir == null:
		return
	var mods := Array(dir.get_directories())
	mods.sort()
	for mod in mods:
		var path := "%s/%s/data/%s.json" % [root, mod, name]
		if not FileAccess.file_exists(path):
			continue
		var extra = JSON.parse_string(FileAccess.get_file_as_string(path))
		if extra is Dictionary:
			into.merge(extra, true)
		else:
			push_warning("Ignored a mod file that is not a JSON object: " + path)

static func item(id: String) -> Dictionary:
	return table("items")[id]

static func stackable(id: String) -> bool:
	return item(id).get("stack", false)
