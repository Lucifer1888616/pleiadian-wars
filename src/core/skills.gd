class_name Skills
extends RefCounted
## Thirty skills, levels 1 to 99, with an original experience curve.

const MAX_LEVEL := 99
const MAX_XP := 200_000_000

static var _table: PackedInt64Array = PackedInt64Array()
static var _names: Array = []

static func names() -> Array:
	if _names.is_empty():
		for group in DB.table("skills").values():
			_names.append_array(group)
	return _names

static func xp_for_level(level: int) -> int:
	if _table.is_empty():
		for l in range(1, MAX_LEVEL + 1):
			_table.append(int(floor(15.0 * pow(l - 1, 2) * pow(1.04, l - 1))))
	return _table[clampi(level, 1, MAX_LEVEL) - 1]

static func level_for_xp(xp: int) -> int:
	var level := 1
	while level < MAX_LEVEL and xp >= xp_for_level(level + 1):
		level += 1
	return level

static func title(skill: String) -> String:
	return skill.capitalize()
