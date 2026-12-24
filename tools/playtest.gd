extends SceneTree
## A scripted newcomer plays every quest from a fresh character, using only the
## commands a real client can send. Reports time taken and deaths.
##   godot --headless --path . -s res://tools/playtest.gd -- [seed]

const LIMIT := 40000  # ticks for one step before we call it stuck
const GIVE_UP := 200000  # ticks for the whole run, about 33 hours of play

var sim: Sim
var p: PlayerState
var deaths: Array = []
var goal := ""
var stuck := false
var weapon := ""  # what the bot means to be fighting with
var recovered := 0  # deaths whose dropped items have been collected

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var seed_value := int(args[0]) if args.size() > 0 else 1
	sim = Sim.new(seed_value)
	p = sim.add_player(1, "Newcomer")
	var total := 0
	for step in ["broken_vessel", "fleet_stores", "prisoner", "pale_question", "broken_star", "forbidden_equation", "six_faces"]:
		goal = step
		var from := sim.tick_count
		var died := deaths.size()
		call(step)
		var done: bool = p.quests.get(step, {}).get("done", false)
		print("%-20s %s  %5.1f min  deaths %d  combat %d  hp %d  marks %d" % [step, "done " if done else "STUCK",
			(sim.tick_count - from) * 0.6 / 60.0, deaths.size() - died, p.combat_level(), p.level("vitality"), p.count("stellar_mark") + p.bank.get("stellar_mark", 0)])
		if not done:
			break
	print("total %.0f min, %d deaths %s" % [sim.tick_count * 0.6 / 60.0, deaths.size(), deaths])
	quit()

# ------------------------------------------------------------------- basics

func tick() -> void:
	if p.hp <= p.level("vitality") / 2:
		for i in p.inv.size():
			if p.inv[i] != null and DB.item(p.inv[i][0]).has("heal"):
				sim.command(1, {"t": "item", "slot": i, "action": "eat"})
				break
	var where := "%s %s" % [p.map_id, p.pos]
	var near: Array = sim.npcs.values().filter(func(n): return n.map == p.map_id and n.target == 1).map(func(n): return n.type)
	sim.tick()
	if sim.tick_count >= GIVE_UP:
		print("stuck: ran out of time on ", goal, ", deaths ", deaths.size(), ", ", p.map_id, p.pos)
		OS.kill(OS.get_process_id())
	for e in p.events:
		if e.t == "msg" and e.text.begins_with("You wake"):
			deaths.append(goal)
			if OS.get_environment("DEATHS") != "":
				print("death: ", goal, " ", where, " attackers ", near, " food ", p.count("cooked_fin"))
	sim.clear_events()

func until(check: Callable, again: Callable = Callable(), limit: int = LIMIT) -> bool:
	for i in limit:
		if check.call():
			return true
		if again.is_valid() and p.action.is_empty():
			again.call()
		tick()
	if limit >= LIMIT:
		print("stuck: ", get_stack().slice(1, 4).map(func(f): return "%s:%d" % [f.function, f.line]), " ", p.map_id, p.pos, " ", p.action, " ", p.ui.type, " ", p.inv.filter(func(s): return s != null), " q=", p.quests.get(goal))
		quit(1)
	stuck = true
	return false

func obj_at(type: String) -> Array:
	return sim.maps[p.map_id].objects.filter(func(o): return o.type == type)

## The nearest object of a type that is not currently used up.
func nearest(type: String) -> int:
	var best := -1
	var best_d := 1e9
	for o in obj_at(type):
		var d: float = p.pos.distance_to(o.pos)
		if not sim.depleted.has("%s:%d" % [p.map_id, o.id]) and d < best_d:
			best = o.id
			best_d = d
	return best

func use(type: String) -> void:
	var id := nearest(type)
	if id >= 0:
		sim.command(1, {"t": "interact", "kind": "object", "id": id})

func travel(map: String) -> void:
	for i in 6:
		if p.map_id == map:
			return
		var gate := "gate_" + map if p.map_id == "valorian" else "gate_home_" + p.map_id
		var from := p.map_id
		until(func(): return p.map_id != from, func(): use(gate), 600)

func npc(type: String) -> Dictionary:
	var best := {}
	for n in sim.npcs.values():
		if n.type == type and n.alive and (best.is_empty() or p.pos.distance_to(n.pos) < p.pos.distance_to(best.pos)):
			best = n
	return best

func talk(map: String, who: String, picks: Array) -> void:
	travel(map)
	for attempt in 4:
		var ok := until(func(): return p.ui.type == "dialogue", func(): sim.command(1, {"t": "interact", "kind": "npc", "id": npc(who).id, "action": "talk"}), 800)
		if ok:
			break
	for text in picks:
		for i in p.ui.get("options", []).size():
			if p.ui.options[i].text.begins_with(text):
				sim.command(1, {"t": "dialogue", "choice": i})
				break
	sim.command(1, {"t": "close"})

func slot_of(item: String) -> int:
	for i in p.inv.size():
		if p.inv[i] != null and p.inv[i][0] == item:
			return i
	return -1

func equip(item: String) -> void:
	if slot_of(item) >= 0:
		sim.command(1, {"t": "item", "slot": slot_of(item), "action": "equip"})

## Banks everything that is not food, ammunition, money or a weapon.
func tidy(force: bool = false, keep: String = "") -> void:
	if p.free_slots() >= 8 and not force:
		return
	travel("valorian")
	until(func(): return p.ui.type == "bank", func(): use("bank"), 600)
	for i in p.inv.size():
		if p.inv[i] != null:
			var def := DB.item(p.inv[i][0])
			if not (def.has("heal") or def.has("slot") or p.inv[i][0] in ["stellar_mark", "resonance_shard", "energy_cell", "cipher", keep]):
				sim.command(1, {"t": "bank", "op": "deposit", "slot": i, "qty": 1000000})
	sim.command(1, {"t": "close"})

func gather(map: String, type: String, item: String, amount: int) -> void:
	if p.free_slots() < amount - p.count(item):
		tidy(true, item)
	travel(map)
	until(func():
		# Go back after a death, and bank when the bag fills.
		if p.map_id != map or (p.free_slots() == 0 and p.count(item) < amount):
			tidy(true, item)
			travel(map)
		return p.count(item) >= amount,
		func(): use(type))

func craft(station: String, recipe: String, item: String, amount: int) -> void:
	travel("valorian")
	until(func(): return p.ui.type == "craft" and p.ui.station == station, func(): use(station), 600)
	var list: Array = DB.table("recipes")[station]
	for i in list.size():
		if list[i].name == recipe:
			until(func(): return p.count(item) >= amount or not list[i].inputs.keys().all(func(k): return p.count(k) >= int(list[i].inputs[k])),
				func(): sim.command(1, {"t": "craft", "index": i}), 600)
	sim.command(1, {"t": "close"})

## Fish and cook until carrying this many healing items.
func stock_food(amount: int) -> void:
	tidy()
	for round_no in 8:
		var have := p.count("cooked_fin")
		if have >= amount:
			# Clear out leftovers so there is room for what comes next.
			tidy(true)
			return
		var need := mini(amount - have + 2, p.free_slots())
		gather("valorian", "fishing_pool", "raw_fin", p.count("raw_fin") + need)
		craft("stove", "Grilled glimmerfin", "cooked_fin", amount)

func kill(map: String, type: String, count: Callable) -> void:
	travel(map)
	until(func():
		recover()
		# A death can leave the weapon behind: take it up again, or buy one.
		if weapon != "" and p.equip.get("weapon", "") != weapon:
			if slot_of(weapon) < 0 and p.count("stellar_mark") >= Sim.buy_price(weapon):
				talk_shop()
				sim.command(1, {"t": "shop", "op": "buy", "item": weapon, "qty": 1})
				sim.command(1, {"t": "close"})
			equip(weapon)
		if p.map_id != map:
			travel(map)
		if p.count("cooked_fin") == 0:
			stock_food(12)
			travel(map)
		return count.call(),
		func():
			# Pick up money and ammunition first, as a player would.
			for g in sim.ground.values():
				if g.map == p.map_id and g.owner == p.name and g.item in ["stellar_mark", "resonance_shard", "energy_cell"] \
						and p.pos.distance_to(g.pos) < 10 and p.room_for(g.item) > 0:
					sim.command(1, {"t": "interact", "kind": "ground", "id": g.id})
					return
			var n := npc(type)
			# Deal with whoever is already on us first.
			var attacker: Dictionary = sim.npcs.get(p.engaged_by, {})
			if not attacker.is_empty() and attacker.alive and attacker.target == 1 and sim.tick_count < p.engaged_until:
				n = attacker
			if not n.is_empty():
				sim.command(1, {"t": "interact", "kind": "npc", "id": n.id, "action": "attack"}))

# ------------------------------------------------------------------- quests

func broken_vessel() -> void:
	talk("valorian", "kaelen", ["To protect", "Then test", "I will"])
	kill("valorian", "training_drone", func(): return p.quests.broken_vessel.kills >= 3)
	talk("valorian", "kaelen", ["Thank you"])

func fleet_stores() -> void:
	talk("valorian", "quartermaster", ["Does the fleet", "I'll cook"])
	tidy()
	stock_food(5)
	talk("valorian", "quartermaster", ["All yours"])
	gather("valorian", "alloy_rock", "alloy_ore", 6)
	craft("forge", "Alloy bar", "alloy_bar", 3)
	talk("valorian", "quartermaster", ["Here are"])

func prisoner() -> void:
	stock_food(14)
	talk("mars", "drazek", ["Why should", "I will fetch"])
	travel("mars")
	until(func():
		if p.map_id != "mars" or p.free_slots() < 2:
			tidy(true)
			travel("mars")
		return p.count("cipher") > 0,
		func(): use("cache"))
	talk("mars", "drazek", ["Keep your head"])
	talk("valorian", "seraya", ["He took"])

func pale_question() -> void:
	# The gate needs Navigation 2, which one trip elsewhere provides.
	stock_food(14)
	talk("mantid", "ssil", ["No.", "I will search"])
	tidy()
	gather("mantid", "ruin", "fragment", 3)
	talk("mantid", "ssil", ["Then who"])

func broken_star() -> void:
	stock_food(16)
	talk("orion", "rhex", ["What is", "Consider"])
	kill("orion", "void_jackal", func(): return p.quests.broken_star.kills >= 3)
	talk("orion", "rhex", ["On my way"])
	gather("orion", "wreck", "scrap", 5)
	talk("orion", "nyra", ["Take them"])
	talk("orion", "rhex", ["I won't"])

func forbidden_equation() -> void:
	talk("valorian", "seraya", ["What do you", "I'll gather"])
	stock_food(12)
	gather("mars", "cache", "circuit", 2)
	gather("mantid", "ruin", "fragment", 2)
	talk("valorian", "seraya", ["Run the test"])

func six_faces() -> void:
	talk("mars", "drazek", ["How do I", "Dominar falls"])
	equip("harmonic_shield")
	equip("focus_crystal")
	weapon = "focus_crystal"
	# A sensible player trains first, here to level 25, on drones then legionnaires.
	kill("valorian", "training_drone", func(): return p.level("disciplines") >= 12 or p.count("resonance_shard") < 20)
	stock_food(16)
	restock_shards()
	kill("mars", "legionnaire", func():
		restock_shards()
		return p.level("disciplines") >= 25)
	print("  trained to disciplines %d after %.0f min of play" % [p.level("disciplines"), sim.tick_count * 0.6 / 60.0])
	stock_food(20)
	restock_shards()
	travel("mars")
	var lair := Vector2i(40, 41)
	until(func():
		if p.map_id != "mars":
			stock_food(20)
			travel("mars")
		var danger: Array = []
		for h in sim.hazards:
			danger.append_array(h.tiles)
		var boss := npc("dominar")
		if p.pos in danger and p.action.get("kind", "") != "tile":
			var best := p.pos
			var score := func(q: Vector2i) -> int: return Sim._distance(q, p.pos) * 10 + Sim._distance(q, lair)
			for x in range(-3, 4):
				for y in range(-3, 4):
					var t := p.pos + Vector2i(x, y)
					if sim.maps.mars.walkable(t) and not t in danger and (best == p.pos or score.call(t) < score.call(best)):
						best = t
			sim.command(1, {"t": "walk", "x": best.x, "y": best.y})
		elif not p.pos in danger and not boss.is_empty() and p.action.get("id", -1) != boss.id:
			sim.command(1, {"t": "interact", "kind": "npc", "id": boss.id, "action": "attack"})
		return p.quests.six_faces.kills >= 1)
	talk("mars", "drazek", ["Then it"])

func restock_shards() -> void:
	if p.count("resonance_shard") >= 40 or p.count("stellar_mark") < 100:
		return
	var back := p.map_id
	talk_shop()
	sim.command(1, {"t": "shop", "op": "buy", "item": "resonance_shard", "qty": mini(400, p.count("stellar_mark") / 2)})
	sim.command(1, {"t": "close"})
	travel(back)

## After dying, go back for what was dropped before it disappears.
func recover() -> void:
	if recovered == deaths.size():
		return
	recovered = deaths.size()
	for g in sim.ground.values():
		if not (g.death and g.owner == p.name and sim.ground.has(g.id)):
			continue
		travel(g.map)
		if p.free_slots() == 0:
			break
		until(func(): return not sim.ground.has(g.id) or p.map_id != g.map or p.free_slots() == 0,
			func(): sim.command(1, {"t": "interact", "kind": "ground", "id": g.id}), 400)
	for item in ["harmonic_shield", weapon]:
		equip(item)

func talk_shop() -> void:
	travel("valorian")
	until(func(): return p.ui.type == "dialogue", func(): sim.command(1, {"t": "interact", "kind": "npc", "id": npc("quartermaster").id, "action": "talk"}), 800)
	for i in p.ui.get("options", []).size():
		if p.ui.options[i].text.begins_with("Show me"):
			sim.command(1, {"t": "dialogue", "choice": i})
			return
