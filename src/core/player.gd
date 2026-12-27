class_name PlayerState
extends RefCounted
## Everything the server knows about one character.

const INV_SIZE := 28
const EQUIP_SLOTS := ["head", "neck", "cape", "body", "weapon", "shield", "legs", "hands", "feet", "ring"]
const SAVE_VERSION := 13
const SEA_MARGIN := 60  # how far the continent moved when the sea came round it
const SPECIES := {
	"human": "Amentharan Human", "pleiadian": "Pleiadian", "amphibinoid": "Amphibinoid Reptilian",
	"mantid": "Mantid", "machine": "Awakened Machine", "emerald_kin": "Emerald Kin",
}
## Old sci-fi skills and the medieval ones their experience moves into.
const OLD_SKILLS := {
	"bladecraft": ["attack", "strength"], "photonics": ["archery"], "disciplines": ["sorcery"], "guard": ["defense"],
	"vitality": ["vitality"], "mining": ["mining"], "cultivation": ["farming"], "salvaging": ["archaeology"],
	"aquaculture": ["fishing"], "forging": ["smithing"], "cookery": ["cooking"], "engineering": ["crafting"],
	"navigation": ["navigation"], "contemplation": ["contemplation"], "archaeology": ["archaeology"], "infiltration": ["stealth"],
}
const MAX_STACK := 1_000_000_000
## The island faiths became schools of Min-Hapi: what a save holds keeps its worth.
const RENAMED := {"tidekeepers": "presence", "lantern_quiet": "unsaid", "ember_hearth": "mending_hand", "reckoners": "open_question",
	"tidekeepers_cloak": "presence_cloak", "lantern_quiet_cloak": "unsaid_cloak", "ember_hearth_cloak": "mending_hand_cloak", "reckoners_cloak": "open_question_cloak"}
const STANCES := ["accurate", "aggressive", "defensive", "balanced"]
const LOOKS := {
	"hair": ["#4a3426", "#c87a38", "#e8d090", "#141018", "#c8c4bc", "#7a2418"],
	"skin": ["#d8ad88", "#f0d0b8", "#b07850", "#7a4e34", "#e8c0a0"],
	"tunic": ["#8a6a48", "#2f7a52", "#2f5fa8", "#8a3a4a", "#6a5a8a", "#4a4a52"],
}

var id: int
var name: String
var map_id := "world"
var region := ""  # where they were last tick; not saved
var venom := 0  # ticks of poison left; not saved
var friends: Array = []  # names, as typed
var spell := "spark"
const MAX_FRIENDS := 50
var pos := Vector2i(194, 168)
var aboard := false  # in a boat, on open water
var faith := ""  # the religion held, if any
var species := "human"
var created := false
var xp_rate := 1.0
var faction := {}  # id -> reputation
var lore := {}  # manuscripts read: id -> true
var marks := {}  # choices made and shrines sat at: name -> value
var steps: Array = []  # tiles walked this tick, for smooth drawing
var xp := {}
var hp := 10
var devotion := 11
var run := false
const BOOK := "book_of_return"
const RECHARGE := 1000  # ten minutes of play, in ticks
var hunt := {}  # {foe, left, total}, while the Huntmaster's task is in hand
var hunt_points := 0
var hunts_done := 0
var clues := {}  # clue item -> {steps: [index], at}
var trails := 0  # trails finished
var emote_cooldown := 0
var special := 100  # energy for special attacks
var special_armed := false  # the next blow is to be a special one
var recall := 0  # ticks until the book home has gathered itself again
var dash := false  # running just this once, however the run orb is set
var energy := 100
var active := ""  # devotion ward or aura
var renewal := 0  # ticks of Green Rising left
var inv: Array = []
var equip := {}
var bank := {}
var quests := {}  # id -> {stage, kills, done}
var action := {}  # what the player is walking to or doing
var path: Array[Vector2i] = []
var ui := {"type": ""}
var events: Array = []
var cooldown := 0
var eat_cooldown := 0
var chat_cooldown := 0
var trade_request := 0
var engaged_by := 0  # the creature currently fighting this player
var engaged_until := 0
var look := {"hair": 0, "skin": 0, "tunic": 0}
var stance := "accurate"
var retaliate := true
var pvp_timer := 0  # ticks left "in combat" with another player
var pvp_by := 0

static func create(player_id: int, player_name: String) -> PlayerState:
	var p := PlayerState.new()
	p.id = player_id
	p.name = player_name
	p.inv.resize(INV_SIZE)
	for s in Skills.names():
		p.xp[s] = 0
	p.xp.vitality = Skills.xp_for_level(10)
	p.equip = {"weapon": "bronze_shortsword", "body": "traveller_tunic", "legs": "traveller_hose"}
	for entry in [["hatchet", 1], ["pickaxe", 1], ["fishing_net", 1], ["tinderbox", 1], ["bread", 1], ["bread", 1], ["bread", 1], ["bread", 1],
			["bread", 1], ["copper_coin", 100], [BOOK, 1]]:
		p.add_item(entry[0], entry[1])
	p.hp = p.level("vitality")
	return p

func level(skill: String) -> int:
	return Skills.level_for_xp(xp.get(skill, 0))

## Whether an arm's power has been taken further by its second chapter.
func deep(power: String) -> bool:
	for id in quests:
		if quests[id].done and DB.table("quests").get(id, {}).get("deepens", "") == power:
			return true
	return false

func max_devotion() -> int:
	return 10 + level("devotion") + equipment_bonus("devotion_bonus")

func combat_level() -> int:
	var offence := maxi((level("attack") + level("strength")) / 2, maxi(level("archery"), level("sorcery")))
	return int((offence * 1.3 + level("defense") + level("vitality") + level("devotion") * 0.25) / 3.25) + 1

func message(text: String) -> void:
	events.append({"t": "msg", "text": text})

func gain(skill: String, amount: int) -> void:
	if amount <= 0:
		return
	var blessed: float = DB.table("faiths").get(faith, {}).get("xp", {}).get(skill, 1.0)
	amount = maxi(1, int(amount * blessed * xp_rate * ((1.0 + (1.0 / 6.0 if deep("lamp_of_wisdom") else 0.1)) if active == "lamp_of_wisdom" else 1.0)))
	var before := level(skill)
	xp[skill] = mini(xp[skill] + amount, Skills.MAX_XP)
	events.append({"t": "xp", "skill": skill, "amount": amount})
	var after := level(skill)
	if after > before:
		events.append({"t": "level", "skill": skill, "level": after})
		message("Congratulations, you've just advanced your %s level! It is now %d." % [Skills.title(skill), after])
		if skill == "vitality":
			hp += after - before

# ---- inventory ----

func count(item: String) -> int:
	var total := 0
	for slot in inv:
		if slot != null and slot[0] == item:
			total += slot[1]
	return total

func free_slots() -> int:
	return inv.count(null)

## How many of `item` would fit right now.
func room_for(item: String) -> int:
	if DB.stackable(item):
		var have := count(item)
		if have > 0:
			return MAX_STACK - have
		return MAX_STACK if free_slots() > 0 else 0
	return free_slots()

## Adds up to qty and returns how many were added.
func add_item(item: String, qty: int) -> int:
	qty = mini(qty, room_for(item))
	if qty <= 0:
		return 0
	if DB.stackable(item):
		for slot in inv:
			if slot != null and slot[0] == item:
				slot[1] += qty
				return qty
		inv[inv.find(null)] = [item, qty]
	else:
		for i in qty:
			inv[inv.find(null)] = [item, 1]
	return qty

## Removes up to qty and returns how many were removed.
func remove_item(item: String, qty: int) -> int:
	var left := qty
	for i in range(INV_SIZE - 1, -1, -1):
		if left <= 0:
			break
		if inv[i] != null and inv[i][0] == item:
			var take := mini(left, inv[i][1])
			inv[i][1] -= take
			left -= take
			if inv[i][1] == 0:
				inv[i] = null
	return qty - left

func equipment_bonus(key: String) -> int:
	var total := 0
	for slot in equip:
		total += int(DB.item(equip[slot]).get(key, 0))
	return total

# ---- persistence ----

## Everyone who has a journey has the book, in the pack or the bank.
func ensure_book() -> void:
	if count(BOOK) == 0 and int(bank.get(BOOK, 0)) == 0 and add_item(BOOK, 1) == 0:
		bank[BOOK] = 1

func to_save() -> Dictionary:
	return {"version": SAVE_VERSION, "map": map_id, "x": pos.x, "y": pos.y, "xp": xp.duplicate(), "hp": hp,
		"devotion": devotion, "run": run, "energy": energy, "inv": inv.duplicate(true), "species": species,
		"created": created, "faction": faction.duplicate(), "lore": lore.duplicate(), "marks": marks.duplicate(), "equip": equip.duplicate(), "look": look.duplicate(),
		"stance": stance, "retaliate": retaliate, "aboard": aboard, "faith": faith, "recall": recall, "special": special, "clues": clues.duplicate(true), "trails": trails, "hunt": hunt.duplicate(), "hunt_points": hunt_points, "hunts_done": hunts_done, "bank": bank.duplicate(), "quests": quests.duplicate(true), "friends": friends.duplicate(), "spell": spell}

## Turns a version 1 (science-fiction) save into this one: experience carries
## over to the matching skills; items and quests of that world do not exist here.
# A save is read from disk, where anything may have happened to it. Every field
# is taken only if it is the kind of thing expected.
static func as_int(v: Variant, fallback: int = 0) -> int:
	if v is int:
		return v
	if v is float and is_finite(v):
		return int(clampf(v, -2e9, 2e9))
	return fallback

static func as_dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}

static func as_list(v: Variant) -> Array:
	return v if v is Array else []

static func as_str(v: Variant, fallback: String = "") -> String:
	return v if v is String else fallback

static func as_flag(v: Variant, fallback: bool) -> bool:
	return v if v is bool else fallback

static func migrate(d: Dictionary) -> Dictionary:
	var version := as_int(d.get("version"), 1)
	if version >= SAVE_VERSION:
		return d
	if version == 2:
		return _onto_the_continent(d)
	if version >= 3:
		# Versions 4 and 5 added the friends list and the chosen spell, which
		# start empty. Version 6 put the sea round the continent.
		var same := d.duplicate(true)
		var shift := func(entry: Variant):
			if entry is Dictionary and as_str(entry.get("map")) == "world":
				entry.x = as_int(entry.get("x")) + SEA_MARGIN
				entry.y = as_int(entry.get("y")) + SEA_MARGIN
		if version < 6:
			shift.call(same)
			for pile in as_list(same.get("piles")):
				shift.call(pile)
		# Version 7 grew the continent, and two islands moved out to make room.
		# Version 8 added armour trimming, which starts untrained. Version 9 the
		# book home, which starts charged. Version 10 hunts, none yet taken.
		# Version 11 special attack energy, which starts full. Version 12 trails.
		# Version 13 firemaking, which starts untrained.
		var moved_out := func(entry: Variant):
			if entry is Dictionary and as_str(entry.get("map")) == "world":
				var at := Vector2i(as_int(entry.get("x")), as_int(entry.get("y")))
				if Rect2i(279, 129, 55, 56).has_point(at):
					entry.x = at.x + 90
				elif Rect2i(137, 276, 55, 54).has_point(at):
					entry.y = at.y + 110
		if version < 7:
			moved_out.call(same)
			for pile in as_list(same.get("piles")):
				moved_out.call(pile)
		same.version = SAVE_VERSION
		return same
	var out := d.duplicate(true)
	var moved := {}
	var old := as_dict(d.get("xp"))
	for skill in old:
		for target in OLD_SKILLS.get(skill, []):
			moved[target] = maxi(moved.get(target, 0), as_int(old[skill]))
	out.xp = moved
	out.erase("map")
	out.quests = {}
	out.look = {}
	out.version = SAVE_VERSION
	return out

## Version 3 joined the outdoor regions into one world: move old positions there.
static func _onto_the_continent(d: Dictionary) -> Dictionary:
	var out := d.duplicate(true)
	var areas: Dictionary = DB.table("maps").world.areas
	var move := func(entry: Variant):
		if entry is Dictionary and areas.has(as_str(entry.get("map"))):
			var at: Array = areas[entry.map].at
			entry.x = as_int(entry.get("x")) + int(at[0])
			entry.y = as_int(entry.get("y")) + int(at[1])
			entry.map = "world"
	move.call(out)
	for pile in as_list(out.get("piles")):
		move.call(pile)
	out.version = SAVE_VERSION
	return out

## Restores a save, dropping anything the current data no longer knows.
## The save with any old names, wherever items or a faith are kept, made new.
static func _renamed(saved: Dictionary) -> Dictionary:
	var d := saved.duplicate(true)
	var now := func(v: Variant) -> Variant: return RENAMED.get(v, v) if v is String else v
	if d.has("faith"):
		d.faith = now.call(d.faith)
	for slot in as_list(d.get("inv")):
		if slot is Array and slot.size() == 2:
			slot[0] = now.call(slot[0])
	var worn := as_dict(d.get("equip"))
	for slot in worn:
		worn[slot] = now.call(worn[slot])
	var stored := as_dict(d.get("bank"))
	for item in stored.keys():
		if RENAMED.has(item):
			stored[RENAMED[item]] = stored[item]
			stored.erase(item)
	return d

func load_save(saved_game: Dictionary) -> void:
	var d := _renamed(migrate(saved_game))
	var items := DB.table("items")
	var where := as_str(d.get("map"))
	if DB.table("maps").has(where):
		map_id = where
		pos = Vector2i(as_int(d.get("x"), pos.x), as_int(d.get("y"), pos.y))
	var skills := as_dict(d.get("xp"))
	for s in Skills.names():
		xp[s] = clampi(as_int(skills.get(s), xp[s]), 0, Skills.MAX_XP)
	var kind := as_str(d.get("species"), "human")
	species = kind if SPECIES.has(kind) else "human"
	created = as_flag(d.get("created"), false)
	hp = clampi(as_int(d.get("hp"), 10), 1, level("vitality"))
	run = as_flag(d.get("run"), false)
	energy = clampi(as_int(d.get("energy"), 100), 0, 100)
	var saved := as_list(d.get("inv"))
	inv.fill(null)
	for i in mini(saved.size(), INV_SIZE):
		var slot := as_list(saved[i])
		if slot.size() == 2 and items.has(as_str(slot[0])) and as_int(slot[1]) > 0:
			inv[i] = [slot[0], mini(as_int(slot[1]), MAX_STACK) if DB.stackable(slot[0]) else 1]
	equip = {}
	var worn := as_dict(d.get("equip"))
	for slot in worn:
		var item := as_str(worn[slot])
		if items.has(item) and slot is String and items[item].get("slot", "") == slot:
			equip[slot] = item
	devotion = clampi(as_int(d.get("devotion"), 11), 0, max_devotion())
	var looks := as_dict(d.get("look"))
	for part in LOOKS:
		look[part] = clampi(as_int(looks.get(part)), 0, LOOKS[part].size() - 1)
	var chosen := as_str(d.get("stance"), "accurate")
	stance = chosen if chosen in STANCES else "accurate"
	aboard = as_flag(d.get("aboard"), false)
	recall = clampi(as_int(d.get("recall")), 0, RECHARGE)
	special = clampi(as_int(d.get("special"), 100), 0, 100)
	trails = clampi(as_int(d.get("trails")), 0, 1000000)
	clues = {}
	var read := as_dict(d.get("clues"))
	for key in read:
		if not (key is String and items.has(key) and items[key].has("clue")):
			continue
		var trail := as_dict(read[key])
		var total: int = DB.table("clues")[items[key].clue].steps.size()
		var steps := as_list(trail.get("steps")).map(func(v): return clampi(as_int(v), 0, total - 1))
		if not steps.is_empty():
			clues[key] = {"steps": steps.slice(0, 8), "at": clampi(as_int(trail.get("at")), 0, mini(steps.size(), 8) - 1)}
	hunt = {}
	var task := as_dict(d.get("hunt"))
	if DB.table("npcs").has(as_str(task.get("foe"))) and as_int(task.get("left")) > 0:
		hunt = {"foe": task.foe, "left": mini(as_int(task.left), 999), "total": clampi(as_int(task.get("total")), 1, 999)}
	hunt_points = clampi(as_int(d.get("hunt_points")), 0, 1000000)
	hunts_done = clampi(as_int(d.get("hunts_done")), 0, 1000000)
	var held := as_str(d.get("faith"))
	faith = held if DB.table("faiths").has(held) else ""
	retaliate = as_flag(d.get("retaliate"), true)
	var known := as_str(d.get("spell"), "spark")
	spell = known if DB.table("spells").has(known) else "spark"
	friends = []
	for entry in as_list(d.get("friends")):
		var friend := as_str(entry)
		if friend.length() >= 2 and friend.length() <= 12 and friends.size() < MAX_FRIENDS:
			friends.append(friend)
	faction = {}
	var standing := as_dict(d.get("faction"))
	for f in standing:
		if f is String and DB.table("factions").has(f):
			faction[f] = maxi(as_int(standing[f]), 0)
	lore = {}
	for book in as_dict(d.get("lore")):
		if book is String and DB.table("books").has(book):
			lore[book] = true
	marks = {}
	var made := as_dict(d.get("marks"))
	for key in made:
		marks[str(key)] = str(made[key])
	bank = {}
	var stored := as_dict(d.get("bank"))
	for item in stored:
		if item is String and items.has(item) and as_int(stored[item]) > 0:
			bank[item] = mini(as_int(stored[item]), MAX_STACK)
	quests = {}
	var journal := as_dict(d.get("quests"))
	for q in journal:
		if q is String and DB.table("quests").has(q) and journal[q] is Dictionary:
			var s: Dictionary = journal[q]
			var stages: int = DB.table("quests")[q].stages.size()
			quests[q] = {"stage": clampi(as_int(s.get("stage")), 0, stages - 1), "kills": as_int(s.get("kills")), "done": as_flag(s.get("done"), false)}
			if as_int(s.get("times")) > 0:
				quests[q].times = as_int(s.times)

