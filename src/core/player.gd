class_name PlayerState
extends RefCounted
## Everything the server knows about one character.

const INV_SIZE := 28
const EQUIP_SLOTS := ["head", "body", "legs", "weapon", "shield"]
const MAX_STACK := 1_000_000_000
const STANCES := ["accurate", "balanced", "defensive"]
const LOOKS := {
	"hair": ["#e8e4d0", "#f2d98a", "#d9dee8", "#9a6a3c", "#2e2a30", "#8fb8ff"],
	"skin": ["#f1d3bd", "#f7e2d2", "#d9ab8c", "#a9745a", "#cfd8ee"],
	"tunic": ["#dfe8f5", "#5f86d8", "#3f8f86", "#8d6ac4", "#c46a6a", "#4a4f66"],
}

var id: int
var name: String
var map_id := "valorian"
var pos := Vector2i(24, 22)
var steps: Array = []  # tiles walked this tick, for smooth drawing
var xp := {}
var hp := 10
var resonance := 11
var run := false
var energy := 100
var protect := ""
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
	for s in Skills.NAMES:
		p.xp[s] = 0
	p.xp.vitality = Skills.xp_for_level(10)
	p.equip = {"weapon": "dawn_blade", "body": "cadet_tunic", "legs": "cadet_greaves"}
	for entry in [["photon_pistol", 1], ["energy_cell", 80], ["focus_crystal", 1], ["resonance_shard", 80],
			["cooked_fin", 1], ["cooked_fin", 1], ["cooked_fin", 1], ["cooked_fin", 1], ["stellar_mark", 100]]:
		p.add_item(entry[0], entry[1])
	p.hp = p.level("vitality")
	return p

func level(skill: String) -> int:
	return Skills.level_for_xp(xp.get(skill, 0))

func max_resonance() -> int:
	return 10 + level("contemplation")

func combat_level() -> int:
	var offence := maxi(level("bladecraft"), maxi(level("photonics"), level("disciplines")))
	return int((offence * 1.3 + level("guard") + level("vitality")) / 3.0)

func message(text: String) -> void:
	events.append({"t": "msg", "text": text})

func gain(skill: String, amount: int) -> void:
	if amount <= 0:
		return
	var before := level(skill)
	xp[skill] = mini(xp[skill] + amount, Skills.MAX_XP)
	events.append({"t": "xp", "skill": skill, "amount": amount})
	var after := level(skill)
	if after > before:
		events.append({"t": "level", "skill": skill, "level": after})
		message("Your %s level is now %d." % [Skills.title(skill), after])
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

func to_save() -> Dictionary:
	return {"map": map_id, "x": pos.x, "y": pos.y, "xp": xp.duplicate(), "hp": hp,
		"resonance": resonance, "run": run, "energy": energy, "inv": inv.duplicate(true),
		"equip": equip.duplicate(), "look": look.duplicate(), "stance": stance, "retaliate": retaliate, "bank": bank.duplicate(), "quests": quests.duplicate(true)}

## Restores a save, dropping anything the current data no longer knows.
func load_save(d: Dictionary) -> void:
	var items := DB.table("items")
	if DB.table("maps").has(d.get("map", "")):
		map_id = d.map
		pos = Vector2i(int(d.get("x", 24)), int(d.get("y", 22)))
	for s in Skills.NAMES:
		xp[s] = clampi(int(d.get("xp", {}).get(s, xp[s])), 0, Skills.MAX_XP)
	hp = clampi(int(d.get("hp", 10)), 1, level("vitality"))
	resonance = clampi(int(d.get("resonance", 11)), 0, max_resonance())
	run = bool(d.get("run", false))
	energy = clampi(int(d.get("energy", 100)), 0, 100)
	var saved: Array = d.get("inv", [])
	inv.fill(null)
	for i in mini(saved.size(), INV_SIZE):
		if saved[i] is Array and items.has(saved[i][0]) and int(saved[i][1]) > 0:
			inv[i] = [saved[i][0], int(saved[i][1])]
	equip = {}
	for slot in d.get("equip", {}):
		var item: String = d.equip[slot]
		if items.has(item) and items[item].get("slot", "") == slot:
			equip[slot] = item
	for part in LOOKS:
		look[part] = clampi(int(d.get("look", {}).get(part, 0)), 0, LOOKS[part].size() - 1)
	stance = d.get("stance", "accurate") if d.get("stance", "accurate") in STANCES else "accurate"
	retaliate = bool(d.get("retaliate", true))
	bank = {}
	for item in d.get("bank", {}):
		if items.has(item) and int(d.bank[item]) > 0:
			bank[item] = int(d.bank[item])
	quests = {}
	for q in d.get("quests", {}):
		if DB.table("quests").has(q):
			var s: Dictionary = d.quests[q]
			quests[q] = {"stage": int(s.get("stage", 0)), "kills": int(s.get("kills", 0)), "done": bool(s.get("done", false))}
