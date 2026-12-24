class_name Guide
extends RefCounted
## "What does this level get me?", read straight from the game data so it
## cannot drift out of date.

const WARDS := {"Blade ward": 1, "Photonic ward": 5, "Discipline ward": 10}

## [[level, text], ...] in level order.
static func unlocks(skill: String) -> Array:
	var out: Array = []
	for map_id in DB.table("maps"):
		var map: Dictionary = DB.table("maps")[map_id]
		var listed := {}
		for entry in map.objects:
			var o: Dictionary = DB.table("objects")[entry[0]]
			if o.get("skill", "") == skill and not listed.has(entry[0]):
				listed[entry[0]] = true
				out.append([int(o.level), "%s the %s (%s)" % [o.action, o.name.to_lower(), map.name]])
			var need: Array = o.get("require", {}).get("skill", [])
			if not need.is_empty() and need[0] == skill:
				out.append([int(need[1]), "Use the %s" % o.name])
	for list in DB.table("recipes").values():
		for r in list:
			if r.skill == skill:
				out.append([int(r.level), "Make: %s" % r.name])
	for item in DB.table("items").values():
		if item.get("req", {}).has(skill):
			out.append([int(item.req[skill]), "Equip: %s" % item.name])
	if skill == "contemplation":
		for ward in WARDS:
			out.append([WARDS[ward], ward])
		out.append([1, "Meditate at a shrine to restore resonance"])
	if skill == "navigation":
		out.append([15, "Recover run energy faster"])
		out.append([30, "Recover run energy faster still"])
	if skill in ["bladecraft", "photonics", "disciplines"]:
		out.append([1, "Each level makes hits land harder and more often"])
	if skill == "guard":
		out.append([1, "Each level makes you harder to hit"])
	if skill == "vitality":
		out.append([1, "Each level adds one hit point"])
	out.sort_custom(func(a, b): return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
	return out
