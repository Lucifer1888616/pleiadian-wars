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
	"firemaking": "Use a tinderbox on logs, then cook on the fire",
	"woodcutting": "Any tree in the land gives logs. Better hatchets cut faster",
	"mining": "Better pickaxes mine faster",
	"fishing": "Each kind of spot offers two ways, each with its own tool",
	"armour_trimming": "Apprentice benches: Greenriver and Aurelheim. Journeyman frames: Ironvale and the Artificers' Hall. Master's tables: Highcrown and the Saturnian Depths",
}

## [[level, text, item pictured or ""], ...] in level order.
static func unlocks(skill: String) -> Array:
	var out: Array = []
	if BASICS.has(skill):
		out.append([1, BASICS[skill], ""])
	# Each thing to gather once, however many places it is found.
	var things := {}  # "action name" -> [level, item, {place: true}]
	for map_id in DB.table("maps"):
		var map: Dictionary = DB.table("maps")[map_id]
		for entry in map.objects:
			var o: Dictionary = DB.table("objects")[entry[0]]
			if o.get("skill", "") == skill and not o.has("methods"):
				var what := "%s the %s" % [o.action, o.name.to_lower()]
				if not things.has(what):
					things[what] = [int(o.level), o.get("gives", ""), {}]
				things[what][2][map.name] = true
	for what in things:
		var places: Array = things[what][2].keys()
		var where: String = places[0] if places.size() == 1 else "%s and %d more" % [places[0], places.size() - 1]
		out.append([things[what][0], "%s (%s)" % [what, where], things[what][1]])
	var caught := {}
	for o in DB.table("objects").values():
		var need: Array = o.get("require", {}).get("skill", [])
		if need.size() == 2 and need[0] == skill:
			out.append([int(need[1]), "Enter: %s" % o.name, ""])
		if o.get("skill", "") != skill:
			continue
		for way in o.get("methods", []):
			for fish in way.catch:
				if not caught.has(fish[0]):
					caught[fish[0]] = true
					var with: String = DB.item(way.tool).name.to_lower()
					if way.bait != "":
						with += " and " + DB.item(way.bait).name.to_lower()
					# Nothing comes up before the spot itself can be fished that way.
					out.append([maxi(int(fish[1]), int(way.level)), "%s: %s, with a %s" % [way.verb, DB.item(fish[0]).name, with], fish[0]])
	for list in DB.table("recipes").values():
		for r in list:
			if r.skill == skill:
				out.append([int(r.level), "Make: %s" % r.name, r.output if r.output != "" else r.inputs.keys()[0]])
	for id in DB.table("items"):
		var item: Dictionary = DB.table("items")[id]
		if item.get("req", {}).has(skill):
			out.append([int(item.req[skill]), "Equip: %s" % item.name, id])
		var use: Array = item.get("use", [])
		if use.size() == 2 and use[0] == skill:
			out.append([int(use[1]), "Use: %s" % item.name, id])
		if skill == "devotion" and item.has("bury"):
			out.append([1, "Bury: %s" % item.name, id])
		if skill == "firemaking" and item.has("fire"):
			out.append([int(item.fire[0]), "Burn: %s" % item.name, id])
	for a in DB.table("abilities").values():
		if a.get("skill", "devotion") == skill and not a.has("quest"):
			out.append([int(a.level), "%s: %s" % [a.name, a.text], ""])
	out.sort_custom(func(a, b): return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
	return out
