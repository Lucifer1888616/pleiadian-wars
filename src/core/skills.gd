class_name Skills
extends RefCounted
## Sixteen skills, levels 1 to 99, with an original experience curve.

const NAMES := ["bladecraft", "photonics", "disciplines", "guard", "vitality",
	"mining", "cultivation", "salvaging", "aquaculture", "forging", "cookery",
	"engineering", "navigation", "contemplation", "archaeology", "infiltration"]
const MAX_LEVEL := 99
const MAX_XP := 200_000_000

static var _table: PackedInt64Array = PackedInt64Array()

static func xp_for_level(level: int) -> int:
	if _table.is_empty():
		for l in range(1, MAX_LEVEL + 1):
			_table.append(int(floor(45.0 * pow(l - 1, 2) * pow(1.04, l - 1))))
	return _table[clampi(level, 1, MAX_LEVEL) - 1]

static func level_for_xp(xp: int) -> int:
	var level := 1
	while level < MAX_LEVEL and xp >= xp_for_level(level + 1):
		level += 1
	return level

static func title(skill: String) -> String:
	return "Crystal Mining" if skill == "mining" else skill.capitalize()
