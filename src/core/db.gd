class_name DB
extends RefCounted
## Static game data, loaded once from res://data.

static var _cache := {}

static func table(name: String) -> Dictionary:
	if not _cache.has(name):
		var text := FileAccess.get_file_as_string("res://data/%s.json" % name)
		var parsed = JSON.parse_string(text)
		assert(parsed is Dictionary, "bad data file: " + name)
		_cache[name] = parsed
	return _cache[name]

static func item(id: String) -> Dictionary:
	return table("items")[id]

static func stackable(id: String) -> bool:
	return item(id).get("stack", false)
