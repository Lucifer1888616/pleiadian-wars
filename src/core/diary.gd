class_name Diary
extends RefCounted
## Whether a diary's tasks are done, judged from what a character has and has
## done. The server awards by it and the journal shows it, from the same facts.

## `you` needs xp, quests, marks, trails and hunts_done.
static func done(task: Array, you: Dictionary) -> bool:
	match task[1]:
		"level":
			return Skills.level_for_xp(int(you.xp.get(task[2], 0))) >= int(task[3])
		"quest":
			return you.quests.get(task[2], {}).get("done", false)
		"mark":
			return you.marks.has(task[2])
		"slew":
			return you.marks.has("slew:" + str(task[2]))
		"trails":
			return int(you.get("trails", 0)) >= int(task[2])
		"hunts":
			return int(you.get("hunts_done", 0)) >= int(task[2])
	return false

static func count(diary: Dictionary, you: Dictionary) -> int:
	return diary.tasks.filter(func(task): return done(task, you)).size()

## Lands in the order they are meant to be tried.
static func order() -> Array:
	var all := DB.table("diaries")
	var keys: Array = all.keys()
	keys.sort_custom(func(a, b): return int(all[a].rank) < int(all[b].rank))
	return keys
