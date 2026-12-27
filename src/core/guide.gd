class_name Guide
extends RefCounted
## "What does this level get me?", read straight from the game data so it
## cannot drift out of date.

const BASICS := {
	"attack": "Each level makes melee blows land more often",
	"strength": "Each level makes melee blows hit harder",
	"defense": "Each level makes you harder to hit",
	"vitality": "Each level adds one hit point",
	"archery": "Each level improves your arrows",
	"sorcery": "Each level improves your sorcery",
	"devotion": "Pray at an altar of Min-Hapi; each level adds one devotion",
	"contemplation": "Meditate at the shrines of the Seven Arms",
	"navigation": "Grows each time you travel a road",
	"agility": "Every fifteen levels, run energy returns faster",
	"firemaking": "Use a tinderbox on logs: oak at 1, ironwood at 30, yew at 45, sunwood at 60. Cook on the fire",
	"armour_trimming": "Apprentice benches: Greenriver and Aurelheim. Journeyman frames: Ironvale and the Artificers' Hall. Master's tables: Highcrown and the Saturnian Depths",
}

## [[level, text], ...] in level order.
static func unlocks(skill: String) -> Array:
	var out: Array = []
	if BASICS.has(skill):
		out.append([1, BASICS[skill]])
	for map_id in DB.table("maps"):
		var map: Dictionary = DB.table("maps")[map_id]
		var listed := {}
		for entry in map.objects:
			var o: Dictionary = DB.table("objects")[entry[0]]
			if o.get("skill", "") == skill and not listed.has(entry[0]):
				listed[entry[0]] = true
				out.append([int(o.level), "%s the %s (%s)" % [o.action, o.name.to_lower(), map.name]])
	for o in DB.table("objects").values():
		var need: Array = o.get("require", {}).get("skill", [])
		if need.size() == 2 and need[0] == skill:
			out.append([int(need[1]), "Enter: %s" % o.name])
	for list in DB.table("recipes").values():
		for r in list:
			if r.skill == skill:
				out.append([int(r.level), "Make: %s" % r.name])
	for item in DB.table("items").values():
		if item.get("req", {}).has(skill):
			out.append([int(item.req[skill]), "Equip: %s" % item.name])
	for a in DB.table("abilities").values():
		if a.get("skill", "devotion") == skill and not a.has("quest"):
			out.append([int(a.level), "%s: %s" % [a.name, a.text]])
	out.sort_custom(func(a, b): return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
	return out
