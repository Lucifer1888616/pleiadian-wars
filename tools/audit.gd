extends SceneTree
## Walks every route the main story asks for and lists creatures on the way that
## are far stronger than a walker would be at that point.
##
##   godot --headless --path . -s res://tools/audit.gd -- <playtest log>
##
## The log supplies the combat level reached at each quest.

const MARGIN := 8  # levels above the walker before a creature counts

var maps := {}
var found := {}  # "creature near place" -> [level of walker, quest]
var done := {}  # quests finished so far, as the sim would see them
var fought := {}  # creatures already asked for: no longer a surprise

func _init() -> void:
	var levels := {}
	var order: Array = []
	var line_of := RegEx.create_from_string("^([a-z_0-9]+)\\s+done\\s.*combat (\\d+)")
	for line in FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]).split("\n"):
		var m := line_of.search(line)
		if m and DB.table("quests").has(m.get_string(1)):
			order.append(m.get_string(1))
			levels[m.get_string(1)] = int(m.get_string(2))
	for id in DB.table("maps"):
		maps[id] = GameMap.new(id)
	var at_map := "world"
	var at := Vector2i(int(DB.table("maps").world.areas.greenriver.spawn[0]), int(DB.table("maps").world.areas.greenriver.spawn[1]))
	var level := 3
	for quest in order:
		var q: Dictionary = DB.table("quests")[quest]
		var you := {"quests": {}, "marks": {}, "lore": {}, "inv": [], "faction": {}, "campaign": "main"}
		var stops: Array = [Wayfinder.step(you, quest, at_map, at)]
		for i in q.stages.size():
			you.quests[quest] = {"stage": i, "kills": 0, "done": false}
			var stage: Dictionary = q.stages[i]
			you.marks = {}
			you.lore = {}
			# Each mark and book in turn, then whoever hears of it.
			for mark in stage.get("visit", []):
				stops.append(Wayfinder.step(you, quest, at_map, at))
				you.marks[mark] = "x"
			for book in stage.get("read", []):
				stops.append(Wayfinder.step(you, quest, at_map, at))
				you.lore[book] = true
			stops.append(Wayfinder.step(you, quest, at_map, at))
			if stage.has("kill"):
				you.quests[quest].kills = int(stage.kill.count)
				stops.append(Wayfinder.step(you, quest, at_map, at))
		for stop in stops:
			if not stop.has("map"):
				continue
			# A creature to be fought is not a surprise.
			var wanted := _targets(q)
			for hop in 8:
				var way := Wayfinder.towards(at_map, at, stop)
				if way.is_empty():
					break
				_walk(at_map, at, way.pos, level, quest, wanted)
				at = way.pos
				if way.door == "":
					break
				for obj in maps[at_map].objects:
					if obj.pos == way.pos:
						var def: Dictionary = DB.table("objects")[obj.type]
						at_map = def.dest
						at = Vector2i(int(def.arrive[0]), int(def.arrive[1]))
						break
		level = levels[quest]
		done[quest] = {"done": true}
		for target in _targets(q):
			fought[target] = true
	print("%d quests walked, %d dangers" % [order.size(), found.size()])
	for what in found:
		print("  %-52s walker %2d at %s" % [what, found[what][0], found[what][1]])
	quit()

func _targets(q: Dictionary) -> Array:
	return q.stages.filter(func(s): return s.has("kill")).map(func(s): return s.kill.npc)

func _walk(map_id: String, from: Vector2i, to: Vector2i, level: int, quest: String, wanted: Array) -> void:
	var map: GameMap = maps[map_id]
	var path := map.find_path(from, func(t): return Sim._adjacent(t, to) or t == to, to)
	var creatures: Array = map.def.npcs.filter(func(e):
		var d: Dictionary = DB.table("npcs")[e[0]]
		return d.hostile and int(d.aggro) > 0 and int(d.level) > level + MARGIN and not e[0] in wanted and not fought.has(e[0]) and Sim.notices(d, done))
	for tile in path:
		for e in creatures:
			var d: Dictionary = DB.table("npcs")[e[0]]
			if Sim._distance(tile, Vector2i(int(e[1]), int(e[2]))) <= int(d.aggro) + int(d.wander):
				var where := map.place_at(tile)
				if where == "":
					where = map.def.areas.get(map.area_at(tile), {}).get("name", "open country") if map.def.has("areas") else map.def.name
				var key := "%s (%d) near %s" % [d.name, d.level, where]
				if not found.has(key):
					found[key] = [level, quest]
