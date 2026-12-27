class_name Hints
extends RefCounted
## One-time advice for someone new, said in the chat when it first applies.
## It reads only what the player is already shown.

const SEEN := "user://hints.json"

const TEXT := {
	"start": "Follow the gold diamond: it marks your next step. Left-click a person to talk to them.",
	"fight": "The combat tab sets your stance, which decides the skill a fight trains.",
	"eat": "Your health is low. Click food in your pack to eat it, even mid-fight.",
	"hungry": "Your health is low and you have no food. Back away, and buy bread or cook fish before fighting again.",
	"full": "Your pack is full. A bank will hold what you don't need.",
	"fell": "What you dropped lies where you fell, for a short while. The line under your combat level counts it down.",
	"ranged": "Bows and sceptres need arrows or sigil stones. Bows beat casters, sceptres beat fighters, blades beat archers.",
	"level": "Open the skills tab to see how far you are from the next level.",
	"run": "A long way to go? Click the boot by the little map to run, or hold Ctrl as you click.",
	"book": "The book in your pack takes you home to Aurelheim from anywhere. It then needs ten minutes to recharge.",
	"special": "The combat tab has a special attack. Arm it and your next blow spends some of the green bar.",
	"find": "A rare find! Right-click it in your pack and choose Open.",
	"clue": "A clue scroll. Right-click it to Read the riddle, then Dig where it means, or speak with who it means.",
	"hunt": "The gold diamond now leads to your quarry. Click the hunt in your journal to switch it off.",
	"gate": "You have set foot on a far land. A gate in Aurelheim's square now leads straight back to it.",
}

var seen := {}
var enabled := true
var path := SEEN

func _init(save_to: String = SEEN) -> void:
	path = save_to
	var s := Store.read(path)
	enabled = bool(s.get("on", true))
	for key in s.get("seen", []):
		seen[str(key)] = true

func toggle() -> void:
	enabled = not enabled
	# Turning them on again starts them over.
	if enabled:
		seen.clear()
	_save()

func _save() -> void:
	Store.write(path, {"on": enabled, "seen": seen.keys()})

## The advice that has just become useful, at most one at a time.
func check(s: Dictionary) -> String:
	if not enabled or not s.you.created:
		return ""
	for key in TEXT:
		if not seen.has(key) and _applies(key, s):
			seen[key] = true
			_save()
			return TEXT[key]
	return ""

func _applies(key: String, s: Dictionary) -> bool:
	var you: Dictionary = s.you
	var inv: Array = you.inv.filter(func(slot): return slot != null)
	match key:
		"start":
			return you.quests.is_empty()
		"fight":
			return s.events.any(func(e): return e.t == "hit")
		"eat", "hungry":
			var low: bool = s.players.any(func(p): return p.id == you.id and p.hp * 5 <= p.max_hp * 3)
			var food := inv.any(func(slot): return DB.item(slot[0]).has("heal"))
			return low and food == (key == "eat")
		"full":
			return inv.size() == you.inv.size()
		"fell":
			return not s.get("pile", {}).is_empty()
		"ranged":
			return you.equip.values().any(func(id): return DB.item(id).get("style", "melee") != "melee") \
				or inv.any(func(slot): return DB.item(slot[0]).get("style", "melee") != "melee")
		"level":
			return s.events.any(func(e): return e.t == "level")
		"run":
			# once someone has been spoken to and there are places to go
			return not you.quests.is_empty() and not you.get("run", false)
		"book":
			return you.quests.values().any(func(q): return q.done)
		"special":
			return seen.has("fight") and you.get("special", 0) >= 100 and s.events.any(func(e): return e.t == "hit")
		"find":
			return inv.any(func(slot): return DB.item(slot[0]).has("open"))
		"clue":
			return inv.any(func(slot): return DB.item(slot[0]).has("clue"))
		"hunt":
			return not you.get("hunt", {}).is_empty()
		"gate":
			return you.get("marks", {}).keys().any(func(k): return str(k).begins_with("seen:"))
	return false
