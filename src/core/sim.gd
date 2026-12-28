class_name Sim
extends RefCounted
## The authoritative world. Offline play runs one in-process; the dedicated
## server runs one for everybody. Clients only ever send commands to it.

const TICK := 0.6
const LOOT_PRIVATE := 100
const LOOT_LIFE := 300
const DEATH_PILE_LIFE := 1500  # 15 minutes
const PVP_COMBAT := 16  # about ten seconds
const PVP_LEVEL_RANGE := 10
const ENGAGED := 8  # ticks a creature's claim on a player lasts without a swing
const START_MAP := "world"
const VIEW := 32  # how far a player is told about
const CROWD := 60  # and how many other players at most
const AWAKE := 40  # creatures farther than this from everyone stand still
const COIN := "copper_coin"
const RENEWAL_TICKS := 24
## The Festival of the Rising River comes round every half hour of play.
const FESTIVAL_EVERY := 3000
const FESTIVAL_FROM := 1500
const FESTIVAL_TICKS := 500
const MELEE := "melee"
const STUDY_EVERY := 3

var tick_count := 0
var maps := {}
var players := {}  # id -> PlayerState
var npcs := {}  # id -> Dictionary
var ground := {}  # id -> Dictionary
var depleted := {}  # "map:object" -> tick it returns
var hazards: Array = []  # {map, tiles, at, damage, source}
var trades := {}  # player id -> shared trade Dictionary
var rng := RandomNumberGenerator.new()
## Server rules.
var pvp_enabled := true
var xp_rate := 1.0
var offline := false
var campaign := "main"  # "reed" is Moshe Reed's own story, played alone
var _next_id := 1
## Set when items moved between characters, so the server saves them together.
var needs_save := false

## Each story has its own people: Reed's meets everyone before they met him.
static func cast_for(npc: String, story: String) -> bool:
	var def: Dictionary = DB.table("npcs")[npc]
	return def.hostile or def.get("only", "main") == story or npc == "merchant_tilda"

func _init(seed_value: int = 0, story: String = "main") -> void:
	campaign = story
	if seed_value:
		rng.seed = seed_value
	else:
		rng.randomize()
	for map_id in DB.table("maps"):
		var map := GameMap.new(map_id)
		maps[map_id] = map
		for entry in map.def.npcs:
			if not cast_for(entry[0], campaign):
				continue
			var def: Dictionary = DB.table("npcs")[entry[0]]
			var home := Vector2i(int(entry[1]), int(entry[2]))
			var n := {"id": _next(), "type": entry[0], "map": map_id, "home": home, "pos": home,
				"hp": int(def.hp), "alive": true, "respawn_at": 0, "target": 0, "cooldown": 0, "steps": []}
			npcs[n.id] = n

## The entry point of a named region of the continent.
func region_spawn(region: String) -> Vector2i:
	var at: Array = maps.world.def.areas[region].spawn
	return Vector2i(int(at[0]), int(at[1]))

func place_name(map_id: String, at: Vector2i) -> String:
	var map: GameMap = maps[map_id]
	var region := map.area_at(at)
	return map.def.name if region == "" else map.def.areas[region].name

func festival() -> bool:
	var at := tick_count % FESTIVAL_EVERY
	return at >= FESTIVAL_FROM and at < FESTIVAL_FROM + FESTIVAL_TICKS

func _next() -> int:
	_next_id += 1
	return _next_id

# ------------------------------------------------------------------ players

func add_player(id: int, player_name: String, save: Dictionary = {}) -> PlayerState:
	var p := PlayerState.create(id, player_name)
	p.xp_rate = xp_rate
	if campaign == "reed" and save.is_empty():
		_as_reed(p)
		players[id] = p
		p.message("You are Moshe Reed, a copyist at the hermitage. You are not yet anyone's prophet.")
		return p
	if not save.is_empty():
		p.load_save(save)
		p.ensure_book()
	else:
		p.pos = maps[p.map_id].spawn
	p.aboard = p.aboard and maps[p.map_id].sailable(p.pos)
	if not p.aboard and not maps[p.map_id].walkable(p.pos):
		p.pos = maps[p.map_id].spawn
	players[id] = p
	for entry in PlayerState.as_list(save.get("piles")):
		var pile := PlayerState.as_dict(entry)
		var item := PlayerState.as_str(pile.get("item"))
		var where := PlayerState.as_str(pile.get("map"))
		var qty := PlayerState.as_int(pile.get("qty"))
		if DB.table("items").has(item) and maps.has(where) and qty > 0:
			_drop(where, Vector2i(PlayerState.as_int(pile.get("x")), PlayerState.as_int(pile.get("y"))), item,
				mini(qty, PlayerState.MAX_STACK), p.name, clampi(PlayerState.as_int(pile.get("ticks")), 1, DEATH_PILE_LIFE), true)
	p.message("Welcome to The Pleiadian Wars.")
	return p

## Reed arrives fully formed: he is a particular man, not a blank character.
func _as_reed(p: PlayerState) -> void:
	p.name = "Moshe Reed"
	p.created = true
	p.look = {"hair": 0, "skin": 2, "tunic": 1}
	p.map_id = "world"
	p.pos = region_spawn("hermitage")
	for skill in ["attack", "strength", "defense"]:
		p.xp[skill] = Skills.xp_for_level(12)
	p.xp.vitality = Skills.xp_for_level(20)
	p.xp.devotion = Skills.xp_for_level(8)
	p.hp = p.level("vitality")
	p.devotion = p.max_devotion()
	p.equip = {"weapon": "ash_quarterstaff", "head": "prophetic_head", "body": "prophetic_body", "legs": "prophetic_legs", "neck": "seven_amulet"}

## The save for a player, including their unclaimed death pile.
func save_of(id: int) -> Dictionary:
	var p: PlayerState = players[id]
	var d := p.to_save()
	d.piles = []
	for g in ground.values():
		if g.death and g.owner == p.name:
			d.piles.append({"map": g.map, "x": g.pos.x, "y": g.pos.y, "item": g.item, "qty": g.qty, "ticks": g.expires - tick_count})
	return d

func remove_player(id: int) -> Dictionary:
	if not players.has(id):
		return {}
	_cancel_trade(id, "The other player left.")
	var leaver: PlayerState = players[id]
	if leaver.pvp_timer > 0 and players.has(leaver.pvp_by):
		_die(leaver, players[leaver.pvp_by])
	var save := save_of(id)
	for gid in ground.keys():
		if ground[gid].death and ground[gid].owner == players[id].name:
			ground.erase(gid)
	players.erase(id)
	for n in npcs.values():
		if n.target == id:
			n.target = 0
	return save

# ------------------------------------------------------------------ commands

static func _int(c: Dictionary, key: String, fallback: int = -1) -> int:
	var v = c.get(key)
	if v is int:
		return v
	if v is float and is_finite(v):
		return int(clampf(v, -2e9, 2e9))
	return fallback

static func _str(c: Dictionary, key: String) -> String:
	var v = c.get(key)
	return v if v is String else ""

## Every field is untrusted: it may come from a modified client.
func command(id: int, c: Dictionary) -> void:
	if not players.has(id):
		return
	var p: PlayerState = players[id]
	match _str(c, "t"):
		"walk":
			var to := Vector2i(_int(c, "x"), _int(c, "y"))
			var map: GameMap = maps[p.map_id]
			if to.x >= 0 and to.y >= 0 and to.x < map.size.x and to.y < map.size.y:
				_interrupt(p)
				p.action = {"kind": "tile", "pos": to}
		"interact":
			_begin_interaction(p, _str(c, "kind"), _int(c, "id"), _str(c, "action"))
		"run":
			p.run = c.get("on") is bool and c.on
		"dash":
			p.dash = true
		"special":
			_arm_special(p)
		"emote":
			_emote(p, _str(c, "id"))
		"chop":
			var at := Vector2i(_int(c, "x"), _int(c, "y"))
			if maps[p.map_id].tree_at(at) != "" and not _felled(p.map_id, at) and not trades.has(p.id):
				_interrupt(p)
				p.action = {"kind": "chop", "pos": at}
		"use":
			_use_on(p, _int(c, "a"), _int(c, "b"))
		"fire":
			var id_of := _int(c, "id")
			if fires.has(id_of) and fires[id_of].map == p.map_id and not trades.has(p.id):
				_interrupt(p)
				p.action = {"kind": "fire", "id": id_of}
		"stance":
			if _str(c, "style") in PlayerState.STANCES:
				p.stance = c.style
		"faith":
			_choose_faith(p, _str(c, "id"))
		"retaliate":
			p.retaliate = c.get("on") is bool and c.on
		"look":
			var part := _str(c, "part")
			if PlayerState.LOOKS.has(part):
				p.look[part] = posmod(_int(c, "index", 0), PlayerState.LOOKS[part].size())
		"ability":
			_use_ability(p, _str(c, "id"))
		"spell":
			var chosen := _str(c, "id")
			var spells := DB.table("spells")
			if spells.has(chosen):
				if p.level("sorcery") >= int(spells[chosen].level):
					p.spell = chosen
				else:
					p.message("You need sorcery %d for %s." % [int(spells[chosen].level), spells[chosen].name])
		"create":
			_create(p, c)
		"item":
			_item_action(p, _int(c, "slot"), _str(c, "action"))
		"drop_all":
			var slot := _int(c, "slot")
			if slot >= 0 and slot < p.INV_SIZE and p.inv[slot] != null:
				var item: String = p.inv[slot][0]
				for i in p.INV_SIZE:
					if p.inv[i] != null and p.inv[i][0] == item:
						_item_action(p, i, "drop")
		"swap":
			var a := _int(c, "a")
			var b := _int(c, "b")
			if a >= 0 and b >= 0 and a < p.INV_SIZE and b < p.INV_SIZE and not trades.has(id):
				var held = p.inv[a]
				p.inv[a] = p.inv[b]
				p.inv[b] = held
		"unequip":
			var slot := _str(c, "slot")
			if p.equip.has(slot) and not trades.has(id):
				if p.add_item(p.equip[slot], 1) == 1:
					p.equip.erase(slot)
				else:
					p.message("Your inventory is full.")
		"dialogue":
			_choose(p, _int(c, "choice"))
		"bank":
			_bank(p, c)
		"shop":
			_shop(p, c)
		"craft":
			if p.ui.type == "craft":
				var list: Array = DB.table("recipes")[p.ui.station]
				var i := _int(c, "index")
				if i >= 0 and i < list.size():
					# Without a number, as many as the materials allow.
					p.action = {"kind": "craft", "station": p.ui.station, "index": i, "wait": 0,
						"left": clampi(_int(c, "qty", 10000), 1, 10000)}
		"trade":
			_trade_command(p, c)
		"chat":
			var text := _str(c, "text").strip_edges().left(120)
			if text != "" and p.chat_cooldown <= 0:
				p.chat_cooldown = 2
				for other in players.values():
					other.events.append({"t": "chat", "from": p.name, "text": text})
		"friend":
			_friend(p, _str(c, "op"), _str(c, "name").strip_edges())
		"whisper":
			_whisper(p, _str(c, "to").strip_edges(), _str(c, "text").strip_edges().left(120))
		"close":
			_interrupt(p)

func _online(name: String) -> PlayerState:
	for other in players.values():
		if other.name.to_lower() == name.to_lower():
			return other
	return null

func _friend(p: PlayerState, op: String, name: String) -> void:
	var at := -1
	for i in p.friends.size():
		if p.friends[i].to_lower() == name.to_lower():
			at = i
	if op == "remove" and at >= 0:
		p.message("%s is no longer on your friends list." % p.friends[at])
		p.friends.remove_at(at)
		needs_save = true
	elif op == "add" and at < 0:
		if name.length() < 2 or name.length() > 12 or name.to_lower() == p.name.to_lower():
			p.message("That is not a name you can add.")
		elif p.friends.size() >= PlayerState.MAX_FRIENDS:
			p.message("Your friends list is full.")
		else:
			p.friends.append(name)
			needs_save = true
			p.message("%s is now on your friends list." % name)

## A message only its two ends see.
func _whisper(p: PlayerState, to: String, text: String) -> void:
	if text == "" or p.chat_cooldown > 0:
		return
	p.chat_cooldown = 2
	var other := _online(to)
	if other == null or other == p:
		p.message("%s is not here to hear you." % to.left(12))
		return
	other.events.append({"t": "whisper", "from": p.name, "text": text})
	p.events.append({"t": "whispered", "to": other.name, "text": text})

## Species, appearance and (offline only) name, chosen once.
func _create(p: PlayerState, c: Dictionary) -> void:
	if p.created:
		return
	var species := _str(c, "species")
	if not PlayerState.SPECIES.has(species):
		return
	p.species = species
	for part in PlayerState.LOOKS:
		p.look[part] = posmod(_int(c, part, 0), PlayerState.LOOKS[part].size())
	var chosen := _str(c, "name").strip_edges()
	if offline and chosen.length() >= 2:
		p.name = chosen.left(12)
	p.created = true
	p.message("Welcome to Greenriver, %s." % p.name)

func _interrupt(p: PlayerState) -> void:
	p.action = {}
	p.dash = false
	p.path.clear()
	p.ui = {"type": ""}
	p.trade_request = 0
	_cancel_trade(p.id, "Trade declined.")

func _begin_interaction(p: PlayerState, kind: String, target: int, verb: String) -> void:
	var ok := false
	match kind:
		"npc":
			ok = npcs.has(target) and npcs[target].map == p.map_id and npcs[target].alive
		"object":
			ok = target >= 0 and target < maps[p.map_id].objects.size()
		"ground":
			ok = ground.has(target) and _sees(p, ground[target])
		"player":
			ok = target != p.id and players.has(target) and players[target].map_id == p.map_id
			if verb != "attack" and verb != "follow":
				verb = "trade"
	if ok:
		_interrupt(p)
		p.action = {"kind": kind, "id": target, "verb": verb, "wait": 0}

# ------------------------------------------------------------------- the tick

func tick() -> void:
	tick_count += 1
	var at := tick_count % FESTIVAL_EVERY
	if at == FESTIVAL_FROM or at == FESTIVAL_FROM + FESTIVAL_TICKS:
		for p in players.values():
			p.message("The Festival of the Rising River begins: offerings count double." if festival()
				else "The Festival of the Rising River is over, until the water rises again.")
	for key in depleted.keys():
		if depleted[key] <= tick_count:
			depleted.erase(key)
	for gid in ground.keys():
		if ground[gid].expires <= tick_count:
			ground.erase(gid)
	for trees in felled.values():
		for tile in trees.keys():
			if trees[tile] <= tick_count:
				trees.erase(tile)
	for fid in fires.keys():
		if fires[fid].expires <= tick_count:
			fires.erase(fid)
	for p in players.values():
		_tick_player(p)
	_sort_players()
	_dismiss_minions()
	for n in npcs.values():
		# Respawns and pursuits carry on; idle creatures far from anyone wait.
		if n.target == 0 and n.alive and not _watched(n.map, n.pos):
			n.steps = []
			continue
		_tick_npc(n)
	# After everyone has moved, so stepping away on the last tick still works.
	_resolve_hazards()
	_celebrate()

var _near := {}  # map -> {square of AWAKE tiles -> [player] within reach of it}

## Lists against each square of the map the players near enough to matter to a
## creature standing there, in the order they arrived, so that a creature makes
## one look-up rather than asking everyone on the server.
func _sort_players() -> void:
	_near = {}
	for p in players.values():
		var squares: Dictionary = _near.get_or_add(p.map_id, {})
		var here := Vector2i(p.pos.x / AWAKE, p.pos.y / AWAKE)
		for x in range(-1, 2):
			for y in range(-1, 2):
				squares.get_or_add(here + Vector2i(x, y), []).append(p)

const NOBODY: Array = []

## Everyone who could be within AWAKE of a spot.
func _around(map_id: String, at: Vector2i) -> Array:
	var squares: Dictionary = _near.get(map_id, {})
	return squares.get(Vector2i(at.x / AWAKE, at.y / AWAKE), NOBODY)

func _watched(map_id: String, at: Vector2i) -> bool:
	for p in _around(map_id, at):
		if _distance(p.pos, at) <= AWAKE:
			return true
	return false

## Those who rose a level this tick are seen by others to have done so.
func _celebrate() -> void:
	for p in players.values():
		if p.events.any(func(e): return e.t == "level"):
			for other in players.values():
				if other != p and other.map_id == p.map_id and _distance(other.pos, p.pos) <= VIEW:
					other.events.append({"t": "fireworks", "pid": p.id})

## A word on the way into country well above the walker's strength.
func _warn_of_danger(p: PlayerState) -> void:
	var map: GameMap = maps[p.map_id]
	var region := map.area_at(p.pos) if map.def.has("areas") else p.map_id
	if region == p.region:
		return
	p.region = region
	# Coming somewhere new, you hear its tune, and keep it.
	var track: String = region if region != "" else p.map_id
	if not p.marks.has("music:" + track):
		p.marks["music:" + track] = "heard"
		if p.created:
			p.message("You have unlocked a new music track.")
	var place: Dictionary = map.def.areas.get(region, {}) if map.def.has("areas") else map.def
	if place.is_empty():
		return
	var level := int(place.get("level", 0))
	if p.combat_level() < level:
		p.message("%s is dangerous. Things here are fought by people of combat level %d and more." % [place.name, level])

const VENOM_EVERY := 4
const CELL := 24  # tiles to a side of the squares creatures are sorted into

## Coming upon a named place for the first time teaches a traveller something,
## and whoever has seen them all has earned a ring.
func _discover(p: PlayerState) -> void:
	var map: GameMap = maps[p.map_id]
	if map.sea and not p.aboard:
		var region := map.area_at(p.pos, 0)
		var here: Dictionary = map.def.areas.get(region, {})
		var land: String = here.get("isle", region) if here.get("island", false) else ""
		if land != "" and not p.marks.has("seen:" + land):
			p.marks["seen:" + land] = "found"
	var name := map.place_at(p.pos)
	if name == "" or p.marks.has("place:" + name):
		return
	p.marks["place:" + name] = "found"
	var all: Array = map.def.places
	var found := all.filter(func(place): return p.marks.has("place:" + place.name)).size()
	p.message("You have found %s. (%d of %d)" % [name, found, all.size()])
	p.gain("navigation", 250)
	if found == all.size():
		if p.add_item("cartographers_ring", 1) == 0:
			p.bank.cartographers_ring = 1
		p.message("You have walked every named place. A ring for the cartographer.")

var felled := {}  # map -> {tile -> the tick its tree stands again}
const TREE_XP := 25

func _felled(map_id: String, at: Vector2i) -> bool:
	return felled.get(map_id, {}).has(at)

## Any tree of the scenery yields ordinary logs, then falls, and in time regrows.
## The best of a kind of tool carried that the character can use: how much it
## adds to each stroke, or -1 with none. A plain one asks no level.
func tool_edge(p: PlayerState, kind: String) -> float:
	var id := best_tool(p, kind)
	return -1.0 if id == "" else float(DB.item(id).get("edge_bonus", 0.0))

func best_tool(p: PlayerState, kind: String) -> String:
	var found := ""
	var best := -1.0
	for slot in p.inv:
		if slot == null:
			continue
		var def := DB.item(slot[0])
		if def.get("tool_for", "") != kind:
			continue
		var use: Array = def.get("use", [])
		if use.size() == 2 and p.level(use[0]) < int(use[1]):
			continue
		if float(def.get("edge_bonus", 0.0)) > best:
			best = float(def.get("edge_bonus", 0.0))
			found = slot[0]
	return found

## The item seen in the character's hand while at this work, or "".
func _in_hand(p: PlayerState, doing: String) -> String:
	if doing == "woodcutting" or doing == "mining":
		return best_tool(p, "hatchet" if doing == "woodcutting" else "pickaxe")
	if doing != "fishing" or p.action.get("kind") != "object":
		return ""
	var def: Dictionary = DB.table("objects")[maps[p.map_id].objects[p.action.id].type]
	for way in def.get("methods", []):
		if way.verb == p.action.get("verb", way.verb):
			return way.tool
	return def.get("tool", "")

func _chop(p: PlayerState) -> void:
	var at: Vector2i = p.action.pos
	if _felled(p.map_id, at):
		p.action = {}
		return
	if not _approach(p, at, 1):
		return
	var edge := tool_edge(p, "hatchet")
	if edge < 0.0:
		p.message("You need a hatchet for that.")
		p.action = {}
		return
	if p.room_for("logs") == 0:
		p.message("Your inventory is full.")
		p.action = {}
		return
	p.action.wait = int(p.action.get("wait", 0)) + 1
	if p.action.wait % 3 != 0:
		return
	if rng.randf() >= minf(0.95, (0.45 + (p.level("woodcutting") - 1) * 0.012) * (1.0 + edge)):
		return
	p.add_item("logs", 1)
	p.gain("woodcutting", TREE_XP)
	p.message("You get some logs.")
	_find(p, "woodcutting")
	felled.get_or_add(p.map_id, {})[at] = tick_count + 40 + rng.randi_range(0, 30)
	p.action = {}

var fires := {}  # id -> {id, map, pos, expires}
var _next_fire := 1
const FIRE_TICKS := 100  # a fire burns about a minute

## One thing in the pack used on another. For now, a tinderbox on logs.
func _use_on(p: PlayerState, a: int, b: int) -> void:
	if a < 0 or b < 0 or a >= p.INV_SIZE or b >= p.INV_SIZE or p.inv[a] == null or p.inv[b] == null or trades.has(p.id):
		return
	var first: String = p.inv[a][0]
	var second: String = p.inv[b][0]
	if DB.item(second).get("lights", false):
		var swap := first
		first = second
		second = swap
	if not DB.item(first).get("lights", false) or not DB.item(second).has("fire"):
		p.message("Nothing interesting happens.")
		return
	var need := int(DB.item(second).fire[0])
	if p.level("firemaking") < need:
		p.message("You need firemaking level %d to light those." % need)
		return
	_interrupt(p)
	p.action = {"kind": "light", "log": second, "wait": 0}

func _fire_at(map_id: String, at: Vector2i) -> bool:
	return fires.values().any(func(f): return f.map == map_id and f.pos == at)

func _light(p: PlayerState) -> void:
	var log_id: String = p.action.log
	if p.count(log_id) == 0 or p.count("tinderbox") == 0:
		p.action = {}
		return
	if p.aboard or _fire_at(p.map_id, p.pos):
		p.message("You can't light a fire here.")
		p.action = {}
		return
	p.action.wait += 1
	if p.action.wait < 2:
		return
	var kind: Array = DB.item(log_id).fire
	if rng.randf() >= minf(0.95, 0.55 + (p.level("firemaking") - int(kind[0])) * 0.02):
		return
	p.remove_item(log_id, 1)
	fires[_next_fire] = {"id": _next_fire, "map": p.map_id, "pos": p.pos, "expires": tick_count + FIRE_TICKS + rng.randi_range(0, 60)}
	_next_fire += 1
	p.gain("firemaking", int(kind[1]))
	p.message("The fire catches.")
	p.action = {}
	# You step back from it, to the west if there is room.
	var map: GameMap = maps[p.map_id]
	for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if map.can_step(p.pos, p.pos + d):
			p.pos += d
			p.steps = [p.pos]
			break

const EMOTES: Array[String] = ["wave", "bow", "cheer", "dance", "yes", "no", "think", "laugh"]
const EMOTE_WAIT := 4  # ticks between one gesture and the next

## A gesture, seen by everyone near enough. It stops whatever was being done.
func _emote(p: PlayerState, id: String) -> void:
	if id not in EMOTES or p.emote_cooldown > 0:
		return
	p.emote_cooldown = EMOTE_WAIT
	_interrupt(p)
	_seen_by_all(p, {"t": "emote", "pid": p.id, "name": id})

func _seen_by_all(p: PlayerState, event: Dictionary) -> void:
	for other in players.values():
		if other.map_id == p.map_id and _distance(other.pos, p.pos) <= VIEW:
			other.events.append(event)

const DIARY_EVERY := 10  # ticks between looks at a character's diaries

## Whoever has done all a land's tasks is rewarded, once.
func _keep_diaries(p: PlayerState) -> void:
	var you := {"xp": p.xp, "quests": p.quests, "marks": p.marks, "trails": p.trails, "hunts_done": p.hunts_done}
	var diaries := DB.table("diaries")
	for key in diaries:
		var diary: Dictionary = diaries[key]
		if p.marks.has("diary:" + key) or Diary.count(diary, you) < diary.tasks.size():
			continue
		p.marks["diary:" + key] = "done"
		if p.add_item(diary.cloak, 1) == 0:
			p.bank[diary.cloak] = 1
		var coins := int(diary.coins)
		if p.add_item(COIN, coins) == 0:
			p.bank[COIN] = int(p.bank.get(COIN, 0)) + coins
		p.message("You have completed the %s diary! You receive the %s and %d coins." % [diary.name, DB.item(diary.cloak).name, coins])

func _tick_player(p: PlayerState) -> void:
	_warn_of_danger(p)
	if tick_count % DIARY_EVERY == 0 and p.created:
		_keep_diaries(p)
	_discover(p)
	if p.venom > 0:
		p.venom -= 1
		if p.venom % VENOM_EVERY == 0:
			p.hp = maxi(p.hp - 1, 0)
			_hit_event(p.map_id, p.pos, 1, p.pos, MELEE)
			if p.hp == 0:
				_die(p)
				return
	p.steps = []
	p.cooldown = maxi(p.cooldown - 1, 0)
	p.eat_cooldown = maxi(p.eat_cooldown - 1, 0)
	p.emote_cooldown = maxi(p.emote_cooldown - 1, 0)
	p.recall = maxi(p.recall - 1, 0)
	if tick_count % SPECIAL_EVERY == 0:
		p.special = mini(p.special + 10, 100)
	p.chat_cooldown = maxi(p.chat_cooldown - 1, 0)
	p.pvp_timer = maxi(p.pvp_timer - 1, 0)
	if tick_count % (5 if p.active == "light_of_regeneration" else 20) == 0 and p.hp < p.level("vitality"):
		p.hp += 1
	_drain(p)
	if p.renewal > 0:
		p.renewal -= 1
		if p.renewal % 2 == 0:
			p.hp = mini(p.hp + 1 + p.level("vitality") / 30, p.level("vitality"))
	if not p.action.is_empty():
		_act(p)
	# Navigators recover their breath faster.
	if p.steps.is_empty() and tick_count % maxi(1, 3 - p.level("agility") / 15) == 0:
		p.energy = mini(p.energy + 1, 100)

func _walk(p: PlayerState) -> void:
	var count := 2 if (p.run or p.dash) and p.energy > 0 else 1
	var map: GameMap = maps[p.map_id]
	if p.aboard:
		count = boat_speed(p)
	for i in count:
		if p.path.is_empty() or not map.can_step(p.pos, p.path[0], p.aboard):
			break
		p.pos = p.path.pop_front()
		p.steps.append(p.pos)
		if p.aboard:
			p.gain("sailing", 3)
	if p.steps.size() == 2 and not p.aboard:
		p.energy -= 1

## Tiles a boat makes in one tick: better hands get more from the wind.
static func boat_speed(p: PlayerState) -> int:
	var sailing := p.level("sailing")
	return 2 + (1 if sailing >= 20 else 0) + (1 if sailing >= 50 else 0) + int(DB.table("faiths").get(p.faith, {}).get("sail", 0))

static func _adjacent(a: Vector2i, b: Vector2i) -> bool:
	return absi(a.x - b.x) + absi(a.y - b.y) == 1

static func _distance(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))

func _in_range(map: GameMap, from: Vector2i, to: Vector2i, reach: int) -> bool:
	if reach <= 1:
		return _adjacent(from, to)
	return from != to and _distance(from, to) <= reach and map.line_of_sight(from, to)

## Walks toward the target; true once the player is in reach of it.
func _approach(p: PlayerState, target: Vector2i, reach: int) -> bool:
	var map: GameMap = maps[p.map_id]
	var there := func(t: Vector2i) -> bool:
		return t == target if reach == 0 else _in_range(map, t, target, reach)
	if there.call(p.pos):
		p.path.clear()
		return true
	# A route that still ends where it should, from where we are, is kept.
	if p.path.is_empty() or not there.call(p.path.back()) or not map.can_step(p.pos, p.path[0], p.aboard) or _distance(p.pos, p.path[0]) != 1:
		p.path = map.find_path(p.pos, there, target, p.aboard)
	if p.path.is_empty():
		p.message("You can't reach that.")
		p.action = {}
		return false
	_walk(p)
	# Act on the same tick you arrive, as long as the tile is right.
	return there.call(p.pos)

func _weapon(p: PlayerState) -> Dictionary:
	if p.equip.has("weapon"):
		return DB.item(p.equip.weapon)
	return {"style": MELEE, "power": 0, "accuracy": 0, "speed": 4, "damage": "crush"}

func _act(p: PlayerState) -> void:
	var a := p.action
	if p.aboard and a.kind != "tile" and not (a.kind == "object" and _from_boat(maps[p.map_id].objects[a.id].type)):
		p.message("Not from a boat. Put in at a mooring first.")
		p.action = {}
		return
	match a.kind:
		"tile":
			var map: GameMap = maps[p.map_id]
			var to: Vector2i = a.pos
			if p.path.is_empty():
				p.path = map.find_path(p.pos, func(t): return t == to, to, p.aboard)
			_walk(p)
			if p.path.is_empty():
				p.action = {}
		"npc":
			var n: Dictionary = npcs.get(a.id, {})
			if n.is_empty() or not n.alive or n.map != p.map_id:
				p.action = {}
			elif DB.table("npcs")[n.type].hostile and a.verb == "attack":
				_attack_npc(p, n)
			elif not DB.table("npcs")[n.type].hostile and _approach(p, n.pos, 1):
				p.action = {}
				_talk(p, n.type, "")
				_asked(p, n.type)
		"object":
			_use_object(p, maps[p.map_id].objects[a.id])
		"light":
			_light(p)
		"chop":
			_chop(p)
		"fire":
			var fire: Dictionary = fires.get(a.id, {})
			if fire.is_empty() or fire.map != p.map_id:
				p.action = {}
			elif _approach(p, fire.pos, 1):
				p.action = {}
				p.ui = {"type": "craft", "station": "range"}
		"ground":
			var g: Dictionary = ground.get(a.id, {})
			if g.is_empty() or not _sees(p, g):
				p.action = {}
			elif _approach(p, g.pos, 0):
				var got := p.add_item(g.item, g.qty)
				needs_save = needs_save or (got > 0 and g.owner != p.name)
				g.qty -= got
				if g.qty <= 0:
					ground.erase(g.id)
				if got == 0:
					p.message("Your inventory is full.")
				p.action = {}
		"player":
			var other: PlayerState = players.get(a.id)
			if other == null or other.map_id != p.map_id:
				p.action = {}
			elif a.verb == "attack":
				_attack_player(p, other)
			elif a.verb == "follow":
				_follow(p, other)
			elif _approach(p, other.pos, 1):
				p.action = {}
				_request_trade(p, other)
		"craft":
			_craft(p)
		"recall":
			_recall(p)

# ------------------------------------------------------------------- combat

## Keeps a step behind somebody until told to do something else, or they are
## lost to sight.
func _follow(p: PlayerState, other: PlayerState) -> void:
	if other.aboard or _distance(p.pos, other.pos) > VIEW:
		p.message("You lose sight of %s." % other.name)
		p.action = {}
	elif p.pos == other.pos:
		# step out from under their feet
		for d in GameMap.DIRS.slice(0, 4):
			if maps[p.map_id].can_step(p.pos, p.pos + d):
				p.path = [p.pos + d] as Array[Vector2i]
				_walk(p)
				break
	elif not _adjacent(p.pos, other.pos):
		_approach(p, other.pos, 1)

static func triangle(attacker: String, defender: String) -> float:
	var beats := {"melee": "archery", "archery": "sorcery", "sorcery": "melee"}
	if beats.get(attacker) == defender:
		return 1.2
	if beats.get(defender) == attacker:
		return 0.8
	return 1.0

func _roll_hit(att_level: int, accuracy: int, def_level: int, defence: int, max_hit: int, mult: float) -> int:
	var att := (att_level + 8) * (accuracy + 64) * mult
	var dfn := float((def_level + 8) * (defence + 64))
	if rng.randf() >= att / (att + dfn):
		return 0
	return rng.randi_range(1, maxi(1, int(round(max_hit * mult))))

const SKILL_OF := {"melee": "attack", "archery": "archery", "sorcery": "sorcery"}

## Uses up ammunition and starts the cooldown; false if there is none left.
func _swing(p: PlayerState) -> bool:
	var weapon := _weapon(p)
	var ammo: String = weapon.get("ammo", "")
	# A spell spends more stones than a plain bolt.
	var cost := int(DB.table("spells")[p.spell].stones) if weapon.style == "sorcery" else 1
	if ammo != "" and p.count(ammo) < cost:
		p.message("You have not enough %s left." % DB.item(ammo).name.to_lower())
		p.action = {}
		return false
	if ammo != "":
		p.remove_item(ammo, cost)
	p.cooldown = int(weapon.get("speed", 4))
	return true

## Melee accuracy comes from Attack and its force from Strength.
func _damage(p: PlayerState, def_level: int, defence: int, def_style: String, weak: String = "", force_of: float = 1.0) -> int:
	var weapon := _weapon(p)
	var skill: String = SKILL_OF[weapon.style]
	var force := p.level("strength") if weapon.style == MELEE else p.level(skill)
	var mult := triangle(weapon.style, def_style)
	if weak != "" and weapon.get("damage", "") == weak:
		mult *= 1.25
	if p.active == "radiance":
		mult *= 1.1
	if _standing(p):
		mult *= 1.15
	var max_hit := 1 + int((force + 7) * (p.equipment_bonus("power") + 8) / 64.0)
	var accuracy := p.equipment_bonus("accuracy") + (8 if p.stance == "accurate" else 0)
	return _roll_hit(p.level(skill), accuracy, def_level, defence, max_hit, mult * force_of)

const SPECIAL_EVERY := 25  # ticks for a tenth of the special energy to return

## What the weapon in hand can do when its wielder puts everything into it.
static func special_of(weapon: Dictionary) -> Dictionary:
	if weapon.get("style", "melee") == "archery":
		return {"name": "Twin shot", "cost": 50, "blows": 2, "text": "Two arrows at once."}
	if weapon.get("style", "melee") == "sorcery":
		return {"name": "Focused bolt", "cost": 50, "force": 1.4, "text": "A bolt two fifths stronger and surer."}
	match weapon.get("damage", "crush"):
		"stab":
			return {"name": "Twin strike", "cost": 40, "blows": 2, "force": 0.9, "text": "Two quick blows, each a little weaker."}
		"slash":
			return {"name": "Cleave", "cost": 50, "force": 1.35, "text": "One blow a third stronger and surer."}
	return {"name": "Sunder", "cost": 35, "sunder": 25, "text": "Breaks the enemy's guard for fifteen seconds."}

func _arm_special(p: PlayerState) -> void:
	if p.special_armed:
		p.special_armed = false
		return
	var move := special_of(_weapon(p))
	if p.special < int(move.cost):
		p.message("%s needs %d%% special energy; you have %d%%." % [move.name, move.cost, p.special])
	else:
		p.special_armed = true

## The stance decides which skills the experience goes to.
func _combat_xp(p: PlayerState, dmg: int) -> void:
	var style: String = _weapon(p).style
	if style == MELEE:
		match p.stance:
			"accurate":
				p.gain("attack", dmg * 16)
			"aggressive":
				p.gain("strength", dmg * 16)
			"defensive":
				p.gain("defense", dmg * 16)
			"balanced":
				for skill in ["attack", "strength", "defense"]:
					p.gain(skill, dmg * 6)
	elif p.stance == "defensive":
		p.gain(SKILL_OF[style], dmg * 8)
		p.gain("defense", dmg * 8)
	else:
		p.gain(SKILL_OF[style], dmg * 16)
	p.gain("vitality", dmg * 5)

static func _guard_level(p: PlayerState) -> int:
	return p.level("defense") + (6 if p.stance == "defensive" else 0) + (8 if p.active == "harmonic_accord" else 0) + (8 if _standing(p) else 0) \
		+ (6 if p.active == "unbowed" and p.deep("unbowed") else 0)

static func _standing(p: PlayerState) -> bool:
	var line := 3 if p.deep("stand_between") else 2  # quarters of full health
	return p.active == "stand_between" and p.hp * 4 < p.level("vitality") * line

## How much of a blow of `style` gets through an active ward.
static func _warded(p: PlayerState, style: String, share: float) -> float:
	var ability: Dictionary = DB.table("abilities").get(p.active, {})
	return share if ability.get("style", "") == style else 1.0

## One creature at a time: true if something other than `n` is fighting `p`.
func _engaged_elsewhere(p: PlayerState, n: Dictionary) -> bool:
	if p.engaged_by == n.id or tick_count >= p.engaged_until:
		return false
	var other: Dictionary = npcs.get(p.engaged_by, {})
	return not other.is_empty() and other.alive and other.map == p.map_id and other.target == p.id and not _kin(n, other)

func _engage(p: PlayerState, n: Dictionary) -> void:
	p.engaged_by = n.id
	p.engaged_until = tick_count + ENGAGED

func _attack_npc(p: PlayerState, n: Dictionary) -> void:
	if _engaged_elsewhere(p, n):
		p.message("The %s is attacking you. Deal with it first." % DB.table("npcs")[npcs[p.engaged_by].type].name.to_lower())
		p.action = {}
		return
	var weapon := _weapon(p)
	if not _approach(p, n.pos, int(weapon.get("range", 1))) or p.cooldown > 0 or not _swing(p):
		return
	var def: Dictionary = DB.table("npcs")[n.type]
	var move := {}
	if p.special_armed:
		p.special_armed = false
		move = special_of(weapon)
		if p.special < int(move.cost):
			move = {}
		else:
			p.special -= int(move.cost)
			p.message("%s!" % move.name)
	var guard := int(def.defence)
	if tick_count < int(n.get("sundered_until", 0)):
		guard = guard * 6 / 10
	var dmg := 0
	for blow in int(move.get("blows", 1)):
		var dealt := _damage(p, guard, int(def.get("armour", 0)), def.style, def.get("weak", ""), float(move.get("force", 1.0)))
		if n.get("ward", "") == weapon.style:
			dealt = int(dealt * 0.2)
		var hurt := mini(dealt, n.hp)
		n.hp -= hurt
		dmg += hurt
		_wound(p, n, hurt)
		_hit_event(p.map_id, n.pos, hurt, p.pos, weapon.style)
		_combat_xp(p, hurt)
		if n.hp <= 0:
			break
	if move.has("sunder") and dmg > 0 and n.hp > 0:
		n.sundered_until = tick_count + int(move.sunder)
		p.message("Its guard is broken.")
	if n.target == 0:
		n.target = p.id
		n.cooldown = 2
	if weapon.style == "sorcery" and dmg > 0:
		_spell_effect(p, n, dmg)
	# Some take into themselves whatever is being used against them.
	if def.has("adapts") and n.hp > 0 and tick_count >= n.get("next_ward", 0):
		n.ward = weapon.style
		n.next_ward = tick_count + int(def.adapts)
		n.ward_until = tick_count + int(def.adapts) * 2 / 5
		p.message("%s takes your %s into itself. Use something else, or wait." % [def.name, weapon.style])
	if n.hp <= 0:
		_kill_npc(p, n)

## What the chosen spell does beyond the harm of the bolt itself.
func _spell_effect(p: PlayerState, n: Dictionary, dmg: int) -> void:
	var spell: Dictionary = DB.table("spells")[p.spell]
	if spell.has("slow"):
		# Only ever this far behind, however often it is struck.
		n.cooldown = mini(n.cooldown + int(spell.slow), 6)
	if spell.has("drain"):
		p.hp = mini(p.hp + maxi(dmg * int(spell.drain) / 100, 1), p.level("vitality"))
	if spell.has("splash"):
		var share := dmg * int(spell.splash) / 100
		for other in npcs.values():
			if other.id == n.id or other.map != n.map or not other.alive or not DB.table("npcs")[other.type].hostile or not _adjacent(other.pos, n.pos):
				continue
			var hurt := mini(share, other.hp)
			other.hp -= hurt
			_wound(p, other, hurt)
			_hit_event(p.map_id, other.pos, hurt, p.pos, "sorcery")
			_combat_xp(p, hurt)
			if other.target == 0:
				other.target = p.id
				other.cooldown = 3
			if other.hp <= 0:
				# The fight with the one aimed at goes on.
				var still: Dictionary = p.action
				_kill_npc(p, other)
				p.action = still

# ------------------------------------------------------- player versus player

func in_pvp(p: PlayerState) -> bool:
	return maps[p.map_id].in_pvp(p.pos)

## Why `p` may not attack `other`, or "" if they may.
func pvp_refusal(p: PlayerState, other: PlayerState) -> String:
	if not pvp_enabled:
		return "This server does not allow player combat."
	if p.aboard or other.aboard:
		return "Not across the water."
	if not in_pvp(p) or not in_pvp(other):
		return "You can only fight other players in the contested zone."
	if absi(p.combat_level() - other.combat_level()) > PVP_LEVEL_RANGE:
		return "Your combat levels are too far apart."
	return ""

func _attack_player(p: PlayerState, other: PlayerState) -> void:
	# Approach first: the attacker may still be on the way into the zone.
	var weapon := _weapon(p)
	if not _approach(p, other.pos, int(weapon.get("range", 1))):
		return
	var why := pvp_refusal(p, other)
	if why != "":
		p.message(why)
		p.action = {}
		return
	if p.cooldown > 0 or not _swing(p):
		return
	var dmg := _damage(p, _guard_level(other), other.equipment_bonus("defence"), _weapon(other).style)
	dmg = int(dmg * _warded(other, weapon.style, 0.5))
	dmg = mini(dmg, other.hp)
	other.hp -= dmg
	_hit_event(p.map_id, other.pos, dmg, p.pos, weapon.style)
	_combat_xp(p, dmg)
	p.pvp_timer = PVP_COMBAT
	p.pvp_by = other.id
	other.pvp_timer = PVP_COMBAT
	other.pvp_by = p.id
	if trades.has(other.id):
		_cancel_trade(other.id, "Trade interrupted by combat.")
	if other.hp <= 0:
		p.message("You have defeated %s." % other.name)
		_die(other, p)
		p.action = {}
		p.pvp_timer = 0
	elif other.retaliate and other.action.is_empty() and other.ui.type == "":
		other.action = {"kind": "player", "id": p.id, "verb": "attack", "wait": 0}

## Keeps count of who has done how much to a creature.
func _wound(p: PlayerState, n: Dictionary, hurt: int) -> void:
	var by: Dictionary = n.get_or_add("wounds", {})
	by[p.id] = by.get(p.id, 0) + hurt

## Whoever struck the last blow, and everyone else still by who did a tenth of
## the work: a fight won together counts for all who fought it.
func _sharers(p: PlayerState, n: Dictionary) -> Array:
	var out: Array = [p]
	var tenth := maxi(int(DB.table("npcs")[n.type].hp) / 10, 1)
	var by: Dictionary = n.get("wounds", {})
	for id in by:
		var other: PlayerState = players.get(id)
		if other != null and other != p and by[id] >= tenth and other.map_id == n.map and _distance(other.pos, n.pos) <= VIEW:
			out.append(other)
	return out

func _kill_npc(p: PlayerState, n: Dictionary) -> void:
	var def: Dictionary = DB.table("npcs")[n.type]
	if def.get("rises", false) and not n.get("risen", false):
		n.risen = true
		n.hp = int(def.hp) / 2
		p.message("%s will not accept that it has ended, and stands up again." % def.name)
		return
	n.erase("risen")
	var sharers := _sharers(p, n)
	n.erase("wounds")
	if def.has("mark"):
		for who in sharers:
			who.marks[def.mark] = "slain"
	for other in players.values():
		if other.map_id == n.map and _distance(other.pos, n.pos) <= VIEW:
			other.events.append({"t": "fall", "x": n.pos.x, "y": n.pos.y})
	n.alive = false
	n.target = 0
	n.erase("ward")
	n.erase("ward_turn")
	n.respawn_at = tick_count + int(def.respawn)
	p.action = {}
	for drop in def.drops:
		if rng.randf() < float(drop.chance):
			_drop(n.map, n.pos, drop.item, rng.randi_range(int(drop.min), int(drop.max)), p.name, LOOT_LIFE, false)
	# Now and then anything of some strength was carrying something better.
	if int(def.level) >= RARE_FROM and rng.randi_range(1, RARE_ODDS) == 1:
		var luck: String = _gem() if rng.randf() < 0.6 else "sunken_casket"
		_drop(n.map, n.pos, luck, 1, p.name, LOOT_LIFE, false)
		p.message("Something rare fell: %s." % DB.item(luck).name.to_lower())
	for who in sharers:
		_hunted(who, n.type)
		if def.get("boss", false):
			who.marks["slew:" + n.type] = "slain"
	_maybe_clue(p, n, int(def.level))
	for who in sharers:
		for quest in who.quests:
			var state: Dictionary = who.quests[quest]
			if state.done:
				continue
			var stage: Dictionary = DB.table("quests")[quest].stages[state.stage]
			if stage.has("kill") and stage.kill.npc == n.type and state.kills < int(stage.kill.count):
				state.kills += 1
				who.message("%s: %d/%d" % [def.name, state.kills, int(stage.kill.count)])

func _hit_event(map_id: String, at: Vector2i, dmg: int, from: Vector2i, style: String) -> void:
	for p in players.values():
		if p.map_id == map_id and _distance(p.pos, at) <= VIEW:
			p.events.append({"t": "hit", "x": at.x, "y": at.y, "dmg": dmg, "fx": from.x, "fy": from.y, "style": style})

## Near enough to its ground to be worth fighting.
func _within_reach(n: Dictionary, p: PlayerState) -> bool:
	return p.map_id == n.map and not p.aboard and _distance(n.home, p.pos) <= 11

## Of those who have hurt it and are still there, the one who has hurt it most.
func _next_foe(n: Dictionary) -> PlayerState:
	var best: PlayerState = null
	var most := 0
	var by: Dictionary = n.get("wounds", {})
	for id in by:
		var other: PlayerState = players.get(id)
		if other != null and by[id] > most and _within_reach(n, other):
			best = other
			most = by[id]
	return best

func _tick_npc(n: Dictionary) -> void:
	n.steps = []
	var def: Dictionary = DB.table("npcs")[n.type]
	if not n.alive:
		if tick_count >= n.respawn_at:
			n.alive = true
			n.hp = int(def.hp)
			n.pos = n.home
		return
	if not def.hostile:
		return
	if n.has("ward_until") and tick_count >= n.ward_until:
		n.erase("ward_until")
		n.erase("ward")
	var map: GameMap = maps[n.map]
	n.cooldown = maxi(n.cooldown - 1, 0)
	var target: PlayerState = players.get(n.target)
	if target != null and not _within_reach(n, target):
		# Someone else may still be at it: turn to them, and heal nothing.
		target = _next_foe(n)
		if target != null:
			n.target = target.id
			_engage(target, n)
		else:
			n.target = 0
			n.hp = int(def.hp)
			n.erase("ward")
			n.erase("ward_turn")
			n.erase("summoned")
			n.erase("risen")
			n.erase("wounds")
	if target == null and int(def.aggro) > 0:
		for p in _around(n.map, n.pos):
			if p.map_id == n.map and not p.aboard and p.active != "unbowed" and _distance(n.pos, p.pos) <= int(def.aggro) \
					and _distance(n.home, p.pos) <= 11 and notices(def, p.quests) and not _engaged_elsewhere(p, n) and map.line_of_sight(n.pos, p.pos):
				target = p
				break
		if target != null:
			n.target = target.id
			n.cooldown = 2
			_engage(target, n)
	if target == null:
		if n.pos != n.home and _distance(n.pos, n.home) > int(def.wander):
			_npc_step(n, n.home)
		elif rng.randf() < 0.12:
			var to: Vector2i = n.pos + GameMap.DIRS[rng.randi() % 4]
			if _distance(to, n.home) <= int(def.wander) and map.can_step(n.pos, to):
				n.pos = to
				n.steps.append(to)
		return
	if def.has("summon"):
		_summon(n, def.summon, target)
	if def.has("wards") and tick_count >= n.get("next_ward", 0):
		_raise_ward(n, def)
	if def.has("slam") and tick_count >= n.get("next_slam", 0):
		_slam(n, def.slam, target)
	var reach := int(def.range)
	if not _in_range(map, n.pos, target.pos, reach):
		_npc_step(n, target.pos)
		return
	if n.cooldown > 0:
		return
	if _engaged_elsewhere(target, n):
		n.target = 0
		return
	_engage(target, n)
	n.cooldown = 4
	var guard_style: String = _weapon(target).style
	var dmg := _roll_hit(int(def.attack), 0, _guard_level(target), target.equipment_bonus("defence"),
		int(def.max_hit), triangle(def.style, guard_style))
	dmg = int(dmg * _warded(target, def.style, 0.3))
	dmg = mini(dmg, target.hp)
	target.hp -= dmg
	_hit_event(n.map, target.pos, dmg, n.pos, def.style)
	target.gain("defense", dmg * 4)
	if dmg > 0 and def.has("drains"):
		n.hp = mini(n.hp + dmg * int(def.drains), int(def.hp))
	if dmg > 0 and def.has("venom"):
		if target.venom == 0:
			target.message("You are poisoned. A healing draught will stop it.")
		target.venom = int(def.venom)
	# Fight back if idle.
	if target.retaliate and target.action.is_empty() and target.ui.type == "":
		target.action = {"kind": "npc", "id": n.id, "verb": "attack", "wait": 0}
	if target.hp <= 0:
		_die(target)

## At each mark of its strength spent, a creature calls others to its side.
func _summon(n: Dictionary, summon: Dictionary, target: PlayerState) -> void:
	var called: int = n.get("summoned", 0)
	var marks: Array = summon.at
	if called >= marks.size() or n.hp * 100 > int(DB.table("npcs")[n.type].hp) * int(marks[called]):
		return
	n.summoned = called + 1
	var map: GameMap = maps[n.map]
	var def: Dictionary = DB.table("npcs")[summon.type]
	var placed := 0
	for d in GameMap.DIRS:
		var at: Vector2i = n.pos + d * 2
		if placed >= int(summon.count):
			break
		if not map.walkable(at):
			continue
		var minion := {"id": _next(), "type": summon.type, "map": n.map, "home": at, "pos": at, "hp": int(def.hp), "alive": true,
			"respawn_at": 0, "target": target.id, "cooldown": 3, "steps": [], "owner": n.id}
		npcs[minion.id] = minion
		placed += 1
	target.message("%s calls for help!" % DB.table("npcs")[n.type].name)

## Those who were called leave when slain, or when their caller has no quarrel.
func _dismiss_minions() -> void:
	for n in npcs.values():
		if n.has("owner"):
			var owner: Dictionary = npcs[n.owner]
			if not n.alive or not owner.alive or owner.target == 0:
				npcs.erase(n.id)

## Those called to a side fight alongside: not one at a time.
static func _kin(a: Dictionary, b: Dictionary) -> bool:
	return a.get("owner", a.id) == b.get("owner", b.id)

## Whether a creature starts on someone of its own accord: soldiers of a war
## only on those who are in it, and a story's enemy no longer on those who have
## already beaten it. Either can still be attacked.
static func notices(def: Dictionary, quests: Dictionary) -> bool:
	if def.has("wakes_after") and not quests.get(def.wakes_after, {}).get("done", false):
		return false
	return not (def.has("rests_after") and quests.get(def.rests_after, {}).get("done", false))

## A boss turns aside one style at a time; its styles come round in order.
func _raise_ward(n: Dictionary, def: Dictionary) -> void:
	var styles: Array = def.wards.styles
	var turn: int = n.get("ward_turn", 0)
	n.ward = styles[turn % styles.size()]
	n.ward_turn = turn + 1
	n.next_ward = tick_count + int(def.wards.every)
	for p in players.values():
		if p.map_id == n.map:
			p.message("%s raises a ward against %s." % [def.name, n.ward])

## Marks the tiles under and around the target; they erupt a few ticks later.
func _slam(n: Dictionary, slam: Dictionary, target: PlayerState) -> void:
	var map: GameMap = maps[n.map]
	var tiles: Array[Vector2i] = []
	var shape: String = slam.get("shape", "burst")
	var warn: String = slam.get("warn", "raises its weapon. Move!")
	if shape == "turns":
		# A smash underfoot, then the ring, and round again.
		n.smashes = int(n.get("smashes", 0)) + 1
		shape = "burst" if n.smashes % 2 == 1 else "ring"
		if shape == "burst":
			warn = "raises a fist over you. Move!"
	match shape:
		"ring":
			# Everything a few paces out; beside the creature, or far off, is safe.
			for x in range(-4, 5):
				for y in range(-4, 5):
					if maxi(absi(x), absi(y)) >= 2 and map.walkable(n.pos + Vector2i(x, y)):
						tiles.append(n.pos + Vector2i(x, y))
		"line":
			# Three wide, from the creature out through whoever it is facing.
			var way: Vector2i = (target.pos - n.pos).sign()
			if way == Vector2i.ZERO:
				way = Vector2i(0, 1)
			var side: Vector2i = Vector2i(1, 0) if way.x == 0 else (Vector2i(0, 1) if way.y == 0 else Vector2i(way.x, 0))
			for i in range(1, 9):
				for across in [-1, 0, 1]:
					var t: Vector2i = n.pos + way * i + side * across
					if map.walkable(t) and not t in tiles:
						tiles.append(t)
			if not target.pos in tiles:
				tiles.append(target.pos)
		_:
			tiles.append(target.pos)
			for d in GameMap.DIRS.slice(0, 4):
				if map.walkable(target.pos + d):
					tiles.append(target.pos + d)
			for i in 6:
				var t: Vector2i = target.pos + Vector2i(rng.randi_range(-2, 2), rng.randi_range(-2, 2))
				if map.walkable(t) and not t in tiles:
					tiles.append(t)
	if tiles.is_empty():
		return
	var sight: int = 0 if target.active != "true_sight" else (3 if target.deep("true_sight") else 2)
	n.next_slam = tick_count + int(slam.every) + sight
	var warning := int(slam.delay) + sight
	hazards.append({"map": n.map, "tiles": tiles, "at": tick_count + warning, "damage": int(slam.damage), "source": n.id})
	target.message("%s %s" % [DB.table("npcs")[n.type].name, warn])

func _resolve_hazards() -> void:
	for h in hazards.duplicate():
		if not npcs[h.source].alive:
			hazards.erase(h)
		elif tick_count >= h.at:
			hazards.erase(h)
			for p in players.values():
				if p.map_id == h.map and p.pos in h.tiles:
					var dmg := mini(h.damage, p.hp)
					p.hp -= dmg
					_hit_event(h.map, p.pos, dmg, npcs[h.source].pos, MELEE)
					if p.hp <= 0:
						_die(p)

func _npc_step(n: Dictionary, to: Vector2i) -> void:
	var map: GameMap = maps[n.map]
	var path := map.find_path(n.pos, func(t): return _adjacent(t, to), to)
	if not path.is_empty():
		n.pos = path[0]
		n.steps.append(n.pos)

## You keep your three most valuable items; the rest wait where you fell.
func _die(p: PlayerState, killer: PlayerState = null) -> void:
	_interrupt(p)
	p.message("Oh dear, you are dead!")
	var carried: Array = []
	var tools: Array = []  # a craft is never lost with a life
	var shots: Array = []  # nor, to a creature, the means to shoot back
	for slot in p.inv:
		# Quest items can't be had twice, so they stay too.
		if slot != null and (DB.item(slot[0]).get("tool", false) or DB.item(slot[0]).get("quest", false)):
			tools.append(slot[0])
		elif slot != null and killer == null and DB.item(slot[0]).get("ammo_item", false):
			shots.append([slot[0], slot[1]])
		elif slot != null:
			if DB.stackable(slot[0]):
				carried.append([slot[0], slot[1]])
			else:
				carried.append([slot[0], 1])
	for slot in p.equip:
		carried.append([p.equip[slot], 1])
	carried.sort_custom(func(a, b): return int(DB.item(a[0]).value) > int(DB.item(b[0]).value))
	p.inv.fill(null)
	p.equip = {}
	# What falls from a boat washes up at the nearest mooring.
	var fell := _ashore(p) if p.aboard else p.pos
	for tool in tools:
		p.add_item(tool, 1)
	for stack in shots:
		p.add_item(stack[0], stack[1])
	for i in carried.size():
		var item: String = carried[i][0]
		var qty: int = carried[i][1]
		if i < 3:
			p.add_item(item, 1)
			qty -= 1
		if qty > 0:
			if killer == null or DB.item(item).get("quest", false):
				_drop(p.map_id, fell, item, qty, p.name, DEATH_PILE_LIFE, true)
			else:
				_drop(p.map_id, fell, item, qty, killer.name, LOOT_LIFE, false)
	for n in npcs.values():
		if n.target == p.id:
			n.target = 0
	p.active = ""
	p.renewal = 0
	p.venom = 0
	p.pvp_timer = 0
	p.aboard = false
	p.path.clear()
	var home := "sanctuary" if p.quests.get("journey", {}).get("done", false) else "greenriver"
	if campaign == "reed":
		home = "hermitage"
	# The far places are havens of their own: waking at their door keeps what
	# was dropped within reach.
	if maps[p.map_id].def.get("haven", false):
		p.pos = maps[p.map_id].spawn
		p.region = p.map_id
		p.message("You wake by the entrance.")
	else:
		p.map_id = "world"
		p.pos = region_spawn(home)
	p.steps = []
	p.hp = p.level("vitality")
	p.devotion = p.max_devotion()
	p.message(("You are mended. " if maps[p.map_id].def.get("haven", false) else "You wake among the pilgrims, mended. ") + ("Your dropped items wait for 15 minutes."
		if killer == null else "The victor claims what you dropped."))

func _drop(map_id: String, at: Vector2i, item: String, qty: int, owner: String, life: int, death: bool) -> void:
	var id := _next()
	ground[id] = {"id": id, "map": map_id, "pos": at, "item": item, "qty": qty, "owner": owner,
		"public_at": tick_count + LOOT_PRIVATE, "expires": tick_count + life, "death": death}

func _sees(p: PlayerState, g: Dictionary) -> bool:
	if g.map != p.map_id:
		return false
	if g.owner == p.name:
		return true
	return not g.death and tick_count >= g.public_at

# ---------------------------------------------------- resources and stations

func _use_object(p: PlayerState, obj: Dictionary) -> void:
	var def: Dictionary = DB.table("objects")[obj.type]
	if def.get("afloat", false) and not p.aboard:
		p.message("That is out on the water. You need to be in your boat.")
		p.action = {}
		return
	if not _approach(p, obj.pos, 1):
		return
	if def.kind == "mooring":
		_moor(p, obj)
		return
	if def.has("faith"):
		p.ui = {"type": "faith", "faith": def.faith}
		p.action = {}
		return
	if def.kind == "resource":
		_gather(p, obj, def)
		return
	if def.kind == "practice":
		_practise(p, def.skill, int(def.level), int(def.xp))
		return
	if def.get("hearth", false):
		if p.count(PlayerState.BOOK) == 0 and int(p.bank.get(PlayerState.BOOK, 0)) == 0:
			p.ensure_book()
			p.message("The stone is warm. A book is in your hands.")
		else:
			p.message("The stone is warm. Your book knows the way here.")
	elif def.has("book"):
		_open_book(p, def.book)
		p.ui = {"type": "book", "book": def.book}
	elif DB.table("recipes").has(obj.type):
		p.ui = {"type": "craft", "station": obj.type}
	elif def.has("dest"):
		_use_gate(p, def)
	elif def.get("task", false):
		if p.marks.has(obj.type):
			p.message("That is already done.")
		else:
			p.action.wait += 1
			if p.action.wait < STUDY_EVERY:
				return
			p.marks[obj.type] = "done"
			p.message(def.done)
	elif def.has("principle"):
		if p.action.wait == 0:
			p.message("You meditate on %s." % def.principle)
		if p.action.wait >= STUDY_EVERY - 1:
			p.marks[obj.type] = "sat"
		_practise(p, "contemplation", 1, 16)
		return
	elif obj.type == "bank":
		p.ui = {"type": "bank"}
	elif obj.type == "prayer_altar":
		# After the pilgrimage, something may be seen here, once.
		if p.quests.get("pilgrimage", {}).get("done", false) and not p.lore.has("vision_rivers"):
			_open_book(p, "vision_rivers")
			p.ui = {"type": "book", "book": "vision_rivers"}
			p.action = {}
			return
		if p.action.wait == 0:
			p.message("You kneel, or simply stand, before the Lady.")
		_practise(p, "devotion", 1, 18)
		if p.action.wait % STUDY_EVERY == 0:
			p.devotion = mini(p.devotion + 4, p.max_devotion())
		return
	elif obj.type == "spring":
		p.hp = p.level("vitality")
		p.energy = 100
		p.message("The water restores you.")
	p.action = {}

func _open_book(p: PlayerState, book: String) -> void:
	if not p.lore.has(book):
		p.lore[book] = true
		p.gain("discernment", 120)
		p.message("You read: %s." % DB.table("books")[book].title)

## Steady training beside a beam, a den, a rift or a shrine.
func _practise(p: PlayerState, skill: String, level: int, xp: int) -> void:
	if p.level(skill) < level:
		p.message("You need %s level %d for that." % [Skills.title(skill), level])
		p.action = {}
		return
	p.action.wait += 1
	if p.action.wait % STUDY_EVERY == 0:
		p.gain(skill, xp)

const READING := 5  # ticks the book takes to read

func _begin_recall(p: PlayerState) -> void:
	if p.recall > 0:
		var left := int(ceil(p.recall * TICK))
		p.message("The book is still gathering itself: %d:%02d to go." % [left / 60, left % 60])
		return
	if p.pvp_timer > 0:
		p.message("You cannot lose yourself in a book while someone is trying to kill you.")
		return
	_interrupt(p)
	p.action = {"kind": "recall", "wait": 0, "hp": p.hp}
	p.message("You open the book and read of home.")

## Reading takes a moment, and a blow loses the place.
func _recall(p: PlayerState) -> void:
	if p.hp < int(p.action.hp) or p.pvp_timer > 0:
		p.action = {}
		p.message("You are struck, and lose your place.")
		return
	p.action.hp = p.hp
	p.action.wait += 1
	if p.action.wait < READING:
		return
	var home := hearth()
	_interrupt(p)
	_move_to(p, "world", home)
	p.recall = PlayerState.RECHARGE
	p.events.append({"t": "recall", "x": home.x, "y": home.y})
	p.message("You close the book at the hearthstone of Aurelheim.")

## The tile beside the capital's hearthstone.
func hearth() -> Vector2i:
	var map: GameMap = maps.world
	for o in map.objects:
		if o.type == "hearthstone":
			for d in GameMap.DIRS:
				if map.walkable(o.pos + d):
					return o.pos + d
	return map.spawn

func _move_to(p: PlayerState, map_id: String, at: Vector2i) -> void:
	p.map_id = map_id
	p.aboard = false
	p.pos = at
	p.steps = []
	p.path.clear()
	for n in npcs.values():
		if n.target == p.id:
			n.target = 0

## A faith is taken up at its own shrine, by someone who has done its rite,
## and set down as freely.
func _choose_faith(p: PlayerState, id: String) -> void:
	if p.ui.type != "faith":
		return
	var faiths := DB.table("faiths")
	var here: String = p.ui.faith
	if id == "":
		if p.faith == here:
			p.faith = ""
			p.message("You set %s down. No one will ask you why." % _way_of(faiths[here]))
		return
	if id != here or p.faith == here:
		return
	var rite: Dictionary = DB.table("quests")[faiths[here].rite]
	if not p.quests.get(faiths[here].rite, {}).get("done", false):
		p.message("First complete %s." % rite.name)
		return
	var before := p.faith
	p.faith = here
	p.message("You take up %s.%s" % [_way_of(faiths[here]), "" if before == "" else " You leave %s as a friend." % faiths[before].name])

## "the way of the Presence", but not "the way of the Way of the Logos".
static func _way_of(faith: Dictionary) -> String:
	return faith.name if faith.name.begins_with("the Way") else "the way of " + faith.name

## What can be worked without going ashore.
static func _from_boat(type: String) -> bool:
	var def: Dictionary = DB.table("objects")[type]
	return def.kind == "mooring" or def.get("afloat", false)

## Somewhere to stand beside the mooring nearest a boat.
func _ashore(p: PlayerState) -> Vector2i:
	var map: GameMap = maps[p.map_id]
	var best := map.spawn
	var best_d := INF
	for o in map.objects:
		if o.type == "mooring" and float(p.pos.distance_squared_to(o.pos)) < best_d:
			for d in GameMap.DIRS:
				if map.walkable(o.pos + d):
					best = o.pos + d
					best_d = p.pos.distance_squared_to(o.pos)
					break
	return best

## Into the boat from a jetty, or out of it onto one.
func _moor(p: PlayerState, obj: Dictionary) -> void:
	var map: GameMap = maps[p.map_id]
	p.action = {}
	if not p.aboard and not p.marks.has("boat"):
		p.message("You have no boat. Anu, at Sapphire Harbour, builds them.")
		return
	for d in GameMap.DIRS:
		var t: Vector2i = obj.pos + d
		if map.walkable(t) if p.aboard else map.sailable(t):
			p.aboard = not p.aboard
			p.pos = t
			p.path.clear()
			p.steps = []
			p.message("You cast off. Click the water to steer." if p.aboard else "You step ashore.")
			# Whatever was after you stays behind.
			for n in npcs.values():
				if n.target == p.id:
					n.target = 0
			return

func _use_gate(p: PlayerState, def: Dictionary) -> void:
	var need: Dictionary = def.get("require", {})
	if campaign == "reed" and def.dest != "world":
		p.message("That way belongs to a later day.")
		return
	if need.has("quest") and not p.quests.get(need.quest, {}).get("done", false):
		p.message("The road is watched. Complete %s first." % DB.table("quests")[need.quest].name)
		return
	if need.has("seen") and not p.marks.has("seen:" + need.seen):
		p.message("The gate will open once you have set foot on %s by boat." % String(need.seen).capitalize())
		return
	if need.has("skill") and p.level(need.skill[0]) < int(need.skill[1]):
		p.message("You need %s level %d to use this gate." % [Skills.title(need.skill[0]), int(need.skill[1])])
		return
	_move_to(p, def.dest, Vector2i(int(def.arrive[0]), int(def.arrive[1])))
	p.gain("navigation", 60)
	p.message("You arrive at %s." % place_name(p.map_id, p.pos))

const SPOT_TURN := 100  # ticks a shoal stays before the spots change about

## Of three fishing spots, one at a time has nothing in it.
func spot_quiet(obj_id: int) -> bool:
	return (tick_count / SPOT_TURN + obj_id) % 3 == 0

## One cast with the method chosen at a fishing spot.
func _fish(p: PlayerState, obj: Dictionary, def: Dictionary) -> void:
	var way: Dictionary = def.methods[0]
	for m in def.methods:
		if m.verb == p.action.get("verb", ""):
			way = m
	if spot_quiet(obj.id):
		p.message("The fish have moved on.")
		p.action = {}
		return
	var level := p.level("fishing")
	var why := ""
	if level < int(way.level):
		why = "You need fishing level %d for that." % int(way.level)
	elif p.count(way.tool) == 0:
		why = "You need a %s for that." % DB.item(way.tool).name.to_lower()
	elif way.bait != "" and p.count(way.bait) == 0:
		why = "You have no %s." % DB.item(way.bait).name.to_lower()
	elif p.free_slots() == 0:
		why = "Your inventory is full."
	if why != "":
		p.message(why)
		p.action = {}
		return
	p.action.wait += 1
	if p.action.wait % 4 != 0:
		return
	if rng.randf() >= minf(0.95, float(way.chance) + (level - int(way.level)) * 0.008):
		return
	var rows: Array = way.catch.filter(func(c): return level >= int(c[1])).map(func(c): return [c[0], c[3], c[2]])
	var row := _weighted(rows)
	if way.bait != "":
		p.remove_item(way.bait, 1)
	p.add_item(row[0], 1)
	p.gain("fishing", int(row[2]))
	p.message("You catch: %s." % DB.item(row[0]).name.trim_prefix("Raw "))
	_find(p, "fishing")

func _gather(p: PlayerState, obj: Dictionary, def: Dictionary) -> void:
	if def.has("methods"):
		_fish(p, obj, def)
		return
	var key := "%s:%d" % [p.map_id, obj.id]
	if depleted.has(key):
		p.action = {}
		return
	if p.level(def.skill) < int(def.level):
		p.message("You need %s level %d for that." % [Skills.title(def.skill), int(def.level)])
		p.action = {}
		return
	var tool: String = def.get("tool", "")
	var keen := 0.0
	if tool == "hatchet" or tool == "pickaxe":
		keen = tool_edge(p, tool)
	if keen < 0.0 or (tool != "" and tool != "hatchet" and tool != "pickaxe" and p.count(tool) == 0):
		p.message("You need a %s for that." % DB.item(tool).name.to_lower())
		p.action = {}
		return
	if p.room_for(def.gives) == 0:
		p.message("Your inventory is full.")
		p.action = {}
		return
	p.action.wait += 1
	if p.action.wait % 3 != 0:
		return
	var blessing := 0.15 if p.active == "blessing_of_abundance" else 0.0
	var gift: float = DB.table("faiths").get(p.faith, {}).get("gather", {}).get(def.skill, 0.0)
	var chance := minf(0.95, (float(def.chance) + (p.level(def.skill) - int(def.level)) * 0.01) * (1.0 + keen) + blessing + gift)
	if rng.randf() >= chance:
		if def.has("watched") and rng.randf() < float(def.watched):
			p.message("You are noticed, and think better of it.")
			p.action = {}
		return
	var span: Array = def.get("amount", [1, 1])
	var got := p.add_item(def.gives, rng.randi_range(int(span[0]), int(span[1])))
	p.gain(def.skill, int(def.xp))
	p.message("You get: %s%s." % [DB.item(def.gives).name, " x%d" % got if got > 1 else ""])
	_find(p, def.skill)
	if def.has("bonus"):
		p.add_item(def.bonus, 1)
	if int(def.respawn) > 0 and rng.randf() < float(def.get("falls", 1.0)):
		depleted[key] = tick_count + int(def.respawn)
		p.action = {}

const FIND_ODDS := 90  # one gathering success in this many turns something up
const FINDS := {"mining": "gem", "woodcutting": "bird_nest", "hunting": "bird_nest", "fishing": "sunken_casket",
	"archaeology": "sunken_casket", "farming": "seed_pouch", "herbalism": "seed_pouch"}
const RARE_ODDS := 50  # and one fall in this many, from level RARE_FROM up
const RARE_FROM := 15
const GEMS := [["uncut_sapphire", 55], ["uncut_emerald", 28], ["uncut_ruby", 13], ["uncut_diamond", 4]]

## Now and then work turns something up.
func _find(p: PlayerState, skill: String) -> void:
	if not FINDS.has(skill) or rng.randi_range(1, FIND_ODDS) != 1:
		return
	var find: String = FINDS[skill]
	if find == "gem":
		find = _gem()
	if p.add_item(find, 1) == 0:
		_drop(p.map_id, p.pos, find, 1, p.name, LOOT_LIFE, false)
	p.message("A rare find: %s!" % DB.item(find).name.to_lower())

func _gem() -> String:
	return _weighted(GEMS)[0]

## A row of [..., weight at index 1, ...] picked by weight.
func _weighted(rows: Array) -> Array:
	var total := 0
	for row in rows:
		total += int(row[1])
	var roll := rng.randi_range(1, total)
	for row in rows:
		roll -= int(row[1])
		if roll <= 0:
			return row
	return rows.back()

func _open(p: PlayerState, slot: int, def: Dictionary) -> void:
	p.inv[slot] = null
	for roll in int(def.get("rolls", 1)):
		var row := _weighted(def.open)
		var qty := rng.randi_range(int(row[2]), int(row[3]))
		var got := p.add_item(row[0], qty)
		if got < qty:
			_drop(p.map_id, p.pos, row[0], qty - got, p.name, LOOT_LIFE, false)
		p.message("Inside the %s: %s%s." % [def.name.to_lower(), DB.item(row[0]).name.to_lower(), " x%d" % qty if qty > 1 else ""])

# ------------------------------------------------------------------- trails

const CLUE_ODDS := 70  # one fall in this many, from level CLUE_FROM up
const CLUE_FROM := 8
const CLUE_FAR := 40  # creatures this strong carry the longer trail

## The riddle a scroll is showing, choosing its trail the first time it is read.
func _clue_step(p: PlayerState, scroll: String) -> Dictionary:
	var tier: String = DB.item(scroll).clue
	var table: Dictionary = DB.table("clues")[tier]
	if not p.clues.has(scroll):
		var left: Array = range(table.steps.size())
		var chosen: Array = []
		for i in int(table.count):
			chosen.append(left.pop_at(rng.randi_range(0, left.size() - 1)))
		p.clues[scroll] = {"steps": chosen, "at": 0}
	var trail: Dictionary = p.clues[scroll]
	return table.steps[int(trail.steps[int(trail.at)])]

func _dig(p: PlayerState, scroll: String) -> void:
	var step := _clue_step(p, scroll)
	if step.kind != "dig" or p.aboard:
		p.message("There is nothing to dig for here.")
		return
	var nearest := 9999
	if p.map_id == step.map:
		for spot in step.spots:
			nearest = mini(nearest, _distance(p.pos, Vector2i(int(spot[0]), int(spot[1]))))
	if nearest <= int(step.reach):
		_solved(p, scroll)
	else:
		p.message("You dig. Nothing, but this feels close." if nearest <= int(step.reach) + 14 else "You dig, and find nothing.")

## Someone a scroll points at has been spoken to.
func _asked(p: PlayerState, npc: String) -> void:
	for scroll in p.clues.keys():
		if p.count(scroll) > 0:
			var step := _clue_step(p, scroll)
			if step.kind == "talk" and step.who == npc:
				_solved(p, scroll)

func _solved(p: PlayerState, scroll: String) -> void:
	var trail: Dictionary = p.clues[scroll]
	trail.at = int(trail.at) + 1
	if trail.at < trail.steps.size():
		p.message("You find the next riddle: %s" % _clue_step(p, scroll).text)
		return
	p.clues.erase(scroll)
	p.remove_item(scroll, 1)
	var casket: String = "trail_casket_" + DB.item(scroll).clue
	if p.add_item(casket, 1) == 0:
		p.bank[casket] = int(p.bank.get(casket, 0)) + 1
	p.trails += 1
	p.message("The trail ends! You receive: %s. (%d trails finished)" % [DB.item(casket).name.to_lower(), p.trails])

## A creature of some strength may have been carrying a scroll.
func _maybe_clue(p: PlayerState, n: Dictionary, level: int) -> void:
	if level < CLUE_FROM or rng.randi_range(1, CLUE_ODDS) != 1:
		return
	var scroll := "clue_far" if level >= CLUE_FAR else "clue_near"
	if p.count(scroll) == 0 and int(p.bank.get(scroll, 0)) == 0:
		p.clues.erase(scroll)
		_drop(n.map, n.pos, scroll, 1, p.name, LOOT_LIFE, false)
		p.message("A clue scroll fell!")

# ------------------------------------------------------------------- hunts

## Quarry suited to the hunter: nothing far above them, nothing long outgrown.
func _give_hunt(p: PlayerState) -> void:
	if not p.hunt.is_empty():
		p.message("Your hunt: %d more %s, %s." % [int(p.hunt.left), DB.table("npcs")[p.hunt.foe].name.to_lower(), _haunt(p.hunt.foe)])
		return
	var level := p.combat_level()
	var prey: Array = DB.table("npcs").huntmaster.prey
	var fit := prey.filter(func(row): return int(row[1]) <= level + 4 and int(row[1]) >= level * 2 / 3 - 8)
	if fit.is_empty():
		fit = prey.filter(func(row): return int(row[1]) <= maxi(level + 4, int(prey[0][1])))
		fit = fit.slice(maxi(fit.size() - 5, 0))
	var row: Array = fit[rng.randi_range(0, fit.size() - 1)]
	var count := rng.randi_range(12, 30)
	p.hunt = {"foe": row[0], "left": count, "total": count}
	p.message("Hunt %d of %s, %s." % [count, DB.table("npcs")[row[0]].name.to_lower(), _haunt(row[0])])

func _haunt(foe: String) -> String:
	for row in DB.table("npcs").huntmaster.prey:
		if row[0] == foe:
			return "in " + String(row[2]).trim_prefix("The ").insert(0, "the " if String(row[2]).begins_with("The ") else "")
	return "abroad"

func _hunted(p: PlayerState, type: String) -> void:
	if p.hunt.is_empty() or p.hunt.foe != type:
		return
	p.hunt.left = int(p.hunt.left) - 1
	if p.hunt.left > 0:
		if int(p.hunt.left) % 5 == 0:
			p.message("Hunt: %d to go." % p.hunt.left)
		return
	var level := int(DB.table("npcs")[type].level)
	var total := int(p.hunt.total)
	p.hunt = {}
	p.hunts_done += 1
	var points := (3 + level / 12) * (5 if p.hunts_done % 10 == 0 else 1)
	p.hunt_points += points
	p.gain("vitality", total * level * 4)
	if p.add_item(COIN, total * level) == 0:
		p.bank[COIN] = int(p.bank.get(COIN, 0)) + total * level
	p.message("Hunt finished! %d hunt points (%d in all). Return to Garran for another." % [points, p.hunt_points])

func _drop_hunt(p: PlayerState) -> void:
	if p.hunt.is_empty():
		p.message("You have no hunt to call off.")
	elif p.hunt_points < 2:
		p.message("That costs 2 hunt points.")
	else:
		p.hunt_points -= 2
		p.hunt = {}
		p.message("The hunt is called off.")

func _redeem(p: PlayerState, item: String, cost: int) -> void:
	if p.hunt_points < cost:
		p.message("You need %d hunt points; you have %d." % [cost, p.hunt_points])
	elif p.add_item(item, 1) == 0:
		p.message("Your inventory is full.")
	else:
		p.hunt_points -= cost
		p.message("You receive: %s." % DB.item(item).name)

func _craft(p: PlayerState) -> void:
	var a := p.action
	a.wait += 1
	if a.wait % 3 != 1:
		return
	var r: Dictionary = DB.table("recipes")[a.station][a.index]
	var fail := ""
	if p.level(r.skill) < int(r.level):
		fail = "You need %s level %d for that." % [Skills.title(r.skill), int(r.level)]
	for item in r.inputs:
		if p.count(item) < int(r.inputs[item]):
			fail = "You need %d x %s." % [int(r.inputs[item]), DB.item(item).name]
	if fail != "":
		if a.wait == 1:
			p.message(fail)
		p.action = {}
		return
	var held := p.inv.duplicate(true)
	for item in r.inputs:
		p.remove_item(item, int(r.inputs[item]))
	if r.output == "":
		p.gain(r.skill, int(r.xp) * (2 if festival() else 1))
		p.devotion = mini(p.devotion + 5, p.max_devotion())
		p.message("You leave your offering. Nothing is asked in return.")
		_made_one(p)
		return
	var burnt: bool = r.burn and rng.randf() < maxf(0.0, 0.35 - (p.level(r.skill) - int(r.level)) * 0.02)
	var out: String = "burnt_food" if burnt else r.output
	if p.room_for(out) < int(r.qty):
		p.inv = held
		p.message("Your inventory is full.")
		p.action = {}
		return
	p.add_item(out, int(r.qty))
	if burnt:
		p.message("You burn the food.")
	else:
		p.gain(r.skill, int(r.xp))
		p.message("You make: %s." % r.name)
	_made_one(p)

## Counts off one of the number asked for, burnt or not.
func _made_one(p: PlayerState) -> void:
	p.action.left -= 1
	if p.action.left <= 0:
		p.action = {}

# -------------------------------------------------- items, shields, bank, shop

## Devotion powers: wards and auras toggle; the rest act at once.
func _use_ability(p: PlayerState, id: String) -> void:
	var abilities := DB.table("abilities")
	if id == "" or p.active == id:
		p.active = ""
		return
	if not abilities.has(id):
		return
	var a: Dictionary = abilities[id]
	var needed: String = a.get("quest", "")
	if needed != "" and not p.quests.get(needed, {}).get("done", false):
		p.message("Complete %s first." % DB.table("quests")[needed].name)
		return
	var skill: String = a.get("skill", "devotion")
	if p.level(skill) < int(a.level):
		p.message("You need %s level %d for %s." % [Skills.title(skill), int(a.level), a.name])
		return
	if a.kind != "instant":
		if p.devotion <= 0:
			p.message("Your devotion is spent. Pray at an altar, or rest a while.")
		else:
			p.active = id
		return
	var cost := int(a.cost)
	if id == "seventh_arm" and p.deep(id):
		cost /= 2
	if p.devotion < cost:
		p.message("You need %d devotion for %s." % [cost, a.name])
		return
	p.devotion -= cost
	if id == "compassionate_restoration":
		p.hp = mini(p.hp + p.level("vitality") / 4, p.level("vitality"))
	elif id == "sevenfold_liberation":
		p.hp = p.level("vitality")
		p.energy = 100
	elif id == "unbound_step":
		p.energy = 100
	elif id == "open_hand":
		var reach := 6 if p.deep(id) else 3
		var part := 3 if p.deep(id) else 4
		for other in players.values():
			if other.map_id == p.map_id and _distance(other.pos, p.pos) <= reach:
				other.hp = mini(other.hp + other.level("vitality") / part, other.level("vitality"))
				if other != p:
					other.message("%s's open hand restores you." % p.name)
	elif id == "green_rising":
		p.renewal = RENEWAL_TICKS * 3 / 2 if p.deep(id) else RENEWAL_TICKS
	elif id == "seventh_arm":
		if p.pvp_timer > 0:
			p.devotion += cost
			p.message("Not in the middle of a fight.")
			return
		_interrupt(p)
		_move_to(p, "world", region_spawn("sanctuary"))
	p.message("%s answers." % a.name)
	p.gain("devotion", cost * 6)

## Devotion is spent while a power is held and returns on its own otherwise.
## Running out ends the power and costs nothing more.
func _drain(p: PlayerState) -> void:
	if p.active != "":
		var every := 2 if DB.table("abilities").get(p.active, {}).get("kind") == "ward" else 4
		if DB.table("faiths").get(p.faith, {}).get("calm", false):
			every += every / 2
		if tick_count % every == 0:
			p.devotion -= 1
			p.gain("devotion", 2)
			if p.devotion <= 0:
				p.devotion = 0
				p.active = ""
				p.message("Your devotion is spent for now. It will return.")
	elif tick_count % 12 == 0 and p.devotion < p.max_devotion():
		p.devotion += 1

func _item_action(p: PlayerState, slot: int, verb: String) -> void:
	if slot < 0 or slot >= p.INV_SIZE or p.inv[slot] == null or trades.has(p.id):
		return
	var item: String = p.inv[slot][0]
	var def := DB.item(item)
	match verb:
		"equip":
			if not def.has("slot"):
				return
			for skill in def.req:
				if p.level(skill) < int(def.req[skill]):
					p.message("You need %s level %d to equip that." % [Skills.title(skill), int(def.req[skill])])
					return
			# A two-handed weapon and a shield cannot be held together.
			var clash := ""
			if def.get("two_handed", false):
				clash = "shield"
			elif def.slot == "shield" and p.equip.has("weapon") and DB.item(p.equip.weapon).get("two_handed", false):
				clash = "weapon"
			var previous: String = p.equip.get(def.slot, "")
			if clash != "" and p.equip.has(clash) and previous != "" and p.free_slots() == 0:
				p.message("Your inventory is full.")
				return
			p.inv[slot] = null if previous == "" else [previous, 1]
			p.equip[def.slot] = item
			if clash != "" and p.equip.has(clash):
				p.add_item(p.equip[clash], 1)
				p.equip.erase(clash)
			p.devotion = mini(p.devotion, p.max_devotion())
		"open":
			if def.has("open"):
				_open(p, slot, def)
		"bury":
			if def.has("bury"):
				p.inv[slot] = null
				p.message("You dig a hole and lay the bones to rest.")
				p.gain("devotion", int(def.bury) * (2 if festival() else 1))
		"read":
			if def.get("recall", false):
				_begin_recall(p)
			elif def.has("clue"):
				p.message("The scroll reads: %s" % _clue_step(p, item).text)
		"dig":
			if def.has("clue"):
				_dig(p, item)
		"eat":
			if def.has("heal") and p.eat_cooldown == 0:
				p.eat_cooldown = 3
				p.cooldown = maxi(p.cooldown, 2)
				p.inv[slot] = null
				p.hp = mini(p.hp + int(def.heal), p.level("vitality"))
				p.message("You eat the %s." % def.name.to_lower())
				if DB.item(item).get("cures", item == "healing_draught") and p.venom > 0:
					p.venom = 0
					p.message("The poison is stopped.")
		"drop":
			if p.aboard:
				p.message("It would go to the bottom. Put in first.")
				return
			if def.get("quest", false):
				p.message("That belongs to your story. Keep it, or bank it.")
				return
			_drop(p.map_id, p.pos, item, p.inv[slot][1], p.name, LOOT_LIFE, false)
			p.inv[slot] = null

func _bank(p: PlayerState, c: Dictionary) -> void:
	if p.ui.type != "bank":
		return
	match _str(c, "op"):
		"deposit":
			var slot := _int(c, "slot")
			if slot >= 0 and slot < p.INV_SIZE and p.inv[slot] != null:
				var item: String = p.inv[slot][0]
				var qty := p.remove_item(item, maxi(_int(c, "qty", 1), 0))
				if qty > 0:
					_into_bank(p, item, qty)
		"deposit_all":
			for slot in p.inv:
				if slot != null:
					_into_bank(p, slot[0], slot[1])
			p.inv.fill(null)
		"withdraw":
			var item := _str(c, "item")
			if p.bank.has(item):
				var out := item
				if c.get("note") is bool and c.note:
					if DB.table("items").has("note_" + item):
						out = "note_" + item
					else:
						p.message("That cannot be withdrawn as a note.")
				var got := p.add_item(out, clampi(_int(c, "qty", 1), 0, p.bank[item]))
				p.bank[item] -= got
				if p.bank[item] <= 0:
					p.bank.erase(item)
				if got == 0:
					p.message("Your inventory is full.")

## A note goes back into the strongbox as the goods it stands for.
func _into_bank(p: PlayerState, item: String, qty: int) -> void:
	var goods: String = DB.item(item).get("note_of", item)
	p.bank[goods] = p.bank.get(goods, 0) + qty

static func buy_price(item: String) -> int:
	return maxi(1, int(DB.item(item).value))

static func sell_price(item: String) -> int:
	return int(DB.item(item).value * 0.4)

## "" if sold to this player, "-" if the shop doesn't stock it, else why not.
static func shop_refusal(p: PlayerState, shop: String, item: String) -> String:
	for entry in DB.table("shops")[shop].stock:
		var id: String = entry.item if entry is Dictionary else entry
		if id != item:
			continue
		if entry is Dictionary and p.faction.get(entry.faction, 0) < int(entry.rep):
			return "You need %d standing with the %s." % [int(entry.rep), DB.table("factions")[entry.faction].name]
		var mastery: String = DB.item(item).get("mastery", "")
		if mastery != "" and p.level(mastery) < Skills.MAX_LEVEL:
			return "Only a master of %s may wear that." % Skills.title(mastery)
		return ""
	return "-"

func _shop(p: PlayerState, c: Dictionary) -> void:
	if p.ui.type != "shop":
		return
	# Buying is capped; selling a stack of notes may run to any number held.
	var qty := clampi(_int(c, "qty", 1), 0, 1000 if _str(c, "op") == "buy" else 1000000000)
	match _str(c, "op"):
		"buy":
			var item := _str(c, "item")
			var why := shop_refusal(p, p.ui.shop, item)
			if why != "":
				if why != "-":
					p.message(why)
				return
			var price := buy_price(item)
			qty = mini(qty, p.count(COIN) / price)
			if qty <= 0:
				p.message("You can't afford that.")
				return
			var held := p.inv.duplicate(true)
			p.remove_item(COIN, qty * price)
			var got := p.add_item(item, qty)
			if got < qty:
				p.inv = held
				p.remove_item(COIN, got * price)
				if p.add_item(item, got) < got or got == 0:
					p.inv = held
					p.message("Your inventory is full.")
		"sell":
			var slot := _int(c, "slot")
			if slot < 0 or slot >= p.INV_SIZE or p.inv[slot] == null:
				return
			var item: String = p.inv[slot][0]
			if item == COIN or DB.item(item).get("quest", false) or sell_price(item) <= 0:
				p.message("Nobody will buy that.")
				return
			qty = mini(qty, p.count(item))
			var held := p.inv.duplicate(true)
			p.remove_item(item, qty)
			if p.add_item(COIN, qty * sell_price(item)) < qty * sell_price(item):
				p.inv = held
				p.message("Your inventory is full.")

# -------------------------------------------------------- dialogue and quests

static func quest_stage(p: PlayerState, quest: String):
	if not p.quests.has(quest):
		return "new"
	if p.quests[quest].done:
		# A contract that is finished is there to be taken again.
		return "new" if DB.table("quests")[quest].get("repeat", false) else "done"
	return p.quests[quest].stage

## What can be handed in: the bag, plus the bank for quest items.
static func _held(p: PlayerState, item: String) -> int:
	return p.count(item) + (int(p.bank.get(item, 0)) if DB.item(item).get("quest", false) else 0)

func stage_ready(p: PlayerState, quest: String) -> bool:
	var state: Dictionary = p.quests.get(quest, {})
	if state.is_empty() or state.done:
		return false
	var stage: Dictionary = DB.table("quests")[quest].stages[state.stage]
	if stage.has("kill") and state.kills < int(stage.kill.count):
		return false
	for mark in stage.get("visit", []):
		if not p.marks.has(mark):
			return false
	for book in stage.get("read", []):
		if not p.lore.has(book):
			return false
	for item in stage.get("bring", {}):
		if _held(p, item) < int(stage.bring[item]):
			return false
	return true

func _condition(p: PlayerState, c: Dictionary) -> bool:
	for part in c.get("all", []):
		if not _condition(p, part):
			return false
	if c.has("quest"):
		var want = c.get("stage", "new")
		var have = quest_stage(p, c.quest)
		if typeof(have) == TYPE_STRING:
			if not (want is String and want == have):
				return false
		elif want is String or int(want) != have:
			return false
		if c.has("ready") and stage_ready(p, c.quest) != c.ready:
			return false
	if c.has("rep") and p.faction.get(c.rep[0], 0) < int(c.rep[1]):
		return false
	if c.has("faith") and p.faith != c.faith:
		return false
	if c.has("mark") and p.marks.get(c.mark[0], "") != c.mark[1]:
		return false
	for item in c.get("has", {}):
		if p.count(item) < int(c.has[item]):
			return false
	return true

## Opens a dialogue node; an empty node means "pick this speaker's entry".
func _talk(p: PlayerState, npc: String, node: String) -> void:
	var tree: Dictionary = DB.table("dialogues")[npc]
	if node == "":
		for entry in tree.entry:
			if not entry.has("if") or _condition(p, entry["if"]):
				node = entry.node
				break
	var options: Array = []
	var all: Array = tree.nodes[node].options
	for i in all.size():
		if not all[i].has("if") or _condition(p, all[i]["if"]):
			options.append({"text": all[i].text, "index": i})
	p.ui = {"type": "dialogue", "npc": npc, "node": node, "text": tree.nodes[node].text, "options": options}

func _choose(p: PlayerState, choice: int) -> void:
	if p.ui.type != "dialogue" or choice < 0 or choice >= p.ui.options.size():
		return
	var npc: String = p.ui.npc
	var option: Dictionary = DB.table("dialogues")[npc].nodes[p.ui.node].options[p.ui.options[choice].index]
	p.ui = {"type": ""}
	for act in option.get("do", []):
		match act[0]:
			"start_quest":
				if quest_stage(p, act[1]) is String and quest_stage(p, act[1]) == "new":
					var times := int(p.quests.get(act[1], {}).get("times", 0))
					p.quests[act[1]] = {"stage": 0, "kills": 0, "done": false}
					if times > 0:
						p.quests[act[1]].times = times
					# A pilgrimage is walked after it is asked for.
					for stage in DB.table("quests")[act[1]].stages:
						for mark in stage.get("visit", []):
							p.marks.erase(mark)
					p.message("Quest started: %s." % DB.table("quests")[act[1]].name)
			"advance":
				_advance(p, act[1])
			"mark":
				p.marks[act[1]] = act[2]
			"vision":
				_open_book(p, act[1])
				p.ui = {"type": "book", "book": act[1]}
			"rep":
				_raise_standing(p, act[1], int(act[2]))
			"shop":
				p.ui = {"type": "shop", "shop": act[1]}
			"hunt":
				_give_hunt(p)
			"hunt_drop":
				_drop_hunt(p)
			"redeem":
				_redeem(p, act[1], int(act[2]))
	if option.has("goto"):
		_talk(p, npc, option.goto)

## Completes the current stage if its requirement is met, taking any items it
## asked for. Checked here, not when the dialogue opened: the player may have
## dropped or banked them since.
func _advance(p: PlayerState, quest: String) -> void:
	var state: Dictionary = p.quests.get(quest, {})
	if state.is_empty() or state.done:
		return
	var def: Dictionary = DB.table("quests")[quest]
	var stage: Dictionary = def.stages[state.stage]
	if not stage_ready(p, quest):
		if stage.has("bring"):
			p.message("You no longer have everything that was asked for.")
		return
	for item in stage.get("bring", {}):
		var taken := p.remove_item(item, int(stage.bring[item]))
		if taken < int(stage.bring[item]) and p.bank.has(item):
			p.bank[item] -= int(stage.bring[item]) - taken
			if p.bank[item] <= 0:
				p.bank.erase(item)
	if state.stage + 1 < def.stages.size():
		state.stage += 1
		state.kills = 0
		return
	state.done = true
	p.events.append({"t": "quest"})
	p.message("Quest complete: %s!" % def.name)
	if def.has("deepens"):
		var power: Dictionary = DB.table("abilities")[def.deepens]
		p.message("%s deepens. %s" % [power.name, power.deeper])
	for skill in def.reward.xp:
		p.gain(skill, int(def.reward.xp[skill]))
	if def.get("repeat", false):
		state.times = int(state.get("times", 0)) + 1
	for f in def.reward.get("rep", {}):
		_raise_standing(p, f, int(def.reward.rep[f]))
	for mark in def.reward.get("marks", []):
		p.marks[mark] = "yes"
	for item in def.reward.items:
		var qty := int(def.reward.items[item])
		var got := p.add_item(item, qty)
		if got < qty:
			p.bank[item] = p.bank.get(item, 0) + qty - got
			p.message("No room: %s was sent to your bank." % DB.item(item).name)

static func rank_of(faction: String, standing: int) -> String:
	var rank := ""
	for step in DB.table("factions")[faction].ranks:
		if standing >= int(step[0]):
			rank = step[1]
	return rank

func _raise_standing(p: PlayerState, faction: String, amount: int) -> void:
	var was: int = p.faction.get(faction, 0)
	p.faction[faction] = was + amount
	var name: String = DB.table("factions")[faction].name
	if rank_of(faction, was) != rank_of(faction, was + amount):
		p.message("You are now %s of the %s." % [rank_of(faction, was + amount), name])
	else:
		p.message("Your standing with the %s rises." % name)

# ------------------------------------------------------------------- trading

func _request_trade(p: PlayerState, other: PlayerState) -> void:
	if trades.has(p.id) or trades.has(other.id):
		p.message("That player is busy.")
		return
	if other.trade_request == p.id and _adjacent(p.pos, other.pos):
		var t := {"a": p.id, "b": other.id, "offer": {p.id: {}, other.id: {}}, "ok": {p.id: false, other.id: false}, "stage": 1}
		trades[p.id] = t
		trades[other.id] = t
		for who in [p, other]:
			who.action = {}
			who.path.clear()
			who.ui = {"type": "trade"}
			who.trade_request = 0
	else:
		p.trade_request = other.id
		p.message("Sending a trade request to %s..." % other.name)
		other.events.append({"t": "msg", "text": "%s wishes to trade with you. Right-click them to accept." % p.name})

func _cancel_trade(id: int, why: String) -> void:
	if not trades.has(id):
		return
	var t: Dictionary = trades[id]
	for who in [t.a, t.b]:
		trades.erase(who)
		if players.has(who):
			players[who].ui = {"type": ""}
			players[who].message(why)

func _trade_command(p: PlayerState, c: Dictionary) -> void:
	if not trades.has(p.id):
		return
	var t: Dictionary = trades[p.id]
	var mine: Dictionary = t.offer[p.id]
	var changed := false
	match _str(c, "op"):
		"offer":
			var slot := _int(c, "slot")
			if t.stage == 1 and slot >= 0 and slot < p.INV_SIZE and p.inv[slot] != null:
				var item: String = p.inv[slot][0]
				if DB.item(item).get("quest", false):
					p.message("That can't be traded.")
					return
				var total := mini(mine.get(item, 0) + maxi(_int(c, "qty", 1), 0), p.count(item))
				changed = total != mine.get(item, 0)
				if total > 0:
					mine[item] = total
		"remove":
			var item := _str(c, "item")
			if t.stage == 1 and mine.has(item):
				mine.erase(item)
				changed = true
		"accept":
			# The client names the screen it saw, so a late click can't confirm the next one.
			if _int(c, "stage") != t.stage:
				return
			t.ok[p.id] = true
			if t.ok[t.a] and t.ok[t.b]:
				if t.stage == 1:
					t.stage = 2
					t.ok = {t.a: false, t.b: false}
				else:
					_complete_trade(t)
		"decline":
			_cancel_trade(p.id, "Trade declined.")
	if changed:
		t.ok = {t.a: false, t.b: false}

## Swaps both offers at once, or neither.
func _complete_trade(t: Dictionary) -> void:
	var a: PlayerState = players[t.a]
	var b: PlayerState = players[t.b]
	var held_a := a.inv.duplicate(true)
	var held_b := b.inv.duplicate(true)
	var ok := true
	for pair in [[a, t.offer[t.a]], [b, t.offer[t.b]]]:
		for item in pair[1]:
			ok = pair[0].remove_item(item, pair[1][item]) == pair[1][item] and ok
	for pair in [[b, t.offer[t.a]], [a, t.offer[t.b]]]:
		for item in pair[1]:
			ok = pair[0].add_item(item, pair[1][item]) == pair[1][item] and ok
	if not ok:
		a.inv = held_a
		b.inv = held_b
		_cancel_trade(t.a, "Trade failed: not enough inventory space.")
		return
	needs_save = true
	_cancel_trade(t.a, "Trade complete.")

# ----------------------------------------------------------------- snapshots

## The skill being practised at a resource, station or shrine; otherwise "".
func _doing(p: PlayerState) -> String:
	if p.action.get("kind") == "light":
		return "cooking"
	if p.action.get("kind") == "chop" and p.steps.is_empty() and _adjacent(p.pos, p.action.pos):
		return "woodcutting"
	if p.action.get("kind") == "recall":
		return "devotion"
	if p.action.get("kind") == "craft":
		return DB.table("recipes")[p.action.station][p.action.index].skill
	if p.action.get("kind") == "object" and p.steps.is_empty() \
			and _adjacent(p.pos, maps[p.map_id].objects[p.action.id].pos):
		var obj: Dictionary = DB.table("objects")[maps[p.map_id].objects[p.action.id].type]
		if obj.has("principle"):
			return "contemplation"
		return obj.get("skill", "devotion" if obj.model == "prayer" else "work")
	return ""

## What one player is allowed to know this tick.
## The others a player is told about: everyone in view, or in a crowd the
## nearest of them. The player is always first.
func _nearest_players(p: PlayerState, here: Array) -> Array:
	var rings: Array = []
	rings.resize(VIEW + 1)
	for other in here:
		if other.id != p.id:
			var d := _distance(other.pos, p.pos)
			if d <= VIEW:
				if rings[d] == null:
					rings[d] = []
				rings[d].append(other)
	var out: Array = [p]
	for ring in rings:
		if ring != null:
			for other in ring:
				if out.size() > CROWD:
					return out
				out.append(other)
	return out

## `views` may be shared between the snapshots of one tick, so that what many
## can see is worked out once; leave it empty otherwise.
func snapshot(id: int, views: Dictionary = {}) -> Dictionary:
	var p: PlayerState = players[id]
	var s := {"tick": tick_count, "map": p.map_id, "players": [], "npcs": [], "depleted": [], "ground": []}
	if views.is_empty():
		views.players = {}  # map -> [PlayerState]
		views.npcs = {}  # map -> [view]
		views.seen = {}  # player id -> view
		for other in players.values():
			views.players.get_or_add(other.map_id, []).append(other)
		for n in npcs.values():
			if n.alive:
				views.npcs.get_or_add(n.map, {}).get_or_add(n.pos / CELL, []).append({"id": n.id, "type": n.type, "pos": n.pos, "steps": n.steps, "hp": n.hp, "ward": n.get("ward", "")})
	for other in _nearest_players(p, views.players.get(p.map_id, [])):
		var view: Dictionary = views.seen.get_or_add(other.id, {})
		if view.is_empty():
			view.merge({"id": other.id, "name": other.name, "pos": other.pos, "steps": other.steps,
				"hp": other.hp, "max_hp": other.level("vitality"), "equip": other.equip,
				"active": other.active, "aboard": other.aboard, "species": other.species, "doing": _doing(other), "tool": _in_hand(other, _doing(other)), "face": other.action.pos if other.action.get("kind") == "chop" else null, "look": other.look, "pvp": in_pvp(other), "level": other.combat_level()})
		s.players.append(view)
	var cells: Dictionary = views.npcs.get(p.map_id, {})
	var low := (p.pos - Vector2i(VIEW, VIEW)).maxi(0) / CELL
	var high := (p.pos + Vector2i(VIEW, VIEW)) / CELL
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			for view in cells.get(Vector2i(x, y), []):
				if _distance(view.pos, p.pos) <= VIEW:
					s.npcs.append(view)
	for key in depleted:
		if key.get_slice(":", 0) == p.map_id:
			var obj: Dictionary = maps[p.map_id].objects[int(key.get_slice(":", 1))]
			if _distance(obj.pos, p.pos) <= VIEW:
				s.depleted.append(obj.id)
	for obj in maps[p.map_id].objects:
		if DB.table("objects")[obj.type].get("roams", false) and _distance(obj.pos, p.pos) <= VIEW and spot_quiet(obj.id):
			s.depleted.append(obj.id)
	for g in ground.values():
		if _sees(p, g) and _distance(g.pos, p.pos) <= VIEW:
			s.ground.append({"id": g.id, "pos": g.pos, "item": g.item, "qty": g.qty})
	s.felled = []
	for at in felled.get(p.map_id, {}):
		if _distance(at, p.pos) <= VIEW:
			s.felled.append(at)
	s.fires = []
	for f in fires.values():
		if f.map == p.map_id and _distance(f.pos, p.pos) <= VIEW:
			s.fires.append({"id": f.id, "pos": f.pos})
	s.hazards = []
	for h in hazards:
		if h.map == p.map_id and _distance(h.tiles[0], p.pos) <= VIEW:
			s.hazards.append({"tiles": h.tiles.duplicate(), "ticks": h.at - tick_count})
	s.pile = {}
	for g in ground.values():
		if g.death and g.owner == p.name:
			var left := int((g.expires - tick_count) * TICK)
			if s.pile.is_empty() or left < s.pile.seconds:
				s.pile = {"map": g.map, "pos": g.pos, "seconds": left}
	var quest_view := {}
	for q in p.quests:
		quest_view[q] = p.quests[q].duplicate()
		quest_view[q].ready = stage_ready(p, q)
	var ui: Dictionary = p.ui.duplicate(true)
	if ui.type == "bank":
		ui.items = p.bank.duplicate()
	elif ui.type == "trade" and trades.has(id):
		var t: Dictionary = trades[id]
		var them: int = t.b if t.a == id else t.a
		ui.merge({"with": players[them].name, "stage": t.stage, "mine": t.offer[id].duplicate(),
			"theirs": t.offer[them].duplicate(), "ok": t.ok[id], "their_ok": t.ok[them]})
	s.festival = festival()
	s.you = {"id": id, "hp": p.hp, "devotion": p.devotion, "max_devotion": p.max_devotion(), "species": p.species, "created": p.created,
		"name": p.name, "faction": p.faction.duplicate(),
		"run": p.run, "energy": p.energy, "active": p.active, "xp": p.xp.duplicate(),
		"inv": p.inv.duplicate(true), "equip": p.equip.duplicate(), "quests": quest_view,
		"level": p.combat_level(), "ui": ui, "stance": p.stance, "retaliate": p.retaliate,
		"look": p.look.duplicate(), "pvp": in_pvp(p), "venom": p.venom > 0, "aboard": p.aboard, "faith": p.faith, "recall": p.recall, "trails": p.trails, "hunts_done": p.hunts_done,
		"riddles": p.clues.keys().filter(func(k): return p.count(k) > 0).map(func(k): return _clue_step(p, k).text), "special": p.special, "special_armed": p.special_armed, "hunt": p.hunt.duplicate(), "hunt_points": p.hunt_points, "spell": p.spell, "friends": p.friends.map(func(f): return {"name": f, "online": _online(f) != null}), "campaign": campaign, "lore": p.lore.duplicate(), "marks": p.marks.duplicate()}
	s.events = p.events.duplicate()
	return s

## Call once per tick after every player's snapshot has been taken.
func clear_events() -> void:
	for p in players.values():
		p.events.clear()
