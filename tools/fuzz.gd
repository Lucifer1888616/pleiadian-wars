extends SceneTree
## Tries to break the rules. Many players send sensible, odd and nonsense
## commands; after every tick the state is checked. A second part moves items
## about in every way there is and counts them.
##
##   godot --headless --path . -s res://tools/fuzz.gd -- [seed] [ticks]
##
## Prints what it broke. Script errors on stderr are failures too.

const PLAYERS := 12

var rng := RandomNumberGenerator.new()
var sim: Sim
var broken := {}  # what -> how often
var sent := 0
var reached := {}  # what actually happened, so a quiet run means something

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	rng.seed = int(args[0]) if args.size() > 0 else 1
	var ticks := int(args[1]) if args.size() > 1 else 4000
	var t := Time.get_ticks_msec()
	_chaos(ticks)
	print("chaos done in %d s" % ((Time.get_ticks_msec() - t) / 1000))
	_conservation(ticks)
	print("conservation done in %d s" % ((Time.get_ticks_msec() - t) / 1000))
	print("reached: ", reached)
	for what in broken:
		print("BROKEN x%d: %s" % [broken[what], what])
	print("fuzz: %d commands, %d kinds of fault" % [sent, broken.size()])
	quit(1 if broken.size() > 0 else 0)

func fault(what: String, detail: String = "") -> void:
	if not broken.has(what) and detail != "":
		print("first ", what, ": ", detail)
	broken[what] = broken.get(what, 0) + 1

func note(p: PlayerState) -> void:
	for event in p.events:
		if event.t == "msg":
			for kind in ["Trade complete", "Trade failed", "You wake", "Quest complete", "Quest started", "You eat", "You equip"]:
				if event.text.begins_with(kind):
					reached[kind] = reached.get(kind, 0) + 1
	if p.ui.type != "":
		reached["screen: " + p.ui.type] = reached.get("screen: " + p.ui.type, 0) + 1
	if not p.bank.is_empty():
		reached["ticks with a bank"] = reached.get("ticks with a bank", 0) + 1

func pick(list: Array) -> Variant:
	return list[rng.randi() % list.size()] if not list.is_empty() else null

# ----------------------------------------------------------------- nonsense

func junk(depth: int = 0) -> Variant:
	match rng.randi() % (12 if depth < 2 else 10):
		0: return null
		1: return rng.randi_range(-5, 40)
		2: return pick([-9223372036854775807, 9223372036854775807, 2147483648, -1, 0])
		3: return pick([NAN, INF, -INF, 1e30, 0.5])
		4: return pick(["", "x", "attack", "trade", "npc", "ground", "object", "player", "bank", "offer", "accept"])
		5: return "A".repeat(rng.randi_range(100, 5000))
		6: return true
		7: return pick(DB.table("items").keys())
		8: return Vector2i(rng.randi(), rng.randi())
		9: return StringName("x")
		10: return [junk(depth + 1), junk(depth + 1)]
		_: return {"t": junk(depth + 1), "x": junk(depth + 1)}

const VERBS := ["faith", "walk", "interact", "run", "stance", "retaliate", "look", "ability", "create", "item", "drop_all",
	"swap", "unequip", "dialogue", "bank", "shop", "craft", "trade", "chat", "friend", "whisper", "spell", "close"]
const FIELDS := ["x", "y", "kind", "id", "action", "on", "style", "part", "index", "species", "name", "slot", "a", "b",
	"choice", "op", "item", "qty", "stage", "text", "to", "hair", "skin", "tunic"]

## Now and then somebody is put to sea with a boat of their own.
func launch(p: PlayerState) -> void:
	var moorings: Array = sim.maps.world.objects.filter(func(o): return o.type == "mooring")
	var at: Vector2i = pick(moorings).pos
	if rng.randf() < 0.5:
		at = pick(sim.maps.world.objects.filter(func(o): return DB.table("objects")[o.type].get("afloat", false))).pos
	for d in GameMap.DIRS:
		if sim.maps.world.sailable(at + d):
			p.map_id = "world"
			p.pos = at + d
			p.aboard = true
			p.path.clear()
			p.action = {}
			p.ui = {"type": ""}
			reached.launched = reached.get("launched", 0) + 1
			return

func nonsense() -> Dictionary:
	var c := {"t": pick(VERBS) if rng.randf() < 0.9 else junk()}
	for i in rng.randi_range(0, 4):
		c[pick(FIELDS)] = junk()
	return c

# ------------------------------------------------------------------ sensible

func sensible(id: int) -> Dictionary:
	var p: PlayerState = sim.players[id]
	var map: GameMap = sim.maps[p.map_id]
	var slot := rng.randi_range(0, p.INV_SIZE - 1)
	if p.ui.type == "dialogue" and rng.randf() < 0.7:
		return {"t": "dialogue", "choice": rng.randi_range(0, maxi(p.ui.options.size() - 1, 0))}
	if p.ui.type == "shop" and rng.randf() < 0.6:
		var entry: Variant = pick(DB.table("shops")[p.ui.shop].stock)
		return {"t": "shop", "op": pick(["buy", "sell"]), "item": entry.item if entry is Dictionary else entry, "slot": slot, "qty": pick([1, 10, 100000])}
	if p.ui.type == "bank" and rng.randf() < 0.6:
		return {"t": "bank", "op": pick(["deposit", "deposit_all", "withdraw"]), "slot": slot,
			"item": pick(p.bank.keys()) if not p.bank.is_empty() else "bread", "qty": pick([1, 5, 1000000000])}
	if p.ui.type == "craft" and rng.randf() < 0.6:
		return {"t": "craft", "index": rng.randi_range(0, DB.table("recipes")[p.ui.station].size() - 1)}
	if p.ui.type == "trade" and rng.randf() < 0.8:
		return {"t": "trade", "op": pick(["offer", "offer", "remove", "accept", "accept", "accept", "decline"]), "slot": slot,
			"qty": pick([1, 3, 1000000000]), "item": "bread", "stage": sim.trades[id].stage if sim.trades.has(id) else 1}
	if p.ui.type == "faith" and rng.randf() < 0.7:
		return {"t": "faith", "id": pick(DB.table("faiths").keys() + [""])}
	if p.aboard and rng.randf() < 0.5:
		var moorings: Array = map.objects.filter(func(o): return (o.type == "mooring" or DB.table("objects")[o.type].get("afloat", false)) and Sim._distance(o.pos, p.pos) < 30)
		var m: Variant = pick(moorings)
		if m and rng.randf() < 0.4:
			return {"t": "interact", "kind": "object", "id": m.id}
		return {"t": "walk", "x": p.pos.x + rng.randi_range(-12, 12), "y": p.pos.y + rng.randi_range(-12, 12)}
	match rng.randi() % 10:
		0:
			return {"t": "walk", "x": p.pos.x + rng.randi_range(-12, 12), "y": p.pos.y + rng.randi_range(-12, 12)}
		1:
			var near: Array = sim.npcs.values().filter(func(n): return n.map == p.map_id and Sim._distance(n.pos, p.pos) < 8)
			var n: Variant = pick(near)
			return {"t": "interact", "kind": "npc", "id": n.id, "action": pick(["talk", "attack"])} if n else {"t": "close"}
		2:
			var near: Array = map.objects.filter(func(o): return Sim._distance(o.pos, p.pos) < 8)
			var o: Variant = pick(near)
			return {"t": "interact", "kind": "object", "id": o.id} if o else {"t": "close"}
		3:
			var g: Variant = pick(sim.ground.keys())
			return {"t": "interact", "kind": "ground", "id": g} if g != null else {"t": "close"}
		4:
			return {"t": "interact", "kind": "player", "id": pick(sim.players.keys()), "action": pick(["attack", "trade", "follow"])}
		5:
			return {"t": "item", "slot": slot, "action": pick(["eat", "drop", "equip", "bury", "use", "read", "dig", "open"])}
		6:
			return {"t": "unequip", "slot": pick(PlayerState.EQUIP_SLOTS)}
		7:
			if rng.randf() < 0.5:
				var f: Variant = pick(sim.fires.keys())
				return {"t": "use", "a": slot, "b": rng.randi_range(-2, p.INV_SIZE)} if f == null or rng.randf() < 0.7 else {"t": "fire", "id": f}
			if rng.randf() < 0.3:
				var near: Array = sim.maps[p.map_id].props.filter(func(t): return Sim._distance(t, p.pos) < 12)
				var t: Vector2i = pick(near) if not near.is_empty() else p.pos
				return {"t": "chop", "x": t.x + rng.randi_range(-1, 1), "y": t.y}
			return {"t": "swap", "a": slot, "b": rng.randi_range(0, p.INV_SIZE - 1)}
		8:
			return {"t": "ability", "id": pick(DB.table("abilities").keys())} if rng.randf() < 0.7 else {"t": "spell", "id": pick(DB.table("spells").keys())}
		_:
			return {"t": "drop_all", "slot": slot} if rng.randf() < 0.2 else {"t": "stance", "style": pick(PlayerState.STANCES)}

## Puts a player somewhere interesting, with things in the bag: what an honest
## player would have after hours, got in one step.
func shuffle_about(id: int) -> void:
	var p: PlayerState = sim.players[id]
	if sim.trades.has(id):
		return
	if rng.randf() < 0.5:
		# Beside another player, so they can trade and fight.
		var other: PlayerState = sim.players[pick(sim.players.keys())]
		p.map_id = other.map_id
		p.pos = other.pos
		p.aboard = other.aboard
		if other.aboard:
			p.marks.boat = "yes"
	else:
		var map_id: String = pick(sim.maps.keys())
		var map: GameMap = sim.maps[map_id]
		var target: Vector2i = pick(map.objects.map(func(o): return o.pos) + map.def.npcs.map(func(e): return Vector2i(int(e[1]), int(e[2]))))
		for d in GameMap.DIRS:
			if map.walkable(target + d):
				p.aboard = false
				p.map_id = map_id
				p.pos = target + d
				break
	p.path.clear()
	p.action = {}
	p.ui = {"type": ""}
	p.marks.boat = "yes"
	if rng.randf() < 0.25:
		launch(p)
	if rng.randf() < 0.15:
		p.venom = 40
		p.hp = rng.randi_range(1, 4)
	for i in 4:
		p.add_item(pick(DB.table("items").keys()), pick([1, 1, 5, 1000]))
	p.add_item("copper_coin", 5000)
	if rng.randf() < 0.3:
		p.xp[pick(p.xp.keys())] += 200000
	if rng.randf() < 0.3:
		p.faction[pick(DB.table("factions").keys())] = pick([0, 60, 200, 1000])
	if rng.randf() < 0.4:
		# Somewhere along a quest, as if it had been played that far.
		var quest: String = pick(DB.table("quests").keys())
		var stages: Array = DB.table("quests")[quest].stages
		p.quests[quest] = {"stage": rng.randi_range(0, stages.size() - 1), "kills": pick([0, 100]), "done": rng.randf() < 0.3}

# ---------------------------------------------------------------- the checks

func check_player(p: PlayerState) -> void:
	var items := DB.table("items")
	if not sim.maps.has(p.map_id):
		fault("unknown map " + p.map_id)
		return
	if p.aboard:
		if not sim.maps[p.map_id].sailable(p.pos):
			fault("a boat out of the water", "%s %s %s" % [p.pos, p.action, p.ui.type])
	elif not sim.maps[p.map_id].walkable(p.pos):
		fault("standing in something solid on " + p.map_id, "%s %s %s aboard=%s water=%s" % [p.pos, p.action, p.ui.type, p.aboard, sim.maps[p.map_id].water.has(p.pos)])
	if p.hp < 0 or p.hp > p.level("vitality"):
		fault("hit points out of range")
	if p.energy < 0 or p.energy > 100:
		fault("energy out of range")
	if p.devotion < 0:
		fault("negative devotion")
	if p.inv.size() != p.INV_SIZE:
		fault("bag changed size")
	for slot in p.inv:
		if slot == null:
			continue
		if not items.has(slot[0]):
			fault("unknown item in bag")
		elif slot[1] < 1:
			fault("empty or negative stack of " + slot[0])
		elif slot[1] > 1 and not DB.stackable(slot[0]):
			fault("unstackable item stacked: " + slot[0])
		elif slot[1] > PlayerState.MAX_STACK:
			fault("stack over the limit")
	for key in p.bank:
		if not items.has(key) or p.bank[key] < 1:
			fault("bad bank entry")
	for part in p.equip:
		if not part in PlayerState.EQUIP_SLOTS or not items.has(p.equip[part]) or items[p.equip[part]].get("slot", "") != part:
			fault("worn in the wrong place")
	if p.faction.values().any(func(v): return v < 0):
		fault("negative standing")

func check_world() -> void:
	for p in sim.players.values():
		check_player(p)
	for g in sim.ground.values():
		if g.qty < 1 or not DB.table("items").has(g.item):
			fault("bad thing on the ground")
		if not sim.maps[g.map].walkable(g.pos) and sim.maps[g.map].water.has(g.pos):
			fault("something lies on open water, out of reach", "%s %s death=%s owner=%s" % [g.pos, g.item, g.death, g.owner])
	for n in sim.npcs.values():
		if n.alive and n.hp <= 0:
			fault("walking dead: " + n.type)
	for id in sim.trades:
		if not sim.players.has(id):
			fault("trade with someone gone")
	if sim.npcs.size() > 2000:
		fault("creatures without end")

func rejoin(id: int) -> void:
	var before: PlayerState = sim.players[id]
	var name: String = before.name
	var save: Dictionary = sim.remove_player(id)
	var text := JSON.stringify(save)
	var back := sim.add_player(id, name, JSON.parse_string(text))
	if back.xp != before.xp or back.faction != before.faction:
		fault("leaving and returning changed skills or standing")
	if back.bank != before.bank:
		fault("leaving and returning changed the bank")
	check_player(back)

func _chaos(ticks: int) -> void:
	sim = Sim.new(rng.randi())
	sim.pvp_enabled = true
	for i in range(1, PLAYERS + 1):
		sim.add_player(i, "Fuzz%d" % i)
		sim.command(i, {"t": "create", "species": pick(PlayerState.SPECIES.keys())})
	for t in ticks:
		for id in sim.players.keys():
			if rng.randf() < 0.004:
				shuffle_about(id)
			for k in rng.randi_range(0, 3):
				sent += 1
				sim.command(id, nonsense() if rng.randf() < 0.2 else sensible(id))
			if rng.randf() < 0.002:
				rejoin(id)
		sim.tick()
		for p in sim.players.values():
			note(p)
		check_world()
		for id in sim.players.keys():
			sim.snapshot(id)
		sim.clear_events()
	# A damaged save must not stop anyone getting in.
	for i in 300:
		var save: Dictionary = sim.players[1].to_save()
		for k in rng.randi_range(1, 4):
			save[pick(save.keys())] = junk()
		var p := Sim.new(1).add_player(1, "Damaged", save)
		if p == null:
			fault("a damaged save kept a player out")

## Everything anyone owns, and everything lying about.
func census() -> Dictionary:
	var total := {}
	for p in sim.players.values():
		for slot in p.inv:
			if slot != null:
				total[slot[0]] = total.get(slot[0], 0) + slot[1]
		for part in p.equip:
			total[p.equip[part]] = total.get(p.equip[part], 0) + 1
		for key in p.bank:
			total[key] = total.get(key, 0) + p.bank[key]
	for g in sim.ground.values():
		total[g.item] = total.get(g.item, 0) + g.qty
	return total

## Trade, bank, drop, fetch, wear, die, leave and return: none may make or
## unmake a thing.
func _conservation(ticks: int) -> void:
	sim = Sim.new(rng.randi())
	sim.pvp_enabled = true
	var bank := 0
	for o in sim.maps.world.objects:
		if o.type == "bank":
			bank = o.id
			break
	var home: Vector2i = sim.maps.world.objects[bank].pos
	var spot := home
	for d in GameMap.DIRS:
		if sim.maps.world.walkable(home + d):
			spot = home + d
	var stands: Array[Vector2i] = []
	for d in GameMap.DIRS:
		if sim.maps.world.walkable(home + d):
			stands.append(home + d)
	stands.sort_custom(func(a, b): return a.x < b.x if a.x != b.x else a.y < b.y)
	spot = stands[0]
	for i in range(1, 5):
		var p := sim.add_player(i, "Keeper%d" % i)
		sim.command(i, {"t": "create", "species": "human"})
		p.map_id = "world"
		p.pos = spot
		for item in ["copper_coin", "arrows", "bread", "bronze_head", "iron_body", "cooked_trout"]:
			p.add_item(item, 40 if DB.stackable(item) else 2)
	var want := census()
	for t in mini(ticks, 3000):
		for id in sim.players.keys():
			var p: PlayerState = sim.players[id]
			# Each has a place by the strongbox, beside the one they trade with.
			var stand: Vector2i = stands[(id - 1) % stands.size()]
			if p.map_id != "world" or (Sim._distance(p.pos, stand) > 0 and rng.randf() < 0.1):
				p.map_id = "world"
				p.pos = stand
			var partner: int = id + 1 if id % 2 == 1 else id - 1
			if p.ui.type != "bank" and not sim.trades.has(id) and rng.randf() < 0.25:
				sim.command(id, {"t": "interact", "kind": "player", "id": partner, "action": "trade"})
				continue
			var slot := rng.randi_range(0, p.INV_SIZE - 1)
			var other: int = pick(sim.players.keys())
			var choices := [{"t": "interact", "kind": "object", "id": bank}, {"t": "interact", "kind": "player", "id": other, "action": "trade"},
				{"t": "item", "slot": slot, "action": "drop"}, {"t": "item", "slot": slot, "action": "equip"},
				{"t": "unequip", "slot": pick(PlayerState.EQUIP_SLOTS)}, {"t": "swap", "a": slot, "b": rng.randi_range(0, 27)}]
			if p.ui.type == "bank":
				choices = [{"t": "bank", "op": "deposit", "slot": slot, "qty": pick([1, 7, 1000000000])}, {"t": "bank", "op": "deposit_all"},
					{"t": "bank", "op": "withdraw", "item": pick(want.keys()), "qty": pick([1, 7, 1000000000])}, {"t": "close"}]
			elif p.ui.type == "trade" and sim.trades.has(id):
				var stage: int = sim.trades[id].stage
				var accept := {"t": "trade", "op": "accept", "stage": stage}
				var offer := {"t": "trade", "op": "offer", "slot": slot, "qty": pick([1, 3, 1000000000])}
				choices = [offer, offer, accept, accept, accept, accept, accept, accept, {"t": "trade", "op": "remove", "item": pick(want.keys())},
					{"t": "item", "slot": slot, "action": "drop"}, {"t": "item", "slot": slot, "action": "equip"}]
				if rng.randf() < 0.03:
					choices = [{"t": "trade", "op": "decline"}]
			elif not sim.ground.is_empty() and rng.randf() < 0.4:
				choices = [{"t": "interact", "kind": "ground", "id": pick(sim.ground.keys())}]
			sent += 1
			sim.command(id, pick(choices))
			if rng.randf() < 0.001:
				sim._die(p)
			if rng.randf() < 0.001:
				# Their dropped piles go with them and come back with them.
				var name := p.name
				var save := sim.remove_player(id)
				var back := sim.add_player(id, name, JSON.parse_string(JSON.stringify(save)))
				back.pos = spot
				back.map_id = "world"
		for g in sim.ground.values():
			g.expires = sim.tick_count + 1000  # nothing rots while we count
		sim.tick()
		for p in sim.players.values():
			note(p)
		sim.clear_events()
		var have := census()
		if have != want:
			for item in want.keys() + have.keys():
				if have.get(item, 0) != want.get(item, 0):
					fault("%s %s" % ["created" if have.get(item, 0) > want.get(item, 0) else "destroyed", item])
			want = have
