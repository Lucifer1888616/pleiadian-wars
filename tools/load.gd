extends SceneTree
## How long a server tick takes with many players: the rules, then a packed
## snapshot for each, as the dedicated server does it. A tick has 600 ms.
##
##   godot --headless --path . -s res://tools/load.gd

func _init() -> void:
	print("%8s %9s %9s %9s %11s" % ["players", "rules ms", "send ms", "worst ms", "KB/s each"])
	for count in [10, 50, 100, 200]:
		_measure(count, false)
	print("-- all standing in one town:")
	for count in [50, 200]:
		_measure(count, true)
	quit()

func _measure(count: int, crowded: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = count
	var sim := Sim.new(1)
	var map: GameMap = sim.maps.world
	map.prepare()
	var towns: Array = map.def.areas.keys()
	for i in range(1, count + 1):
		var p := sim.add_player(i, "Load%d" % i)
		sim.command(i, {"t": "create", "species": "human"})
		var town := sim.region_spawn("greenriver" if crowded else towns[i % towns.size()])
		for tries in 40:
			var at := town + Vector2i(rng.randi_range(-8, 8), rng.randi_range(-8, 8))
			if map.walkable(at):
				p.pos = at
				break
		p.xp.vitality = 3_000_000
		p.hp = p.level("vitality")
	var rules := 0.0
	var send := 0.0
	var worst := 0.0
	var bytes := 0
	const TICKS := 100
	for t in TICKS:
		# A third of them give a new order each tick: walk, fight, or gather.
		for i in range(1, count + 1):
			if (i + t) % 3 != 0:
				continue
			var p: PlayerState = sim.players[i]
			if rng.randf() < 0.6:
				sim.command(i, {"t": "walk", "x": p.pos.x + rng.randi_range(-15, 15), "y": p.pos.y + rng.randi_range(-15, 15)})
			else:
				for n in sim.npcs.values():
					if n.map == p.map_id and n.alive and Sim._distance(n.pos, p.pos) < 10:
						sim.command(i, {"t": "interact", "kind": "npc", "id": n.id, "action": "attack"})
						break
		var a := Time.get_ticks_usec()
		sim.tick()
		var b := Time.get_ticks_usec()
		var views := {}
		for i in sim.players:
			bytes += (Net.pack(sim.snapshot(i, views))[0] as PackedByteArray).size()
		sim.clear_events()
		var c := Time.get_ticks_usec()
		rules += (b - a) / 1000.0
		send += (c - b) / 1000.0
		worst = maxf(worst, (c - a) / 1000.0)
	print("%8d %9.1f %9.1f %9.1f %11.1f" % [count, rules / TICKS, send / TICKS, worst, bytes / float(TICKS * count) / Sim.TICK / 1024.0])
