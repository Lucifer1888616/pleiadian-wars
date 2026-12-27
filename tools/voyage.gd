extends SceneTree
## Plays quests by following the gold marker and nothing else: walks, sails,
## goes through doors, fights, gathers, makes and buys with real commands, and
## reports any quest it cannot finish. The character is a strong one, since the
## point is whether the way is open, not whether the fights are fair (see
## duel.gd for that).
##
##   godot --headless --path . -s res://tools/voyage.gd [-- quest ...]
##
## With no quests named: every quest of the main campaign but the repeating
## contracts.

const LIMIT := 9000  # ticks a quest may take before it counts as stuck
const STILL := 700   # ticks with nothing changing before it counts as stuck

var sim: Sim
var p: PlayerState

func _init() -> void:
	sim = Sim.new(int(OS.get_environment("SEED")) if OS.get_environment("SEED") != "" else 5)
	for map in sim.maps.values():
		map.prepare()
	var wanted: Array = Array(OS.get_cmdline_user_args())
	var quests := DB.table("quests")
	if wanted.is_empty():
		wanted = quests.keys().filter(func(q): return quests[q].get("campaign", "main") == "main" and not quests[q].get("repeat", false))
	var done := {}
	var stuck: Array = []
	var total := 0
	while true:
		var next := ""
		for q in wanted:
			if not done.has(q) and Wayfinder.needs(quests[q]).all(func(r): return done.get(r, true) == true):
				next = q
				break
		if next == "":
			break
		var before := sim.tick_count
		var why := _play(next)
		done[next] = why == ""
		var took := sim.tick_count - before
		total += took
		if why == "":
			print("done %-24s %5.1f min" % [next, took * Sim.TICK / 60.0])
		else:
			stuck.append(next)
			print("STUCK %s: %s" % [next, why])
	# Every quarry the Huntmaster can set must be reachable by his marker.
	if OS.get_cmdline_user_args().is_empty():
		var reached := 0
		for row in DB.table("npcs").huntmaster.prey:
			var why := _hunt(row[0])
			if why == "":
				reached += 1
			else:
				stuck.append(row[0])
				print("STUCK hunt %s: %s" % [row[0], why])
		print("%d hunts run down" % reached)
	for q in wanted:
		if not done.has(q):
			print("not tried (waits on a stuck quest): ", q)
	print("%d finished, %d stuck, %.0f minutes of play" % [done.values().count(true), stuck.size(), total * Sim.TICK / 60.0])
	quit(1 if not stuck.is_empty() else 0)

## A fresh, strong character at the capital, who owns a boat.
func _fresh(quest: String) -> void:
	if p != null:
		sim.players.erase(1)
	p = sim.add_player(1, "Voyager")
	p.created = true
	for s in Skills.names():
		p.xp[s] = Skills.xp_for_level(99)
	p.hp = p.level("vitality")
	p.equip = {"weapon": "sevenfold_longsword", "head": "sevenfold_head", "body": "sevenfold_body", "legs": "sevenfold_legs",
		"shield": "sevenfold_shield", "hands": "sevenfold_hands", "feet": "sevenfold_feet"}
	p.inv.fill(null)
	for tool in ["hatchet", "pickaxe", "fishing_net", PlayerState.BOOK]:
		p.add_item(tool, 1)
	p.add_item("copper_coin", 100000)
	for i in 8:
		p.add_item("cooked_sturgeon", 1)
	p.marks.boat = "yes"
	p.run = true
	p.map_id = "world"
	p.pos = sim.hearth()
	var def: Dictionary = DB.table("quests").get(quest, {"requires": ""})
	p.faith = def.get("faith", "")
	# Every chapter before this one is behind the character, and so is the
	# standing a faction asks before it will tell its story.
	var earlier: Array = Wayfinder.needs(def).duplicate()
	while not earlier.is_empty():
		var r: String = earlier.pop_back()
		p.quests[r] = {"stage": 0, "kills": 0, "done": true}
		# and what that chapter left in the pack for good
		for item in DB.table("quests")[r].reward.get("items", {}):
			if DB.item(item).get("quest", false) and p.count(item) == 0:
				p.add_item(item, 1)
		earlier.append_array(Wayfinder.needs(DB.table("quests")[r]))
	if def.has("standing"):
		p.faction[def.faction] = int(def.standing)

func _you() -> Dictionary:
	return {"quests": p.quests, "marks": p.marks, "lore": p.lore, "inv": p.inv, "bank": p.bank, "faction": p.faction,
		"campaign": "main", "aboard": p.aboard, "faith": p.faith, "level": p.combat_level(), "hunt": p.hunt}

## Follows the marker to one creature of a kind and brings it down.
func _hunt(foe: String) -> String:
	_fresh("")
	p.hunt = {"foe": foe, "left": 1, "total": 1}
	for t in LIMIT:
		if p.hunts_done > 0:
			return ""
		var target := Wayfinder.hunt(_you(), p.map_id, p.pos)
		_act("", {}, target)
		sim.tick()
		var died: bool = p.events.any(func(e): return e.t == "msg" and e.text.begins_with("You wake"))
		sim.clear_events()
		if died:
			return "died near %s" % p.pos
		p.energy = 100
	return "too long. At %s %s, wants %s" % [p.map_id, p.pos, Wayfinder.hunt(_you(), p.map_id, p.pos)]

## "" when the quest is finished, else what went wrong.
func _play(quest: String) -> String:
	_fresh(quest)
	var def: Dictionary = DB.table("quests")[quest]
	var last := ""
	var same := 0
	var doing := ""
	for t in LIMIT:
		if p.quests.get(quest, {}).get("done", false):
			return ""
		var target := Wayfinder.step(_you(), quest, p.map_id, p.pos)
		# Sent off on another errand first: take that one up instead.
		var now_on := quest
		if target.get("text", "").begins_with("First, "):
			for other in DB.table("quests"):
				if target.text.begins_with("First, %s:" % DB.table("quests")[other].name):
					now_on = other
		def = DB.table("quests")[now_on]
		doing = "%s -> %s" % [target.get("text", "nowhere"), target.get("pos", "?")]
		_act(now_on, def, target)
		sim.tick()
		var died: bool = p.events.any(func(e): return e.t == "msg" and e.text.begins_with("You wake"))
		var said: Array = p.events.filter(func(e): return e.t == "msg").map(func(e): return e.text)
		sim.clear_events()
		if died:
			return "died while: " + doing
		p.energy = 100
		var now := "%s %s %s %s" % [p.map_id, p.pos, p.quests.get(quest), p.inv.hash()]
		same = same + 1 if now == last else 0
		last = now
		if same > STILL:
			return "nothing changes. At %s %s, action %s, ui %s, wants: %s%s" % [p.map_id, p.pos, p.action, p.ui.get("type"), doing,
				"" if said.is_empty() else " said: " + said[-1]]
	return "too long. At %s %s, wants: %s, journal %s" % [p.map_id, p.pos, doing, p.quests.get(quest)]

## A full pack is thinned as a player would: a find is opened, else a meal left.
func _make_room() -> void:
	if p.free_slots() > 0 or p.ui.type != "":
		return
	for i in p.inv.size():
		if p.inv[i] != null and DB.item(p.inv[i][0]).has("open"):
			sim.command(1, {"t": "item", "slot": i, "action": "open"})
			return
	for i in p.inv.size():
		if p.inv[i] != null and DB.item(p.inv[i][0]).has("heal"):
			sim.command(1, {"t": "item", "slot": i, "action": "drop"})
			return

## Steps off ground that is about to erupt, as a player is told to.
func _dodge() -> bool:
	var danger: Array = []
	for h in sim.hazards:
		if h.map == p.map_id:
			danger.append_array(h.tiles)
	if not p.pos in danger:
		return false
	if p.action.get("kind", "") == "tile":
		return true
	var map: GameMap = sim.maps[p.map_id]
	for reach in range(1, 6):
		for x in range(-reach, reach + 1):
			for y in range(-reach, reach + 1):
				var at := p.pos + Vector2i(x, y)
				if map.walkable(at) and not at in danger:
					sim.command(1, {"t": "walk", "x": at.x, "y": at.y})
					return true
	return false

func _eat() -> void:
	if p.hp * 2 > p.level("vitality"):
		return
	for i in p.inv.size():
		if p.inv[i] != null and DB.item(p.inv[i][0]).has("heal"):
			sim.command(1, {"t": "item", "slot": i, "action": "eat"})
			return

func _act(quest: String, def: Dictionary, target: Dictionary) -> void:
	_eat()
	_make_room()
	if _dodge():
		return
	if p.ui.type == "dialogue":
		_answer(quest, def)
		return
	if p.ui.type == "craft" and _make(def):
		return
	if p.ui.type == "shop" and _buy(def):
		return
	if p.ui.type == "book":
		sim.command(1, {"t": "close"})
		return
	if not target.has("map"):
		return
	var way := Wayfinder.towards(p.map_id, p.pos, target)
	if way.is_empty():
		return
	# Already getting on with it?
	if p.action.get("kind", "") in ["npc", "object", "craft"] and p.action.get("tag", Vector2i(-9, -9)) in [way.pos, Vector2i(-9, -9)]:
		return
	var map: GameMap = sim.maps[p.map_id]
	for o in map.objects:
		if o.pos == way.pos:
			sim.command(1, {"t": "interact", "kind": "object", "id": o.id})
			if not p.action.is_empty():
				p.action.tag = way.pos
			return
	# A creature or person: the nearest living one of the kind that lives there.
	var kind := ""
	for n in sim.npcs.values():
		if n.map == p.map_id and n.home == way.pos:
			kind = n.type
	if kind == "":
		if p.action.is_empty():
			sim.command(1, {"t": "walk", "x": way.pos.x, "y": way.pos.y})
		return
	var best := {}
	for n in sim.npcs.values():
		if n.type == kind and n.map == p.map_id and n.alive and (best.is_empty() or Sim._distance(n.pos, p.pos) < Sim._distance(best.pos, p.pos)):
			best = n
	if best.is_empty():
		return
	var verb := "attack" if DB.table("npcs")[kind].hostile else "talk"
	sim.command(1, {"t": "interact", "kind": "npc", "id": best.id, "action": verb})
	if not p.action.is_empty():
		p.action.tag = way.pos

## Takes the quest, reports it, or answers its question; else says goodbye.
func _answer(quest: String, def: Dictionary) -> void:
	var replies: Array = [def.accept, "Report: " + def.name]
	for stage in def.stages:
		if stage.has("choices"):
			replies.append(stage.choices[0].reply)
		elif stage.has("reply"):
			replies.append(stage.reply)
	var want: Array = ["About: " + def.name] + replies
	for text in want:
		for i in p.ui.options.size():
			if p.ui.options[i].text == text:
				sim.command(1, {"t": "dialogue", "choice": i})
				return
	# A shop the marker sent us to.
	for i in p.ui.options.size():
		var shop: String = p.ui.npc
		if DB.table("shops").has(shop) and not _needed(def).is_empty() \
				and DB.table("shops")[shop].stock.any(func(e): return (e if e is String else e.item) in _needed(def)) \
				and (p.ui.options[i].text.begins_with("Show me") or p.ui.options[i].text.begins_with("What")):
			sim.command(1, {"t": "dialogue", "choice": i})
			return
	sim.command(1, {"t": "close"})

## Every item still wanted, and what goes into making it.
func _needed(def: Dictionary) -> Array:
	var state: Dictionary = p.quests.get(def.get("_id", ""), {})
	var out: Array = []
	var queue: Array = []
	for stage in def.stages:
		for item in stage.get("bring", {}):
			queue.append(item)
	while not queue.is_empty() and out.size() < 30:
		var item: String = queue.pop_front()
		if item in out:
			continue
		out.append(item)
		for list in DB.table("recipes").values():
			for r in list:
				if r.output == item:
					queue.append_array(r.inputs.keys())
	return out

func _make(def: Dictionary) -> bool:
	if p.action.get("kind", "") == "craft":
		return true
	var wanted := _needed(def)
	var list: Array = DB.table("recipes")[p.ui.station]
	for i in list.size():
		var r: Dictionary = list[i]
		if r.output in wanted and r.inputs.keys().all(func(k): return p.count(k) >= int(r.inputs[k])):
			sim.command(1, {"t": "craft", "index": i})
			return true
	sim.command(1, {"t": "close"})
	return false

func _buy(def: Dictionary) -> bool:
	for item in _needed(def):
		for entry in DB.table("shops")[p.ui.shop].stock:
			if (entry if entry is String else entry.item) == item:
				sim.command(1, {"t": "shop", "op": "buy", "item": item, "qty": 1})
				sim.command(1, {"t": "close"})
				return true
	sim.command(1, {"t": "close"})
	return false
