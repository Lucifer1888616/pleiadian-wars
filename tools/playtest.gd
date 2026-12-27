extends SceneTree
## A scripted newcomer plays the story from a fresh character, using only the
## commands a real client can send. Reports time taken and deaths.
##   godot --headless --path . -s res://tools/playtest.gd -- [seed]

const GIVE_UP := 200000  # ticks, about 33 hours of play
const FOOD := "cooked_trout"
const STORY := ["stranger", "broken_shrine", "seven_armed", "summons", "journey", "pilgrimage", "unsayable",
	"emerald_king", "sapphire_throne", "watch_oath", "covenant", "prison", "gods_born", "beneath_abbey", "arm_wisdom", "arm_sovereignty", "arm_compassion", "arm_discernment", "arm_courage",
	"arm_regeneration", "arm_liberation", "black_banner", "captives", "six_faces", "ironvale", "high_priest", "pale_forest", "impossible_tower", "forgotten_lab", "pale_road", "pale_memory", "pale_warden", "war_gathering", "war_legions", "river_defense", "seven_bridges", "marches_freed", "black_citadel", "depths_descent", "depths_hours", "depths_regulator", "frontier_stair", "frontier_names", "frontier_throne", "beyond_gateway", "beyond_visitors", "beyond_expedition", "beyond_samael", "beyond_architects", "beyond_commonwealth", "seven_rivers", "time_temple", "final_vision", "kings_decision", "last_warden", "revelation", "impermanent_kingdom"]

const REED := ["r_doubt", "r_interpret", "r_flood", "r_prince", "r_student", "r_shrines", "r_covenant"]

var sim: Sim
var p: PlayerState
var deaths: Array = []
var recovered := 0
var goal := ""
## STYLE=archery or STYLE=sorcery plays with a bow or a sceptre.
var style := OS.get_environment("STYLE")
var outfitting := false
var broke := {}  # goals at which the ammunition ran out
var tries := {}  # dropped pile -> times gone back for it

## [weapon, who sells it, level], worst first.
const ARMOURY := {
	"archery": [["ash_shortbow", "merchant_tilda", 1], ["oak_shortbow", "merchant_tilda", 10], ["yew_longbow", "captain_aldric", 20],
		["crossbow", "captain_aldric", 30], ["horn_crossbow", "warden_hapu", 45], ["starwood_longbow", "sela", 58]],
	"sorcery": [["pilgrim_scepter", "merchant_tilda", 1], ["reed_scepter", "merchant_tilda", 10], ["crystal_scepter", "scholar_nefret", 22],
		["moonsilver_scepter", "scholar_nefret", 34], ["starglass_scepter", "sela", 48]],
}

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var story := "reed" if "reed" in args else "main"
	sim = Sim.new(int(args[0]) if args.size() > 0 else 1, story)
	p = sim.add_player(1, "Newcomer")
	sim.command(1, {"t": "create", "species": "human"})
	var steps: Array = (STORY if story == "main" else REED).duplicate()
	# TALES=1 also plays every faction's chapters after the main story.
	if story == "main" and OS.get_environment("TALES") != "":
		for part in [1, 2]:
			for faction in DB.table("factions"):
				steps.append("tale_%s_%d" % [faction, part])
	# PLACES=1 also runs the errands of the named places (all but the iron one,
	# which wants smelting the bot has not learned).
	if story == "main" and OS.get_environment("PLACES") != "":
		for id in DB.table("quests"):
			if id.begins_with("place_") and id != "place_city":
				steps.append(id)
	# ARMS=1 also plays each arm's second chapter.
	if story == "main" and OS.get_environment("ARMS") != "":
		for id in DB.table("quests"):
			if id.begins_with("arm2_"):
				steps.append(id)
	# ISLES=1 also gets a boat and does the rite on each island.
	if story == "main" and OS.get_environment("ISLES") != "":
		steps.append_array(["first_voyage", "tide_rite", "lantern_rite", "ember_rite", "oru_rite"])
	# DEEDS=1 also does the fighting quests of the eastern and southern lands
	# (the rest ask for mining and smithing the bot has not learned).
	if story == "main" and OS.get_environment("DEEDS") != "":
		steps.append_array(["under_rats", "wood_boar", "wood_crypt", "delve_golem", "fen_remedy", "fen_mother", "moor_toll", "moor_hark", "moor_watch"])
	# GUARDIANS=1 also fights the six Guardians.
	if story == "main" and OS.get_environment("GUARDIANS") != "":
		steps.append("guardians")
	# BOUNTIES=1 also hunts the four great beasts after the main story.
	if story == "main" and OS.get_environment("BOUNTIES") != "":
		steps.append_array(["bounty_giant", "bounty_serpent", "bounty_pharaoh", "bounty_dragon"])
	for step in steps:
		goal = step
		var from := sim.tick_count
		var died := deaths.size()
		if step.begins_with("tale_"):
			# The bot does not grind contracts: it is handed the standing.
			p.faction[DB.table("quests")[step].faction] = maxi(p.faction.get(DB.table("quests")[step].faction, 0), 150)
		if step.begins_with("tale_") or step.begins_with("depths_") or step.begins_with("frontier_") or step.begins_with("beyond_") or step in ["seven_rivers", "time_temple", "final_vision", "kings_decision", "last_warden", "revelation", "impermanent_kingdom"] or step.begins_with("arm_") or step.begins_with("arm2_") or step == "guardians" or step.begins_with("under_") or step.begins_with("wood_") or step.begins_with("delve_") or step.begins_with("fen_") or step.begins_with("moor_") or step == "first_voyage" or step.ends_with("_rite") or step.begins_with("r_") or step.begins_with("pale_") or step.begins_with("bounty_") or step.begins_with("place_") or step.begins_with("war_") or step in ["impossible_tower", "forgotten_lab", "river_defense", "seven_bridges", "marches_freed", "black_citadel"] or step in ["black_banner", "captives", "six_faces", "ironvale", "high_priest"]:
			arm(step)
		else:
			call(step)
		var done: bool = p.quests.get(step, {}).get("done", false)
		print("%-16s %s %6.1f min  deaths %d  combat %d  attack %d  hp %d  coins %d" % [step, "done " if done else "STUCK",
			(sim.tick_count - from) * 0.6 / 60.0, deaths.size() - died, p.combat_level(), p.level("attack"), p.level("vitality"),
			p.count("copper_coin")])
		if not done:
			print("stuck at ", p.map_id, p.pos, " ", p.action, " ", p.quests.get(step), " ", p.inv.filter(func(s): return s != null))
			break
	if style != "":
		print("style %s: level %d, ran out at %s, carrying %s" % [style, p.level(style), broke.keys(), p.equip.get("weapon", "nothing")])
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
	if OS.get_environment("DEATHS") != "" and p.events.any(func(e): return e.t == "msg" and e.text.begins_with("You wake")):
		print("death: %s at %s by %s, bread %d trout %d, atk %d str %d def %d vit %d" % [goal, where, near, p.count("bread"), p.count(FOOD), p.level("attack"), p.level("strength"), p.level("defense"), p.level("vitality")])
	if sim.tick_count >= GIVE_UP:
		print("stuck: ran out of time on ", goal, " ", p.map_id, p.pos, " ", p.action, " deaths ", deaths.size())
		OS.kill(OS.get_process_id())
	for e in p.events:
		if e.t == "msg" and e.text.begins_with("You wake"):
			deaths.append(goal)
	sim.clear_events()

func until(check: Callable, again: Callable = Callable(), limit: int = 30000) -> bool:
	for i in limit:
		if check.call():
			return true
		if again.is_valid() and p.action.is_empty():
			again.call()
		tick()
	return false

## Where a spot is: a region of the continent, or the name of a dungeon.
func place_of(map_id: String, at: Vector2i) -> String:
	return sim.maps[map_id].area_at(at, 4) if map_id == "world" else map_id

func here() -> String:
	return place_of(p.map_id, p.pos)

func areas() -> Dictionary:
	return sim.maps.world.def.areas

## The map holding the first object of a type, and the place it stands in.
func place_holding(type: String) -> String:
	for map_id in sim.maps:
		for o in sim.maps[map_id].objects:
			if o.type == type:
				return place_of(map_id, o.pos)
	return ""

## Walks there, taking a stair or door when the place is indoors.
func travel(place: String) -> void:
	var map_id := "world" if areas().has(place) else place
	# Doors can lead through other places: take the first of the shortest way.
	for hop in 8:
		if p.map_id == map_id:
			break
		var first := {}  # map -> the door in this one that starts the way to it
		var queue: Array = [p.map_id]
		while not queue.is_empty():
			var from: String = queue.pop_front()
			for o in sim.maps[from].objects:
				var dest: String = DB.table("objects")[o.type].get("dest", "")
				if dest != "" and dest != p.map_id and not first.has(dest):
					first[dest] = o.type if from == p.map_id else first[from]
					queue.append(dest)
		if not first.has(map_id):
			break
		var was := p.map_id
		until(func(): return p.map_id != was, func(): use(first[map_id]), 2500)
		if p.map_id == was:
			break
	if map_id == "world" and p.map_id == "world":
		cross(place)
	if map_id == "world" and here() != place:
		var goal := sim.region_spawn(place)
		until(func(): return p.map_id == "world" and here() == place and Sim._distance(p.pos, goal) < 12,
			func(): sim.command(1, {"t": "walk", "x": goal.x, "y": goal.y}), 2500)

## By boat, when the sea lies between here and there.
func cross(place: String) -> void:
	var areas_of: Dictionary = DB.table("maps").world.areas
	var there := place if areas_of.get(place, {}).get("island", false) else ""
	var here_isle := Wayfinder.island_at(p.pos)
	if not p.aboard and here_isle == there:
		return
	var moorings: Array = sim.maps.world.objects.filter(func(o): return o.type == "mooring")
	var put_in := func(isle: String) -> Dictionary:
		var best := {}
		for o in moorings:
			if Wayfinder.island_at(o.pos) == isle and (best.is_empty() or Sim._distance(o.pos, p.pos) < Sim._distance(best.pos, p.pos)):
				best = o
		return best
	var use_it := func(o: Dictionary): return func(): sim.command(1, {"t": "interact", "kind": "object", "id": o.id})
	if not p.aboard:
		var near: Dictionary = put_in.call(here_isle)
		until(func(): return p.aboard, use_it.call(near), 2500)
	var far: Dictionary = put_in.call(there)
	until(func(): return not p.aboard, use_it.call(far), 2500)

func nearest_object(type: String) -> int:
	var best := -1
	var best_d := 1e9
	for o in sim.maps[p.map_id].objects:
		var d: float = p.pos.distance_to(o.pos)
		if o.type == type and not sim.depleted.has("%s:%d" % [p.map_id, o.id]) and d < best_d:
			best = o.id
			best_d = d
	return best

func use(type: String) -> void:
	var id := nearest_object(type)
	if id >= 0:
		sim.command(1, {"t": "interact", "kind": "object", "id": id})

func npc(type: String) -> Dictionary:
	var best := {}
	for n in sim.npcs.values():
		if n.type == type and n.alive and n.map == p.map_id and (best.is_empty() or p.pos.distance_to(n.pos) < p.pos.distance_to(best.pos)):
			best = n
	return best

func home_of(type: String) -> String:
	for n in sim.npcs.values():
		if n.type == type and (n.map != "world" or sim.maps.world.area_at(n.home) != ""):
			return place_of(n.map, n.home)
	return ""

func approach_and_talk(who: String) -> void:
	travel(home_of(who))
	for attempt in 4:
		if until(func(): return p.ui.type == "dialogue", func(): sim.command(1, {"t": "interact", "kind": "npc", "id": npc(who).id, "action": "talk"}), 800):
			return
		travel(home_of(who))

func pick(text: String) -> void:
	for i in p.ui.get("options", []).size():
		if p.ui.options[i].text.begins_with(text):
			sim.command(1, {"t": "dialogue", "choice": i})
			return

func talk(who: String, picks: Array) -> void:
	approach_and_talk(who)
	for text in picks:
		pick(text)
	sim.command(1, {"t": "close"})

func slot_of(item: String) -> int:
	for i in p.inv.size():
		if p.inv[i] != null and p.inv[i][0] == item:
			return i
	return -1

func equip(item: String) -> void:
	if slot_of(item) >= 0:
		sim.command(1, {"t": "item", "slot": slot_of(item), "action": "equip"})

## Wear the best thing carried in every slot.
func dress() -> void:
	var value := func(id: String) -> float:
		var d := DB.item(id)
		return d.get("defence", 0) * 2.0 + d.get("power", 0) + d.get("accuracy", 0)
	for i in p.inv.size():
		if p.inv[i] == null:
			continue
		var def := DB.item(p.inv[i][0])
		if not def.has("slot") or def.get("two_handed", false) or def.get("style", "melee") != "melee":
			continue
		if style != "" and (def.slot == "weapon" or (def.slot == "shield" and DB.item(p.equip.get("weapon", "bread")).get("two_handed", false))):
			continue
		var worn: String = p.equip.get(def.slot, "")
		if worn == "" or value.call(p.inv[i][0]) > value.call(worn):
			sim.command(1, {"t": "item", "slot": i, "action": "equip"})

## Gear that found its way into the bank is taken out and worn again.
func rearm() -> void:
	if p.equip.size() >= 6 or not sim.maps[p.map_id].objects.any(func(o): return o.type == "bank"):
		return
	var spare: Array = p.bank.keys().filter(func(id):
		var d := DB.item(id)
		return d.has("slot") and d.get("style", "melee") == "melee" and not d.get("two_handed", false) and not p.equip.has(d.slot) and d.get("req", {}).keys().all(func(k): return p.level(k) >= int(d.req[k])))
	if spare.is_empty() or p.free_slots() == 0:
		return
	until(func(): return p.ui.type == "bank", func(): use("bank"), 400)
	for id in spare:
		sim.command(1, {"t": "bank", "op": "withdraw", "item": id, "qty": 1})
	sim.command(1, {"t": "close"})
	dress()

## Banks what isn't food, tools, money or wearable.
func tidy(keep: String = "", food_too: bool = false) -> void:
	travel("greenriver")
	until(func(): return p.ui.type == "bank", func(): use("bank"), 800)
	for i in p.inv.size():
		if p.inv[i] != null:
			var def := DB.item(p.inv[i][0])
			if not ((def.has("heal") and not food_too) or p.inv[i][0] in ["arrows", "sigil_stone", "copper_coin", "hatchet", "pickaxe", "fishing_net", "emerald_seal", "sapphire_seal", keep]):
				sim.command(1, {"t": "bank", "op": "deposit", "slot": i, "qty": 1000000})
	sim.command(1, {"t": "close"})

func gather(map: String, type: String, item: String, amount: int) -> void:
	travel(map)
	until(func():
		if p.map_id != ("world" if areas().has(map) else map) or (p.free_slots() == 0 and p.count(item) < amount):
			tidy(item)
			travel(map)
		return p.count(item) >= amount,
		func(): use(type))

func craft(station: String, recipe: String, item: String, amount: int) -> void:
	travel("greenriver")
	until(func(): return p.ui.type == "craft" and p.ui.station == station, func(): use(station), 800)
	var list: Array = DB.table("recipes")[station]
	for i in list.size():
		if list[i].name == recipe:
			until(func(): return p.count(item) >= amount or not list[i].inputs.keys().all(func(k): return p.count(k) >= int(list[i].inputs[k])),
				func(): sim.command(1, {"t": "craft", "index": i}), 800)
	sim.command(1, {"t": "close"})

func stock_food(amount: int) -> void:
	for round_no in 8:
		var have := p.count(FOOD)
		if have >= amount:
			return
		if p.free_slots() < amount - have + 2:
			tidy()
		gather("greenriver", "trout_water", "raw_trout", mini(p.count("raw_trout") + amount - have + 2, p.count("raw_trout") + p.free_slots()))
		craft("range", "Cooked river trout", FOOD, amount)

## After dying, go back for what was dropped before it disappears.
func recover() -> void:
	if recovered == deaths.size():
		return
	recovered = deaths.size()
	for g in sim.ground.values():
		if not (g.death and g.owner == p.name and sim.ground.has(g.id)):
			continue
		# Twice killed going back for it is enough: leave it lying.
		tries[g.pos] = int(tries.get(g.pos, 0)) + 1
		if tries[g.pos] > 2:
			continue
		travel(place_of(g.map, g.pos))
		until(func(): return not sim.ground.has(g.id) or p.map_id != g.map or p.free_slots() == 0,
			func(): sim.command(1, {"t": "interact", "kind": "ground", "id": g.id}), 400)
	dress()

func kill(type: String, count: Callable) -> void:
	if DB.table("npcs")[type].get("boss", false):
		pack_for_a_boss()
	outfit()
	travel(home_of(type))
	# SAVES=<folder> keeps the character as it stands before each fight,
	# for tools/duel.gd.
	var folder := OS.get_environment("SAVES")
	var keep := "%s/%s__%s.json" % [folder, goal, type]
	if folder != "" and not FileAccess.file_exists(keep):
		dress()
		var file := FileAccess.open(keep, FileAccess.WRITE)
		file.store_string(JSON.stringify(p.to_save()))
	until(func():
		recover()
		if p.map_id != ("world" if areas().has(home_of(type)) else home_of(type)):
			travel(home_of(type))
		# Head back before the pack is quite empty, as anyone would.
		if p.count(FOOD) + p.count("bread") + p.count("cooked_sturgeon") <= 2 and p.hp < p.level("vitality") * 3 / 4:
			stock_food(12)
			travel(home_of(type))
		rearm()
		dress()
		# A death leaves the bow in the pack or on the ground: take it up again.
		if style != "" and ((p.count(ammo()) == 0 and sim.tick_count % 200 < 2) or (not p.equip.has("weapon") and sim.tick_count % 200 < 2)):
			outfit()
			travel(home_of(type))
		# Step off glowing ground.
		var danger: Array = []
		for h in sim.hazards:
			danger.append_array(h.tiles)
		if p.pos in danger and p.action.get("kind", "") != "tile":
			var best := p.pos
			var lair := p.pos
			for n in sim.npcs.values():
				if n.type == type and n.map == p.map_id:
					lair = n.home
			for x in range(-3, 4):
				for y in range(-3, 4):
					var t := p.pos + Vector2i(x, y)
					# nearest safe tile, preferring ones back toward the lair
					var score := func(q: Vector2i) -> int: return Sim._distance(q, p.pos) * 10 + Sim._distance(q, lair)
					if sim.maps[p.map_id].walkable(t) and not t in danger and (best == p.pos or score.call(t) < score.call(best)):
						best = t
			sim.command(1, {"t": "walk", "x": best.x, "y": best.y})
		return count.call(),
		func():
			for g in sim.ground.values():
				if g.map == p.map_id and g.owner == p.name and (g.item in ["copper_coin", "arrows", "sigil_stone"] or (style != "" and p.count("copper_coin") < 300 and g.item in ["hide", "bone"] and p.free_slots() > 2)) and p.map_id == g.map and p.pos.distance_to(g.pos) < 10:
					sim.command(1, {"t": "interact", "kind": "ground", "id": g.id})
					return
			var n := npc(type)
			var attacker: Dictionary = sim.npcs.get(p.engaged_by, {})
			if not attacker.is_empty() and attacker.alive and attacker.target == 1 and sim.tick_count < p.engaged_until:
				n = attacker
			if not n.is_empty() and not (p.pos in _hot()):
				sim.command(1, {"t": "interact", "kind": "npc", "id": n.id, "action": "attack"}))

func _hot() -> Array:
	var out: Array = []
	for h in sim.hazards:
		out.append_array(h.tiles)
	return out

# ------------------------------------------------------------------- styles

func ammo() -> String:
	return "arrows" if style == "archery" else "sigil_stone"

func owns(item: String) -> bool:
	return p.count(item) > 0 or p.bank.has(item) or p.equip.values().has(item)

func shop_at(seller: String, item: String, qty: int) -> void:
	approach_and_talk(seller)
	for line in ["Show me your goods", "Show me the armoury", "What can the library", "Open the Guardians", "Is there anything"]:
		pick(line)
	sim.command(1, {"t": "shop", "op": "buy", "item": item, "qty": qty})
	sim.command(1, {"t": "close"})

## Hides, bones and the like are money to whoever carries them to a stall.
func sell_loot() -> void:
	var loot := ["hide", "bone", "raw_venison", "wool", "raw_beef", "raw_fowl", "feather", "iron_bar", "silversteel_bar", "resonance_crystal", "relic"]
	for item in loot:
		if p.bank.has(item):
			withdraw(item, mini(p.bank[item], maxi(p.free_slots() - 4, 0)))
	if not loot.any(func(i): return p.count(i) > 0):
		return
	approach_and_talk("merchant_tilda")
	pick("Show me your goods")
	for i in p.inv.size():
		if p.inv[i] != null and p.inv[i][0] in loot:
			sim.command(1, {"t": "shop", "op": "sell", "slot": i, "qty": 1000000})
	sim.command(1, {"t": "close"})

## Better fish for a boss, from the strongbox or a stall.
func pack_for_a_boss() -> void:
	if p.combat_level() < 30 or p.count("cooked_sturgeon") >= 8:
		return
	tidy()
	for slot in p.inv.size():
		if p.inv[slot] != null and p.inv[slot][0] in [FOOD, "bread"]:
			until(func(): return p.ui.type == "bank", func(): use("bank"), 800)
			sim.command(1, {"t": "bank", "op": "deposit", "slot": slot, "qty": 1})
	sim.command(1, {"t": "close"})
	if p.bank.has("cooked_sturgeon"):
		withdraw("cooked_sturgeon", mini(14, p.bank.cooked_sturgeon))
	var missing := mini(14 - p.count("cooked_sturgeon"), p.free_slots() - 2)
	if missing > 0 and p.count("copper_coin") >= missing * Sim.buy_price("cooked_sturgeon"):
		shop_at("warden_hapu", "cooked_sturgeon", missing)

func withdraw(item: String, qty: int) -> void:
	until(func(): return p.ui.type == "bank", func(): use("bank"), 1500)
	sim.command(1, {"t": "bank", "op": "withdraw", "item": item, "qty": qty})
	sim.command(1, {"t": "close"})

## Carries the best weapon of the chosen style that can be had, with shots for
## it, as a player of that style would see to before a fight.
func outfit() -> void:
	if style == "" or outfitting or not p.quests.get("stranger", {}).get("done", false):
		return
	outfitting = true
	# A purchase needs somewhere to go.
	if p.free_slots() < 4:
		tidy()
	if p.bank.has(ammo()):
		withdraw(ammo(), 1000000)
	var best := ""
	for entry in ARMOURY[style]:
		var item: String = entry[0]
		if p.level(style) < int(entry[2]):
			continue
		# The beacon-keeper sells only to those who have climbed to them.
		var reachable: bool = entry[1] != "sela" or p.quests.get("depths_regulator", {}).get("done", false)
		if not owns(item) and reachable and p.count("copper_coin") >= Sim.buy_price(item) + 100:
			shop_at(entry[1], item, 1)
		if owns(item):
			best = item
	if p.count(ammo()) < 150 and p.count("copper_coin") < 300:
		sell_loot()
	if p.count(ammo()) < 150 and p.count("copper_coin") >= 50:
		shop_at("merchant_tilda", ammo(), mini(p.count("copper_coin"), 600))
	if best != "" and p.equip.get("weapon", "") != best:
		if p.count(best) == 0:
			withdraw(best, 1)
		equip(best)
	if p.count(ammo()) == 0:
		if not broke.has(goal):
			broke[goal] = true
			print("  BROKE: no %s and %d coins at %s" % [ammo(), p.count("copper_coin"), goal])
		# Nothing to shoot: fall back on whatever blade there is.
		for i in p.inv.size():
			if p.inv[i] != null and DB.item(p.inv[i][0]).get("style", "") == "melee" and DB.item(p.inv[i][0]).get("slot", "") == "weapon":
				equip(p.inv[i][0])
				break
	outfitting = false

# ------------------------------------------------------------------- quests

func stranger() -> void:
	talk("elder_maren", ["About: The Stranger", "I'll help"])
	kill("goblin", func(): return p.quests.stranger.kills >= 3)
	talk("elder_maren", ["I'll find"])
	talk("pilgrim_anwe", ["Whose was"])

func broken_shrine() -> void:
	talk("pilgrim_anwe", ["About: The Broken", "I'll gather"])
	tidy()
	gather("greenriver", "oak_tree", "oak_log", 3)
	gather("greenriver", "bronze_rock", "bronze_ore", 2)
	craft("furnace", "Bronze bar", "bronze_bar", 1)
	talk("pilgrim_anwe", ["Who is"])

func seven_armed() -> void:
	talk("pilgrim_anwe", ["About: The Seven", "I'll feed"])
	stock_food(3)
	talk("pilgrim_anwe", ["What must"])
	talk("elder_maren", ["Then let"])

func summons() -> void:
	talk("elder_maren", ["About: The Prophet", "I'll clear"])
	stock_food(12)
	kill("cultist_scout", func(): return p.quests.summons.kills >= 3)
	talk("elder_maren", ["I'll go west"])
	dress()

func journey() -> void:
	talk("elder_maren", ["About: Journey", "I'm on"])
	talk("moshe_reed", ["Why did"])

func emerald_king() -> void:
	talk("moshe_reed", ["About: Audience", "I'll go"])
	stock_food(16)
	talk("sir_jacob", ["Name the"])
	kill("dire_wolf", func(): return p.quests.emerald_king.kills >= 4)
	talk("sir_jacob", ["I'll carry"])
	dress()

func sapphire_throne() -> void:
	talk("moshe_reed", ["About: The Sapphire", "I'll go"])
	stock_food(8)
	talk("master_sean", ["I'll study"])
	gather("nefershal", "lore_stone", "glyph_rubbing", 3)
	talk("master_sean", ["Thank"])
	dress()

func covenant() -> void:
	talk("moshe_reed", ["About: The Royal", "I have them"])
	talk("moshe_reed", ["Tell me"])

func beneath_abbey() -> void:
	talk("moshe_reed", ["About: Beneath", "I'll face"])
	dress()
	# A sensible player arms up first: iron from the Crown's armoury.
	var trained := "attack" if style == "" else style
	kill("dire_wolf", func(): return p.level(trained) >= 20)
	approach_and_talk("captain_aldric")
	pick("Show me")
	for item in ["iron_longsword", "iron_head", "iron_body", "iron_legs", "iron_shield"]:
		sim.command(1, {"t": "shop", "op": "buy", "item": item, "qty": 1})
	sim.command(1, {"t": "close"})
	sim.command(1, {"t": "stance", "style": "aggressive"})
	kill("dire_wolf", func():
		dress()
		return style != "" or p.level("strength") >= 22)
	sim.command(1, {"t": "stance", "style": "accurate"})
	print("  trained to attack %d strength %d after %.0f min of play" % [p.level("attack"), p.level("strength"), sim.tick_count * 0.6 / 60.0])
	dress()
	stock_food(20)
	kill("black_knight", func(): return p.quests.beneath_abbey.kills >= 1)
	talk("moshe_reed", ["I'll think"])

func read_book(id: String) -> void:
	var type := "lectern_" + id
	travel(place_holding(type))
	until(func(): return p.lore.has(id), func(): use(type), 3000)
	sim.command(1, {"t": "close"})

func pilgrimage() -> void:
	talk("keeper_ysolde", ["About: The Pilgrimage", "I'll walk"])
	for arm in ["wisdom", "sovereignty", "compassion", "discernment", "courage", "regeneration", "liberation"]:
		until(func(): return p.marks.has("shrine_" + arm), func(): use("shrine_" + arm), 1500)
		sim.command(1, {"t": "walk", "x": p.pos.x, "y": p.pos.y})
	talk("keeper_ysolde", ["Thank you"])
	dress()

func unsayable() -> void:
	talk("brother_ilan", ["About: What Cannot", "I'll read"])
	read_book("two_seers")
	talk("brother_ilan", ["Let me answer"])
	talk("brother_ilan", ["Both."])

func watch_oath() -> void:
	talk("sir_jacob", ["About: The Oath", "I'll hear"])
	talk("captain_aldric", ["I'll carry"])
	talk("master_sean", ["Thank"])
	talk("sir_jacob", ["To protect"])

func prison() -> void:
	talk("moshe_reed", ["About: A Prison", "I'll go"])
	talk("vesh", ["Sit beside"])
	talk("moshe_reed", ["I will"])

func gods_born() -> void:
	talk("master_sean", ["About: The Gods", "I'll look"])
	read_book("makers_made")
	read_book("empty_names")
	travel("sanctuary")
	until(func(): return p.level("dimensional_studies") >= 5, func(): use("veil_rift"), 3000)
	sim.command(1, {"t": "walk", "x": p.pos.x, "y": p.pos.y})
	read_book("architect_note")
	talk("master_sean", ["Here is"])
	talk("master_sean", ["Show that"])

## Plays any questline from its own stages, so new ones need no new code.
func arm(id: String) -> void:
	var def: Dictionary = DB.table("quests")[id]
	dress()
	talk(def.giver, ["About: " + def.name, def.accept])
	for i in def.stages.size():
		var stage: Dictionary = def.stages[i]
		for book in stage.get("read", []):
			read_book(book)
		for mark in stage.get("visit", []):
			if DB.table("npcs").has(mark):
				stock_food(16)
				kill(mark, func(): return p.marks.has(mark))
				continue
			var where := place_holding(mark)
			var inside: String = "world" if areas().has(where) else where
			# Nobody sets out across bad country with an empty bag.
			if p.count(FOOD) + p.count("bread") < 4:
				stock_food(12)
			outfit()
			travel(where)
			until(func():
				recover()
				if p.map_id != inside:
					travel(where)
				dress()
				return p.marks.has(mark),
				func(): use(mark))
			sim.command(1, {"t": "walk", "x": p.pos.x, "y": p.pos.y})
		if stage.has("bring"):
			make_room(stage.bring)
		for item in stage.get("bring", {}):
			fetch(item, int(stage.bring[item]))
		if stage.has("kill"):
			stock_food(16)
			kill(stage.kill.npc, func(): return p.quests[id].kills >= int(stage.kill.count))
		var reply: String = stage.choices[0].reply if stage.has("choices") else stage.reply
		talk(stage.to, ["Report: " + def.name, reply] if def.get("optional", false) else [reply])
	dress()

func fetch(item: String, amount: int) -> void:
	match item:
		"cooked_trout":
			stock_food(amount)
		"healing_draught":
			var recipe: Dictionary = DB.table("recipes").cauldron.filter(func(r): return r.output == "healing_draught")[0]
			var missing := maxi(amount - p.count("healing_draught"), 0)
			for herb in recipe.inputs:
				gather("greenriver", "herb_patch" if herb == "river_herb" else "barley_field", herb, int(recipe.inputs[herb]) * missing)
			craft("cauldron", "Healing draught", "healing_draught", amount)
		"barley":
			gather("greenriver", "barley_field", "barley", amount)
		"oak_log":
			gather("greenriver", "oak_tree", "oak_log", amount)
		"river_herb":
			gather("greenriver", "herb_patch", "river_herb", amount)

func make_room(items: Dictionary) -> void:
	var needed := 6
	for item in items:
		# A draught takes two herbs to brew.
		needed += int(items[item]) * (2 if item == "healing_draught" else 1)
	tidy()
	if p.free_slots() < needed:
		# Spare food goes to the bank as well.
		tidy("", true)
