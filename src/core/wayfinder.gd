class_name Wayfinder
extends RefCounted
## "Where do I go next?", worked out from the game data: what each quest wants
## now, where that is, and which door leads towards it.

## The quests a character could take up today, in story order.
static func available(you: Dictionary) -> Array:
	var out: Array = []
	var quests := DB.table("quests")
	for id in quests:
		var q: Dictionary = quests[id]
		if you.quests.has(id) or q.campaign != you.get("campaign", "main") or q.get("repeat", false):
			continue
		if not needs(q).all(func(n): return you.quests.get(n, {}).get("done", false)):
			continue
		if q.has("standing") and int(you.faction.get(q.faction, 0)) < int(q.standing):
			continue
		if q.has("faith") and you.get("faith", "") != q.faith:
			continue
		out.append(id)
	return out

## How far above the character a fight may be before it is called hard.
const HARD := 8

## The level of the strongest creature a quest asks to have fought, or 0.
static func danger(id: String) -> int:
	var worst := 0
	for stage in DB.table("quests")[id].stages:
		if stage.has("kill"):
			worst = maxi(worst, int(DB.table("npcs")[stage.kill.npc].level))
	return worst

## What can be started, in the order worth offering it: the main story, then
## what the character can manage, nearest first, and the hard things last.
static func suggested(you: Dictionary, map: String, from: Vector2i) -> Array:
	var quests := DB.table("quests")
	var rank := {}
	for id in available(you):
		var at := step(you, id, map, from)
		var there: Vector2i = at.get("pos", from)
		var far := from.distance_to(there) if at.get("map", map) == map else 10000.0
		var hard := danger(id) > int(you.get("level", 3)) + HARD
		rank[id] = [2 if hard else (1 if quests[id].get("optional", false) else 0), float(danger(id)) if hard else far]
	var out: Array = rank.keys()
	out.sort_custom(func(a, b): return rank[a] < rank[b])
	return out

## Quests in hand, contracts after the rest.
static func active(you: Dictionary) -> Array:
	var quests := DB.table("quests")
	var out: Array = you.quests.keys().filter(func(id): return quests.has(id) and not you.quests[id].done and quests[id].campaign == you.get("campaign", "main"))
	var order := quests.keys()
	out.sort_custom(func(a, b):
		var ca: bool = quests[a].get("optional", false)
		var cb: bool = quests[b].get("optional", false)
		return cb and not ca if ca != cb else order.find(a) < order.find(b))
	return out

static func needs(q: Dictionary) -> Array:
	if q.requires is Array:
		return q.requires
	return [] if q.requires == "" else [q.requires]

## What a quest wants now: {text, map, pos}, or {} if nothing can be pointed to.
## `from` is where the character stands, to choose the nearest of several.
static func step(you: Dictionary, id: String, map: String, from: Vector2i) -> Dictionary:
	# Out at sea the choice is made as if from the capital, so that it holds
	# still while the boat moves.
	var chosen_from := _home() if map == "world" and you.get("aboard", false) else from
	var target := _step(you, id, map, chosen_from)
	# Where every way in is still barred, the thing to do is what unbars it.
	var bar := _barred(you, map, target)
	if bar == "":
		bar = _lacking(you, id)
	if bar != "" and bar != id:
		var first := step(you, _earliest(you, bar), map, from)
		if first.has("text"):
			if not first.text.begins_with("First, "):
				first.text = "First, %s: %s" % [DB.table("quests")[_earliest(you, bar)].name, first.text]
			return first
	return by_sea(you, target, map, from)

## The first chapter still to be done on the way to a quest, which may be itself.
static func _earliest(you: Dictionary, id: String) -> String:
	if not you.quests.has(id):
		for need in needs(DB.table("quests")[id]):
			if not you.quests.get(need, {}).get("done", false):
				return _earliest(you, need)
	return id

## A quest that awards something this one asks to be brought, and that nothing
## else can supply, when it has not been done: the seals, for one.
static func _lacking(you: Dictionary, id: String) -> String:
	var quests := DB.table("quests")
	var state: Dictionary = you.quests.get(id, {})
	if state.is_empty() or state.done:
		return ""
	for item in quests[id].stages[state.stage].get("bring", {}):
		if not DB.item(item).get("quest", false) or _held(you, item) > 0 or int(you.get("bank", {}).get(item, 0)) > 0:
			continue
		for other in quests:
			if quests[other].campaign == quests[id].campaign and quests[other].reward.get("items", {}).has(item) \
					and not you.quests.get(other, {}).get("done", false):
				return other
	return ""

## The quest that must be finished before the target's map can be entered, or "".
static func _barred(you: Dictionary, map: String, target: Dictionary) -> String:
	if not target.has("map") or target.map == map:
		return ""
	var bar := ""
	for entry in DB.table("objects"):
		var def: Dictionary = DB.table("objects")[entry]
		if def.get("dest", "") != target.map:
			continue
		var quest: String = def.get("require", {}).get("quest", "")
		if quest == "" or you.quests.get(quest, {}).get("done", false):
			return ""
		bar = quest
	return bar

## Where to go for the Huntmaster's quarry, or {} with no hunt in hand.
static func hunt(you: Dictionary, map: String, from: Vector2i) -> Dictionary:
	var task: Dictionary = you.get("hunt", {})
	if task.is_empty():
		return {}
	var chosen_from := _home() if map == "world" and you.get("aboard", false) else from
	var text := "%s (%d left)" % [_name(task.foe), task.left]
	# Only places that can be got into: the nearest on this map, else elsewhere.
	var best := {}
	var score := INF
	var maps := DB.table("maps")
	for id in maps:
		if id != map and _barred(you, map, {"map": id}) != "":
			continue
		for entry in maps[id].npcs:
			if entry[0] != task.foe:
				continue
			var at := Vector2i(int(entry[1]), int(entry[2]))
			var cost := float(chosen_from.distance_squared_to(at)) if id == map else 1e12
			if id == map and id == "world" and island_at(at) != island_at(chosen_from):
				cost = 1e9 + _home().distance_squared_to(at)
			if cost < score:
				score = cost
				best = {"text": text, "map": id, "pos": at}
	return by_sea(you, best, map, from)

## Where the hearthstone stands.
static func _home() -> Vector2i:
	for entry in DB.table("maps").world.objects:
		if entry[0] == "hearthstone":
			return Vector2i(int(entry[1]), int(entry[2]))
	return Vector2i.ZERO

## The land across the water a spot is on, or "" for the mainland.
static func island_at(at: Vector2i) -> String:
	var areas: Dictionary = DB.table("maps").world.areas
	for id in areas:
		var a: Dictionary = areas[id]
		if a.get("island", false) and Rect2i(int(a.at[0]), int(a.at[1]), int(a.size[0]), int(a.size[1])).has_point(at):
			return a.get("isle", id)  # a continent is many regions
	return ""

## Turns a target across the water into the next thing to do about it: get a
## boat, walk to a mooring, or steer for the right one.
static func by_sea(you: Dictionary, target: Dictionary, map: String, from: Vector2i) -> Dictionary:
	if map != "world" or not target.has("map"):
		return target
	var aboard: bool = you.get("aboard", false)
	var here := island_at(from)
	# What is out on the water is worked from a boat: from dry land, that is
	# the first thing to do about it.
	var afloat: bool = target.map == "world" and DB.table("maps").world.objects.any(func(e):
		return Vector2i(int(e[1]), int(e[2])) == target.pos and DB.table("objects")[e[0]].get("afloat", false))
	# Something indoors or underground is wherever its way in is.
	var ashore_at: Vector2i = target.pos
	var there := ""
	if target.map == "world":
		there = island_at(target.pos)
	else:
		var way := towards("world", from, target)
		if not way.is_empty():
			ashore_at = way.pos
			there = island_at(ashore_at)
	if (aboard and afloat) or (not aboard and here == there and not afloat):
		return target
	if not aboard and not you.marks.has("boat"):
		return _person("harbour_anu", "You need a boat: see %s" % _name("harbour_anu"), map, from)
	# Aboard, make for the far shore; ashore, for this one's mooring.
	var shore := there if aboard else here
	var near: Vector2i = ashore_at if aboard else from
	var best := {}
	var score := INF
	for entry in DB.table("maps").world.objects:
		var at := Vector2i(int(entry[1]), int(entry[2]))
		if entry[0] == "mooring" and island_at(at) == shore and float(near.distance_squared_to(at)) < score:
			score = near.distance_squared_to(at)
			best = {"text": "%s (%s)" % [target.text, "put in here" if aboard else "by boat"], "map": "world", "pos": at}
	return best if not best.is_empty() else target

static func _step(you: Dictionary, id: String, map: String, from: Vector2i) -> Dictionary:
	var q: Dictionary = DB.table("quests")[id]
	var state: Dictionary = you.quests.get(id, {})
	if state.is_empty():
		return _person(q.giver, "Speak with %s" % _name(q.giver), map, from)
	if state.done:
		return {}
	var stage: Dictionary = q.stages[state.stage]
	if stage.has("kill") and int(state.kills) < int(stage.kill.count):
		var foe: String = stage.kill.npc
		return _person(foe, "%s (%d/%d)" % [_name(foe), state.kills, stage.kill.count], map, from)
	for mark in stage.get("visit", []):
		if not you.marks.has(mark):
			# A mark is left by using a thing, or by overcoming a creature.
			if DB.table("npcs").has(mark):
				return _person(mark, "Overcome the %s" % _name(mark), map, from)
			return _thing(mark, "%s the %s" % [DB.table("objects")[mark].action, DB.table("objects")[mark].name.to_lower()], map, from)
	for book in stage.get("read", []):
		if not you.lore.has(book):
			return _thing("lectern_" + book, "Read %s" % DB.table("books")[book].title, map, from)
	for item in stage.get("bring", {}):
		var have := _held(you, item)
		if have < int(stage.bring[item]) and not DB.item(item).get("quest", false):
			var tally := "%s %d/%d" % [DB.item(item).name, have, stage.bring[item]]
			var way := _source(you, item, int(stage.bring[item]) - have, map, from, 0)
			if way.is_empty():
				return {"text": "Get %s" % tally}
			way.text = "%s (%s)" % [way.text, tally]
			return way
	return _person(stage.to, "Speak with %s" % _name(stage.to), map, from)

static func _held(you: Dictionary, item: String) -> int:
	var have := 0
	for slot in you.inv:
		if slot != null and slot[0] == item:
			have += slot[1]
	return have

## Where to go next for `count` more of an item: the thing that yields it, or
## the bench that makes it, or first whatever that bench still wants; failing
## those, someone who sells it or a creature that drops it. {} if nowhere.
static func _source(you: Dictionary, item: String, count: int, map: String, from: Vector2i, depth: int) -> Dictionary:
	var best := {}
	var lowest := 1000
	for type in DB.table("objects"):
		var def: Dictionary = DB.table("objects")[type]
		if def.get("gives", "") != item:
			continue
		var found := _thing(type, "%s the %s" % [def.action, def.name.to_lower()], map, from)
		if found.has("map") and int(def.level) < lowest:
			lowest = int(def.level)
			best = found
	if not best.is_empty():
		return best
	if depth < 3:
		for station in DB.table("recipes"):
			for r in DB.table("recipes")[station]:
				if r.output != item:
					continue
				var batches := ceili(float(count) / maxi(int(r.qty), 1))
				for input in r.inputs:
					var short: int = int(r.inputs[input]) * batches - _held(you, input)
					# Enough for one is enough to set to work.
					if _held(you, input) < int(r.inputs[input]) and short > 0:
						var first := _source(you, input, short, map, from, depth + 1)
						if not first.is_empty():
							first.text = "%s for %s" % [first.text, DB.item(item).name.to_lower()]
							return first
				var bench := _thing(station, "Make %s at the %s" % [DB.item(item).name.to_lower(), DB.table("objects")[station].name.to_lower()], map, from)
				if bench.has("map"):
					return bench
	for seller in DB.table("shops"):
		for entry in DB.table("shops")[seller].stock:
			if (entry if entry is String else entry.item) == item:
				var found := _person(seller, "Buy %s from %s" % [DB.item(item).name.to_lower(), _name(seller)], map, from)
				if found.has("map"):
					return found
	for foe in DB.table("npcs"):
		if DB.table("npcs")[foe].get("drops", []).any(func(d): return d.item == item):
			var found := _person(foe, "Win %s from the %s" % [DB.item(item).name.to_lower(), _name(foe).to_lower()], map, from)
			if found.has("map"):
				return found
	return {}

static func _name(npc: String) -> String:
	return DB.table("npcs")[npc].name

static func _person(npc: String, text: String, map: String, from: Vector2i) -> Dictionary:
	return _nearest("npcs", npc, text, map, from)

static func _thing(type: String, text: String, map: String, from: Vector2i) -> Dictionary:
	return _nearest("objects", type, text, map, from)

static func _nearest(list: String, type: String, text: String, map: String, from: Vector2i) -> Dictionary:
	var best := {"text": text}
	var score := INF
	var maps := DB.table("maps")
	var here := island_at(from) if map == "world" else ""
	for id in maps:
		for entry in maps[id][list]:
			if entry[0] != type:
				continue
			var at := Vector2i(int(entry[1]), int(entry[2]))
			# Anything on this map beats anything elsewhere.
			var cost := float(from.distance_squared_to(at)) if id == map else 1e12
			# And on this land beats anything over the water, however close it
			# looks: those are ranked by how near they lie to the capital.
			if id == map and id == "world" and island_at(at) != here:
				cost = 1e9 + _home().distance_squared_to(at)
			if cost < score:
				score = cost
				best = {"text": text, "map": id, "pos": at}
	return best

## The tile on `map` to head for in order to reach a target: the target itself,
## or the door that starts the shortest way there. {pos, door} or {}.
static func towards(map: String, from: Vector2i, target: Dictionary) -> Dictionary:
	if not target.has("map"):
		return {}
	if target.map == map:
		return {"pos": target.pos, "door": ""}
	var maps := DB.table("maps")
	var objects := DB.table("objects")
	var first := {}  # map reached -> the door in `map` that started there
	var queue: Array = [map]
	while not queue.is_empty():
		var here: String = queue.pop_front()
		for entry in maps[here].objects:
			var dest: String = objects[entry[0]].get("dest", "")
			if dest == "" or dest == map:
				continue
			var at := Vector2i(int(entry[1]), int(entry[2]))
			var door: Dictionary = {"pos": at, "door": objects[entry[0]].name} if here == map else first[here]
			if not first.has(dest) or (here == map and first[dest].door != "" and from.distance_squared_to(at) < from.distance_squared_to(first[dest].pos)):
				if not first.has(dest):
					queue.append(dest)
				first[dest] = door
	return first.get(target.map, {})

## The name of the place a spot is in, for saying where to go.
static func place(map: String, at: Vector2i) -> String:
	var def: Dictionary = DB.table("maps")[map]
	for id in def.get("areas", {}):
		var area: Dictionary = def.areas[id]
		if Rect2i(int(area.at[0]), int(area.at[1]), int(area.size[0]), int(area.size[1])).has_point(at):
			return area.name
	return "the wild country" if def.has("areas") else def.name
