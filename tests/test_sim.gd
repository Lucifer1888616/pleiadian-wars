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

## The nearest object of a type: the continent has several banks and altars.
func obj_id(sim: Sim, map: String, type: String, from: Vector2i = Vector2i.ZERO) -> int:
	var best := -1
	var best_d := 1e12
	for o in sim.maps[map].objects:
		if o.type == type and from.distance_squared_to(o.pos) < best_d:
			best = o.id
			best_d = from.distance_squared_to(o.pos)
	return best

## A spot given in a region's own coordinates, on the continent.
func at(region: String, x: int, y: int) -> Vector2i:
	var origin: Array = DB.table("maps").world.areas[region].at
	return Vector2i(int(origin[0]) + x, int(origin[1]) + y)

func go(sim: Sim, p: PlayerState, region: String, local: Variant = null) -> void:
	if DB.table("maps").world.areas.has(region):
		p.map_id = "world"
		p.pos = sim.region_spawn(region) if local == null else at(region, local.x, local.y)
	else:
		p.map_id = region
		p.pos = sim.maps[region].spawn if local == null else local

func on(sim: Sim, p: PlayerState, region: String) -> bool:
	if DB.table("maps").world.areas.has(region):
		return p.map_id == "world" and sim.maps.world.area_at(p.pos) == region
	return p.map_id == region

func npc_id(sim: Sim, type: String) -> int:
	for n in sim.npcs.values():
		if n.type == type and n.alive:
			return n.id
	return -1

func use(sim: Sim, p: PlayerState, type: String) -> void:
	sim.command(p.id, {"t": "interact", "kind": "object", "id": obj_id(sim, p.map_id, type, p.pos)})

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
	for dir in ["core", "net", "client"]:
		for f in DirAccess.get_files_at("res://src/" + dir):
			if f.ends_with(".gd"):
				check(load("res://src/%s/%s" % [dir, f]).can_instantiate(), "compiles: " + f)
	for test in [_data, _maps, _creation_and_saves, _equipment, _skilling, _devotion, _quests, _boss, _death,
			_trade, _hostile, _pvp, _single_combat, _server_rules, _art, _wire, _theology, _seven_arms, _marches, _prophet, _continent, _factions, _tales, _havens, _wayfinder, _beasts, _crowds, _friends, _spells, _ammunition, _places, _notice, _hints, _second_chapters, _guardians, _obtainable, _sailing, _doors, _deeds, _routes, _at_sea, _fishing_at_sea, _bank_search, _world_map, _suggestions, _training, _regions, _revisit, _ladders, _conversation, _fellowship, _backups, _first_fight, _bring_way, _gait, _following, _trimming, _continents, _knights, _hub, _marker, _rewards, _specials, _trails, _diaries, _manners, _fires, _outdoors, _tools, _make_some, _remarks, _guides, _hands, _bows, _burial, _notes, _amounts, _shores, _banks, _stalls]:
		test.call()
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func slot(p: PlayerState, item: String) -> int:
	for i in p.inv.size():
		if p.inv[i] != null and p.inv[i][0] == item:
			return i
	return -1

func give(p: PlayerState, items: Dictionary) -> void:
	for item in items:
		p.add_item(item, items[item])

func set_level(p: PlayerState, skills: Array, level: int) -> void:
	for skill in skills:
		p.xp[skill] = Skills.xp_for_level(level)
	p.hp = p.level("vitality")

func _data() -> void:
	var items := DB.table("items")
	var skills := Skills.names()
	check(skills.size() == 33, "33 skills")
	for l in range(2, 100):
		check(Skills.level_for_xp(Skills.xp_for_level(l)) == l and Skills.level_for_xp(Skills.xp_for_level(l) - 1) == l - 1, "threshold %d" % l)
	var obtainable := {"copper_coin": true, "burnt_food": true, "uncut_sapphire": true, "uncut_emerald": true,
		"uncut_ruby": true, "uncut_diamond": true, "logs": true}  # gems are found; logs come from any tree
	for o in DB.table("objects").values():
		for way in o.get("methods", []):
			for row in way.catch:
				obtainable[row[0]] = true
	for o in DB.table("objects").values():
		if o.kind == "resource":
			check(items.has(o.gives), "resource gives a known item")
			obtainable[o.gives] = true
			obtainable[o.get("bonus", "")] = true
		if o.has("skill"):
			check(o.skill in skills, "object skill " + o.skill)
	for list in DB.table("recipes").values():
		for r in list:
			check(r.skill in skills and (r.output == "" or items.has(r.output)), "recipe " + r.name)
			obtainable[r.output] = true
	for n in DB.table("npcs").values():
		for d in n.get("drops", []):
			check(items.has(d.item), "drop " + d.item)
			obtainable[d.item] = true
		for worn in n.get("wears", {}).values():
			check(items.has(worn), "worn " + worn)
	for list in DB.table("recipes").values():
		for r in list:
			for item in r.inputs:
				check(items.has(item) and obtainable.has(item), "obtainable: " + item)
	var every_skill: Array = []
	for group in DB.table("skills").values():
		every_skill.append_array(group.keys() if group is Dictionary else group)
	for q in DB.table("quests"):
		for skill in DB.table("quests")[q].reward.xp:
			check(skill in every_skill, "%s rewards a real skill: %s" % [q, skill])
	var spots := {}
	for map_id in DB.table("maps"):
		for entry in DB.table("maps")[map_id].objects + DB.table("maps")[map_id].npcs:
			var at := "%s %d,%d" % [map_id, entry[1], entry[2]]
			check(not spots.has(at), "one thing to a tile: %s %s and %s" % [at, spots.get(at, ""), entry[0]])
			spots[at] = entry[0]
	for shop in DB.table("shops").values():
		for entry in shop.stock:
			check(items.has(entry.item if entry is Dictionary else entry), "shop stock")
	for id in items:
		for skill in items[id].get("req", {}):
			check(skill in skills, "requirement on " + id)
		check(not items[id].has("slot") or items[id].slot in PlayerState.EQUIP_SLOTS, "slot of " + id)
	for name in DB.table("dialogues"):
		var tree: Dictionary = DB.table("dialogues")[name]
		for e in tree.entry:
			check(tree.nodes.has(e.node), "entry node " + e.node)
		for node in tree.nodes.values():
			for o in node.options:
				check(not o.has("goto") or tree.nodes.has(o.goto), "goto in " + name)
	for skill in skills:
		check(not Guide.unlocks(skill).is_empty(), "something to do with " + skill)
	for group in DB.table("skills").values():
		for skill in group:
			check(items.has("cape_" + skill) and items["cape_" + skill].req[skill] == 99, "mastery cape for " + skill)
	# Every skill has something a level 1 character can train on.
	var combat := ["attack", "strength", "defense", "vitality", "archery", "sorcery", "navigation", "sailing", "firemaking"]
	for skill in skills:
		var easy: bool = skill in combat
		for o in DB.table("objects").values():
			easy = easy or (o.get("skill", "") == skill and int(o.level) == 1)
			easy = easy or (skill == "devotion" and o.model == "prayer") or (skill == "contemplation" and o.has("principle"))
		for list in DB.table("recipes").values():
			for r in list:
				easy = easy or (r.skill == skill and int(r.level) == 1)
		check(easy, "can start training " + skill)
	# Mods are layered over the base tables.
	DirAccess.make_dir_recursive_absolute("user://modtest/a/data")
	Store.write("user://modtest/a/data/items.json", {"bread": {"name": "Modded bread"}, "new_thing": {"name": "New"}})
	var table := {"bread": {"name": "Barley bread"}}
	DB.merge_mods(table, "user://modtest", "items")
	check(table.bread.name == "Modded bread" and table.has("new_thing"), "mods replace and add entries")

func _maps() -> void:
	var sim := Sim.new(1)
	for id in sim.maps:
		var map: GameMap = sim.maps[id]
		check(map.walkable(map.spawn), id + " spawn walkable")
		var seen := {map.spawn: true}
		var queue: Array[Vector2i] = [map.spawn]
		# Islands are walked from their own landing; sailing is tested apart.
		var areas: Dictionary = map.def.get("areas", {})
		for region in areas:
			if areas[region].get("island", false):
				seen[sim.region_spawn(region)] = true
				queue.append(sim.region_spawn(region))
		var head := 0
		while head < queue.size():
			var cur := queue[head]
			head += 1
			for dir in GameMap.DIRS:
				var next := cur + dir
				if not seen.has(next) and map.can_step(cur, next):
					seen[next] = true
					queue.append(next)
		var targets: Array = []
		for o in map.objects:
			targets.append([o.type, o.pos])
		for e in map.def.npcs:
			targets.append([e[0], Vector2i(int(e[1]), int(e[2]))])
		for t in targets:
			if DB.table("objects").get(t[0], {}).get("afloat", false):
				continue  # reached by boat: tested with the sailing
			check(GameMap.DIRS.slice(0, 4).any(func(d): return seen.has(t[1] + d)), "%s: %s at %s reachable" % [id, t[0], t[1]])
		for region in map.def.get("areas", {}):
			check(seen.has(sim.region_spawn(region)), "can walk to " + region)
	for o in DB.table("objects").values():
		if o.has("dest"):
			var spot := Vector2i(int(o.arrive[0]), int(o.arrive[1]))
			check(sim.maps[o.dest].walkable(spot), "arrival walkable %s %s" % [o.dest, spot])
			for e in sim.maps[o.dest].def.npcs:
				var def: Dictionary = DB.table("npcs")[e[0]]
				var gap := Sim._distance(spot, Vector2i(int(e[1]), int(e[2])))
				check(not def.hostile or gap > int(def.aggro) + int(def.wander), "safe arrival on " + o.dest)
	for region in DB.table("maps").world.areas:
		for e in sim.maps.world.def.npcs:
			var def: Dictionary = DB.table("npcs")[e[0]]
			var gap := Sim._distance(sim.region_spawn(region), Vector2i(int(e[1]), int(e[2])))
			check(not def.hostile or gap > int(def.aggro) + int(def.wander), "safe entry to " + region)

func _creation_and_saves() -> void:
	var sim := Sim.new(2)
	sim.offline = true
	var p := sim.add_player(1, "Traveller")
	check(not p.created and on(sim, p, "greenriver"), "starts uncreated in Greenriver")
	sim.command(1, {"t": "create", "species": "dragon"})
	check(not p.created, "unknown species refused")
	sim.command(1, {"t": "create", "species": "emerald_kin", "hair": 2, "skin": -1, "tunic": 99, "name": "Iset"})
	check(p.created and p.species == "emerald_kin" and p.name == "Iset" and p.look.hair == 2, "created")
	check(p.look.skin >= 0 and p.look.skin < 5 and p.look.tunic >= 0 and p.look.tunic < 6, "looks stay in range")
	sim.command(1, {"t": "create", "species": "human"})
	check(p.species == "emerald_kin", "only once")
	var online := Sim.new(2)
	var q := online.add_player(1, "Account")
	online.command(1, {"t": "create", "species": "mantid", "name": "Impostor"})
	check(q.name == "Account", "online names are the account's")
	p.faction.covenant = 70
	p.bank.bronze_bar = 4
	p.quests.stranger = {"stage": 1, "kills": 3, "done": false}
	var save: Dictionary = JSON.parse_string(JSON.stringify(sim.remove_player(1)))
	var again := Sim.new(3).add_player(9, "Iset", save)
	check(again.species == "emerald_kin" and again.created and again.xp == p.xp and again.inv == p.inv and again.equip == p.equip
		and again.bank == p.bank and again.quests == p.quests and again.faction == p.faction, "save round-trip")
	# A save from the science-fiction version keeps its experience.
	var old := {"map": "mars", "x": 3, "y": 3, "xp": {"bladecraft": 5000, "forging": 900, "guard": 300}, "inv": [["dawn_blade", 1]],
		"bank": {"stellar_mark": 50}, "quests": {"broken_vessel": {"stage": 1}}}
	var moved := Sim.new(4).add_player(1, "Veteran", old)
	check(moved.xp.attack == 5000 and moved.xp.strength == 5000 and moved.xp.smithing == 900 and moved.xp.defense == 300, "experience carries over")
	check(moved.map_id == "world" and moved.quests.is_empty() and moved.bank.is_empty(), "old-world items and quests do not")

func _equipment() -> void:
	var sim := Sim.new(5)
	var p := sim.add_player(1, "Smith")
	p.inv.fill(null)
	give(p, {"bronze_greatsword": 1, "bronze_shield": 1, "iron_longsword": 1, "bronze_head": 1, "bronze_hands": 1,
		"bronze_feet": 1, "wool_cape": 1, "seven_amulet": 1, "copper_ring": 1})
	for item in ["bronze_shield", "bronze_head", "bronze_hands", "bronze_feet", "wool_cape", "seven_amulet", "copper_ring"]:
		sim.command(1, {"t": "item", "slot": slot(p, item), "action": "equip"})
	check(p.equip.size() == 10, "all ten slots fill: %s" % [p.equip.keys()])
	check(p.max_devotion() == 10 + 1 + 3, "amulet adds devotion")
	sim.command(1, {"t": "item", "slot": slot(p, "bronze_greatsword"), "action": "equip"})
	check(p.equip.weapon == "bronze_greatsword" and not p.equip.has("shield") and p.count("bronze_shield") == 1, "two-handed drops the shield to the bag")
	sim.command(1, {"t": "item", "slot": slot(p, "bronze_shield"), "action": "equip"})
	check(p.equip.shield == "bronze_shield" and not p.equip.has("weapon") and p.count("bronze_greatsword") == 1, "a shield puts the two-hander away")
	sim.command(1, {"t": "item", "slot": slot(p, "iron_longsword"), "action": "equip"})
	check(not p.equip.has("weapon") or p.equip.weapon != "iron_longsword", "needs Attack 10")
	set_level(p, ["attack"], 10)
	sim.command(1, {"t": "item", "slot": slot(p, "iron_longsword"), "action": "equip"})
	check(p.equip.weapon == "iron_longsword", "equips at level")
	# Every armour and weapon shows on the figure without errors.
	for species in PlayerState.SPECIES:
		for id in DB.table("items"):
			var def: Dictionary = DB.item(id)
			if def.has("slot") and (species == "human" or id.begins_with("iron_")):
				var figure := Models.character(species, {}, {def.slot: id})
				check(figure.get_child_count() >= 5, "%s wears %s" % [species, id])
				figure.free()

func _skilling() -> void:
	var sim := Sim.new(6)
	var p := sim.add_player(1, "Worker")
	p.inv.fill(null)
	use(sim, p, "oak_tree")
	run(sim, 60)
	check(p.count("oak_log") == 0, "no chopping without a hatchet")
	give(p, {"hatchet": 1, "pickaxe": 1, "fishing_net": 1})
	for job in [["oak_tree", "oak_log"], ["bronze_rock", "bronze_ore"], ["trout_water", "raw_trout"], ["barley_field", "barley"],
			["herb_patch", "river_herb"], ["game_trail", "raw_venison"]]:
		use(sim, p, job[0])
		check(run(sim, 300, func(): return p.count(job[1]) > 0), "gathers " + job[1])
	check(p.count("hide") > 0, "hunting also yields a hide")
	give(p, {"bronze_ore": 6})
	for craft in [["furnace", "Bronze bar", "bronze_bar"], ["anvil", "Bronze dagger", "bronze_dagger"]]:
		use(sim, p, craft[0])
		check(run(sim, 200, func(): return p.ui.type == "craft"), "opens " + craft[0])
		var list: Array = DB.table("recipes")[craft[0]]
		for i in list.size():
			if list[i].name == craft[1]:
				sim.command(1, {"t": "craft", "index": i})
		check(run(sim, 30, func(): return p.count(craft[2]) > 0), "makes " + craft[2])
	for practice in [["beast_den", "beast_lore"], ["balance_beam", "agility"]]:
		use(sim, p, practice[0])
		check(run(sim, 200, func(): return p.xp[practice[1]] > 0), "trains " + practice[1])

func _devotion() -> void:
	var sim := Sim.new(7)
	var p := sim.add_player(1, "Pilgrim")
	sim.command(1, {"t": "ability", "id": "sacred_discernment"})
	check(p.active == "", "level requirement")
	sim.command(1, {"t": "ability", "id": "emerald_protection"})
	check(p.active == "emerald_protection", "ward on")
	var had := p.devotion
	run(sim, 8)
	check(p.devotion < had, "held powers drain")
	run(sim, 40)
	check(p.active == "" and p.hp == p.level("vitality"), "running out ends it, at no other cost")
	had = p.devotion
	run(sim, 60)
	check(p.devotion > had, "devotion returns by itself")
	set_level(p, ["devotion"], 10)
	p.devotion = p.max_devotion()
	p.hp = 1
	sim.command(1, {"t": "ability", "id": "compassionate_restoration"})
	check(p.hp == 1 + p.level("vitality") / 4 and p.devotion == p.max_devotion() - 7, "restoration")
	check(Sim.triangle("melee", "archery") > 1.0 and Sim.triangle("archery", "sorcery") > 1.0 and Sim.triangle("sorcery", "melee") > 1.0, "combat triangle")

## The story itself is played end to end by tools/playtest.gd; these check the rules.
func _quests() -> void:
	var sim := Sim.new(8)
	var p := sim.add_player(1, "Helper")
	p.pos = at("greenriver", 28, 6)
	use(sim, p, "abbey_stair")
	run(sim, 60)
	check(p.map_id == "world", "the stair is watched at first")
	go(sim, p, "greenriver")
	talk(sim, p, "elder_maren", ["About: The Stranger", "I'll help"])
	check(p.quests.has("stranger"), "quest started")
	sim.command(1, {"t": "interact", "kind": "npc", "id": npc_id(sim, "pilgrim_anwe"), "action": "talk"})
	run(sim, 80, func(): return p.ui.type == "dialogue")
	check(not p.ui.options.any(func(o): return o.text.begins_with("About: The Broken")), "later quests wait for earlier ones")
	p.quests.stranger = {"stage": 1, "kills": 3, "done": false}
	var rep: int = p.faction.get("free_merchants", 0)
	talk(sim, p, "pilgrim_anwe", ["Whose was it"])
	check(p.quests.stranger.done and p.faction.free_merchants == rep + 40 and p.count("bronze_head") == 1, "reward and standing")
	talk(sim, p, "pilgrim_anwe", ["About: The Broken", "I'll gather"])
	give(p, {"oak_log": 3, "bronze_bar": 1})
	sim.command(1, {"t": "interact", "kind": "npc", "id": npc_id(sim, "pilgrim_anwe"), "action": "talk"})
	check(run(sim, 40, func(): return p.ui.type == "dialogue"), "offers the hand-in")
	sim.command(1, {"t": "item", "slot": slot(p, "bronze_bar"), "action": "drop"})
	sim.command(1, {"t": "dialogue", "choice": 0})
	check(not p.quests.broken_shrine.done, "no hand-in without the goods")
	# A seal that went to the bank still counts.
	p.quests.covenant = {"stage": 0, "kills": 0, "done": false}
	p.bank.emerald_seal = 1
	p.add_item("sapphire_seal", 1)
	go(sim, p, "sanctuary")
	talk(sim, p, "moshe_reed", ["Tell me"])
	check(p.quests.covenant.done and not p.bank.has("emerald_seal") and p.count("sapphire_seal") == 0, "seals handed in from bank and bag")
	go(sim, p, "greenriver")
	# Faction standing unlocks goods.
	check(Sim.shop_refusal(p, "captain_aldric", "emerald_knight_body").begins_with("You need"), "standing required")
	p.faction.emerald_crown = 100
	check(Sim.shop_refusal(p, "captain_aldric", "emerald_knight_body") == "", "standing met")
	check(Sim.shop_refusal(p, "keeper_ysolde", "cape_mining").begins_with("Only a master"), "capes are for masters")
	set_level(p, ["mining"], 99)
	check(Sim.shop_refusal(p, "keeper_ysolde", "cape_mining") == "", "master may buy")
	talk(sim, p, "merchant_tilda", ["Show me"])
	var coins := p.count("copper_coin")
	sim.command(1, {"t": "shop", "op": "buy", "item": "bread", "qty": 2})
	check(p.count("copper_coin") == coins - 16, "buys")
	use(sim, p, "bank")
	check(run(sim, 80, func(): return p.ui.type == "bank"), "opens the strongbox")
	sim.command(1, {"t": "bank", "op": "deposit_all"})
	check(p.free_slots() == 28, "deposits")

func _boss() -> void:
	var sim := Sim.new(9)
	var p := sim.add_player(1, "Slayer")
	var boss := npc_id(sim, "black_knight")
	go(sim, p, "abbey", Vector2i(22, 10))
	set_level(p, ["vitality", "defense"], 99)
	p.retaliate = false
	sim.command(1, {"t": "interact", "kind": "npc", "id": boss, "action": "attack"})
	check(run(sim, 10, func(): return not sim.hazards.is_empty()), "the Black Knight slams")
	var slam: Dictionary = sim.hazards[0]
	check(p.pos in slam.tiles and sim.snapshot(1).hazards.size() == 1, "under the player and visible")
	p.action = {}
	var safe := p.pos
	for x in range(-3, 4):
		for y in range(-3, 4):
			var t := p.pos + Vector2i(x, y)
			if safe == p.pos and sim.maps.abbey.walkable(t) and not t in slam.tiles:
				safe = t
	p.run = true
	sim.command(1, {"t": "walk", "x": safe.x, "y": safe.y})
	while sim.tick_count < slam.at:
		sim.tick()
	check(not p.pos in slam.tiles, "three ticks are enough to get clear")

func _death() -> void:
	var sim := Sim.new(5)
	var p := sim.add_player(1, "Faller")
	go(sim, p, "greenriver", Vector2i(24, 40))
	p.inv.fill(null)
	p.add_item("blade_open_path", 1)
	p.add_item("steel_body", 1)
	p.add_item("copper_coin", 500)
	p.add_item("bread", 1)
	p.add_item("fishing_net", 1)
	p.add_item("emerald_seal", 1)
	sim._die(p)
	check(p.count("emerald_seal") == 1, "quest items are kept")
	sim.command(1, {"t": "item", "slot": slot(p, "emerald_seal"), "action": "drop"})
	check(p.count("emerald_seal") == 1, "and can't be dropped")
	check(p.count("fishing_net") == 1, "tools are kept")
	check(p.pos == sim.region_spawn("greenriver") and p.count("blade_open_path") == 1 and p.count("steel_body") == 1, "keeps the most valuable")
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
	a.add_item("copper_coin", 100)
	b.add_item("blade_open_path", 1)
	var open := func():
		sim.command(1, {"t": "interact", "kind": "player", "id": 2})
		run(sim, 10, func(): return a.trade_request == 2)
		sim.command(2, {"t": "interact", "kind": "player", "id": 1})
		return run(sim, 10, func(): return sim.trades.has(1))
	check(open.call(), "trade opens when both ask")
	sim.command(1, {"t": "trade", "op": "offer", "slot": 0, "qty": 40})
	sim.command(2, {"t": "trade", "op": "offer", "slot": 0, "qty": 1})
	sim.command(1, {"t": "item", "slot": 0, "action": "drop"})
	check(a.count("copper_coin") == 100, "can't drop while trading")
	sim.command(1, {"t": "trade", "op": "accept", "stage": 1})
	sim.command(2, {"t": "trade", "op": "offer", "slot": 0, "qty": 1})
	sim.command(2, {"t": "trade", "op": "remove", "item": "blade_open_path"})
	check(sim.trades[1].ok[1] == false, "changing an offer resets acceptance")
	sim.command(2, {"t": "trade", "op": "offer", "slot": 0, "qty": 1})
	for stage in [1, 2]:
		sim.command(1, {"t": "trade", "op": "accept", "stage": stage})
		sim.command(2, {"t": "trade", "op": "accept", "stage": stage})
	check(a.count("blade_open_path") == 1 and b.count("copper_coin") == 40 and a.count("copper_coin") == 60 and b.count("blade_open_path") == 0, "items swap")
	check(sim.trades.is_empty(), "trade closes")
	check(open.call(), "second trade")
	sim.command(1, {"t": "walk", "x": a.pos.x, "y": a.pos.y + 2})
	check(sim.trades.is_empty(), "walking away cancels")
	run(sim, 5)
	b.pos = a.pos + Vector2i(1, 0)
	b.inv.fill(["barley", 1])
	check(open.call(), "third trade")
	var blade := a.inv.find(["blade_open_path", 1])
	sim.command(1, {"t": "trade", "op": "offer", "slot": blade, "qty": 1})
	for stage in [1, 2]:
		sim.command(1, {"t": "trade", "op": "accept", "stage": stage})
		sim.command(2, {"t": "trade", "op": "accept", "stage": stage})
	check(a.count("blade_open_path") == 1 and b.count("barley") == 28, "full bag: nothing moves")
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
	var types := ["walk", "interact", "run", "ability", "create", "item", "swap", "unequip", "dialogue", "bank", "shop", "craft", "trade", "chat", "close", "stance", "retaliate", "look", "nonsense"]
	var keys := ["x", "y", "kind", "id", "action", "on", "style", "slot", "a", "b", "choice", "op", "qty", "item", "index", "stage", "text", "part", "species", "hair", "skin", "tunic", "name"]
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
	check(p.count("copper_coin") <= before.inv.reduce(func(acc, s): return acc + (s[1] if s != null and s[0] == "copper_coin" else 0), 0), "no free money")
	sim.snapshot(1)
	check(true, "survived fuzzing")

## Two neighbouring open tiles inside the contested zone.
func duel_spot(sim: Sim) -> Vector2i:
	var map: GameMap = sim.maps.world
	for x in range(3, 24):
		for y in range(3, 14):
			var spot := at("aurelheim", x, y)
			if map.walkable(spot) and map.walkable(spot + Vector2i(1, 0)):
				return spot
	return Vector2i(-1, -1)

func _pvp() -> void:
	var sim := Sim.new(11)
	var spot := duel_spot(sim)
	var a := sim.add_player(1, "Alpha")
	var b := sim.add_player(2, "Bravo")
	for p in [a, b]:
		go(sim, p, "aurelheim", Vector2i(33, 34))
		p.retaliate = false
	b.pos = at("aurelheim", 34, 34)
	var attack := {"t": "interact", "kind": "player", "id": 2, "action": "attack"}
	sim.command(1, attack)
	run(sim, 20)
	check(b.hp == b.level("vitality") and not sim.in_pvp(a), "no attacks in the safe district")
	a.pos = spot
	b.pos = spot + Vector2i(1, 0)
	b.xp.vitality = Skills.xp_for_level(70)
	b.xp.defense = Skills.xp_for_level(70)
	b.xp.attack = Skills.xp_for_level(70)
	b.xp.strength = Skills.xp_for_level(70)
	b.hp = 70
	sim.command(1, attack)
	run(sim, 20)
	check(b.hp == 70, "level range protects")
	for s in ["vitality", "defense", "attack", "strength"]:
		b.xp[s] = a.xp[s]
	b.hp = 10
	b.inv.fill(null)
	b.equip = {}
	b.add_item("blade_open_path", 1)
	b.add_item("steel_body", 1)
	b.add_item("iron_khopesh", 1)
	b.add_item("copper_coin", 777)
	sim.command(1, attack)
	var dead := run(sim, 600, func():
		a.pos = spot if on(sim, b, "aurelheim") else a.pos
		if a.action.is_empty() and on(sim, b, "aurelheim"):
			sim.command(1, attack)
		return on(sim, b, "greenriver"))
	check(dead, "a player can be defeated")
	var loot: Array = sim.ground.values().filter(func(g): return g.owner == "Alpha" and g.item == "copper_coin")
	check(loot.size() == 1 and loot[0].qty == 777, "the winner gets the drop")
	check(b.count("blade_open_path") == 1 and b.count("steel_body") == 1, "loser keeps three")

	# Logging out mid-fight counts as a defeat.
	b.map_id = "world"
	a.pos = spot
	b.pos = spot + Vector2i(1, 0)
	b.hp = 10
	b.add_item("copper_coin", 50)
	b.pvp_timer = 0
	sim.command(1, attack)
	check(run(sim, 10, func(): return b.pvp_timer > 0), "fight under way")
	var save := sim.remove_player(2)
	check(save.map == "world" and Vector2i(save.x, save.y) == sim.region_spawn("greenriver"), "combat logging is a defeat")

func _single_combat() -> void:
	var sim := Sim.new(51)
	var p := sim.add_player(1, "Surrounded")
	go(sim, p, "abbey", Vector2i(20, 34))
	p.retaliate = false
	var pack: Array = sim.npcs.values().filter(func(n): return n.type == "skeleton").slice(0, 3)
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

func _server_rules() -> void:
	var sim := Sim.new(10)
	sim.pvp_enabled = false
	sim.xp_rate = 3.0
	var a := sim.add_player(1, "Alpha")
	var b := sim.add_player(2, "Bravo")
	a.gain("mining", 100)
	check(a.xp.mining == 300, "experience rate")
	for p in [a, b]:
		p.map_id = "world"
	a.pos = at("aurelheim", 10, 12)
	b.pos = at("aurelheim", 11, 12)
	check(sim.pvp_refusal(a, b).begins_with("This server"), "player combat can be switched off")
	var server := GameServer.new()
	for i in GameServer.LOGINS_PER_MINUTE:
		check(server.allow_attempt("10.0.0.1", 1000 + i), "login %d allowed" % i)
	check(not server.allow_attempt("10.0.0.1", 2000), "login flood blocked")
	server.save_dir = "user://ban-test-%d" % Time.get_ticks_usec()
	Store.write(server.save_dir + "/banned.json", {"names": ["Troll"]})
	check(server.is_banned("tROLL", "10.0.0.1") and not server.is_banned("Nice", "10.0.0.1"), "bans")
	server.free()

func _art() -> void:
	var lady := Models.minhapi()
	var arms: Array = lady.get_children().filter(func(c): return str(c.name).begins_with("arm_"))
	check(arms.size() == 7, "Min-Hapi has exactly seven arms")
	var sides := arms.slice(0, 6).map(func(a): return signf(a.position.x))
	check(sides.count(-1.0) == 3 and sides.count(1.0) == 3 and is_zero_approx(arms[6].position.x), "three pairs and one central")
	lady.free()
	for model in ["wolf", "scarab", "skeleton", "goblin", "cultist", "knight"]:
		var figure := Models.character(model, {})
		check(figure.get_child_count() >= 3, "model " + model)
		figure.free()
	for o in DB.table("objects").values():
		var node := Models.object(o.model, Color(o.color))
		check(node.mesh.get_surface_count() >= 1, "object model " + o.model)
		node.free()
	var places: Array = DB.table("maps").keys() + DB.table("maps").world.areas.keys()
	for place in places:
		check(GameAudio.THEMES.has(place), "music for " + place)
	check(GameAudio.compose("abbey").data.size() > 100000, "music composes")

func _wire() -> void:
	var sim := Sim.new(11)
	var p := sim.add_player(1, "Sender")
	var snap := sim.snapshot(1)
	var packed := Net.pack(snap)
	check(Net.unpack(packed[0], packed[1]) == snap, "snapshot survives compression")
	check(Net.unpack(packed[0], Net.MAX_SNAPSHOT + 1).is_empty() and Net.unpack(packed[0], -1).is_empty(), "absurd sizes refused")
	check(p.pos == sim.region_spawn("greenriver"), "new characters start at the spawn")

func _theology() -> void:
	var sim := Sim.new(12)
	var p := sim.add_player(1, "Seeker")
	var books := DB.table("books")
	for id in books:
		check(not books[id].pages.is_empty() and books[id].title != "", "book " + id)
		if not books[id].get("vision", false):
			check(DB.table("objects").has("lectern_" + id), "lectern for " + id)
	go(sim, p, "sanctuary")
	p.quests.journey = {"stage": 0, "kills": 0, "done": true}

	# Reading is remembered, and a quest can ask for it.
	talk(sim, p, "brother_ilan", ["About: What Cannot", "I'll read"])
	sim.command(1, {"t": "interact", "kind": "npc", "id": npc_id(sim, "brother_ilan"), "action": "talk"})
	run(sim, 30, func(): return p.ui.type == "dialogue")
	check(not p.ui.options.any(func(o): return o.text.begins_with("Let me answer")), "not before reading")
	use(sim, p, "lectern_two_seers")
	check(run(sim, 80, func(): return p.ui.type == "book"), "opens the manuscript")
	check(p.lore.has("two_seers") and p.xp.discernment == 120, "read once")
	talk(sim, p, "brother_ilan", ["Let me answer"])
	var covenant: int = p.faction.get("covenant", 0)
	talk(sim, p, "brother_ilan", ["What I cannot"])
	check(p.quests.unsayable.done and p.marks.unsayable == "apophatic" and p.faction.covenant > covenant, "the choice is remembered")
	talk(sim, p, "keeper_ysolde", ["I answered Ilan"])

	# The pilgrimage: only shrines sat at after it is asked count.
	p.marks.shrine_wisdom = "sat"
	talk(sim, p, "keeper_ysolde", ["About: The Pilgrimage", "I'll walk"])
	check(not p.marks.has("shrine_wisdom") and not sim.stage_ready(p, "pilgrimage"), "starts afresh")
	for arm in ["wisdom", "sovereignty", "compassion", "discernment", "courage", "regeneration", "liberation"]:
		use(sim, p, "shrine_" + arm)
		check(run(sim, 200, func(): return p.marks.has("shrine_" + arm)), "sits at " + arm)
	talk(sim, p, "keeper_ysolde", ["Thank you"])
	check(p.quests.pilgrimage.done and p.count("temple_guardian_body") == 1, "pilgrim's reward")
	use(sim, p, "prayer_altar")
	check(run(sim, 120, func(): return p.ui.type == "book") and p.ui.book == "vision_rivers", "a vision at the altar, once")
	sim.command(1, {"t": "close"})
	use(sim, p, "prayer_altar")
	run(sim, 60)
	check(p.ui.type != "book", "then ordinary prayer")

	# Offerings are voluntary, and count double at the festival.
	p.add_item("bread", 2)
	var offer := func() -> int:
		var before: int = p.xp.devotion
		use(sim, p, "offering_bowl")
		run(sim, 100, func(): return p.ui.type == "craft")
		sim.command(1, {"t": "craft", "index": 0})
		var held := p.count("bread")
		run(sim, 10, func(): return p.count("bread") < held)
		sim.command(1, {"t": "close"})
		return p.xp.devotion - before
	sim.tick_count = 10
	var plain: int = offer.call()
	sim.tick_count = Sim.FESTIVAL_FROM + 10
	check(sim.festival() and offer.call() == plain * 2 and plain > 0, "festival doubles offerings")

	# Beyond the veil waits another face of her, who does not remember.
	use(sim, p, "veil_door")
	run(sim, 100)
	check(p.map_id == "world", "the veil needs study")
	set_level(p, ["dimensional_studies"], 5)
	use(sim, p, "veil_door")
	check(run(sim, 120, func(): return p.map_id == "veil"), "steps through")
	talk(sim, p, "river_lady", ["Moshe Reed serves"])
	check("do not know the name" in p.ui.text, "a manifestation is not the whole")

	# A king's counsel can be disagreed with, and nothing is forced.
	go(sim, p, "aurelheim")
	p.quests.watch_oath = {"stage": 2, "kills": 0, "done": false}
	talk(sim, p, "sir_jacob", ["Require it"])
	check(p.quests.watch_oath.done and p.marks.watch_oath == "compel", "every counsel completes")

	var save: Dictionary = JSON.parse_string(JSON.stringify(sim.remove_player(1)))
	var again := Sim.new(1).add_player(2, "Seeker", save)
	check(again.lore == p.lore and again.marks == p.marks, "reading and choices are saved")

## A tile to stand on next to something.
func beside(map: GameMap, at: Vector2i) -> Vector2i:
	for d in GameMap.DIRS:
		if map.walkable(at + d):
			return at + d
	return at

## Satisfies whatever the current stage asks for, then speaks to whoever ends it.
func finish(sim: Sim, p: PlayerState, quest: String) -> void:
	var def: Dictionary = DB.table("quests")[quest]
	p.quests[quest] = {"stage": 0, "kills": 0, "done": false}
	for i in def.stages.size():
		var stage: Dictionary = def.stages[i]
		if stage.has("kill"):
			p.quests[quest].kills = int(stage.kill.count)
		for item in stage.get("bring", {}):
			p.add_item(item, int(stage.bring[item]))
		for mark in stage.get("visit", []):
			p.marks[mark] = "sat"
		for book in stage.get("read", []):
			p.lore[book] = true
		var who: String = stage.to
		for n in sim.npcs.values():
			if n.type == who:
				p.map_id = n.map
				p.pos = beside(sim.maps[n.map], n.pos)
		var reply: String = stage.choices[0].reply if stage.has("choices") else stage.reply
		sim.command(p.id, {"t": "close"})
		talk(sim, p, who, ["Report: " + def.name, reply] if def.get("optional", false) else [reply])

func _seven_arms() -> void:
	var sim := Sim.new(14)
	var p := sim.add_player(1, "Adept")
	var arms := ["wisdom", "sovereignty", "compassion", "discernment", "courage", "regeneration", "liberation"]
	var quests := DB.table("quests")
	var slots := {}
	set_level(p, ["devotion", "vitality"], 40)
	for arm in arms:
		var id: String = "arm_" + arm
		var power := ""
		for a in DB.table("abilities"):
			if DB.table("abilities")[a].get("quest", "") == id:
				power = a
		sim.command(1, {"t": "ability", "id": power})
		check(power != "" and p.active != power, arm + " power is locked at first")
		p.inv.fill(null)
		finish(sim, p, id)
		var gift: String = quests[id].reward.items.keys()[0]
		check(p.quests[id].done and p.count(gift) == 1, "questline of " + arm)
		check(DB.item(gift).quest and DB.item(gift).has("slot"), "sacred item of " + arm)
		slots[DB.item(gift).slot] = true
		sim.command(1, {"t": "item", "slot": slot(p, gift), "action": "equip"})
		check(p.equip.get(DB.item(gift).slot) == gift, "wears " + gift)
	check(slots.size() == 7, "seven different places on the body")

	# Each power does its own thing.
	var use_power := func(id: String):
		p.active = ""
		p.devotion = p.max_devotion()
		sim.command(1, {"t": "ability", "id": id})
	use_power.call("lamp_of_wisdom")
	var before: int = p.xp.mining
	p.gain("mining", 100)
	check(p.xp.mining - before == 110, "wisdom: learns faster")

	use_power.call("unbowed")
	go(sim, p, "abbey", Vector2i(16, 35))
	run(sim, 6)
	check(sim.npcs.values().all(func(n): return n.target != 1), "sovereignty: nothing starts on you")
	p.active = ""
	check(run(sim, 6, func(): return sim.npcs.values().any(func(n): return n.target == 1)), "and does without it")

	var friend := sim.add_player(2, "Friend")
	p.map_id = "world"
	friend.map_id = "world"
	p.pos = sim.region_spawn("greenriver")
	friend.pos = p.pos + Vector2i(2, 0)
	for n in sim.npcs.values():
		n.target = 0
	p.hp = 5
	friend.hp = 2
	use_power.call("open_hand")
	check(p.hp == 15 and friend.hp == 2 + friend.level("vitality") / 4, "compassion: heals those near")

	var boss: Dictionary = sim.npcs[npc_id(sim, "black_knight")]
	var warning := func(power: String) -> int:
		sim.hazards.clear()
		p.active = power
		sim._slam(boss, DB.table("npcs").black_knight.slam, p)
		return sim.hazards[0].at - sim.tick_count
	check(warning.call("true_sight") == warning.call("") + 2, "discernment: earlier warning")
	sim.hazards.clear()

	p.active = "stand_between"
	p.hp = p.level("vitality")
	var calm := Sim._guard_level(p)
	p.hp = 3
	check(Sim._guard_level(p) == calm + 8, "courage: steadier when hurt")

	p.hp = 3
	use_power.call("green_rising")
	run(sim, Sim.RENEWAL_TICKS)
	check(p.hp >= 3 + Sim.RENEWAL_TICKS / 2, "regeneration: health returns over time")

	go(sim, p, "nefershal")
	p.pvp_timer = 5
	use_power.call("seventh_arm")
	check(on(sim, p, "nefershal") and p.devotion == p.max_devotion(), "no leaving mid-fight, and no cost")
	p.pvp_timer = 0
	use_power.call("seventh_arm")
	check(on(sim, p, "sanctuary"), "liberation: home to the Sanctuary")

func _marches() -> void:
	var sim := Sim.new(15)
	var p := sim.add_player(1, "Marcher")
	set_level(p, ["vitality", "defense", "attack", "strength", "archery"], 90)
	p.retaliate = false
	p.quests.beneath_abbey = {"stage": 0, "kills": 1, "done": true}
	go(sim, p, "marches")
	check(not sim.in_pvp(p), "the western camp is safe")

	# Breaking a Face takes a moment and is remembered.
	for n in sim.npcs.values():
		if sim.maps.world.area_at(n.home) == "marches" and n.map == "world" and DB.table("npcs")[n.type].hostile:
			n.alive = false
			n.respawn_at = 1000000
	use(sim, p, "face_authority")
	check(run(sim, 300, func(): return p.marks.has("face_authority")), "topples a Face")
	for id in ["black_banner", "captives", "six_faces", "ironvale", "high_priest"]:
		finish(sim, p, id)
		check(p.quests[id].done, "Act III: " + id)
	check(p.marks.captives == "release" and p.marks.high_priest == "break", "choices remembered")
	check(p.count("bow_seven_stars") + int(p.bank.get("bow_seven_stars", 0)) == 1, "the bow is won")

	# The High Priest turns aside one style at a time.
	var priest: Dictionary = sim.npcs[npc_id(sim, "high_priest")]
	go(sim, p, "cube_temple", Vector2i(20, 13))
	p.inv.fill(null)
	sim.command(1, {"t": "interact", "kind": "npc", "id": priest.id, "action": "attack"})
	check(run(sim, 10, func(): return priest.get("ward", "") != ""), "raises a ward")
	check(sim.snapshot(1).npcs.any(func(n): return n.ward == "melee"), "and shows it")
	var blows := func(ward: String) -> int:
		var total := 0
		for i in 300:
			priest.ward = ward
			priest.next_ward = sim.tick_count + 1000
			priest.hp = 150
			p.hp = p.level("vitality")
			sim.hazards.clear()
			priest.pos = p.pos + Vector2i(0, -1)
			if p.action.is_empty():
				p.action = {"kind": "npc", "id": priest.id, "verb": "attack", "wait": 0}
			sim.tick()
			sim.clear_events()
			total += 150 - priest.hp
		return total
	var open: int = blows.call("")
	var warded: int = blows.call("melee")
	check(warded * 3 < open, "a ward against your style blunts it (%d of %d)" % [warded, open])
	var seen := {}
	priest.erase("ward_turn")
	priest.next_ward = 0
	for i in 60:
		p.hp = p.level("vitality")
		sim.tick()
		seen[priest.get("ward", "")] = true
	check(seen.has("melee") and seen.has("archery") and seen.has("sorcery"), "the wards come round")

func _prophet() -> void:
	var sim := Sim.new(16, "reed")
	var p := sim.add_player(1, "Anyone")
	check(p.name == "Moshe Reed" and p.created and on(sim, p, "hermitage") and p.equip.body == "prophetic_body", "plays as Reed")
	var people: Array = sim.npcs.values().filter(func(n): return not DB.table("npcs")[n.type].hostile).map(func(n): return n.type)
	check("old_hathra" in people and not "moshe_reed" in people and not "sir_jacob" in people, "his own cast")
	var usual := Sim.new(16)
	check(usual.npcs.values().all(func(n): return n.type != "old_hathra"), "and they are not in the main story")

	# Every quest has someone present to give it and to finish it.
	var quests := DB.table("quests")
	for id in quests:
		var world: Sim = sim if quests[id].campaign == "reed" else usual
		var present: Array = world.npcs.values().map(func(n): return n.type)
		check(quests[id].giver in present and quests[id].stages.all(func(s): return s.to in present), "cast for " + id)
		var before: Variant = quests[id].requires
		for r in (before if before is Array else ([before] if before != "" else [])):
			check(quests[r].campaign == quests[id].campaign, "requirements stay in one story: " + id)

	# The whole country is open to him; the dungeons are not.
	sim.command(1, {"t": "walk", "x": sim.region_spawn("greenriver").x, "y": sim.region_spawn("greenriver").y})
	check(run(sim, 300, func(): return on(sim, p, "greenriver")), "walks down to the village")
	p.quests.beneath_abbey = {"stage": 0, "kills": 1, "done": true}
	p.quests.covenant = {"stage": 0, "kills": 0, "done": true}
	p.pos = at("greenriver", 28, 6)
	use(sim, p, "abbey_stair")
	run(sim, 30)
	check(p.map_id == "world", "later places stay shut")
	p.quests.erase("beneath_abbey")
	p.quests.erase("covenant")
	go(sim, p, "hermitage")

	# A vision arrives with the step that earns it.
	p.add_item("river_herb", 3)
	talk(sim, p, "old_hathra", ["About: The Scribe", "I'll go"])
	talk(sim, p, "old_hathra", ["Very well"])
	use(sim, p, "seer_stone")
	check(run(sim, 200, func(): return p.marks.has("seer_stone")), "sits at the stone")
	talk(sim, p, "old_hathra", ["Listen"])
	check(p.ui.type == "book" and p.ui.book == "vision_first" and p.lore.has("vision_first") and p.quests.r_doubt.done, "first vision")

	var save: Dictionary = JSON.parse_string(JSON.stringify(sim.remove_player(1)))
	var again := Sim.new(1, "reed").add_player(1, "Moshe Reed", save)
	check(again.quests == p.quests and again.lore == p.lore and on(sim, again, "hermitage"), "his story saves")


func _continent() -> void:
	var sim := Sim.new(17)
	var p := sim.add_player(1, "Walker")
	var map: GameMap = sim.maps.world
	for region in map.def.areas:
		check(map.area_at(sim.region_spawn(region)) == region, "region " + region)
	check(map.area_at(Vector2i(2, 2)) == "", "open country between")
	# One long walk, across several regions, with no gate in the way.
	var goal := sim.region_spawn("nefershal")
	sim.command(1, {"t": "walk", "x": goal.x, "y": goal.y})
	var passed := {}
	p.run = true
	var arrived := run(sim, 1500, func():
		p.hp = p.level("vitality")
		p.energy = 100
		passed[map.area_at(p.pos)] = true
		if p.action.is_empty() and p.pos != goal:
			p.action = {"kind": "tile", "pos": goal}
		return p.pos == goal)
	check(arrived and passed.has("greenriver") and passed.has("") and passed.has("nefershal"), "walks from Greenriver to Nefershal %s" % [passed.keys()])
	# Only what is near is sent.
	var snap := sim.snapshot(1)
	check(snap.npcs.size() > 0 and snap.npcs.size() < 40, "nearby creatures only (%d)" % snap.npcs.size())
	check(snap.npcs.all(func(n): return Sim._distance(n.pos, p.pos) <= Sim.VIEW), "within view")
	# Far creatures stand still.
	var far: Dictionary = sim.npcs.values().filter(func(n): return n.map == "world" and DB.table("npcs")[n.type].hostile and Sim._distance(n.pos, p.pos) > 90)[0]
	var was: Vector2i = far.pos
	run(sim, 60)
	check(far.pos == was, "sleeping creatures")
	# A save from the separate regions lands in the right place.
	var old := {"version": 2, "map": "aurelheim", "x": 40, "y": 14, "piles": [{"map": "marches", "x": 3, "y": 4, "item": "bread", "qty": 1, "ticks": 100}]}
	var moved := PlayerState.migrate(old)
	check(moved.map == "world" and Vector2i(moved.x, moved.y) == at("aurelheim", 40, 14) and Vector2i(moved.piles[0].x, moved.piles[0].y) == at("marches", 3, 4), "old positions move onto the continent")
	var indoors := PlayerState.migrate({"version": 2, "map": "abbey", "x": 5, "y": 6})
	check(indoors.map == "abbey" and indoors.x == 5, "dungeons are unchanged")

func _factions() -> void:
	var sim := Sim.new(23)
	var p := sim.add_player(1, "Joiner")
	var quests := DB.table("quests")
	var factions := DB.table("factions")
	var shops := DB.table("shops")
	set_level(p, ["vitality"], 60)
	for f in factions.keys().filter(func(k): return not DB.table("factions")[k].has("knights")):  # orders have their own
		var id: String = "contract_" + f
		check(quests.has(id), "work for " + f)
		check(shops.values().any(func(s): return s.stock.any(func(e): return e is Dictionary and e.faction == f)), "something opens with " + f)
		var def: Dictionary = quests[id]
		var who: String = def.giver
		for n in sim.npcs.values():
			if n.type == who:
				p.map_id = n.map
				p.pos = beside(sim.maps[n.map], n.pos)
		for need in (def.requires if def.requires is Array else [def.requires]):
			if need != "":
				p.quests[need] = {"stage": 0, "kills": 0, "done": true}
		for round_no in 2:
			p.inv.fill(null)
			var before: int = p.faction.get(f, 0)
			talk(sim, p, who, ["Contract: " + def.name, def.accept])
			check(p.quests.has(id) and not p.quests[id].done, "takes work for " + f)
			sim.command(1, {"t": "close"})
			# With work in hand the rest of the conversation is still there.
			talk(sim, p, who, [])
			check(p.ui.type == "dialogue" and p.ui.options.any(func(o): return o.text.begins_with("About the work")), "still talks: " + f)
			var stage: Dictionary = def.stages[0]
			if stage.has("kill"):
				p.quests[id].kills = int(stage.kill.count)
			for item in stage.get("bring", {}):
				p.add_item(item, int(stage.bring[item]))
			sim.command(1, {"t": "close"})
			talk(sim, p, who, ["Report: " + def.name])
			check(p.quests[id].done and p.faction.get(f, 0) == before + 40 and p.quests[id].times == round_no + 1, "paid by %s, round %d" % [f, round_no])
			sim.command(1, {"t": "close"})
	# Goods wait for the rank.
	for n in sim.npcs.values():
		if n.type == "dame_ysara":
			p.map_id = n.map
			p.pos = beside(sim.maps[n.map], n.pos)
	p.inv.fill(null)
	p.add_item("copper_coin", 5000)
	p.faction.emerald_knights = 80
	talk(sim, p, "dame_ysara", ["Open the Knights"])
	sim.command(1, {"t": "shop", "op": "buy", "item": "knights_cape", "qty": 1})
	check(p.count("knights_cape") == 0, "no cloak for a friend")
	p.faction.emerald_knights = 150
	sim.command(1, {"t": "shop", "op": "buy", "item": "knights_cape", "qty": 1})
	check(p.count("knights_cape") == 1, "cloak for the trusted")
	var again := Sim.new(1).add_player(2, "Joiner", p.to_save())
	check(again.quests.contract_covenant.times == 2 and again.faction == p.faction, "contracts and standing save")

func _tales() -> void:
	var sim := Sim.new(29)
	var p := sim.add_player(1, "Teller")
	var quests := DB.table("quests")
	set_level(p, ["vitality", "dimensional_studies"], 60)
	for f in DB.table("factions").keys().filter(func(k): return not DB.table("factions")[k].has("knights")):  # orders have their own
		var one: String = "tale_%s_1" % f
		var two: String = "tale_%s_2" % f
		check(quests.has(one) and quests.has(two), "two chapters for " + f)
		for id in [one, two]:
			var def: Dictionary = quests[id]
			p.map_id = "world"
			p.inv.fill(null)
			for need in def.requires:
				if not need.begins_with("tale_"):
					p.quests[need] = {"stage": 0, "kills": 0, "done": true}
			for n in sim.npcs.values():
				if n.type == def.giver:
					p.map_id = n.map
					p.pos = beside(sim.maps[n.map], n.pos)
			# Not before the standing is there.
			p.faction[f] = int(def.standing) - 1
			sim.command(1, {"t": "close"})
			talk(sim, p, def.giver, [])
			check(not p.ui.options.any(func(o): return o.text == "About: " + def.name), "waits for standing: " + id)
			p.faction[f] = int(def.standing)
			sim.command(1, {"t": "close"})
			talk(sim, p, def.giver, ["About: " + def.name, def.accept])
			check(p.quests.has(id), "told: " + id)
			finish(sim, p, id)
			check(p.quests[id].done, "finished: " + id)
			for gift in def.reward.items:
				check(p.count(gift) >= 1, "reward of " + id)
		var keepsake: String = quests[two].reward.items.keys()[0]
		check(DB.item(keepsake).quest and DB.item(keepsake).has("slot"), "keepsake of " + f)
		var cloak: String = "champion_" + f
		check(DB.table("shops").values().any(func(s): return s.stock.any(func(e): return e is Dictionary and e.item == cloak and int(e.rep) == 900)), "champion cloak of " + f)

func _havens() -> void:
	var sim := Sim.new(31)
	var p := sim.add_player(1, "Faller")
	for place in ["depths", "frontier", "anchorage", "temple_time"]:
		p.map_id = place
		p.pos = sim.maps[place].spawn + Vector2i(1, -1)
		sim._die(p)
		check(p.map_id == place and p.pos == sim.maps[place].spawn, "wakes at the door of " + place)
		check(sim.maps[place].walkable(p.pos), "door is standable: " + place)
		sim.clear_events()
	p.map_id = "abbey"
	p.pos = sim.maps.abbey.spawn
	sim._die(p)
	check(p.map_id == "world", "nearer places still send you home")

func _wayfinder() -> void:
	var quests := DB.table("quests")
	var maps := DB.table("maps")
	var fresh := {"quests": {}, "marks": {}, "lore": {}, "inv": [], "faction": {}, "campaign": "main"}
	check(Wayfinder.available(fresh)[0] == "stranger", "a newcomer is pointed to the first quest")
	check(not Wayfinder.available(fresh).any(func(id): return quests[id].get("repeat", false)), "contracts are not suggested")
	# Every step of every quest can be pointed to, from anywhere.
	for id in quests:
		var q: Dictionary = quests[id]
		var you: Dictionary = fresh.duplicate(true)
		you.campaign = q.campaign
		var giver := Wayfinder.step(you, id, "world", Vector2i(130, 110))
		check(giver.has("map"), "where to take up " + id)
		for i in q.stages.size():
			you.quests[id] = {"stage": i, "kills": 0, "done": false}
			you.marks = {}
			you.lore = {}
			var next := Wayfinder.step(you, id, "world", Vector2i(130, 110))
			check(next.get("text", "") != "" and next.has("map"), "a way on for %s step %d" % [id, i])
			if next.has("map"):
				for from in maps:
					var way := Wayfinder.towards(from, Vector2i(5, 5), next)
					check(way.has("pos"), "a route from %s to %s" % [from, next.map])
	var way := Wayfinder.towards("world", Vector2i(130, 110), {"map": "temple_time", "pos": Vector2i(1, 1)})
	check(way.door == "Door outside time", "the right door")

func _beasts() -> void:
	var sim := Sim.new(37)
	var p := sim.add_player(1, "Hunter")
	set_level(p, ["vitality"], 80)
	var find := func(type: String) -> Dictionary:
		for n in sim.npcs.values():
			if n.type == type and not n.has("owner"):
				return n
		return {}
	var beside := func(n: Dictionary):
		p.map_id = n.map
		for d in GameMap.DIRS:
			if sim.maps[n.map].walkable(n.pos + d):
				p.pos = n.pos + d
				break
		p.hp = p.level("vitality")
	# The quake falls around the giant, not beside it.
	var giant: Dictionary = find.call("hill_giant")
	beside.call(giant)
	giant.target = p.id
	giant.smashes = 1  # the smash underfoot has been; the ring is next
	sim.tick()
	var ring: Array = sim.hazards.filter(func(h): return h.source == giant.id)[0].tiles
	check(not p.pos in ring and ring.all(func(t): return Sim._distance(t, giant.pos) >= 2), "a ring with a safe middle")
	sim.hazards.clear()
	# The breath runs out from the dragon through the hunter.
	var dragon: Dictionary = find.call("frost_dragon")
	beside.call(dragon)
	dragon.target = p.id
	sim.tick()
	var line: Array = sim.hazards.filter(func(h): return h.source == dragon.id)[0].tiles
	check(p.pos in line and line.size() > 8, "a line of breath")
	sim.hazards.clear()
	dragon.target = 0
	# Venom goes on hurting until a draught stops it.
	beside.call(find.call("seven_eyed_serpent"))
	p.venom = 40
	p.pos = sim.region_spawn("sanctuary")
	var before := p.hp
	run(sim, 16)
	check(p.hp < before, "venom hurts")
	p.inv.fill(null)
	p.add_item("healing_draught", 1)
	sim.command(1, {"t": "item", "slot": 0, "action": "eat"})
	check(p.venom == 0 and sim.snapshot(1).you.venom == false, "a draught stops it")
	# The pharaoh calls its beetles, and they leave with it.
	var king: Dictionary = find.call("clockwork_pharaoh")
	beside.call(king)
	king.target = p.id
	king.hp = int(DB.table("npcs").clockwork_pharaoh.hp) / 3
	var count := sim.npcs.size()
	sim.tick()
	check(sim.npcs.size() == count + 2, "beetles called")
	var beetle: Dictionary = sim.npcs.values().filter(func(n): return n.has("owner"))[0]
	p.engaged_by = king.id
	p.engaged_until = sim.tick_count + 20
	check(not sim._engaged_elsewhere(p, beetle), "the called may be fought at once")
	run(sim, 3)
	check(sim.npcs.size() == count + 2, "not called twice")
	king.alive = false
	king.respawn_at = sim.tick_count + 500
	sim.tick()
	check(sim.npcs.size() == count, "they leave when their king falls")

func _crowds() -> void:
	var sim := Sim.new(41)
	for i in range(1, 91):
		var p := sim.add_player(i, "Crowd%d" % i)
		p.pos = sim.region_spawn("greenriver") + Vector2i(i % 9 - 4, i % 7 - 3)
	sim.tick()
	var views := {}
	for i in [1, 45, 90]:
		var alone := sim.snapshot(i)
		var shared := sim.snapshot(i, views)
		check(alone.players.size() == Sim.CROWD + 1 and alone.players[0].id == i, "a crowd is trimmed, never the player")
		check(shared.players == alone.players and shared.npcs == alone.npcs, "sharing views changes nothing")

func _friends() -> void:
	var sim := Sim.new(43)
	var a := sim.add_player(1, "Anna")
	var b := sim.add_player(2, "Ben")
	sim.command(1, {"t": "friend", "op": "add", "name": "ben"})
	sim.command(1, {"t": "friend", "op": "add", "name": "BEN"})
	sim.command(1, {"t": "friend", "op": "add", "name": "Anna"})
	sim.command(1, {"t": "friend", "op": "add", "name": "x"})
	check(a.friends == ["ben"], "one friend, not twice, not oneself")
	check(sim.snapshot(1).you.friends == [{"name": "ben", "online": true}], "here")
	sim.command(1, {"t": "whisper", "to": "Ben", "text": "hello"})
	check(b.events.any(func(e): return e.t == "whisper" and e.from == "Anna") and a.events.any(func(e): return e.t == "whispered"), "private both ways")
	var third := sim.add_player(3, "Cal")
	check(not third.events.any(func(e): return e.t == "whisper"), "nobody else hears")
	var saved := sim.remove_player(1)
	check(Sim.new(1).add_player(9, "Anna", saved).friends == ["ben"], "friends are saved")
	var older := saved.duplicate(true)
	older.version = 3
	older.erase("friends")
	older.x -= PlayerState.SEA_MARGIN  # it was made before the sea came round the land
	older.y -= PlayerState.SEA_MARGIN
	var moved := Sim.new(1).add_player(9, "Anna", older)
	check(moved.map_id == a.map_id and moved.pos == a.pos and moved.xp == a.xp and moved.friends == [], "a version 3 save keeps its place")
	check(Hud.parse_chat("/w Big Ben, see you, soon", "") == {"t": "whisper", "to": "Big Ben", "text": "see you, soon"}, "names with spaces")
	check(Hud.parse_chat("/r yes", "Ben").to == "Ben" and Hud.parse_chat("/r yes", "").has("help"), "reply")
	check(Hud.parse_chat("/friend Ben", "").op == "add" and Hud.parse_chat("/dance", "").has("help") and Hud.parse_chat("hi", "").t == "chat", "other lines")

func _spells() -> void:
	var sim := Sim.new(47)
	var p := sim.add_player(1, "Caster")
	sim.command(1, {"t": "spell", "id": "starburst"})
	check(p.spell == "spark", "not before its level")
	set_level(p, ["sorcery", "vitality"], 60)
	p.inv.fill(null)
	p.add_item("reed_scepter", 1)
	p.add_item("sigil_stone", 9)
	sim.command(1, {"t": "item", "slot": slot(p, "reed_scepter"), "action": "equip"})
	check(p.equip.weapon == "reed_scepter", "a sceptre to cast with")
	sim.command(1, {"t": "spell", "id": "starburst"})
	check(p.spell == "starburst" and sim._swing(p) and p.count("sigil_stone") == 5, "a greater spell costs more stones")
	p.cooldown = 0
	sim._swing(p)
	p.cooldown = 0
	check(not sim._swing(p) and p.count("sigil_stone") == 1, "too few stones: nothing spent")
	var goblins: Array = sim.npcs.values().filter(func(n): return n.type == "goblin")
	var first: Dictionary = goblins[0]
	var second: Dictionary = goblins[1]
	second.pos = first.pos + Vector2i(1, 0)
	second.map = first.map
	var hp: int = second.hp
	sim._spell_effect(p, first, 10)
	check(second.hp == hp - 5 and second.target == 1, "starburst strikes the one beside")
	p.spell = "drink"
	p.hp = 20
	sim._spell_effect(p, first, 12)
	check(p.hp == 23, "drink of light returns health")
	p.spell = "frostbind"
	first.cooldown = 1
	for i in 9:
		sim._spell_effect(p, first, 3)
	check(first.cooldown == 6, "frostbind slows, but never stops")
	var again := Sim.new(1).add_player(9, "Caster", sim.remove_player(1))
	check(again.spell == "frostbind", "the chosen spell is saved")

func _ammunition() -> void:
	var sim := Sim.new(53)
	var p := sim.add_player(1, "Archer")
	var other := sim.add_player(2, "Thief")
	p.add_item("arrows", 500)
	p.add_item("sigil_stone", 70)
	sim._die(p)
	check(p.count("arrows") == 500 and p.count("sigil_stone") == 70, "a creature's victim keeps the shots")
	sim._die(p, other)
	check(p.count("arrows") < 500, "a player's victim does not")

func _places() -> void:
	var sim := Sim.new(59)
	var p := sim.add_player(1, "Surveyor")
	var map: GameMap = sim.maps.world
	var places: Array = map.def.places
	check(places.size() >= 13, "the kingdoms have their places")
	var spots: Array = []
	for place in places:
		var rect := GameMap._rect(place.rect)
		var spot := Vector2i(-1, -1)
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				if spot.x < 0 and map.walkable(Vector2i(x, y)) and map.place_at(Vector2i(x, y)) == place.name:
					spot = Vector2i(x, y)
		check(spot.x >= 0, "one can stand in " + place.name)
		check(not map.find_path(sim.region_spawn("greenriver"), func(t): return t == spot, spot).is_empty(), "and walk there: " + place.name)
		spots.append(spot)
	var navigation: int = p.xp.navigation
	for spot in spots:
		p.pos = spot
		sim._discover(p)
		sim._discover(p)
	check(p.xp.navigation > navigation and p.count("cartographers_ring") == 1, "finding them all earns the ring, once")
	# Nothing far above a newcomer's strength waits in the named places.
	for n in sim.npcs.values():
		if n.map == "world" and DB.table("npcs")[n.type].hostile and map.place_at(n.home) != "":
			check(int(DB.table("npcs")[n.type].level) <= 25, "%s does not belong in %s" % [n.type, map.place_at(n.home)])
	# Every resident's task, asked for and finished in conversation.
	set_level(p, ["vitality"], 60)
	var quests := DB.table("quests")
	for id in quests:
		if not id.begins_with("place_"):
			continue
		var def: Dictionary = quests[id]
		p.inv.fill(null)
		for n in sim.npcs.values():
			if n.type == def.giver:
				p.map_id = n.map
				p.pos = beside(sim.maps[n.map], n.pos)
		sim.command(1, {"t": "close"})
		talk(sim, p, def.giver, ["About: " + def.name, def.accept])
		finish(sim, p, id)
		check(p.quests[id].done, "finished " + id)

func _notice() -> void:
	var sim := Sim.new(61)
	var p := sim.add_player(1, "Walker")
	set_level(p, ["vitality"], 60)
	var soldier := {}
	for n in sim.npcs.values():
		if n.type == "archon_soldier" and n.map == "world":
			soldier = n
			break
	p.map_id = "world"
	p.pos = beside(sim.maps.world, soldier.pos)
	run(sim, 3)
	check(soldier.target == 0, "a war leaves strangers to it alone")
	p.quests.pale_warden = {"stage": 0, "kills": 1, "done": true}
	run(sim, 3)
	check(soldier.target == 1, "and finds those who have joined")
	var knight := {}
	for n in sim.npcs.values():
		if n.type == "black_knight":
			knight = n
	p.map_id = "abbey"
	p.pos = beside(sim.maps.abbey, knight.pos)
	p.quests.beneath_abbey = {"stage": 0, "kills": 1, "done": true}
	p.hp = p.level("vitality")
	run(sim, 3)
	check(knight.target == 0, "a beaten enemy does not start again")
	sim.command(1, {"t": "interact", "kind": "npc", "id": knight.id, "action": "attack"})
	run(sim, 30)
	check(knight.hp < int(DB.table("npcs").black_knight.hp), "but can still be fought")

func _hints() -> void:
	var path := "user://hints_test.json"
	DirAccess.remove_absolute(path)
	var sim := Sim.new(67)
	var p := sim.add_player(1, "Fresh")
	sim.command(1, {"t": "create", "species": "human"})
	var hints := Hints.new(path)
	check(hints.check(sim.snapshot(1)).begins_with("Follow"), "the first hint points the way")
	check(not hints.check(sim.snapshot(1)).begins_with("Follow"), "and is said once")
	p.hp = 1
	p.add_item("bread", 1)
	check(hints.check(sim.snapshot(1)) == Hints.TEXT.eat, "low health with food")
	p.inv.fill(null)
	check(hints.check(sim.snapshot(1)) == Hints.TEXT.hungry, "low health without")
	check(Hints.new(path).seen.has("eat"), "what was said is remembered")
	hints.toggle()
	check(hints.check(sim.snapshot(1)) == "", "hints can be turned off")
	hints.toggle()
	check(hints.check(sim.snapshot(1)) != "", "and start again")
	# Every piece of advice can come to apply.
	var every := Hints.new(path)
	every.enabled = true
	every.seen = {"fight": true}
	var shown := {"you": {"id": 1, "created": true, "quests": {}, "inv": [], "equip": {}, "run": false, "special": 100,
		"hunt": {"foe": "goblin"}, "marks": {"seen:asterra": "found"}}, "players": [{"id": 1, "hp": 1, "max_hp": 10}],
		"events": [{"t": "hit"}, {"t": "level"}], "pile": {"x": 1}}
	var when := {"run": {"quests": {"q": {"done": false}}}, "book": {"quests": {"q": {"done": true}}},
		"find": {"inv": [["bird_nest", 1]]}, "clue": {"inv": [["clue_near", 1]]}, "eat": {"inv": [["bread", 1]]},
		"full": {"inv": [["bread", 1], ["bread", 1]]}, "ranged": {"inv": [["ash_shortbow", 1]]}}
	for key in Hints.TEXT:
		var sample: Dictionary = shown.duplicate(true)
		sample.you.merge(when.get(key, {}), true)
		check(every._applies(key, sample), "the hint about %s can apply" % key)
	DirAccess.remove_absolute(path)

func _second_chapters() -> void:
	var sim := Sim.new(71)
	var p := sim.add_player(1, "Adept")
	set_level(p, ["devotion", "vitality"], 60)
	var quests := DB.table("quests")
	var chapters := quests.keys().filter(func(id): return id.begins_with("arm2_"))
	check(chapters.size() == 7, "every arm has a second chapter")
	for id in chapters:
		var def: Dictionary = quests[id]
		var power: String = def.deepens
		check(DB.table("abilities")[power].quest == def.requires and DB.table("abilities")[power].has("deeper"), "%s deepens its own arm" % id)
		p.quests[def.requires] = {"stage": 0, "kills": 0, "done": true}
		check(not p.deep(power), power + " starts shallow")
		p.inv.fill(null)
		for n in sim.npcs.values():
			if n.type == def.giver:
				p.map_id = n.map
				p.pos = beside(sim.maps[n.map], n.pos)
		sim.command(1, {"t": "close"})
		talk(sim, p, def.giver, ["About: " + def.name, def.accept])
		finish(sim, p, id)
		check(p.quests[id].done and p.deep(power), "finished " + id)
	p.devotion = 40
	p.pvp_timer = 0
	sim.command(1, {"t": "ability", "id": "seventh_arm"})
	check(p.devotion == 35, "the seventh arm costs half")
	p.hp = 40
	p.active = "stand_between"
	check(Sim._standing(p), "stands between from three quarters")
	p.hp = 50
	check(not Sim._standing(p), "but not above")

func _guardians() -> void:
	var sim := Sim.new(73)
	var p := sim.add_player(1, "Unruled")
	set_level(p, ["attack", "strength", "defense", "vitality"], 90)
	p.hp = 90
	# a fit weapon: one of the six mends itself faster than a bronze blade cuts
	p.equip.weapon = "mithralite_longsword"
	var found := {}
	for n in sim.npcs.values():
		if n.type.begins_with("guardian_"):
			found[n.type] = n
	check(found.size() == 6, "six guardians stand in the marches")
	var near := func(n: Dictionary):
		p.map_id = n.map
		p.pos = beside(sim.maps[n.map], n.pos)
		p.hp = 90
	var strike := func(n: Dictionary):
		for i in 400:
			if p.action.is_empty():
				sim.command(1, {"t": "interact", "kind": "npc", "id": n.id, "action": "attack"})
			p.hp = 90
			sim.tick()
			if p.marks.has(n.type):
				return true
		return false
	var adaptive: Dictionary = found.guardian_assimilation
	near.call(adaptive)
	p.retaliate = false
	sim.command(1, {"t": "interact", "kind": "npc", "id": adaptive.id, "action": "attack"})
	run(sim, 3)
	check(adaptive.get("ward", "") == "melee", "Assimilation wards against what strikes it")
	p.action = {}
	run(sim, 8)
	check(adaptive.get("ward", "") == "", "and the ward fades")
	p.retaliate = true
	var drainer: Dictionary = found.guardian_sacrifice
	drainer.hp = 10
	p.retaliate = false
	near.call(drainer)
	p.action = {}
	drainer.target = 1
	for i in 60:
		p.hp = 90
		sim.tick()
	check(drainer.hp > 10, "Sacrifice heals on what it takes")
	p.retaliate = true
	var undying: Dictionary = found.guardian_perpetuity
	near.call(undying)
	undying.hp = 1
	for i in 40:
		sim.command(1, {"t": "interact", "kind": "npc", "id": undying.id, "action": "attack"})
		p.hp = 90
		sim.tick()
		if undying.get("risen", false):
			break
	check(undying.alive and undying.hp > 1 and not p.marks.has("guardian_perpetuity"), "Perpetuity rises once")
	p.quests.six_faces = {"stage": 0, "kills": 0, "done": true}
	p.quests.guardians = {"stage": 0, "kills": 0, "done": false}
	for type in found:
		near.call(found[type])
		p.action = {}
		check(strike.call(found[type]), "overcame " + type)
	check(sim.stage_ready(p, "guardians"), "all six complete the task")

func _obtainable() -> void:
	var got := {"burnt_food": true, "cartographers_ring": true, "book_of_return": true}
	for id in DB.table("items"):
		if DB.item(id).has("note_of"):
			got[id] = true  # written out by a banker
	for id in DB.table("items"):
		if id.begins_with("uncut_") or id.begins_with("hunter_") or id.begins_with("clue_") or id.begins_with("trail_") or id.begins_with("diary_") or id in ["bird_nest", "seed_pouch", "sunken_casket"]:
			got[id] = true  # found, or bought with hunt points
		for row in DB.table("items")[id].get("open", []):
			got[row[0]] = true  # out of something opened
	got.logs = true  # from any tree
	for o in DB.table("objects").values():
		for way in o.get("methods", []):
			for row in way.catch:
				got[row[0]] = true
	for n in DB.table("npcs").values():
		for d in n.get("drops", []):
			got[d.item] = true
	for q in DB.table("quests").values():
		got.merge(q.reward.get("items", {}))
		for stage in q.stages:
			got.merge(stage.get("give", {}))
	for shop in DB.table("shops").values():
		for entry in shop.stock:
			got[entry if entry is String else entry.item] = true
	for o in DB.table("objects").values():
		for key in ["gives", "bonus"]:
			if o.has(key):
				got[o[key]] = true
	for station in DB.table("recipes").values():
		for r in station:
			got[r.output] = true
	for id in DB.table("items"):
		check(got.has(id), "there is a way to get " + id)

func _sailing() -> void:
	var sim := Sim.new(79)
	var p := sim.add_player(1, "Sailor")
	set_level(p, ["vitality"], 60)
	p.hp = 60
	var map: GameMap = sim.maps.world
	var moorings := map.objects.filter(func(o): return o.type == "mooring")
	check(moorings.size() == 16, "four moorings on the mainland, one to an isle and two to each continent")
	# The sea goes all the way round: every mooring can be sailed to from the first.
	var berth := func(o: Dictionary) -> Vector2i:
		for d in GameMap.DIRS:
			if map.sailable(o.pos + d):
				return o.pos + d
		return Vector2i(-1, -1)
	var start: Vector2i = berth.call(moorings[0])
	for o in moorings:
		var to: Vector2i = berth.call(o)
		var path := map.find_path(start, func(t): return t == to, to, true)
		check(to.x >= 0 and (to == start or (not path.is_empty() and path.back() == to)), "sail to the mooring at %s" % o.pos)
	for x in map.size.x:
		check(map.water.has(Vector2i(x, 1)) and map.water.has(Vector2i(x, map.size.y - 2)), "sea north and south") if x % 20 == 0 else null
	# No boat, no voyage.
	var home: Dictionary = moorings.filter(func(o): return Wayfinder.island_at(o.pos) == "")[0]
	var go := func(o: Dictionary, ticks: int):
		sim.command(1, {"t": "interact", "kind": "object", "id": o.id})
		run(sim, ticks)
	p.pos = beside(map, home.pos)
	go.call(home, 3)
	check(not p.aboard, "a boat is needed")
	p.quests.clear()
	finish(sim, p, "first_voyage")
	check(p.marks.has("boat"), "Anu builds a skiff")
	p.pos = beside(map, home.pos)
	go.call(home, 3)
	check(p.aboard and map.sailable(p.pos), "cast off")
	var spot := p.pos
	sim.command(1, {"t": "walk", "x": sim.region_spawn("greenriver").x, "y": sim.region_spawn("greenriver").y})
	run(sim, 4)
	check(p.aboard and map.sailable(p.pos), "a boat stays on the water")
	p.pos = spot
	var there: Dictionary = moorings.filter(func(o): return Wayfinder.island_at(o.pos) == "tide")[0]
	var sailed: int = p.xp.sailing
	go.call(there, 600)
	check(not p.aboard and Wayfinder.island_at(p.pos) == "tide", "put in at the Isle of Tides")
	check(p.xp.sailing > sailed, "sailing is learned by sailing")
	# A boat survives a save.
	go.call(there, 3)
	var again := Sim.new(79)
	var q := again.add_player(1, "Sailor", p.to_save())
	check(q.aboard and q.pos == p.pos, "loads back into the boat")
	go.call(there, 3)
	# A faith is taken at its shrine after its rite, and set down freely.
	var shrine: Dictionary = map.objects.filter(func(o): return o.type == "shrine_of_presence")[0]
	p.pos = beside(map, shrine.pos)
	go.call(shrine, 2)
	check(p.ui.type == "faith", "the shrine speaks")
	sim.command(1, {"t": "faith", "id": "presence"})
	check(p.faith == "", "not before the rite")
	var pace := Sim.boat_speed(p)
	p.quests.tide_rite = {"stage": 0, "kills": 0, "done": true}
	sim.command(1, {"t": "faith", "id": "mending_hand"})
	check(p.faith == "", "only the faith whose shrine this is")
	sim.command(1, {"t": "faith", "id": "presence"})
	check(p.faith == "presence" and Sim.boat_speed(p) == pace + 1, "the school is taken up")
	sim.command(1, {"t": "faith", "id": ""})
	check(p.faith == "", "and set down")
	p.faith = "mending_hand"
	var before: int = p.xp.smithing
	p.gain("smithing", 100)
	check(p.xp.smithing - before == 110, "the hearth teaches its crafts")
	# Every rite can be done.
	p.faith = ""
	for id in ["tide_rite", "lantern_rite", "ember_rite", "oru_rite"]:
		p.quests.erase(id)
		p.inv.fill(null)
		var def: Dictionary = DB.table("quests")[id]
		for n in sim.npcs.values():
			if n.type == def.giver:
				p.map_id = n.map
				p.pos = beside(map, n.pos)
		sim.command(1, {"t": "close"})
		talk(sim, p, def.giver, ["About: " + def.name, def.accept])
		finish(sim, p, id)
		check(p.quests[id].done, "finished " + id)
	# The way there is pointed out.
	var you := {"quests": {}, "marks": {}, "lore": {}, "inv": [], "faction": {}, "campaign": "main"}
	var mainland := sim.region_spawn("greenriver")
	check(Wayfinder.step(you, "tide_rite", "world", mainland).text.begins_with("You need a boat"), "first get a boat")
	you.marks.boat = "yes"
	check(Wayfinder.step(you, "tide_rite", "world", mainland).pos != Vector2i.ZERO and Wayfinder.island_at(Wayfinder.step(you, "tide_rite", "world", mainland).pos) == "", "then a mooring")
	you.aboard = true
	check(Wayfinder.island_at(Wayfinder.step(you, "tide_rite", "world", mainland).pos) == "tide", "then the island")
	# A version 5 save is moved with the continent.
	var old := {"version": 5, "name": "Old", "map": "world", "x": 134, "y": 108}
	var moved := Sim.new(79).add_player(1, "Old", old)
	check(moved.pos == Vector2i(194, 168), "old saves move with the land")
	var kept := Sim.new(79).add_player(1, "Old", {"version": 6, "name": "Old", "faith": "tidekeepers",
		"inv": [["tidekeepers_cloak", 1]], "equip": {"cape": "reckoners_cloak"}, "bank": {"ember_hearth_cloak": 1}})
	check(kept.faith == "presence" and kept.count("presence_cloak") == 1 and kept.equip.cape == "open_question_cloak" and kept.bank.mending_hand_cloak == 1, "renamed faiths keep their gifts")

func _doors() -> void:
	var sim := Sim.new(83)
	var p := sim.add_player(1, "Delver")
	set_level(p, ["vitality"], 99)
	var use := func(map_id: String, type: String) -> bool:
		for o in sim.maps[map_id].objects:
			if o.type == type:
				p.map_id = map_id
				p.pos = beside(sim.maps[map_id], o.pos)
				p.hp = 99
				sim.command(1, {"t": "interact", "kind": "object", "id": o.id})
				run(sim, 3)
				return true
		return false
	var inside := {}
	for key in ["mine_mouth", "glow_mouth", "crypt_stair", "hold_door", "keep_door", "hall_door", "sewer_grate"]:
		var dest: String = DB.table("objects")[key].dest
		check(use.call("world", key) and p.map_id == dest, "through " + key)
		check(use.call(dest, key + "_out") and p.map_id == "world", "and back from " + dest)
		inside[dest] = true
	check(inside.size() == 7, "seven places under roof or rock")
	# Saves from before the continent grew follow their islands out.
	var ember := Sim.new(83).add_player(1, "Old", {"version": 6, "name": "Old", "map": "world", "x": 296, "y": 156})  # by the jetty
	var oru := Sim.new(83).add_player(1, "Old", {"version": 6, "name": "Old", "map": "world", "x": 164, "y": 293})
	check(Wayfinder.island_at(ember.pos) == "ember" and Wayfinder.island_at(oru.pos) == "oru", "old saves stay on their islands")

func _deeds() -> void:
	var sim := Sim.new(89)
	var p := sim.add_player(1, "Doer")
	set_level(p, ["vitality"], 70)
	var quests := DB.table("quests")
	var ids: Array = quests.keys().filter(func(id): return ["under_", "wood_", "delve_", "fen_", "moor_", "crown_", "gold_"].any(func(x): return id.begins_with(x)))
	check(ids.size() >= 12, "the new lands have their quests")
	for id in ids:
		var def: Dictionary = quests[id]
		p.inv.fill(null)
		for n in sim.npcs.values():
			if n.type == def.giver:
				p.map_id = n.map
				p.pos = beside(sim.maps[n.map], n.pos)
		for need in Wayfinder.needs(def):
			p.quests[need] = {"stage": 0, "kills": 0, "done": true}
		sim.command(1, {"t": "close"})
		talk(sim, p, def.giver, ["About: " + def.name, def.accept])
		finish(sim, p, id)
		check(p.quests[id].done, "finished " + id)
	# No creature is written and then left out of the world.
	var present := {}
	for map in sim.maps.values():
		for entry in map.def.npcs:
			present[entry[0]] = true
	var npcs := DB.table("npcs")
	for type in npcs:
		if npcs[type].has("summon"):
			present[npcs[type].summon.type] = true
	for type in npcs:
		if npcs[type].hostile:
			check(present.has(type), type + " is somewhere to be met")

func _routes() -> void:
	var sim := Sim.new(97)
	var map: GameMap = sim.maps.world
	var from := sim.region_spawn("greenriver")
	# Something solid far away: the route ends beside it.
	var rock: Dictionary = {}
	for o in map.objects:
		if o.type == "adamantine_rock" and map.area_at(o.pos) == "downs":
			rock = o
	var path := map.find_path(from, func(t): return Sim._adjacent(t, rock.pos), rock.pos)
	check(not path.is_empty() and Sim._distance(path.back(), rock.pos) == 1, "a route to a far rock ends beside it")
	# An island cannot be walked to: the route goes to the shore nearest it.
	var isle := sim.region_spawn("tide")
	path = map.find_path(from, func(t): return t == isle, isle)
	check(not path.is_empty() and path.back().distance_squared_to(isle) < from.distance_squared_to(isle), "walking toward an island stops at the shore")
	var last := from
	var sound := true
	for step in path:
		sound = sound and map.can_step(last, step)
		last = step
	check(sound, "and every step of it can be taken")

func _at_sea() -> void:
	var sim := Sim.new(101)
	sim.pvp_enabled = true
	var p := sim.add_player(1, "Castaway")
	var other := sim.add_player(2, "Shore")
	var map: GameMap = sim.maps.world
	var mooring: Dictionary = map.objects.filter(func(o): return o.type == "mooring")[0]
	var afloat := func():
		for d in GameMap.DIRS:
			if map.sailable(mooring.pos + d):
				p.pos = mooring.pos + d
				p.aboard = true
	afloat.call()
	var slot_of := p.inv.find(["bread", 1])
	sim.command(1, {"t": "item", "slot": slot_of, "action": "drop"})
	sim.command(1, {"t": "drop_all", "slot": slot_of})
	check(sim.ground.is_empty() and p.count("bread") == 5, "nothing is dropped overboard")
	check(sim.pvp_refusal(other, p) == "Not across the water.", "a boat cannot be attacked")
	p.venom = 40
	p.hp = 1
	run(sim, 10)
	check(not p.aboard and map.walkable(p.pos) and p.hp > 1, "poison at sea wakes you ashore, out of the boat")
	check(not sim.ground.is_empty(), "something fell")
	for g in sim.ground.values():
		check(map.walkable(g.pos) and Sim._distance(g.pos, mooring.pos) <= 2, "and washed up by the mooring")
	sim.command(1, {"t": "walk", "x": p.pos.x + 3, "y": p.pos.y})
	var from := p.pos
	run(sim, 6)
	check(p.pos != from, "and can walk again")

func _fishing_at_sea() -> void:
	var sim := Sim.new(103)
	var p := sim.add_player(1, "Fisher")
	set_level(p, ["fishing", "archaeology", "cooking"], 90)
	var map: GameMap = sim.maps.world
	var mooring: Dictionary = map.objects.filter(func(o): return o.type == "mooring")[0]
	var berth := mooring.pos as Vector2i
	for d in GameMap.DIRS:
		if map.sailable(mooring.pos + d):
			berth = mooring.pos + d
	var count := 0
	for o in map.objects:
		if not DB.table("objects")[o.type].get("afloat", false):
			continue
		count += 1
		var path := map.find_path(berth, func(t): return Sim._adjacent(t, o.pos), o.pos, true)
		check(map.water.has(o.pos) and not map.sailable(o.pos) and not path.is_empty() and Sim._adjacent(path.back(), o.pos), "a boat can reach the %s at %s" % [o.type, o.pos])
	check(count >= 15, "there is something out there")
	var work := func(type: String, gives: String, aboard: bool) -> int:
		var o: Dictionary = map.objects.filter(func(x): return x.type == type)[0]
		p.inv.fill(null)
		p.add_item("fishing_net", 1)
		p.aboard = aboard
		p.pos = berth
		if aboard:
			p.pos = map.find_path(berth, func(t): return Sim._adjacent(t, o.pos), o.pos, true).back()
		sim.command(1, {"t": "interact", "kind": "object", "id": o.id})
		run(sim, 60)
		return p.count(gives)
	for pair in [["mackerel_shoal", "raw_mackerel"], ["tuna_shoal", "raw_tuna"], ["moonray_shoal", "raw_moonray"], ["shipwreck", "oak_log"]]:
		check(work.call(pair[0], pair[1], false) == 0, "%s cannot be worked from the land" % pair[0])
		check(work.call(pair[0], pair[1], true) > 0, "%s is worked from a boat" % pair[0])
	p.aboard = false
	for n in sim.npcs.values():
		if n.type == "old_cask":
			p.map_id = n.map
			p.pos = beside(map, n.pos)
	p.inv.fill(null)
	sim.command(1, {"t": "close"})
	talk(sim, p, "old_cask", ["About: Ask Me About Boats", "I'll go fishing."])
	finish(sim, p, "cask_catch")
	check(p.quests.cask_catch.done, "Old Cask is fed")

func _bank_search() -> void:
	check(Hud.bank_match("bronze_head", ""), "nothing typed shows everything")
	check(Hud.bank_match("bronze_head", " Bronze ") and Hud.bank_match("bronze_head", "helm"), "found by name, any case")
	check(Hud.bank_match("bronze_head", "head") and not Hud.bank_match("bronze_body", "head"), "found by where it is worn")
	check(Hud.bank_match("cooked_trout", "food") and not Hud.bank_match("raw_trout", "food"), "food is what can be eaten")
	check(not Hud.bank_match("bread", "sword"), "and the rest is hidden")

func _world_map() -> void:
	var sim := Sim.new(1)
	for id in sim.maps:
		var map: GameMap = sim.maps[id]
		var region := RegionMap.new(map, map.spawn)
		var extent := Vector2(map.size) * region.scale_of
		var placed := region.layout(ThemeDB.fallback_font)
		for i in placed.size():
			var box: Rect2 = placed[i][3]
			check(box.position.x >= 0 and box.position.y >= 0 and box.end.x <= extent.x + 1 and box.end.y <= extent.y + 1, "%s: %s is on the map" % [id, placed[i][0]])
		if id == "world":
			var labels := region.labels()
			for i in placed.size():
				var spot := Vector2(labels[i][1]) * region.scale_of
				check(placed[i][3].get_center().distance_to(spot) < 60.0, "%s is written by its own region" % placed[i][0])
				for j in i:
					check(not placed[i][3].intersects(placed[j][3]), "%s and %s do not overlap" % [placed[i][0], placed[j][0]])
			var marks := region.markers()
			check(marks.size() >= 15, "ways in, strongboxes and moorings are marked")
			check(region.marker_at((Vector2(marks[0][1]) + Vector2(0.5, 0.5)) * region.scale_of) >= 0, "pointing at a marker finds it")
		region.free()

func _suggestions() -> void:
	var sim := Sim.new(1)
	var you := {"quests": {}, "marks": {}, "lore": {}, "inv": [], "faction": {}, "campaign": "main", "level": 3}
	var from := sim.region_spawn("greenriver")
	var offered := Wayfinder.suggested(you, "world", from)
	check(offered.size() == Wayfinder.available(you).size(), "nothing is hidden, only ordered")
	check(offered[0] == "stranger", "the story comes first")
	var hard := offered.map(func(id): return Wayfinder.danger(id) > 3 + Wayfinder.HARD)
	check(hard.slice(0, Hud.OFFERED).all(func(h): return not h), "a newcomer is not offered a hard fight")
	check(hard.find(true) >= 0 and hard.slice(hard.find(true)).all(func(h): return h), "hard fights come last")
	check(Wayfinder.danger("moor_watch") > 40 and Wayfinder.danger("crown_fit") == 0, "danger is read from what is to be fought")

func _training() -> void:
	# Every skill that is gathered, made or practised has something better to
	# move on to.
	var top := {}
	for o in DB.table("objects").values():
		if o.has("skill"):
			top[o.skill] = maxi(top.get(o.skill, 0), int(o.level))
	for station in DB.table("recipes").values():
		for r in station:
			top[r.skill] = maxi(top.get(r.skill, 0), int(r.level))
	for skill in ["woodcutting", "fishing", "hunting", "farming", "herbalism", "archaeology", "cooking", "alchemy", "fletching",
			"construction", "tailoring", "agility", "stealth", "discernment", "beast_lore", "dimensional_studies"]:
		check(top.get(skill, 0) >= 55, "%s goes beyond the beginner (%d)" % [skill, top.get(skill, 0)])
	# And each new thing can be worked by someone able to.
	var sim := Sim.new(107)
	var p := sim.add_player(1, "Grinder")
	set_level(p, Skills.names(), 90)
	p.hp = 90
	for type in ["ironwood_tree", "sunwood_tree", "moonwort_patch", "starbloom_patch", "wheat_field", "sunfruit_vine", "deep_trail", "old_trail",
			"barrow_dig", "elder_dig", "strongbox_iron", "strongbox_gold", "rope_walk", "high_ledge", "bear_signs", "golem_tracks",
			"forged_stele", "false_oracle", "narrow_rift", "deep_rift"]:
		var def: Dictionary = DB.table("objects")[type]
		var found := false
		for map_id in sim.maps:
			for o in sim.maps[map_id].objects:
				if o.type != type or found:
					continue
				found = true
				p.map_id = map_id
				p.pos = beside(sim.maps[map_id], o.pos)
				p.inv.fill(null)
				p.add_item("hatchet", 1)
				var before: int = p.xp[def.skill]
				sim.command(1, {"t": "interact", "kind": "object", "id": o.id})
				for i in 80:
					p.hp = 90
					sim.tick()
					if p.action.is_empty():
						sim.command(1, {"t": "interact", "kind": "object", "id": o.id})
				check(p.xp[def.skill] > before, "%s teaches %s" % [type, def.skill])
		check(found, type + " is somewhere to be found")
	p.venom = 40
	p.inv.fill(null)
	p.add_item("great_draught", 1)
	p.hp = 10
	p.eat_cooldown = 0
	sim.command(1, {"t": "item", "slot": 0, "action": "eat"})
	check(p.venom == 0 and p.hp == 40, "the greater draughts heal more and still cure")

func _regions() -> void:
	# The quick region lookup answers as a search of every region would.
	var map := GameMap.new("world")
	var wrong := 0
	for x in range(-12, map.size.x + 12, 3):
		for y in range(-12, map.size.y + 12, 3):
			for near in [0, 6, 8]:
				var best := ""
				var best_d: int = near + 1
				for id in map.def.areas:
					var rect := map.area_rect(id)
					var d := maxi(maxi(rect.position.x - x, x - rect.end.x + 1), maxi(rect.position.y - y, y - rect.end.y + 1))
					if d < best_d:
						best = id
						best_d = maxi(d, 0)
				if map.area_at(Vector2i(x, y), near) != best:
					wrong += 1
	check(wrong == 0, "%d region lookups differ" % wrong)

func _revisit() -> void:
	# Going through a door and back must find the country as it was left.
	var view := WorldView.new()
	view._static = null
	view._env = WorldEnvironment.new()
	view._env.environment = Environment.new()
	view.add_child(view._env)
	view.load_map("world")
	var first: GameMap = view.map
	var filled := view._sorted.size()
	view.load_map("delve_mine")
	check(view.map.id == "delve_mine" and view._sorted.size() < filled, "the mine is its own place")
	view.load_map("world")
	check(view.map == first and view._sorted.size() == filled, "the continent is kept, not built again")
	view.free()

func _ladders() -> void:
	# At each height, what a bow or sceptre does a second stays in step with a
	# sword: never more, and never under a third of it.
	var sim := Sim.new(109)
	var p := sim.add_player(1, "Scales")
	var items := DB.table("items")
	for level in [30, 50, 72, 90]:
		set_level(p, ["attack", "strength", "archery", "sorcery"], level)
		var harm := {}
		for style in ["melee", "archery", "sorcery"]:
			var best := ""
			for id in items:
				var d: Dictionary = items[id]
				if d.get("slot", "") != "weapon" or d.get("style", "") != style or d.get("quest", false) or d.get("legendary", false):
					continue
				if style == "melee" and d.family != "longsword":
					continue
				var need: int = int(d.req.get("attack" if style == "melee" else style, 1))
				if need <= level and (best == "" or d.power > items[best].power):
					best = id
			p.equip = {"weapon": best}
			var total := 0
			for i in 20000:
				total += sim._damage(p, level, int(level * 0.6), "melee" if style == "melee" else "sorcery" if style == "sorcery" else "archery")
			harm[style] = float(total) / 20000.0 / float(items[best].speed)
		for style in ["archery", "sorcery"]:
			var share: float = harm[style] / harm.melee
			print("  level %d %s does %d%% of a sword's harm a second" % [level, style, share * 100.0])
			check(share > 0.33 and share < 1.0, "%s at %d is in step with the sword (%d%%)" % [style, level, share * 100.0])

func _conversation() -> void:
	# Everyone has something to talk about, and every topic can be asked and left.
	var sim := Sim.new(113)
	var p := sim.add_player(1, "Talker")
	set_level(p, ["vitality"], 90)
	p.hp = 90
	var talked := {}
	for n in sim.npcs.values():
		if talked.has(n.type) or not DB.table("dialogues").has(n.type):
			continue
		talked[n.type] = true
		var nodes: Dictionary = DB.table("dialogues")[n.type].nodes
		var topics: Array = nodes.hello.options.filter(func(o): return o.get("goto", "").begins_with("topic_"))
		check(not topics.is_empty(), n.type + " has something to say")
		for option in topics:
			var text: String = nodes[option.goto].text
			check(text.length() > 10 and text.length() < 260, "%s: a reply that fits the window" % n.type)

func _fellowship() -> void:
	var sim := Sim.new(127)
	var names := ["Finisher", "Friend", "Toucher", "Watcher"]
	var who: Array = []
	for i in names.size():
		who.append(sim.add_player(i + 1, names[i]))
	var boss := {}
	for n in sim.npcs.values():
		if n.type == "guardian_authority":
			boss = n
	var full := int(DB.table("npcs")[boss.type].hp)
	for p in who:
		p.map_id = boss.map
		p.pos = beside(sim.maps[boss.map], boss.pos)
		p.quests.guardians = {"stage": 0, "kills": 0, "done": false}
	who[0].quests.bounty = {"stage": 0, "kills": 0, "done": true}
	sim._wound(who[0], boss, full / 2)
	sim._wound(who[1], boss, full / 2)
	sim._wound(who[2], boss, 1)
	sim._kill_npc(who[0], boss)
	check(who[0].marks.has("guardian_authority") and who[1].marks.has("guardian_authority"), "a fight won together counts for both")
	check(not who[2].marks.has("guardian_authority") and not who[3].marks.has("guardian_authority"), "a scratch or a look does not")
	check(not boss.has("wounds"), "and it is forgotten afterwards")
	# Quest counts are shared too, but not with someone who has left.
	var rat := {}
	for n in sim.npcs.values():
		if n.type == "giant_rat":
			rat = n
	for p in who:
		p.map_id = rat.map
		p.pos = beside(sim.maps[rat.map], rat.pos)
		p.quests.under_rats = {"stage": 0, "kills": 0, "done": false}
	sim._wound(who[1], rat, 5)
	sim._wound(who[3], rat, 5)
	who[3].map_id = "world"
	sim._kill_npc(who[0], rat)
	check(who[0].quests.under_rats.kills == 1 and who[1].quests.under_rats.kills == 1, "both count the kill")
	check(who[3].quests.under_rats.kills == 0, "one who has gone does not")
	# One who walks away cannot take the fight from the other.
	var knight := {}
	for n in sim.npcs.values():
		if n.type == "corrupted_knight" and n.map == "world":
			knight = n
	for p in who:
		p.map_id = knight.map
		p.pos = beside(sim.maps.world, knight.pos)
		set_level(p, ["vitality"], 99)
		p.hp = 99
		p.retaliate = false
	knight.hp = 20
	knight.target = 1
	sim._wound(who[0], knight, 10)
	sim._wound(who[1], knight, 20)
	who[0].pos = knight.home + Vector2i(30, 0)
	sim._tick_npc(knight)
	check(knight.target == 2 and knight.hp == 20 and knight.has("wounds"), "it turns to the one still there and heals nothing")
	who[1].pos = knight.home + Vector2i(30, 0)
	sim._tick_npc(knight)
	check(knight.target != 2 and knight.hp == int(DB.table("npcs")[knight.type].hp) and not knight.has("wounds"), "with everyone gone it recovers")

func _backups() -> void:
	var path := "user://backup_test.json"
	for suffix in ["", ".bak", ".damaged"]:
		DirAccess.remove_absolute(path + suffix)
	var spoil := func():
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string("{ half a file")
		f.close()
	Store.write(path, {"n": 1}, true)
	check(not FileAccess.file_exists(path + ".bak"), "nothing to keep the first time")
	Store.write(path, {"n": 2}, true)
	check(int(Store.read(path).n) == 2 and int(Store.read(path + ".bak").n) == 1, "the one before is kept")
	spoil.call()
	check(int(Store.read_save(path).get("n", 0)) == 1, "a damaged save falls back to it")
	check(int(Store.read(path).get("n", 0)) == 1 and FileAccess.file_exists(path + ".damaged"), "which is put back, the damaged one set aside")
	spoil.call()
	Store.write(path, {"n": 3}, true)
	check(int(Store.read(path + ".bak").n) == 1, "a damaged file never replaces a good backup")
	spoil.call()
	DirAccess.remove_absolute(path + ".bak")
	check(Store.read_save(path).is_empty() and FileAccess.file_exists(path), "with no backup it is left where it was")
	for suffix in ["", ".bak", ".damaged"]:
		DirAccess.remove_absolute(path + suffix)

func _first_fight() -> void:
	# Someone who has not yet learned to eat should still get through the first
	# quest's fight, nearly always.
	var won := 0
	const TRIES := 40
	for seed_value in TRIES:
		var sim := Sim.new(seed_value)
		var p := sim.add_player(1, "New")
		sim.command(1, {"t": "create", "species": "human"})
		p.quests.stranger = {"stage": 0, "kills": 0, "done": false}
		p.pos = Vector2i(209, 169)
		var died := false
		for t in 900:
			if p.action.is_empty():
				var best := {}
				for n in sim.npcs.values():
					if n.type == "goblin" and n.map == "world" and n.alive and (best.is_empty() or Sim._distance(n.pos, p.pos) < Sim._distance(best.pos, p.pos)):
						best = n
				if not best.is_empty():
					sim.command(1, {"t": "interact", "kind": "npc", "id": best.id, "action": "attack"})
			sim.tick()
			died = died or p.events.any(func(e): return e.t == "msg" and e.text.begins_with("You wake"))
			sim.clear_events()
			if died or p.quests.stranger.kills >= 3:
				break
		if not died and p.quests.stranger.kills >= 3:
			won += 1
	check(won >= TRIES * 9 / 10, "a newcomer who never eats wins the first fight (%d of %d)" % [won, TRIES])

func _bring_way() -> void:
	# The second quest: the marker leads through every stage of the making.
	var sim := Sim.new(1)
	var you := {"quests": {"broken_shrine": {"stage": 0, "kills": 0, "done": false}}, "marks": {}, "lore": {}, "inv": [], "faction": {}, "campaign": "main"}
	var from := sim.region_spawn("greenriver")
	var step := func() -> String: return Wayfinder.step(you, "broken_shrine", "world", from).text
	check(step.call().begins_with("Chop down the oak"), "first the trees: " + step.call())
	you.inv = [["oak_log", 3]]
	check(step.call().begins_with("Mine the bronze"), "then the rock: " + step.call())
	you.inv = [["oak_log", 3], ["bronze_ore", 2]]
	check(step.call().begins_with("Make bronze bar at the furnace"), "then the furnace: " + step.call())
	you.inv = [["oak_log", 3], ["bronze_bar", 1]]
	check(step.call().begins_with("Speak with"), "and then back: " + step.call())
	check(Wayfinder.step(you, "broken_shrine", "world", from).has("pos"), "always with somewhere to go")

func _gait() -> void:
	# Figures keep the pace their tiles were walked at: one a tick, two running.
	var view := WorldView.new()
	for gait in [1, 2]:
		var node := Node3D.new()
		var m := {"node": node, "queue": [], "from": Vector3.ZERO, "t": 0.0, "gait": gait, "face": 0.0}
		for i in gait:
			m.queue.append(Vector3(i + 1, 0, 0))
		var halfway := Sim.TICK / 2.0
		view._advance(m, halfway)
		check(absf(node.position.x - gait * 0.5) < 0.01, "%d tile(s): half way in half a tick (%.2f)" % [gait, node.position.x])
		view._advance(m, halfway)
		check(absf(node.position.x - gait) < 0.01 and m.queue.is_empty(), "and there at the end of it")
		check(absf(m.face - PI / 2.0) < 0.01, "facing the way walked")
		node.free()
	view.free()
	# A walk across open ground goes straight and turns once.
	var map := GameMap.new("world")
	var from := Vector2i(194, 168)
	var to := from + Vector2i(6, 3)
	var path := map.find_path(from, func(t): return t == to, to)
	var turns := 0
	for i in range(1, path.size()):
		var before: Vector2i = path[i - 1] - (from if i == 1 else path[i - 2])
		if path[i] - path[i - 1] != before:
			turns += 1
	check(path.size() == 6 and turns <= 1, "straight, then slanted: %d steps, %d turns" % [path.size(), turns])

func _following() -> void:
	var sim := Sim.new(131)
	var lead := sim.add_player(1, "Lead")
	var tail := sim.add_player(2, "Tail")
	var start := sim.region_spawn("greenriver")
	lead.pos = start
	tail.pos = start
	sim.command(2, {"t": "interact", "kind": "player", "id": 1, "action": "follow"})
	run(sim, 2)
	check(Sim._distance(tail.pos, lead.pos) == 1, "a follower steps out from under")
	sim.command(1, {"t": "walk", "x": start.x + 8, "y": start.y})
	run(sim, 14)
	check(Sim._distance(tail.pos, lead.pos) == 1 and tail.pos != start and tail.action.verb == "follow", "and keeps a step behind")
	sim.command(2, {"t": "walk", "x": start.x, "y": start.y})
	check(tail.action.get("verb", "") != "follow", "until told otherwise")
	sim.command(2, {"t": "interact", "kind": "player", "id": 1, "action": "follow"})
	lead.pos = start + Vector2i(60, 0)
	run(sim, 2)
	check(tail.action.is_empty(), "or they are lost to sight")
	sim.clear_events()
	sim._die(lead)
	check(lead.events.any(func(e): return e.t == "msg" and e.text == "Oh dear, you are dead!"), "death says so")

func _trimming() -> void:
	# Every piece of every metal's plate can be trimmed, at some bench that
	# stands somewhere, and the trim changes nothing but how it looks and sells.
	var items: Dictionary = DB.table("items")
	var made := {}
	var standing := {}
	for map in DB.table("maps").values():
		for o in map.objects:
			standing[o[0]] = true
	for station in DB.table("recipes"):
		for r in DB.table("recipes")[station]:
			if r.skill == "armour_trimming":
				check(standing.has(station), "a %s stands somewhere" % station)
				made[r.output] = true
	var trimmed := 0
	for id in items:
		if not id.ends_with("_trimmed"):
			continue
		trimmed += 1
		var plain: Dictionary = items[id.trim_suffix("_trimmed")]
		check(made.has(id) and items[id].has("edge") and items[id].defence == plain.defence and items[id].req == plain.req and items[id].value > plain.value, "trimmed " + id)
		check(Icons.paint(id).get_data() != Icons.paint(id.trim_suffix("_trimmed")).get_data(), "its picture differs: " + id)
	check(trimmed == 66, "six pieces of eleven metals (%d)" % trimmed)
	# A beginner can make edging and then a trimmed helm.
	var sim := Sim.new(141)
	var p := sim.add_player(1, "Trimmer")
	p.inv.fill(null)
	p.add_item("bronze_bar", 1)
	p.add_item("bronze_head", 1)
	var recipes: Array = DB.table("recipes").trim_bench
	for name in ["Bronze edging x4", "Bronze helm (cream trim)"]:
		p.ui = {"type": "craft", "station": "trim_bench"}
		for i in recipes.size():
			if recipes[i].name == name:
				sim.command(1, {"t": "craft", "index": i})
		run(sim, 2)
	check(p.count("bronze_head_trimmed") == 1 and p.count("bronze_head") == 0 and p.count("bronze_edging") == 2, "edged and trimmed")
	check(p.level("armour_trimming") > 1, "and learnt something (%d)" % p.xp.armour_trimming)
	# The lessons can be walked from first to last.
	var pupil := sim.add_player(2, "Pupil")
	go(sim, pupil, "greenriver", Vector2i(29, 36))
	talk(sim, pupil, "trimmer_oriel", ["About: Edge and Thread", "Teach me."])
	pupil.add_item("bronze_edging", 4)
	talk(sim, pupil, "trimmer_oriel", ["Report: Edge and Thread", "What next?"])
	pupil.add_item("bronze_head_trimmed", 1)
	talk(sim, pupil, "trimmer_oriel", ["Report: Edge and Thread", "Where?"])
	for board in ["pattern_aurelheim", "pattern_ironvale", "pattern_highcrown"]:
		for o in sim.maps.world.objects:
			if o.type == board:
				pupil.pos = o.pos + Vector2i(0, 1)
		use(sim, pupil, board)
		run(sim, 40, func(): return pupil.marks.has(board))
		check(pupil.marks.has(board), "studied " + board)
	go(sim, pupil, "greenriver", Vector2i(29, 36))
	talk(sim, pupil, "trimmer_oriel", ["Report: Edge and Thread", "I will."])
	go(sim, pupil, "artificers_hall", Vector2i(19, 18))
	talk(sim, pupil, "master_ostrec", ["Report: Edge and Thread", "Thank you."])
	check(pupil.quests.trim_lessons.done and pupil.count("bronze_body_trimmed") == 1 and pupil.level("armour_trimming") >= 10,
		"lessons learnt (%d)" % pupil.level("armour_trimming"))
	var old := {"version": 7, "map": "world", "x": 300, "y": 150, "xp": {"attack": 500}}
	var carried := PlayerState.migrate(old)
	check(carried.version == PlayerState.SAVE_VERSION and carried.x == 300, "a version 7 save is not moved again")

func _continents() -> void:
	var sim := Sim.new(151)
	var p := sim.add_player(1, "Voyager")
	set_level(p, Skills.names(), 99)
	var map: GameMap = sim.maps.world
	var lands := {}
	for id in map.def.areas:
		var isle: String = map.def.areas[id].get("isle", "")
		if isle != "":
			lands[isle] = lands.get(isle, 0) + 1
			check(Wayfinder.island_at(sim.region_spawn(id)) == isle, "%s is across the water, on %s" % [id, isle])
	check(lands == {"asterra": 9, "thalmar": 9, "vezzhar": 9, "axiom": 9}, "four continents of nine regions (%s)" % lands)
	# Both can be sailed to from the mainland.
	var moorings := map.objects.filter(func(o): return o.type == "mooring")
	for isle in lands:
		check(moorings.filter(func(o): return Wayfinder.island_at(o.pos) == isle).size() == 2, "two moorings on " + isle)
	# Every tale of both lands can be told to its end, and both ways taken up.
	var tales: Array = DB.table("quests").keys().filter(func(q): return q.get_slice("_", 0) in ["ast", "thl", "vez", "axi"] or q in ["logos_rite", "current_rite", "faces_rite", "calculation_rite"])
	check(tales.size() == 32, "thirty-two quests (%d)" % tales.size())
	var told := {}
	while told.size() < tales.size():
		var before := told.size()
		for q in tales:
			var def: Dictionary = DB.table("quests")[q]
			if told.has(q) or not Wayfinder.needs(def).all(func(r): return told.has(r)):
				continue
			p.inv.fill(null)
			sim.command(1, {"t": "close"})
			for n in sim.npcs.values():
				if n.type == def.giver:
					p.map_id = n.map
					p.pos = beside(sim.maps[n.map], n.pos)
			talk(sim, p, def.giver, ["About: " + def.name, def.accept])
			finish(sim, p, q)
			check(p.quests[q].done, "finished " + q)
			told[q] = true
		check(told.size() > before, "no quest waits on one that cannot be had")
		if told.size() == before:
			break
	for way in ["logos", "current"]:
		var shrine: Dictionary = map.objects.filter(func(o): return o.type == "shrine_of_" + way)[0]
		sim.command(1, {"t": "close"})
		p.map_id = "world"
		p.pos = beside(map, shrine.pos)
		sim.command(1, {"t": "interact", "kind": "object", "id": shrine.id})
		run(sim, 3)
		sim.command(1, {"t": "faith", "id": way})
		check(p.faith == way, "takes up " + way)
	# A held key runs you there once, without setting the orb.
	p.run = false
	p.energy = 100
	var from := sim.region_spawn("greenriver")
	p.map_id = "world"
	p.pos = from
	sim.command(1, {"t": "walk", "x": from.x + 6, "y": from.y})
	sim.command(1, {"t": "dash"})
	sim.tick()
	check(p.steps.size() == 2 and not p.run, "two tiles a tick, this once")
	sim.command(1, {"t": "walk", "x": from.x, "y": from.y})
	sim.tick()
	check(p.steps.size() == 1, "and walking again after")

func _knights() -> void:
	var sim := Sim.new(157)
	var p := sim.add_player(1, "Squire")
	set_level(p, Skills.names(), 99)
	var faiths := DB.table("faiths")
	var map: GameMap = sim.maps.world
	check(faiths.size() == 8, "eight religions and schools")
	for faith in faiths:
		var order: String = "order_" + faith
		var vigil: String = faith + "_vigil"
		var def: Dictionary = DB.table("quests")[vigil]
		check(DB.table("factions")[order].knights == faith and def.faith == faith, faith + " has its knighthood")
		for n in sim.npcs.values():
			if n.type == def.giver:
				p.map_id = n.map
				p.pos = beside(map, n.pos)
		# Nothing is offered to the unsworn.
		p.faith = ""
		sim.command(1, {"t": "close"})
		sim.command(1, {"t": "interact", "kind": "npc", "id": npc_id(sim, def.giver), "action": "talk"})
		run(sim, 80, func(): return p.ui.type == "dialogue")
		check(p.ui.type == "dialogue" and not p.ui.options.any(func(o): return o.text.begins_with("About: " + def.name)), faith + " takes no stranger")
		p.faith = faith
		p.inv.fill(null)
		for q in [vigil, faith + "_trial", faith + "_accolade"]:
			sim.command(1, {"t": "close"})
			for n in sim.npcs.values():
				if n.type == def.giver:
					p.map_id = n.map
					p.pos = beside(map, n.pos)
			var quest: Dictionary = DB.table("quests")[q]
			talk(sim, p, def.giver, ["About: " + quest.name, quest.accept])
			finish(sim, p, q)
			check(p.quests[q].done, "finished " + q)
		for piece in ["head", "body", "legs", "shield", "cape"]:
			var id := "%s_%s" % [order, piece]
			check(p.count(id) == 1, "was given " + id)
		check(Sim.rank_of(order, p.faction[order]) == "Knight", "%s knights (%d)" % [faith, p.faction[order]])

func _hub() -> void:
	var sim := Sim.new(163)
	var p := sim.add_player(1, "Homing")
	var map: GameMap = sim.maps.world
	check(p.count(PlayerState.BOOK) == 1, "a new traveller has the book")
	var home := sim.hearth()
	check(map.walkable(home) and sim.place_name("world", home) == DB.table("maps").world.areas.aurelheim.name, "the hearth is in the capital")
	# Everything a traveller wants is a short walk from it.
	var near := {}
	for o in map.objects:
		if Sim._distance(o.pos, home) <= 30:
			near[o.type] = true
	for type in ["hearthstone", "bank", "range", "furnace", "anvil", "workbench", "loom", "cauldron", "altar", "prayer_altar", "spring", "trim_bench"]:
		check(near.has(type), "the capital has a %s" % type)
	var slot := func() -> int:
		for i in p.INV_SIZE:
			if p.inv[i] != null and p.inv[i][0] == PlayerState.BOOK:
				return i
		return -1
	# Reading takes a moment, from anywhere, and then the book is spent.
	var from := sim.region_spawn("greenriver")
	p.pos = from
	sim.command(1, {"t": "item", "slot": slot.call(), "action": "read"})
	run(sim, 2)
	check(p.pos == from and p.action.kind == "recall", "not at once")
	run(sim, Sim.READING)
	check(p.pos == home and p.recall > PlayerState.RECHARGE - 10, "home")
	p.pos = from
	sim.command(1, {"t": "item", "slot": slot.call(), "action": "read"})
	run(sim, Sim.READING + 1)
	check(p.pos == from, "not again until it has recharged")
	p.recall = 1
	sim.tick()
	check(p.recall == 0, "it recharges")
	# A blow, or a step, loses the place.
	sim.command(1, {"t": "item", "slot": slot.call(), "action": "read"})
	sim.tick()
	p.hp -= 3
	run(sim, Sim.READING + 1)
	check(p.pos == from and p.recall == 0, "a blow loses the place")
	sim.command(1, {"t": "item", "slot": slot.call(), "action": "read"})
	sim.command(1, {"t": "walk", "x": from.x + 3, "y": from.y})
	run(sim, Sim.READING + 3)
	check(p.pos != home and p.recall == 0, "so does walking off")
	# It works from underground and from a boat.
	go(sim, p, "glowcave")
	sim.command(1, {"t": "item", "slot": slot.call(), "action": "read"})
	run(sim, Sim.READING + 1)
	check(p.map_id == "world" and p.pos == home, "home from a cave")
	# It cannot be thrown away, and an old save is given one.
	sim.command(1, {"t": "item", "slot": slot.call(), "action": "drop"})
	check(p.count(PlayerState.BOOK) == 1, "kept")
	sim._die(p)
	check(p.count(PlayerState.BOOK) == 1, "even through death")
	var old := p.to_save()
	old.version = 8
	old.inv = []
	old.bank = {}
	old.erase("recall")
	var back := Sim.new(163).add_player(1, "Old", old)
	check(back.count(PlayerState.BOOK) == 1 and back.recall == 0, "an old save is given the book, charged")
	var again := p.to_save()
	again.recall = 500
	check(Sim.new(163).add_player(1, "Out", again).recall == 500, "logging out does not recharge it")

func _marker() -> void:
	# What is underground on a continent is still across the sea.
	var sim := Sim.new(167)
	var map: GameMap = sim.maps.world
	var you := {"quests": {"ast_glass": {"stage": 0, "kills": 0, "done": false}}, "marks": {"boat": "yes"}, "lore": {}, "inv": [], "bank": {},
		"faction": {}, "campaign": "main", "aboard": false}
	var home := sim.hearth()
	var to := Wayfinder.step(you, "ast_glass", "world", home)
	check(to.text.ends_with("(by boat)") and Wayfinder.island_at(to.pos) == "", "first to a mainland mooring (%s)" % to.text)
	you.aboard = true
	to = Wayfinder.step(you, "ast_glass", "world", to.pos)
	check(Wayfinder.island_at(to.pos) == "asterra", "then across to the land the cave is in (%s)" % to.text)
	you.aboard = false
	to = Wayfinder.step(you, "ast_glass", "world", sim.region_spawn("ast_clearwater"))
	check(to.map == "glass_caves", "and once there, on to the cave, not back to the boat (%s)" % to.text)
	# The marker holds still while a boat is under way, and does not send you
	# over the water for what grows on this side of it.
	you.quests = {"ember_rite": {"stage": 1, "kills": 0, "done": false}}
	to = Wayfinder.step(you, "ember_rite", "world", sim.region_spawn("greenriver"))
	check(to.text.begins_with("Chop") and Wayfinder.island_at(to.pos) == "", "oak from this shore")
	you.aboard = true
	var choices := {}
	for o in map.objects:
		if o.type == "mooring":
			for d in [Vector2i(0, 0), Vector2i(30, -40), Vector2i(-50, 20)]:
				choices[Wayfinder.step(you, "ember_rite", "world", (o.pos + d).clamp(Vector2i.ONE, map.size - Vector2i(2, 2))).pos] = true
	check(choices.size() == 1, "one heading from anywhere at sea (%d)" % choices.size())
	# A step that needs a thing from another quest, or a door another quest
	# holds shut, points there first.
	var short := {"quests": {"covenant": {"stage": 0, "kills": 0, "done": false}, "journey": {"stage": 0, "kills": 0, "done": true}},
		"marks": {}, "lore": {}, "inv": [], "bank": {}, "faction": {}, "campaign": "main", "aboard": false}
	var first := Wayfinder.step(short, "covenant", "world", home)
	check(first.text.begins_with("First, %s:" % DB.table("quests").emerald_king.name), "the missing seal (%s)" % first.text)
	short.quests = {"tale_sapphire_crown_2": {"stage": 0, "kills": 0, "done": false}}
	first = Wayfinder.step(short, "tale_sapphire_crown_2", "world", home)
	check(first.text.begins_with("First, "), "the barred door (%s)" % first.text)
	# Someone waiting on a story errand can still be asked about everything
	# else: a traveller who had taken the Covenant without both seals was once
	# shut out of the quest that gives the second.
	var p := sim.add_player(1, "Envoy")
	p.created = true
	p.quests = {"journey": {"stage": 0, "kills": 0, "done": true}, "sapphire_throne": {"stage": 0, "kills": 0, "done": true},
		"covenant": {"stage": 0, "kills": 0, "done": false}}
	var reed: int = npc_id(sim, "moshe_reed")
	p.map_id = sim.npcs[reed].map
	p.pos = beside(sim.maps[p.map_id], sim.npcs[reed].pos)
	talk(sim, p, "moshe_reed", ["Something else.", "About: " + DB.table("quests").emerald_king.name])
	check(p.ui.type == "dialogue", "the Emerald King's quest can still be taken")
	sim.command(1, {"t": "close"})
	for tree in DB.table("dialogues").values():
		for entry in tree.entry:
			if entry.node.ends_with("_wait"):
				check(tree.nodes[entry.node].options.any(func(o): return o.get("goto", "") == "hello"), "a way back from " + entry.node)
	# No errand asks for more than a pack will hold.
	for id in DB.table("quests"):
		for stage in DB.table("quests")[id].stages:
			var slots := 0
			for item in stage.get("bring", {}):
				slots += 1 if DB.stackable(item) else int(stage.bring[item])
			check(slots <= 20, "%s fits in the pack (%d)" % [id, slots])

func _rewards() -> void:
	var sim := Sim.new(173)
	var p := sim.add_player(1, "Grinder")
	set_level(p, Skills.names(), 60)
	p.hp = 60
	var map: GameMap = sim.maps.world
	var objects := DB.table("objects")
	# No training ground is a long haul from a bank.
	var banks := map.objects.filter(func(o): return o.type == "bank")
	var worst := 0
	for o in map.objects:
		if objects[o.type].kind in ["resource", "practice"] and not objects[o.type].get("afloat", false):
			var near := 999
			for b in banks:
				near = mini(near, Sim._distance(o.pos, b.pos))
			worst = maxi(worst, near)
	check(worst <= 36, "a bank within reach of every spot (%d)" % worst)
	# The square has what a capital should.
	var home := sim.hearth()
	var stalls := 0
	for n in sim.npcs.values():
		if n.type.begins_with("stall_") and Sim._distance(n.pos, home) <= 30:
			stalls += 1
	check(stalls == 4, "four stalls about the square (%d)" % stalls)
	check(map.objects.filter(func(o): return o.type == "bank" and Sim._distance(o.pos, home) <= 16).size() >= 3, "a row of booths")
	# A gate opens once its land has been walked.
	var gate: Dictionary = map.objects.filter(func(o): return o.type == "gate_asterra")[0]
	var use_gate := func():
		p.map_id = "world"
		p.pos = beside(map, gate.pos)
		sim.command(1, {"t": "interact", "kind": "object", "id": gate.id})
		run(sim, 3)
	use_gate.call()
	check(Wayfinder.island_at(p.pos) == "", "shut to the untravelled")
	p.pos = sim.region_spawn("ast_clearwater")
	sim.tick()
	check(p.marks.has("seen:asterra"), "landfall is remembered")
	use_gate.call()
	check(p.pos == sim.region_spawn("ast_clearwater"), "and the gate opens")
	# Guilds want the skill, and then hold banks and richer ground.
	for door in ["delve_door", "angle_door", "grove_gate"]:
		check(int(objects[door].require.skill[1]) == 60 and sim.maps[objects[door].dest].objects.any(func(o): return o.type == "bank"), door)
	# Work turns up rare things, and each opens into something.
	p.inv.fill(null)
	var finds := 0
	for i in 40:
		for item in ["bird_nest", "sunken_casket", "seed_pouch"]:
			p.inv.fill(null)
			p.add_item(item, 1)
			sim.command(1, {"t": "item", "slot": 0, "action": "open"})
			finds += 1 if p.count(item) == 0 and p.inv.any(func(s): return s != null) else 0
	check(finds == 120, "every find holds something (%d)" % finds)
	p.inv.fill(null)
	p.add_item("pickaxe", 1)
	var rock: Dictionary = map.objects.filter(func(o): return o.type == "bronze_rock")[0]
	p.map_id = "world"
	p.pos = beside(map, rock.pos)
	var gems := 0
	for i in 4000:
		if p.action.is_empty():
			sim.command(1, {"t": "interact", "kind": "object", "id": rock.id})
		sim.tick()
		for k in p.INV_SIZE:
			if p.inv[k] != null and p.inv[k][0] != "pickaxe":
				gems += 1 if p.inv[k][0].begins_with("uncut_") else 0
				p.inv[k] = null
		sim.clear_events()
	check(gems >= 1 and gems <= 25, "a gem now and then, not often (%d)" % gems)
	# A hunt: given, counted, paid, and its points spent.
	sim._give_hunt(p)
	var foe: String = p.hunt.foe
	var total: int = p.hunt.total
	var level := int(DB.table("npcs")[foe].level)
	check(total >= 12 and total <= 30 and level <= p.combat_level() + 4, "quarry to suit (%s %d)" % [foe, level])
	var again: Dictionary = p.hunt.duplicate()
	sim._give_hunt(p)
	check(p.hunt == again, "one hunt at a time")
	for i in total:
		sim._hunted(p, foe)
	check(p.hunt.is_empty() and p.hunts_done == 1 and p.hunt_points == 3 + level / 12, "paid in points (%d)" % p.hunt_points)
	p.hunt_points = 100
	p.inv.fill(null)
	sim._redeem(p, "hunter_cape", 25)
	check(p.count("hunter_cape") == 1 and p.hunt_points == 75, "points buy the cloak")
	sim._redeem(p, "hunter_body", 999)
	check(p.count("hunter_body") == 0, "and no more than they are worth")
	sim._give_hunt(p)
	var back := Sim.new(173).add_player(1, "Again", p.to_save())
	check(back.hunt == p.hunt and back.hunt_points == 75 and back.hunts_done == 1, "a hunt survives a save")
	talk(sim, p, "huntmaster", ["Spend my hunt points.", "A sunken casket"])
	check(p.count("sunken_casket") == 1, "bought at the huntmaster's")

func _specials() -> void:
	var sim := Sim.new(179)
	var p := sim.add_player(1, "Duelist")
	set_level(p, Skills.names(), 60)
	p.hp = 60
	var names := {}
	for id in ["mithralite_dagger", "mithralite_longsword", "mithralite_warhammer", "yew_longbow", "pilgrim_scepter"]:
		var move := Sim.special_of(DB.item(id))
		names[move.name] = true
		check(move.cost > 0 and move.cost <= 50, "%s can be afforded twice over" % move.name)
	check(names.size() == 5, "each kind of weapon has its own (%s)" % [names.keys()])
	p.equip.weapon = "mithralite_dagger"
	var foe: Dictionary = {}
	for n in sim.npcs.values():
		if n.type == "rock_golem" and foe.is_empty():
			foe = n
	p.map_id = foe.map
	p.pos = beside(sim.maps[foe.map], foe.pos)
	sim.command(1, {"t": "special"})
	check(p.special_armed and p.special == 100, "made ready, not yet spent")
	sim.command(1, {"t": "interact", "kind": "npc", "id": foe.id, "action": "attack"})
	var hits := 0
	for i in 20:
		sim.tick()
		hits = p.events.filter(func(e): return e.t == "hit" and Vector2i(e.fx, e.fy) == p.pos).size()
		sim.clear_events()
		if hits:
			break
	check(hits == 2 and p.special == 60 and not p.special_armed, "two blows for two fifths (%d, %d)" % [hits, p.special])
	p.action = {}
	p.special = 20
	sim.command(1, {"t": "special"})
	check(not p.special_armed, "not without the energy")
	for i in Sim.SPECIAL_EVERY * 9:
		p.hp = 60
		sim.tick()
	check(p.special == 100, "it comes back, and stops at full (%d)" % p.special)
	p.special = 30
	check(Sim.new(179).add_player(1, "Again", p.to_save()).special == 30, "logging out does not refill it")
	# The marker leads to the quarry, and by boat when it is over the water.
	var you := {"hunt": {"foe": "ash_hound", "left": 4, "total": 9}, "marks": {"boat": "yes"}, "aboard": false, "quests": {}}
	var to := Wayfinder.hunt(you, "world", sim.hearth())
	check(to.text.contains("4 left") and to.text.ends_with("(by boat)"), "led to the mooring (%s)" % to.text)
	check(Wayfinder.hunt({"hunt": {}}, "world", sim.hearth()).is_empty(), "and nowhere with no hunt")
	check(Guide.unlocks("mining").any(func(e): return e[0] == 60 and e[1].contains("Delvers")), "the guide names the guild")

func _trails() -> void:
	var sim := Sim.new(181)
	var map: GameMap = sim.maps.world
	# Every place a riddle names can be walked to and dug at, and every person
	# it names is somewhere to be spoken with.
	var seen := {}
	var queue: Array[Vector2i] = [map.spawn]
	for region in map.def.areas:
		if map.def.areas[region].get("island", false):
			queue.append(sim.region_spawn(region))
	for t in queue:
		seen[t] = true
	var head := 0
	while head < queue.size():
		for dir in GameMap.DIRS:
			var next: Vector2i = queue[head] + dir
			if not seen.has(next) and map.can_step(queue[head], next):
				seen[next] = true
				queue.append(next)
		head += 1
	for tier in DB.table("clues"):
		for step in DB.table("clues")[tier].steps:
			if step.kind == "talk":
				check(sim.npcs.values().any(func(n): return n.type == step.who), "someone to speak with: " + step.who)
				continue
			var open := false
			for spot in step.spots:
				var reach := int(step.reach)
				for x in range(-reach, reach + 1):
					for y in range(-reach, reach + 1):
						open = open or seen.has(Vector2i(int(spot[0]) + x, int(spot[1]) + y))
			check(open, "ground to dig: " + step.text)
	# A trail of each length can be followed to its end.
	var p := sim.add_player(1, "Seeker")
	set_level(p, Skills.names(), 90)
	p.hp = 90
	for scroll in ["clue_near", "clue_far"]:
		for round_of in 6:
			p.inv.fill(null)
			p.add_item(scroll, 1)
			var steps := 0
			while p.count(scroll) > 0 and steps < 8:
				var step: Dictionary = sim._clue_step(p, scroll)
				if step.kind == "dig":
					p.map_id = "world"
					p.aboard = false
					var spot := Vector2i(int(step.spots[0][0]), int(step.spots[0][1]))
					p.pos = spot + Vector2i(60, 0)
					sim.command(1, {"t": "item", "slot": 0, "action": "dig"})
					check(p.clues[scroll].at == steps, "nothing far from the place")
					p.pos = spot + Vector2i(int(step.reach), 0)
					sim.command(1, {"t": "item", "slot": 0, "action": "dig"})
				else:
					sim.command(1, {"t": "close"})
					for n in sim.npcs.values():
						if n.type == step.who:
							p.map_id = n.map
							p.aboard = false
							p.pos = beside(sim.maps[n.map], n.pos)
					talk(sim, p, step.who, [])
				steps += 1
			var casket: String = "trail_casket_" + DB.item(scroll).clue
			check(steps == int(DB.table("clues")[DB.item(scroll).clue].count) and p.count(casket) == 1, "%s ends in a casket (%d steps)" % [scroll, steps])
			p.inv.fill(null)
			p.add_item(casket, 1)
			sim.command(1, {"t": "item", "slot": 0, "action": "open"})
			check(p.count(casket) == 0 and p.inv.any(func(s): return s != null), "the casket holds something")
	check(p.trails == 12, "trails are counted")
	p.inv.fill(null)
	p.add_item("clue_far", 1)
	sim.command(1, {"t": "item", "slot": 0, "action": "read"})
	var back := Sim.new(181).add_player(1, "Again", p.to_save())
	check(back.clues == p.clues and back.trails == 12, "a trail survives a save")
	# Scrolls fall now and then, one of a kind at a time.
	p.inv.fill(null)
	p.clues.clear()
	var foe: Dictionary = sim.npcs.values().filter(func(n): return n.type == "hill_troll")[0]
	var fallen := func() -> int:
		return sim.ground.values().filter(func(g): return g.item == "clue_near").size()
	var before: int = fallen.call()
	for i in 700:
		sim._maybe_clue(p, foe, 20)
	var got: int = fallen.call() - before
	check(got >= 3 and got <= 25, "now and then (%d in 700)" % got)

func _diaries() -> void:
	var sim := Sim.new(191)
	var p := sim.add_player(1, "Chronicler")
	p.created = true
	var diaries := DB.table("diaries")
	check(Diary.order()[0] == "amenthara" and diaries.size() == 6, "six diaries, the home land first")
	for key in Diary.order():
		var diary: Dictionary = diaries[key]
		p.inv.fill(null)
		# All but the last task done earns nothing.
		for i in diary.tasks.size():
			check(not p.marks.has("diary:" + key), "not before the last of %s" % key)
			var task: Array = diary.tasks[i]
			match task[1]:
				"level":
					check(task[2] in Skills.names(), "a real skill: " + task[2])
					p.xp[task[2]] = maxi(p.xp[task[2]], Skills.xp_for_level(int(task[3])))
				"quest":
					p.quests[task[2]] = {"stage": 0, "kills": 0, "done": true}
				"mark":
					p.marks[task[2]] = "found"
				"slew":
					var foe: Array = sim.npcs.values().filter(func(n): return n.type == task[2])
					check(not foe.is_empty(), "there to be slain: " + task[2])
					sim._kill_npc(p, foe[0])
					foe[0].alive = false
					if not p.marks.has("slew:" + str(task[2])):
						sim._kill_npc(p, foe[0])  # one stands up again
				"trails":
					p.trails = int(task[2])
				"hunts":
					p.hunts_done = int(task[2])
			for t in Sim.DIARY_EVERY:
				p.hp = p.level("vitality")
				sim.tick()
		check(p.marks.has("diary:" + key) and p.count(diary.cloak) == 1, "the %s diary is rewarded" % key)
	var had: int = p.count("copper_coin")
	for t in Sim.DIARY_EVERY * 3:
		sim.tick()
	check(p.count("copper_coin") == had, "and only once")
	var back := Sim.new(191).add_player(1, "Again", p.to_save())
	check(back.marks.has("diary:axiom") and back.marks.has("slew:null_throne"), "what was done is remembered")

func _manners() -> void:
	var sim := Sim.new(193)
	var a := sim.add_player(1, "Bower")
	var b := sim.add_player(2, "Watcher")
	a.created = true
	a.pos = sim.region_spawn("greenriver")
	b.pos = a.pos
	sim.clear_events()
	sim.command(1, {"t": "emote", "id": "bow"})
	check(b.events.any(func(e): return e.t == "emote" and e.name == "bow" and e.pid == 1), "a bow is seen by others")
	sim.clear_events()
	sim.command(1, {"t": "emote", "id": "wave"})
	check(b.events.is_empty(), "not one on top of another")
	run(sim, Sim.EMOTE_WAIT)
	sim.command(1, {"t": "emote", "id": "somersault"})
	sim.command(1, {"t": "emote", "id": 7})
	check(a.emote_cooldown == 0, "only the gestures there are")
	# Every gesture moves something.
	for id in Sim.EMOTES:
		var pose := {"arm_l": Vector3.ZERO, "arm_r": Vector3.ZERO, "leg_l": Vector3.ZERO, "leg_r": Vector3.ZERO}
		var moved := false
		for u in [0.3, 0.7, 1.1]:
			WorldView.emote_pose(id, u, pose)
			moved = moved or pose.values().any(func(v): return v.length() > 0.01)
		check(moved, "gesture " + id)
	# Somewhere new unlocks its tune, once.
	sim.tick()
	check(a.marks.has("music:greenriver"), "the village's tune")
	a.pos = sim.region_spawn("aurelheim")
	sim.clear_events()
	sim.tick()
	check(a.marks.has("music:aurelheim") and a.events.any(func(e): return e.t == "msg" and e.text.contains("music track")), "and the capital's")
	var tracks := GameAudio.tracks()
	check(tracks.size() == GameAudio.THEMES.size(), "every tune has a name (%d of %d)" % [tracks.size(), GameAudio.THEMES.size()])
	# A level is seen by those standing by.
	sim.clear_events()
	a.pos = b.pos
	a.gain("mining", 100000)
	sim.tick()
	check(b.events.any(func(e): return e.t == "fireworks" and e.pid == 1), "fireworks")
	# The menu: a row for each choice, and picking does it.
	var menu := ChooseMenu.new()
	var done := []
	menu.entries = [["Attack Goblin", func(): done.append(1), "Attack", "Goblin", Color.YELLOW], ["Cancel", func(): pass]]
	menu.size = Vector2(120, ChooseMenu.HEAD + ChooseMenu.ROW * 2 + 4)
	check(menu.row_at(Vector2(10, 5)) == -1 and menu.row_at(Vector2(10, ChooseMenu.HEAD + 3)) == 0 and menu.row_at(Vector2(10, ChooseMenu.HEAD + ChooseMenu.ROW + 3)) == 1, "rows")
	menu.pick(0)
	menu.pick(-1)
	check(done == [1] and not menu.visible, "chosen once, and gone")
	menu.free()

func _fires() -> void:
	var sim := Sim.new(197)
	var p := sim.add_player(1, "Stoker")
	p.created = true
	p.pos = sim.region_spawn("greenriver")
	check(p.count("tinderbox") == 1, "a new traveller has a tinderbox")
	p.inv.fill(null)
	p.add_item("tinderbox", 1)
	p.add_item("logs", 1)
	p.add_item("yew_log", 1)
	p.add_item("raw_trout", 1)
	sim.command(1, {"t": "use", "a": 0, "b": 2})
	check(p.action.is_empty(), "yew is beyond a beginner")
	sim.command(1, {"t": "use", "a": 0, "b": 3})
	check(p.action.is_empty() and sim.fires.is_empty(), "nothing to be made of a fish and a tinderbox")
	sim.command(1, {"t": "use", "a": -4, "b": 99})
	var at := p.pos
	sim.command(1, {"t": "use", "a": 1, "b": 0})  # either way round
	run(sim, 40, func(): return not sim.fires.is_empty())
	check(sim.fires.size() == 1 and p.count("logs") == 0, "lit")
	var fire: Dictionary = sim.fires.values()[0]
	check(fire.pos == at and p.pos == at + Vector2i(-1, 0), "and stepped back from, to the west")
	check(p.level("firemaking") == 2 and p.xp.firemaking == 40, "and learnt from")
	check(sim.snapshot(1).fires.size() == 1, "seen")
	sim.command(1, {"t": "fire", "id": fire.id})
	run(sim, 2)
	check(p.ui.type == "craft" and p.ui.station == "range", "something to cook on")
	var trout := -1
	var list: Array = DB.table("recipes").range
	for i in list.size():
		if list[i].inputs.has("raw_trout"):
			trout = i
	sim.command(1, {"t": "craft", "index": trout})
	run(sim, 3)
	check(p.count("raw_trout") == 0, "and the fish is cooked, or burnt")
	run(sim, Sim.FIRE_TICKS + 70)
	check(sim.fires.is_empty(), "the fire goes out")
	sim.command(1, {"t": "fire", "id": fire.id})
	check(p.action.get("kind", "") != "fire", "and cannot be cooked on after")

func _outdoors() -> void:
	var sim := Sim.new(199)
	var p := sim.add_player(1, "Forester")
	p.created = true
	var map: GameMap = sim.maps.world
	# Every tree of the scenery is a tree that can be cut.
	var trees := map.props.filter(func(t): return map.tree_at(t) != "")
	check(trees.size() > 2000, "trees across the world (%d)" % trees.size())
	var tree := Vector2i(-1, -1)
	var home := sim.region_spawn("greenriver")
	for t in trees:
		if Sim._distance(t, home) < 30 and GameMap.DIRS.slice(0, 4).any(func(d): return map.walkable(t + d)):
			tree = t
			break
	check(tree.x >= 0, "one near the village")
	p.map_id = "world"
	p.pos = beside(map, tree)
	p.inv.fill(null)
	sim.command(1, {"t": "chop", "x": tree.x, "y": tree.y})
	run(sim, 4)
	check(p.count("logs") == 0 and p.action.is_empty(), "not without a hatchet")
	p.add_item("hatchet", 1)
	p.pos = beside(map, tree)
	sim.command(1, {"t": "chop", "x": tree.x, "y": tree.y})
	run(sim, 60, func(): return p.count("logs") > 0)
	check(p.count("logs") == 1 and p.xp.woodcutting == Sim.TREE_XP, "logs from it")
	check(sim.snapshot(1).felled.has(tree) and p.action.is_empty(), "and down it comes")
	sim.command(1, {"t": "chop", "x": tree.x, "y": tree.y})
	check(p.action.is_empty(), "a stump cannot be chopped")
	sim.command(1, {"t": "chop", "x": -5, "y": 99999})
	run(sim, 80)
	check(sim.snapshot(1).felled.is_empty(), "it grows again")
	for type in ["willow_tree", "maple_tree", "spot_shallows", "spot_river", "spot_sea"]:
		check(map.objects.any(func(o): return o.type == type), "there is a " + type)
	# Each method of fishing wants its tool, its bait and its level.
	var fish := func(type: String, verb: String, ticks: int) -> Array:
		var spot: Dictionary = {}
		for o in map.objects:
			if o.type == type and GameMap.DIRS.slice(0, 4).any(func(d): return map.walkable(o.pos + d)) and not sim.spot_quiet(o.id):
				spot = o
				break
		p.pos = beside(map, spot.pos)
		p.ui = {"type": ""}
		sim.command(1, {"t": "interact", "kind": "object", "id": spot.id, "action": verb})
		run(sim, ticks)
		return p.inv.filter(func(s): return s != null and s[0].begins_with("raw_")).map(func(s): return s[0])
	set_level(p, ["fishing"], 60)
	for case in [["spot_shallows", "Net", "fishing_net", "", ["raw_shrimp"]], ["spot_shallows", "Bait", "fishing_rod", "fishing_bait", ["raw_sardine", "raw_herring"]],
			["spot_river", "Lure", "fly_rod", "feather", ["raw_trout", "raw_salmon"]], ["spot_river", "Bait", "fishing_rod", "fishing_bait", ["raw_pike"]],
			["spot_sea", "Cage", "lobster_pot", "", ["raw_lobster"]], ["spot_sea", "Harpoon", "harpoon", "", ["raw_tuna", "raw_swordfish"]]]:
		p.inv.fill(null)
		check((fish.call(case[0], case[1], 20) as Array).is_empty(), "%s: nothing without the tool" % case[1])
		p.add_item(case[2], 1)
		if case[3] != "":
			check((fish.call(case[0], case[1], 20) as Array).is_empty(), "%s: nothing without bait" % case[1])
			p.add_item(case[3], 200)
		var caught: Array = fish.call(case[0], case[1], 70)
		check(caught.size() >= 2 and caught.all(func(c): return c in case[4]), "%s catches %s" % [case[1], caught])
		if case[3] != "":
			check(p.count(case[3]) < 200, "%s uses bait" % case[1])
	p.inv.fill(null)
	p.add_item("fly_rod", 1)
	p.add_item("feather", 50)
	p.xp.fishing = 0
	check((fish.call("spot_river", "Lure", 40) as Array).is_empty(), "not below the level")
	var quiet := map.objects.filter(func(o): return o.type.begins_with("spot_") and sim.spot_quiet(o.id))
	check(not quiet.is_empty(), "some spots are quiet")
	sim.tick_count += Sim.SPOT_TURN
	check(not sim.spot_quiet(quiet[0].id), "and the fish move about")

func _tools() -> void:
	var sim := Sim.new(211)
	var p := sim.add_player(1, "Hewer")
	p.inv.fill(null)
	check(sim.tool_edge(p, "hatchet") < 0.0, "nothing to cut with")
	p.add_item("hatchet", 1)
	check(sim.tool_edge(p, "hatchet") == 0.0 and sim.tool_edge(p, "pickaxe") < 0.0, "a plain hatchet")
	p.add_item("celestial_hatchet", 1)
	p.add_item("iron_hatchet", 1)
	check(sim.tool_edge(p, "hatchet") == 0.0, "nothing better until the skill is there")
	set_level(p, ["woodcutting"], 6)
	var iron: float = sim.tool_edge(p, "hatchet")
	set_level(p, ["woodcutting"], 65)
	check(iron > 0.0 and sim.tool_edge(p, "hatchet") > iron, "the best that can be used counts")
	# A keener hatchet fells more in the same time.
	var map: GameMap = sim.maps.world
	var home := sim.region_spawn("greenriver")
	var trees := map.props.filter(func(t): return map.tree_at(t) != "" and Sim._distance(t, home) < 45 and GameMap.DIRS.slice(0, 4).any(func(d): return map.walkable(t + d)))
	check(trees.size() > 10, "trees enough")
	var count := func(axe: String) -> int:
		p.inv.fill(null)
		p.add_item(axe, 1)
		set_level(p, ["woodcutting"], 65)
		sim.rng.seed = 5
		var ticks := 0
		for i in 12:
			sim.felled.clear()
			p.map_id = "world"
			p.pos = beside(map, trees[i])
			p.action = {"kind": "chop", "pos": trees[i]}
			while not p.action.is_empty() and ticks < 2000:
				sim.tick()
				sim.clear_events()
				ticks += 1
		return ticks
	var slow: int = count.call("hatchet")
	var fast: int = count.call("celestial_hatchet")
	check(fast <= slow, "quicker with the better one (%d against %d ticks)" % [fast, slow])
	for id in ["iron_pickaxe", "steel_hatchet", "celestial_pickaxe"]:
		check(DB.table("recipes").anvil.any(func(r): return r.output == id), "smithed: " + id)

func _make_some() -> void:
	var sim := Sim.new(311)
	var p := sim.add_player(1, "Maker")
	set_level(p, ["smithing"], 99)
	var list: Array = DB.table("recipes").anvil
	var at := -1
	for i in list.size():
		if list[i].output == "iron_hatchet":
			at = i
	var make := func(qty) -> int:
		p.inv.fill(null)
		for i in 10:
			p.add_item("iron_bar", 1)
		p.ui = {"type": "craft", "station": "anvil"}
		var c := {"t": "craft", "index": at}
		if qty != null:
			c.qty = qty
		sim.command(1, c)
		for t in 40:
			sim.tick()
			sim.clear_events()
		return p.count("iron_hatchet")
	check(make.call(2) == 2 and p.action.is_empty(), "made just the two")
	check(make.call(null) == 5, "without a number, all the bars allow")
	check(make.call(-4) == 1, "a silly number makes one")

func _remarks() -> void:
	for table in ["items", "npcs", "objects"]:
		for id in DB.table(table):
			var line: String = DB.table(table)[id].get("examine", "")
			check(line.ends_with(".") and line.length() < 90 and not "{" in line, "%s %s has a remark: %s" % [table, id, line])
	for kind in GameMap.TREES:
		check(load("res://src/client/client.gd").TREE_REMARKS.has(kind), "a remark for the " + kind)

func _guides() -> void:
	var says := func(skill: String, level: int, part: String) -> bool:
		return Guide.unlocks(skill).any(func(e): return e[0] == level and e[1].contains(part))
	check(says.call("fishing", 20, "Lure") and says.call("fishing", 30, "salmon"), "the guide lists what a fly rod brings up")
	check(says.call("fishing", 40, "lobster pot"), "and what a pot is for")
	check(says.call("woodcutting", 65, "Use: Celestial hatchet"), "the better hatchets")
	check(says.call("firemaking", 15, "Burn: Oak logs"), "what burns, and when")
	for skill in Skills.names():
		var lines := {}
		for e in Guide.unlocks(skill):
			check(e[2] == "" or DB.table("items").has(e[2]), "a picture that exists: " + e[2])
			check(not lines.has([e[0], e[1]]), "said once in %s: %s" % [skill, e[1]])
			lines[[e[0], e[1]]] = true

func _hands() -> void:
	var sim := Sim.new(401)
	var p := sim.add_player(1, "Holder")
	set_level(p, ["woodcutting", "mining", "fishing"], 70)
	p.inv.fill(null)
	for id in ["hatchet", "steel_hatchet", "iron_pickaxe"]:
		p.add_item(id, 1)
	check(sim._in_hand(p, "woodcutting") == "steel_hatchet", "the best hatchet is in hand")
	check(sim._in_hand(p, "mining") == "iron_pickaxe", "and the pickaxe")
	check(sim._in_hand(p, "cooking") == "" and sim._in_hand(p, "") == "", "nothing otherwise")
	p.action = {"kind": "chop", "pos": p.pos + Vector2i(1, 0)}
	check(sim.snapshot(1).players[0].face == p.pos + Vector2i(1, 0), "a chopper faces the tree")
	p.action = {}
	check(sim.snapshot(1).players[0].face == null, "and nothing in particular otherwise")
	var map: GameMap = sim.maps.world
	var seen := 0
	for o in map.objects:
		var def: Dictionary = DB.table("objects")[o.type]
		if def.has("methods") and seen < 3:
			seen += 1
			for way in def.methods:
				p.action = {"kind": "object", "id": o.id, "verb": way.verb}
				check(sim._in_hand(p, "fishing") == way.tool, "%s holds the %s" % [way.verb, way.tool])
	check(seen == 3, "fishing spots to try")
	for id in ["hatchet", "celestial_pickaxe", "fishing_rod", "fly_rod", "harpoon", "fishing_net", "lobster_pot"]:
		var b := Models.Builder.new()
		Models.tool_in_hand(b, id)
		check(not b.parts.is_empty(), "a shape for the " + id)

func _bows() -> void:
	# Among quick bows, asking more of the archer always gives more.
	var quick: Array = DB.table("items").values().filter(func(i): return i.get("family", "") == "shortbow")
	quick.sort_custom(func(a, b): return int(a.req.archery) < int(b.req.archery))
	check(quick.size() == 4, "four shortbows")
	for n in range(1, quick.size()):
		check(quick[n].power > quick[n - 1].power and quick[n].accuracy > quick[n - 1].accuracy
			and quick[n].value > quick[n - 1].value, "%s betters %s" % [quick[n].name, quick[n - 1].name])
	var sim := Sim.new(409)
	var p := sim.add_player(1, "Bowyer")
	set_level(p, ["fletching"], 99)
	var list: Array = DB.table("recipes").workbench
	for id in ["willow_shortbow", "maple_shortbow"]:
		p.inv.fill(null)
		var made := false
		for i in list.size():
			if list[i].output == id:
				for n in 3:
					p.add_item(list[i].inputs.keys()[0], 1)
				p.ui = {"type": "craft", "station": "workbench"}
				sim.command(1, {"t": "craft", "index": i})
				for t in 8:
					sim.tick()
					sim.clear_events()
				made = p.count(id) == 1
		check(made, "fletched: " + id)

func _burial() -> void:
	var sim := Sim.new(419)
	var p := sim.add_player(1, "Sexton")
	p.inv.fill(null)
	p.add_item("bone", 1)
	p.add_item("bread", 1)
	var before: int = p.xp.devotion
	sim.command(1, {"t": "item", "slot": 1, "action": "bury"})
	check(p.count("bread") == 1 and p.xp.devotion == before, "bread is not buried")
	sim.command(1, {"t": "item", "slot": 0, "action": "bury"})
	check(p.count("bone") == 0 and p.xp.devotion == before + (20 if sim.festival() else 10), "bones laid to rest")
	sim.command(1, {"t": "item", "slot": 0, "action": "bury"})
	check(p.xp.devotion <= before + 20, "and only once")
	check(Guide.unlocks("devotion").any(func(e): return e[1] == "Bury: Old bones"), "the guide says so")

func _notes() -> void:
	var sim := Sim.new(431)
	var p := sim.add_player(1, "Clerk")
	p.inv.fill(null)
	p.bank = {"oak_log": 200, "hatchet": 1}
	p.ui = {"type": "bank"}
	sim.command(1, {"t": "bank", "op": "withdraw", "item": "oak_log", "qty": 150, "note": true})
	check(p.count("note_oak_log") == 150 and p.free_slots() == p.INV_SIZE - 1 and p.bank.oak_log == 50, "150 logs in one slot")
	check(p.count("oak_log") == 0, "a note is not the logs")
	sim.command(1, {"t": "bank", "op": "withdraw", "item": "hatchet", "qty": 1, "note": true})
	check(p.count("hatchet") == 1, "what cannot be noted comes out as itself")
	sim.command(1, {"t": "bank", "op": "withdraw", "item": "oak_log", "qty": 2, "note": "yes"})
	check(p.count("oak_log") == 2, "only a true yes writes a note")
	sim.command(1, {"t": "bank", "op": "deposit_all"})
	check(p.bank.oak_log == 200 and not p.bank.has("note_oak_log"), "the bank takes a note back as goods")
	sim.command(1, {"t": "bank", "op": "withdraw", "item": "oak_log", "qty": 100, "note": true})
	var coins := p.count("copper_coin")
	p.ui = {"type": "shop", "shop": "merchant_tilda"}
	sim.command(1, {"t": "shop", "op": "sell", "slot": 0, "qty": 100})
	check(p.count("copper_coin") == coins + 100 * Sim.sell_price("oak_log") and p.count("note_oak_log") == 0, "a stall buys the note at the price of the goods")
	for id in DB.table("items"):
		var of: String = DB.item(id).get("note_of", "")
		if of != "":
			check(DB.table("items").has(of) and DB.stackable(id) and not DB.item(id).has("heal") and not DB.item(id).has("fire"), "a sound note: " + id)

func _amounts() -> void:
	var hud = load("res://src/client/hud.gd")
	for case in [["5", 5], [" 250 ", 250], ["2k", 2000], ["1m", 1000000], ["", 0], ["-3", 0], ["ten", 0], ["1.5k", 0], ["999999m", 1000000000]]:
		check(hud.amount_from(case[0]) == case[1], "amount '%s' is %d" % [case[0], hud.amount_from(case[0])])
	var sim := Sim.new(433)
	var a := sim.add_player(1, "Alpha")
	var b := sim.add_player(2, "Bravo")
	b.pos = a.pos + Vector2i(3, 0)
	a.inv.fill(null)
	b.inv.fill(null)
	a.add_item("note_oak_log", 3000)
	a.ui = {"type": "shop", "shop": "merchant_tilda"}
	sim.command(1, {"t": "shop", "op": "sell", "slot": 0, "qty": 1000000000})
	check(a.count("note_oak_log") == 0 and a.count("copper_coin") == 3000 * Sim.sell_price("oak_log"), "all of a large stack sells at once")
	a.ui = {"type": ""}
	a.inv.fill(null)
	a.add_item("note_oak_log", 500)
	sim.command(1, {"t": "interact", "kind": "player", "id": 2})
	run(sim, 10, func(): return a.trade_request == 2)
	sim.command(2, {"t": "interact", "kind": "player", "id": 1})
	check(run(sim, 10, func(): return sim.trades.has(1)), "a trade opens")
	sim.command(1, {"t": "trade", "op": "offer", "slot": 0, "qty": 400})
	for stage in [1, 2]:
		sim.command(1, {"t": "trade", "op": "accept", "stage": stage})
		sim.command(2, {"t": "trade", "op": "accept", "stage": stage})
	check(b.count("note_oak_log") == 400 and a.count("note_oak_log") == 100, "notes change hands")

func _shores() -> void:
	var sim := Sim.new(439)
	var checked := 0
	for id in sim.maps:
		var map: GameMap = sim.maps[id]
		for o in map.objects:
			if not DB.table("objects")[o.type].model in ["pool", "spot"]:
				continue
			checked += 1
			var banks: Array = GameMap.DIRS.slice(0, 4).map(func(d): return o.pos + d).filter(func(t): return map.walkable(t))
			check(map.water.has(o.pos) and not banks.is_empty(), "%s at %s on %s is in water with a bank" % [o.type, o.pos, id])
			if banks.is_empty():
				continue
			# not a pocket cut off from everything: there is room to walk away
			var seen := {banks[0]: true}
			var queue: Array = [banks[0]]
			while not queue.is_empty() and seen.size() < 150:
				var at: Vector2i = queue.pop_front()
				for d in GameMap.DIRS.slice(0, 4):
					if map.walkable(at + d) and not seen.has(at + d):
						seen[at + d] = true
						queue.append(at + d)
			check(seen.size() >= 150, "the bank by %s at %s on %s leads somewhere" % [o.type, o.pos, id])
	check(checked > 100, "fishing places looked at: %d" % checked)

func _banks() -> void:
	var map := GameMap.new("world")
	map.water.clear()
	map.path_tiles.clear()
	# a stair of water running down to the right
	for x in range(20, 30):
		for y in range(20 + (x - 20), 32):
			map.water[Vector2i(x, y)] = true
	var terrain := Terrain.new(map)
	var line: Array = []
	for i in range(1, 8):
		for c in [Vector2i(20 + i, 20 + i - 1), Vector2i(20 + i, 20 + i)]:
			line.append(Vector2(c) + terrain.shore_shift(c))
	check(line.all(func(p): return absf((p.y - p.x) - (line[0].y - line[0].x)) < 0.001), "a stair is drawn as one straight slant")
	check(terrain.shore_shift(Vector2i(20, 25)) == Vector2.ZERO, "a straight bank stays put")
	check(terrain.shore_shift(Vector2i(25, 29)) == Vector2.ZERO and terrain.shore_shift(Vector2i(5, 5)) == Vector2.ZERO, "open water and dry land are left alone")
	map.path_tiles[Vector2i(23, 22)] = true
	check(terrain.shore_shift(Vector2i(23, 23)) == Vector2.ZERO, "a jetty stays square")
	# and a road slanting across dry land
	map.water.clear()
	map.path_tiles.clear()
	for x in range(40, 50):
		for y in range(40 + (x - 40), 52):
			map.path_tiles[Vector2i(x, y)] = true
	var a := Vector2(Vector2i(43, 42)) + terrain.shore_shift(Vector2i(43, 42))
	var b := Vector2(Vector2i(45, 45)) + terrain.shore_shift(Vector2i(45, 45))
	check(absf((a.y - a.x) - (b.y - b.x)) < 0.001, "a road's stair is straightened too")

func _stalls() -> void:
	var sim := Sim.new(443)
	var p := sim.add_player(1, "Light Fingers")
	var map: GameMap = sim.maps.world
	var find := func(type: String) -> Dictionary:
		return map.objects.filter(func(o): return o.type == type)[0]
	var at := func(o: Dictionary) -> void:
		p.map_id = "world"
		p.pos = beside(map, o.pos)
		p.steps = []
		p.path.clear()
	var bread: Dictionary = find.call("stall_bread")
	p.inv.fill(null)
	var noticed := false
	for attempt in 40:
		at.call(bread)
		sim.depleted.clear()
		sim.command(1, {"t": "interact", "kind": "object", "id": bread.id})
		for t in 12:
			sim.tick()
			noticed = noticed or p.events.any(func(e): return e.t == "msg" and e.text.contains("noticed"))
			sim.clear_events()
		if p.count("bread") > 2 and noticed:
			break
	check(p.count("bread") > 2 and p.xp.stealth >= 18 * 3, "bread and Stealth from the baker's stall")
	check(noticed, "and now and then a reach is noticed")
	var gems: Dictionary = find.call("stall_gems")
	p.inv.fill(null)
	at.call(gems)
	sim.command(1, {"t": "interact", "kind": "object", "id": gems.id})
	for t in 30:
		sim.tick()
		sim.clear_events()
	check(p.count("uncut_sapphire") == 0, "the jeweller's is beyond a beginner")
	for type in ["stall_bread", "stall_fish", "stall_cloth", "stall_gems"]:
		var stall: Dictionary = find.call(type)
		check(GameMap.DIRS.slice(0, 4).any(func(d): return map.walkable(stall.pos + d)), "%s can be reached" % type)
	check(Guide.unlocks("stealth").any(func(e): return e[0] == 55 and e[1].contains("jeweller")), "the guide lists the stalls")
