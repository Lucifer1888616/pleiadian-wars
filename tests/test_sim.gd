extends SceneTree
## Headless rule tests:  godot --headless --path . -s res://tests/test_sim.gd

var failures := 0
var checks := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", what)

func run(sim: Sim, ticks: int, until: Callable = Callable()) -> bool:
	for i in ticks:
		sim.tick()
		sim.clear_events()
		if until.is_valid() and until.call():
			return true
	return not until.is_valid()

func obj_id(sim: Sim, map: String, type: String) -> int:
	for o in sim.maps[map].objects:
		if o.type == type:
			return o.id
	return -1

func npc_id(sim: Sim, type: String) -> int:
	for n in sim.npcs.values():
		if n.type == type and n.alive:
			return n.id
	return -1

func use(sim: Sim, p: PlayerState, type: String) -> void:
	sim.command(p.id, {"t": "interact", "kind": "object", "id": obj_id(sim, p.map_id, type)})

func talk(sim: Sim, p: PlayerState, type: String, picks: Array) -> void:
	sim.command(p.id, {"t": "interact", "kind": "npc", "id": npc_id(sim, type), "action": "talk"})
	check(run(sim, 80, func(): return p.ui.type == "dialogue"), "reached and spoke to " + type)
	for text in picks:
		var found := -1
		for i in p.ui.get("options", []).size():
			if p.ui.options[i].text.begins_with(text):
				found = i
		check(found >= 0, "%s offers '%s'" % [type, text])
		sim.command(p.id, {"t": "dialogue", "choice": found})

func fight(sim: Sim, p: PlayerState, type: String) -> bool:
	var id := npc_id(sim, type)
	if id < 0:
		run(sim, 60)
		id = npc_id(sim, type)
	sim.command(p.id, {"t": "interact", "kind": "npc", "id": id, "action": "attack"})
	return run(sim, 300, func():
		p.hp = p.level("vitality")  # this test is about winning, not surviving
		if sim.npcs[id].alive and p.action.is_empty():
			p.action = {"kind": "npc", "id": id, "verb": "attack", "wait": 0}
		return not sim.npcs[id].alive)

func _init() -> void:
	for path in ["core/sim", "net/game_server", "net/remote_session", "net/local_session", "client/client", "client/hud", "client/menu", "client/world_view", "client/models", "client/audio", "client/minimap", "client/region_map"]:
		check(load("res://src/%s.gd" % path).can_instantiate(), "compiles: " + path)
	_data()
	_maps()
	_play()
	_death()
	_trade()
	_hostile()
	_pvp()
	_new_content()
	_extras()
	_quests_two()
	_boss()
	_guide()
	_single_combat()
	_comforts()
	_wire()
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func _data() -> void:
	var items := DB.table("items")
	for list in DB.table("recipes").values():
		for r in list:
			for item in r.inputs.keys() + [r.output]:
				check(items.has(item), "recipe item " + item)
	for o in DB.table("objects").values():
		check(not o.has("gives") or items.has(o.gives), "resource gives known item")
	for n in DB.table("npcs").values():
		for d in n.get("drops", []):
			check(items.has(d.item), "drop " + d.item)
	for name in DB.table("dialogues"):
		var tree: Dictionary = DB.table("dialogues")[name]
		for e in tree.entry:
			check(tree.nodes.has(e.node), "entry node " + e.node)
		for node in tree.nodes.values():
			for o in node.options:
				check(not o.has("goto") or tree.nodes.has(o.goto), "goto in " + name)
	check(Skills.NAMES.size() == 16, "16 skills")
	check(Skills.level_for_xp(0) == 1 and Skills.level_for_xp(Skills.MAX_XP) == 99, "level bounds")
	for l in range(2, 100):
		check(Skills.xp_for_level(l) > Skills.xp_for_level(l - 1), "curve rises at %d" % l)
		check(Skills.level_for_xp(Skills.xp_for_level(l)) == l and Skills.level_for_xp(Skills.xp_for_level(l) - 1) == l - 1, "threshold %d" % l)

func _maps() -> void:
	var sim := Sim.new(1)
	for id in sim.maps:
		var map: GameMap = sim.maps[id]
		check(map.walkable(map.spawn), id + " spawn walkable")
		var targets: Array = []
		for o in map.objects:
			targets.append([o.type, o.pos])
		for e in map.def.npcs:
			targets.append([e[0], Vector2i(int(e[1]), int(e[2]))])
		for t in targets:
			var path := map.find_path(map.spawn, func(p): return Sim._adjacent(p, t[1]), t[1])
			var end: Vector2i = map.spawn if path.is_empty() else path[-1]
			check(Sim._adjacent(end, t[1]), "%s: %s at %s reachable" % [id, t[0], t[1]])
	for o in DB.table("objects").values():
		if o.has("dest"):
			for e in sim.maps[o.dest].def.npcs:
				var def: Dictionary = DB.table("npcs")[e[0]]
				var gap := Sim._distance(Vector2i(int(o.arrive[0]), int(o.arrive[1])), Vector2i(int(e[1]), int(e[2])))
				check(not def.hostile or gap > int(def.aggro) + int(def.wander), "safe arrival on " + o.dest)
			var at := Vector2i(int(o.arrive[0]), int(o.arrive[1]))
			check(sim.maps[o.dest].walkable(at), "gate arrival %s %s" % [o.dest, at])

func _play() -> void:
	var sim := Sim.new(42)
	var p := sim.add_player(1, "Tester")

	# Movement: one tile a tick walking, two running.
	var from := p.pos
	sim.command(1, {"t": "walk", "x": from.x - 6, "y": from.y})
	sim.tick()
	check(Sim._distance(from, p.pos) == 1, "walk one tile per tick")
	sim.command(1, {"t": "run", "on": true})
	sim.tick()
	check(p.steps.size() == 2, "run two tiles per tick")
	check(run(sim, 10, func(): return p.pos == from + Vector2i(-6, 0)), "arrives at destination")

	# Gates are locked until the quest is done.
	use(sim, p, "gate_mars")
	run(sim, 60)
	check(p.map_id == "valorian", "Mars gate sealed")

	# Quest 1.
	talk(sim, p, "kaelen", ["To protect", "Then test", "I will"])
	check(p.quests.has("broken_vessel"), "quest started")
	for i in 3:
		check(fight(sim, p, "training_drone"), "drone %d disabled" % i)
	check(p.quests.broken_vessel.kills == 3, "kills counted")
	check(p.level("bladecraft") > 1, "combat trains skills")
	talk(sim, p, "kaelen", ["Thank you"])
	check(p.quests.broken_vessel.done, "quest 1 complete")
	check(p.count("harmonic_shield") == 1, "quest reward")

	# Equip, unequip, level requirements.
	var slot := -1
	for i in p.inv.size():
		if p.inv[i] != null and p.inv[i][0] == "harmonic_shield":
			slot = i
	sim.command(1, {"t": "item", "slot": slot, "action": "equip"})
	check(not p.equip.has("shield"), "guard requirement enforced")
	p.xp.guard = Skills.xp_for_level(5)
	sim.command(1, {"t": "item", "slot": slot, "action": "equip"})
	check(p.equip.get("shield") == "harmonic_shield", "equips")
	sim.command(1, {"t": "unequip", "slot": "shield"})
	check(p.count("harmonic_shield") == 1 and not p.equip.has("shield"), "unequips")

	# Bank.
	sim.command(1, {"t": "bank", "op": "deposit_all"})
	check(p.bank.is_empty(), "no banking away from a bank")
	use(sim, p, "bank")
	check(run(sim, 80, func(): return p.ui.type == "bank"), "opens bank")
	var marks := p.count("stellar_mark")
	sim.command(1, {"t": "bank", "op": "deposit_all"})
	check(p.free_slots() == 28 and p.bank.stellar_mark == marks, "deposit all")
	sim.command(1, {"t": "bank", "op": "withdraw", "item": "stellar_mark", "qty": 999999999})
	sim.command(1, {"t": "bank", "op": "withdraw", "item": "cooked_fin", "qty": 2})
	check(p.count("stellar_mark") == marks and p.count("cooked_fin") == 2, "withdraw")
	check(not p.bank.has("stellar_mark"), "empty stacks leave the bank")

	# Shop.
	talk(sim, p, "quartermaster", ["Show me"])
	check(p.ui.type == "shop", "shop opens")
	p.add_item("stellar_mark", 1000)
	marks = p.count("stellar_mark")
	sim.command(1, {"t": "shop", "op": "buy", "item": "cooked_fin", "qty": 3})
	check(p.count("cooked_fin") == 5 and p.count("stellar_mark") == marks - 36, "buys")
	sim.command(1, {"t": "shop", "op": "buy", "item": "guardian_blade", "qty": 1})
	check(p.count("guardian_blade") == 0, "only sells its stock")
	sim.command(1, {"t": "shop", "op": "sell", "slot": p.inv.find(["cooked_fin", 1]), "qty": 1})
	check(p.count("cooked_fin") == 4 and p.count("stellar_mark") == marks - 36 + 4, "sells")
	p.inv.fill(["sylvan_fruit", 1])
	p.inv[0] = ["stellar_mark", 500]
	sim.command(1, {"t": "shop", "op": "buy", "item": "cooked_fin", "qty": 3})
	check(p.count("stellar_mark") == 500, "no charge when the bag is full")
	p.inv.fill(null)

	# Gathering and every station.
	for gather in [["alloy_rock", "alloy_ore"], ["sylvan_bush", "sylvan_fruit"], ["fishing_pool", "raw_fin"]]:
		use(sim, p, gather[0])
		check(run(sim, 200, func(): return p.count(gather[1]) > 0), "gathers " + gather[1])
	p.add_item("alloy_ore", 1)
	for craft in [["forge", 0, "alloy_bar"], ["stove", 0, "cooked_fin"]]:
		use(sim, p, craft[0])
		check(run(sim, 100, func(): return p.ui.type == "craft"), "opens " + craft[0])
		sim.command(1, {"t": "craft", "index": craft[1]})
		check(run(sim, 30, func(): return p.count(craft[2]) > 0 or p.count("burnt_food") > 0), "crafts " + craft[2])
	p.add_item("scrap", 1)
	use(sim, p, "workbench")
	run(sim, 100, func(): return p.ui.type == "craft")
	sim.command(1, {"t": "craft", "index": 0})
	check(run(sim, 10, func(): return p.count("energy_cell") == 15), "assembles cells")
	use(sim, p, "shrine")
	check(run(sim, 100, func(): return p.level("contemplation") > 1), "meditation trains")
	sim.command(1, {"t": "protect", "style": "photonic"})
	check(p.protect == "", "ward level requirement")
	sim.command(1, {"t": "protect", "style": "blade"})
	check(p.protect == "blade", "ward on")
	var res := p.resonance
	sim.command(1, {"t": "walk", "x": p.pos.x + 1, "y": p.pos.y})
	run(sim, 4)
	check(p.resonance < res, "ward drains")

	# Quest 2, on Mars. These checks are about the quest, so be sturdy.
	p.xp.vitality = Skills.xp_for_level(60)
	p.hp = 60
	use(sim, p, "gate_mars")
	check(run(sim, 200, func(): return p.map_id == "mars"), "travels to Mars")
	talk(sim, p, "drazek", ["Why should", "I will fetch"])
	p.inv.fill(null)
	use(sim, p, "cache")
	var got := false
	for attempt in 80:
		use(sim, p, "cache")
		run(sim, 30, func():
			p.hp = p.level("vitality")
			return p.action.is_empty())
		if p.count("cipher") > 0:
			got = true
			break
	check(got, "a cache yields the cipher")
	talk(sim, p, "drazek", ["Keep your head"])
	use(sim, p, "gate_home_mars")
	check(run(sim, 300, func():
		p.hp = p.level("vitality")
		if p.action.is_empty() and p.map_id == "mars":
			use(sim, p, "gate_home_mars")
		return p.map_id == "valorian"), "returns home")
	talk(sim, p, "seraya", ["He took"])
	check(p.quests.prisoner.done, "quest 2 complete")

	# Quest 3, in the Pale Citadel.
	use(sim, p, "gate_mantid")
	check(run(sim, 200, func(): return p.map_id == "mantid"), "travels to the Citadel")
	talk(sim, p, "ssil", ["No.", "I will search"])
	p.inv.fill(null)
	for attempt in 80:
		if p.count("fragment") >= 3:
			break
		use(sim, p, "ruin")
		run(sim, 40, func():
			p.hp = p.level("vitality")
			return p.action.is_empty())
	check(p.count("fragment") >= 3, "excavates fragments")
	talk(sim, p, "ssil", ["Then who"])
	check(p.quests.pale_question.done and p.count("guardian_blade") == 1, "quest 3 complete")

	# Save and reload.
	var save: Dictionary = JSON.parse_string(JSON.stringify(sim.remove_player(1)))
	var again := Sim.new(1).add_player(9, "Tester", save)
	check(again.map_id == p.map_id and again.pos == p.pos and again.xp == p.xp and again.inv == p.inv
		and again.bank == p.bank and again.equip == p.equip and again.quests == p.quests, "save round-trip")

func _death() -> void:
	var sim := Sim.new(5)
	var p := sim.add_player(1, "Faller")
	p.pos = Vector2i(24, 36)
	p.inv.fill(null)
	p.add_item("guardian_blade", 1)
	p.add_item("legion_plate", 1)
	p.add_item("stellar_mark", 500)
	p.add_item("sylvan_fruit", 1)
	sim._die(p)
	check(p.pos == sim.maps.valorian.spawn and p.count("guardian_blade") == 1 and p.count("legion_plate") == 1, "keeps the most valuable")
	var piles: Array = sim.ground.values().filter(func(g): return g.death)
	check(piles.size() >= 3, "drops the rest")
	var save := sim.remove_player(1)
	check(sim.ground.is_empty() and save.piles.size() == piles.size(), "pile travels with the save")
	sim.add_player(2, "Faller", save)
	check(sim.ground.size() == piles.size(), "pile restored")

func _trade() -> void:
	var sim := Sim.new(3)
	var a := sim.add_player(1, "Alpha")
	var b := sim.add_player(2, "Bravo")
	b.pos = a.pos + Vector2i(3, 0)
	a.inv.fill(null)
	b.inv.fill(null)
	a.add_item("stellar_mark", 100)
	b.add_item("guardian_blade", 1)
	var open := func():
		sim.command(1, {"t": "interact", "kind": "player", "id": 2})
		run(sim, 10, func(): return a.trade_request == 2)
		sim.command(2, {"t": "interact", "kind": "player", "id": 1})
		return run(sim, 10, func(): return sim.trades.has(1))
	check(open.call(), "trade opens when both ask")
	sim.command(1, {"t": "trade", "op": "offer", "slot": 0, "qty": 40})
	sim.command(2, {"t": "trade", "op": "offer", "slot": 0, "qty": 1})
	sim.command(1, {"t": "item", "slot": 0, "action": "drop"})
	check(a.count("stellar_mark") == 100, "can't drop while trading")
	sim.command(1, {"t": "trade", "op": "accept", "stage": 1})
	sim.command(2, {"t": "trade", "op": "offer", "slot": 0, "qty": 1})
	sim.command(2, {"t": "trade", "op": "remove", "item": "guardian_blade"})
	check(sim.trades[1].ok[1] == false, "changing an offer resets acceptance")
	sim.command(2, {"t": "trade", "op": "offer", "slot": 0, "qty": 1})
	for stage in [1, 2]:
		sim.command(1, {"t": "trade", "op": "accept", "stage": stage})
		sim.command(2, {"t": "trade", "op": "accept", "stage": stage})
	check(a.count("guardian_blade") == 1 and b.count("stellar_mark") == 40 and a.count("stellar_mark") == 60 and b.count("guardian_blade") == 0, "items swap")
	check(sim.trades.is_empty(), "trade closes")
	check(open.call(), "second trade")
	sim.command(1, {"t": "walk", "x": a.pos.x, "y": a.pos.y + 2})
	check(sim.trades.is_empty(), "walking away cancels")
	run(sim, 5)
	b.pos = a.pos + Vector2i(1, 0)
	b.inv.fill(["sylvan_fruit", 1])
	check(open.call(), "third trade")
	var blade := a.inv.find(["guardian_blade", 1])
	sim.command(1, {"t": "trade", "op": "offer", "slot": blade, "qty": 1})
	for stage in [1, 2]:
		sim.command(1, {"t": "trade", "op": "accept", "stage": stage})
		sim.command(2, {"t": "trade", "op": "accept", "stage": stage})
	check(a.count("guardian_blade") == 1 and b.count("sylvan_fruit") == 28, "full bag: nothing moves")
	open.call()
	sim.remove_player(2)
	check(sim.trades.is_empty() and a.ui.type == "", "logout cancels")

## A modified client can send anything; none of it may crash or cheat.
func _hostile() -> void:
	var sim := Sim.new(8)
	var p := sim.add_player(1, "Mallory")
	var before := p.to_save()
	var junk := [null, -1, 99999999, 1e30, NAN, "x", "", [], {}, [1, 2], true, Vector2.ZERO]
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var types := ["walk", "interact", "run", "protect", "item", "swap", "unequip", "dialogue", "bank", "shop", "craft", "trade", "chat", "close", "stance", "retaliate", "look", "nonsense"]
	var keys := ["x", "y", "kind", "id", "action", "on", "style", "slot", "a", "b", "choice", "op", "qty", "item", "index", "stage", "text", "part"]
	for i in 6000:
		var c := {"t": types[rng.randi() % types.size()]}
		for key in keys:
			if rng.randf() < 0.5:
				c[key] = junk[rng.randi() % junk.size()]
		if rng.randf() < 0.3:
			c.kind = ["npc", "object", "ground", "player"][rng.randi() % 4]
			c.id = rng.randi_range(-2, 60)
		sim.command(1, c)
		if i % 20 == 0:
			sim.tick()
			sim.clear_events()
	check(p.count("stellar_mark") <= before.inv.reduce(func(acc, s): return acc + (s[1] if s != null and s[0] == "stellar_mark" else 0), 0), "no free money")
	sim.snapshot(1)
	check(true, "survived fuzzing")

func _pvp() -> void:
	var sim := Sim.new(11)
	var a := sim.add_player(1, "Alpha")
	var b := sim.add_player(2, "Bravo")
	for p in [a, b]:
		p.map_id = "orion"
		p.pos = Vector2i(10, 22)
		p.retaliate = false
	b.pos = Vector2i(11, 22)
	var attack := {"t": "interact", "kind": "player", "id": 2, "action": "attack"}
	sim.command(1, attack)
	run(sim, 20)
	check(b.hp == b.level("vitality") and not sim.in_pvp(a), "no attacks in the safe district")
	a.pos = Vector2i(40, 22)
	b.pos = Vector2i(41, 22)
	b.xp.vitality = Skills.xp_for_level(70)
	b.xp.guard = Skills.xp_for_level(70)
	b.xp.bladecraft = Skills.xp_for_level(70)
	b.hp = 70
	sim.command(1, attack)
	run(sim, 20)
	check(b.hp == 70, "level range protects")
	for s in ["vitality", "guard", "bladecraft"]:
		b.xp[s] = a.xp[s]
	b.hp = 10
	b.inv.fill(null)
	b.equip = {}
	b.add_item("guardian_blade", 1)
	b.add_item("legion_plate", 1)
	b.add_item("plasma_blade", 1)
	b.add_item("stellar_mark", 777)
	sim.command(1, attack)
	var dead := run(sim, 600, func():
		a.pos = Vector2i(40, 22) if b.map_id == "orion" else a.pos
		if a.action.is_empty() and b.map_id == "orion":
			sim.command(1, attack)
		return b.map_id == "valorian")
	check(dead, "a player can be defeated")
	var loot: Array = sim.ground.values().filter(func(g): return g.owner == "Alpha" and g.item == "stellar_mark")
	check(loot.size() == 1 and loot[0].qty == 777, "the winner gets the drop")
	check(b.count("guardian_blade") == 1 and b.count("legion_plate") == 1, "loser keeps three")

	# Logging out mid-fight counts as a defeat.
	b.map_id = "orion"
	a.pos = Vector2i(40, 22)
	b.pos = Vector2i(41, 22)
	b.hp = 10
	b.add_item("stellar_mark", 50)
	b.pvp_timer = 0
	sim.command(1, attack)
	check(run(sim, 10, func(): return b.pvp_timer > 0), "fight under way")
	var save := sim.remove_player(2)
	check(save.map == "valorian", "combat logging is a defeat")

func _new_content() -> void:
	var sim := Sim.new(12)
	var p := sim.add_player(1, "Courier")
	p.pos = Vector2i(23, 7)
	use(sim, p, "gate_orion")
	run(sim, 40)
	check(p.map_id == "valorian", "Orion gate needs the first quest")
	p.quests.broken_vessel = {"stage": 1, "kills": 3, "done": true}
	use(sim, p, "gate_orion")
	check(run(sim, 80, func(): return p.map_id == "orion"), "travels to Orion")
	talk(sim, p, "rhex", ["What is", "Consider"])
	for i in 3:
		check(fight(sim, p, "void_jackal"), "jackal %d defeated" % i)
	talk(sim, p, "rhex", ["On my way"])
	p.inv.fill(null)
	p.add_item("scrap", 5)
	talk(sim, p, "nyra", ["Take them"])
	talk(sim, p, "rhex", ["I won't"])
	check(p.quests.broken_star.done and p.count("pulse_rifle") == 1 and p.count("scrap") == 0, "Broken Star quest complete")

func _extras() -> void:
	var sim := Sim.new(13)
	var p := sim.add_player(1, "Stylist")
	sim.command(1, {"t": "look", "part": "hair", "index": 3})
	sim.command(1, {"t": "look", "part": "tunic", "index": -1})
	sim.command(1, {"t": "stance", "style": "defensive"})
	sim.command(1, {"t": "stance", "style": "reckless"})
	sim.command(1, {"t": "retaliate", "on": false})
	check(p.look.hair == 3 and p.look.tunic == PlayerState.LOOKS.tunic.size() - 1, "appearance")
	var save: Dictionary = JSON.parse_string(JSON.stringify(sim.remove_player(1)))
	var q := sim.add_player(2, "Stylist", save)
	check(q.look == p.look and q.stance == "defensive" and not q.retaliate, "settings saved")
	var blade := q.xp.bladecraft as int
	q.pos = Vector2i(24, 36)
	check(fight(sim, q, "training_drone") and q.xp.bladecraft == blade and q.xp.guard > 0, "defensive stance trains Guard")
	var server := GameServer.new()
	for i in GameServer.LOGINS_PER_MINUTE:
		check(server.allow_attempt("10.0.0.1", 1000 + i), "login %d allowed" % i)
	check(not server.allow_attempt("10.0.0.1", 2000), "login flood blocked")
	check(server.allow_attempt("10.0.0.2", 2000) and server.allow_attempt("10.0.0.1", 70000), "others and later attempts allowed")
	server.free()
	for region in GameAudio.THEMES:
		check(DB.table("maps").has(region) and GameAudio.compose(region).data.size() > 100000, "theme for " + region)
	check(GameAudio.THEMES.size() == DB.table("maps").size(), "every region has music")

func give(p: PlayerState, items: Dictionary) -> void:
	for item in items:
		p.add_item(item, items[item])

func _quests_two() -> void:
	var sim := Sim.new(21)
	var p := sim.add_player(1, "Helper")
	p.inv.fill(null)

	# Dropping the goods mid-conversation must not complete the stage.
	talk(sim, p, "quartermaster", ["Does the fleet", "I'll cook"])
	give(p, {"cooked_fin": 5})
	sim.command(1, {"t": "interact", "kind": "npc", "id": npc_id(sim, "quartermaster"), "action": "talk"})
	check(run(sim, 20, func(): return p.ui.type == "dialogue"), "offers the hand-in")
	sim.command(1, {"t": "item", "slot": p.inv.find(["cooked_fin", 1]), "action": "drop"})
	sim.command(1, {"t": "dialogue", "choice": 0})
	check(p.quests.fleet_stores.stage == 0 and p.count("cooked_fin") == 4, "no hand-in without the items")
	give(p, {"cooked_fin": 1})
	talk(sim, p, "quartermaster", ["All yours"])
	check(p.quests.fleet_stores.stage == 1 and p.count("cooked_fin") == 0, "fish handed over")
	give(p, {"alloy_bar": 3})
	talk(sim, p, "quartermaster", ["Here are"])
	check(p.quests.fleet_stores.done and p.count("alloy_plate") == 1 and p.count("alloy_bar") == 0, "Fleet Stores complete")

	p.quests.pale_question = {"stage": 0, "kills": 0, "done": true}
	talk(sim, p, "seraya", ["What do you", "I'll gather"])
	give(p, {"circuit": 2, "fragment": 2})
	talk(sim, p, "seraya", ["Run the test"])
	check(p.quests.forbidden_equation.done, "Forbidden Equation complete")

func _strong(p: PlayerState, level: int) -> void:
	for s in ["disciplines", "guard", "vitality"]:
		p.xp[s] = Skills.xp_for_level(level)
	p.hp = level

func _boss() -> void:
	var sim := Sim.new(31)
	var p := sim.add_player(1, "Slayer")
	var boss := npc_id(sim, "dominar")
	p.map_id = "mars"
	p.pos = Vector2i(39, 41)
	_strong(p, 99)
	p.retaliate = false
	sim.command(1, {"t": "interact", "kind": "npc", "id": boss, "action": "attack"})
	check(run(sim, 10, func(): return not sim.hazards.is_empty()), "Dominar slams")
	check(p.pos in sim.hazards[0].tiles and sim.snapshot(1).hazards.size() == 1, "the slam is under the player and visible")
	var hp := p.hp
	p.action = {}
	var safe := p.pos
	for x in range(-4, 5):
		for y in range(-4, 5):
			var t := p.pos + Vector2i(x, y)
			if safe == p.pos and sim.maps.mars.walkable(t) and not t in sim.hazards[0].tiles and Sim._distance(t, p.pos) <= 3:
				safe = t
	p.run = true
	sim.command(1, {"t": "walk", "x": safe.x, "y": safe.y})
	var slam: Dictionary = sim.hazards[0]
	while sim.tick_count < slam.at:
		sim.tick()
	check(not p.pos in slam.tiles, "three ticks are enough to get clear")

	# A prepared player who keeps out of the glow can finish the quest.
	p.quests.prisoner = {"stage": 1, "kills": 0, "done": true}
	p.pos = Vector2i(36, 27)
	p.retaliate = true
	sim.npcs[boss].hp = 130
	sim.npcs[boss].target = 0
	sim.hazards.clear()
	_strong(p, 30)
	p.inv.fill(null)
	give(p, {"focus_crystal": 1, "resonance_shard": 500, "ration": 26})
	sim.command(1, {"t": "item", "slot": 0, "action": "equip"})
	talk(sim, p, "drazek", ["How do I", "Dominar falls"])
	p.pos = Vector2i(40, 36)
	var deaths := 0
	var won := false
	for i in 900:
		if not sim.npcs[boss].alive:
			won = true
			break
		if p.map_id != "mars":
			deaths += 1
			break
		if p.hp <= 14 and p.count("ration") > 0:
			sim.command(1, {"t": "item", "slot": p.inv.find(["ration", 1]), "action": "eat"})
		var danger: Array = []
		for h in sim.hazards:
			danger.append_array(h.tiles)
		if p.pos in danger:
			if p.action.get("kind", "") != "tile":
				var best := p.pos
				for x in range(-3, 4):
					for y in range(-3, 4):
						var t := p.pos + Vector2i(x, y)
						# nearest safe tile, preferring ones back toward the lair
						var score := func(q: Vector2i) -> int: return Sim._distance(q, p.pos) * 10 + Sim._distance(q, Vector2i(40, 39))
						if sim.maps.mars.walkable(t) and not t in danger and (best == p.pos or score.call(t) < score.call(best)):
							best = t
				sim.command(1, {"t": "walk", "x": best.x, "y": best.y})
		elif p.action.is_empty():
			sim.command(1, {"t": "interact", "kind": "npc", "id": boss, "action": "attack"})
		sim.tick()
		sim.clear_events()
	check(won and deaths == 0, "a level 30 player who dodges can win")
	if won:
		print("boss beaten at level 30 using %d rations" % (26 - p.count("ration")))
	if won:
		p.pos = Vector2i(36, 27)
		talk(sim, p, "drazek", ["Then it"])
		check(p.quests.six_faces.done, "The Face of Conquest complete")
	check(sim.hazards.is_empty() or sim.npcs[boss].alive, "slams end with the boss")

func _guide() -> void:
	for skill in Skills.NAMES:
		check(not Guide.unlocks(skill).is_empty(), "guide covers " + skill)
	for skill in ["cultivation", "aquaculture", "infiltration", "archaeology", "cookery"]:
		check(Guide.unlocks(skill).back()[0] >= 15, skill + " has something to work toward")
	# Every input a recipe asks for can actually be obtained somewhere.
	var sources := {"stellar_mark": true, "burnt_food": true}
	for o in DB.table("objects").values():
		sources[o.get("gives", "")] = true
		sources[o.get("quest_find", {}).get("item", "")] = true
	for n in DB.table("npcs").values():
		for d in n.get("drops", []):
			sources[d.item] = true
	for list in DB.table("recipes").values():
		for r in list:
			sources[r.output] = true
	for list in DB.table("recipes").values():
		for r in list:
			for item in r.inputs:
				check(sources.has(item), "obtainable: " + item)
	var sim := Sim.new(41)
	var a := sim.add_player(1, "Alpha")
	var b := sim.add_player(2, "Bravo")
	b.pos = a.pos + Vector2i(1, 0)
	sim.command(1, {"t": "interact", "kind": "player", "id": 2})
	run(sim, 3)
	sim.command(2, {"t": "interact", "kind": "player", "id": 1})
	run(sim, 3)
	for stage in [1, 2]:
		sim.command(1, {"t": "trade", "op": "accept", "stage": stage})
		sim.command(2, {"t": "trade", "op": "accept", "stage": stage})
	check(sim.needs_save, "a completed trade asks for an immediate save")

func _single_combat() -> void:
	var sim := Sim.new(51)
	var p := sim.add_player(1, "Surrounded")
	p.map_id = "mars"
	p.pos = Vector2i(20, 26)
	p.retaliate = false
	var pack: Array = sim.npcs.values().filter(func(n): return n.type == "legionnaire").slice(0, 3)
	for i in pack.size():
		pack[i].pos = p.pos + [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1)][i]
		pack[i].home = pack[i].pos
	var claimed := {}
	for t in 40:
		p.hp = p.level("vitality")
		p.hp = 99
		sim.tick()
		for e in p.events:
			if e.t == "hit":
				claimed[Vector2i(e.fx, e.fy)] = true
		sim.clear_events()
	check(claimed.size() == 1, "only one creature attacks at a time (%d)" % claimed.size())
	var other: Dictionary = pack.filter(func(n): return n.id != p.engaged_by)[0]
	var hp: int = other.hp
	sim.command(1, {"t": "interact", "kind": "npc", "id": other.id, "action": "attack"})
	p.hp = 99
	sim.tick()
	check(other.hp == hp and p.action.is_empty(), "can't start a second fight")
	# Once the first is gone, another may take over.
	for n in pack:
		if n.id == p.engaged_by:
			n.alive = false
			n.respawn_at = 100000
	sim.command(1, {"t": "interact", "kind": "npc", "id": other.id, "action": "attack"})
	sim.tick()
	check(not p.action.is_empty(), "free to fight again")

func _comforts() -> void:
	var sim := Sim.new(61)
	var p := sim.add_player(1, "Careless")
	check(sim.snapshot(1).pile.is_empty(), "no pile to begin with")
	p.map_id = "mars"
	p.pos = Vector2i(20, 26)
	p.add_item("sylvan_fruit", 3)
	sim._die(p)
	var pile: Dictionary = sim.snapshot(1).pile
	check(pile.map == "mars" and pile.pos == Vector2i(20, 26) and pile.seconds > 890, "shows where the items are")
	p.inv.fill(null)
	p.add_item("burnt_food", 5)
	p.add_item("cooked_fin", 2)
	sim.command(1, {"t": "drop_all", "slot": p.inv.find(["burnt_food", 1])})
	check(p.count("burnt_food") == 0 and p.count("cooked_fin") == 2, "drops every one of a kind, nothing else")
	var server := GameServer.new()
	server.save_dir = "user://ban-test-%d" % Time.get_ticks_usec()
	check(not server.is_banned("Troll", "10.0.0.9"), "no list, no bans")
	Store.write(server.save_dir + "/banned.json", {"names": ["Troll"], "addresses": ["10.0.0.9"]})
	check(server.is_banned("tROLL", "10.0.0.1") and server.is_banned("Nice", "10.0.0.9"), "banned by name or address")
	check(not server.is_banned("Nice", "10.0.0.1"), "others get in")
	Store.write(server.save_dir + "/banned.json", {"names": "Troll", "addresses": 5})
	check(not server.is_banned("Nice", "10.0.0.1"), "a malformed list doesn't crash")
	server.free()

func _wire() -> void:
	var sim := Sim.new(71)
	var p := sim.add_player(1, "Worker")
	p.map_id = "mars"
	p.pos = Vector2i(20, 26)
	var snap := sim.snapshot(1)
	var packed := Net.pack(snap)
	check(Net.unpack(packed[0], packed[1]) == snap, "snapshot survives compression")
	check(packed[0].size() * 3 < packed[1], "and gets much smaller")
	check(Net.unpack(packed[0], Net.MAX_SNAPSHOT + 1).is_empty() and Net.unpack(packed[0], -1).is_empty(), "absurd sizes refused")
	check(snap.players[0].doing == "", "idle")
	p.map_id = "valorian"
	p.pos = Vector2i(38, 25)
	use(sim, p, "alloy_rock")
	check(run(sim, 20, func(): return sim.snapshot(1).players[0].doing == "work"), "mining shows as work")
