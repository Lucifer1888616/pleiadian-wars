extends SceneTree
## Experience an hour at every gathering and practice spot, measured by working
## it, at the level it opens and thirty levels on.
##
##   godot --headless --path . -s res://tools/rates.gd

const MINUTES := 30

func _init() -> void:
	var rows := {}  # skill -> [[level, name, at opening, thirty on]]
	var sim := Sim.new(5)
	var p := sim.add_player(1, "Measure")
	for type in DB.table("objects"):
		var def: Dictionary = DB.table("objects")[type]
		if not def.has("skill"):
			continue
		var opens := int(def.level)
		var row := [opens, def.name, rate(sim, p, type, opens), rate(sim, p, type, mini(opens + 30, 99))]
		rows.get_or_add(def.skill, []).append(row)
	for skill in rows:
		rows[skill].sort_custom(func(a, b): return a[0] < b[0])
		print(Skills.title(skill))
		var best := 0
		for r in rows[skill]:
			# A spot that opens later should teach at least as fast.
			var poor: bool = r[2] < best * 0.95
			best = maxi(best, r[2])
			print("  %3d  %-24s %7d %7d%s" % [r[0], r[1], r[2], r[3], "  LESS THAN AN EASIER ONE" if poor else ""])
	quit()

## How close together spots must be for a trainer to go between them.
const NEAR := 24

## Works the largest cluster of the thing anywhere, going to another when one is
## spent. Walking between them is counted, as it would be for a player.
func rate(sim: Sim, p: PlayerState, type: String, level: int) -> int:
	var def: Dictionary = DB.table("objects")[type]
	var map_id := ""
	var spots: Array = []
	for id in sim.maps:
		var here: Array = sim.maps[id].objects.filter(func(o): return o.type == type)
		for centre in here:
			var close := here.filter(func(o): return Sim._distance(o.pos, centre.pos) <= NEAR)
			if close.size() > spots.size():
				spots = close
				map_id = id
	if spots.is_empty():
		return 0
	var map: GameMap = sim.maps[map_id]
	for s in Skills.names():
		p.xp[s] = Skills.xp_for_level(99)
	p.xp[def.skill] = Skills.xp_for_level(level)
	p.map_id = map_id
	p.aboard = def.get("afloat", false)
	p.pos = spots[0].pos
	for d in GameMap.DIRS:
		if map._open(spots[0].pos + d, p.aboard):
			p.pos = spots[0].pos + d
	p.action = {}
	p.path.clear()
	sim.depleted.clear()
	var total := 0
	var ticks := int(MINUTES * 60 / Sim.TICK)
	var target := -1
	for t in ticks:
		p.hp = 99
		p.energy = 100
		for i in p.inv.size():
			p.inv[i] = null
		for tool in ["hatchet", "pickaxe", "fishing_net"]:
			p.add_item(tool, 1)
		if p.action.is_empty():
			var best := INF
			target = -1
			for o in spots:
				if sim.depleted.has("%s:%d" % [map_id, o.id]):
					continue
				var far := float(p.pos.distance_squared_to(o.pos))
				if far < best:
					best = far
					target = o.id
			if target >= 0:
				sim.command(1, {"t": "interact", "kind": "object", "id": target})
		var before: int = p.xp[def.skill]
		sim.tick()
		total += p.xp[def.skill] - before
		# Held at the level being measured.
		p.xp[def.skill] = Skills.xp_for_level(level)
		sim.clear_events()
	return total * 60 / MINUTES
