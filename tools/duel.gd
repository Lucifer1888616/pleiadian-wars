extends SceneTree
## Balance check: fights each saved character against its quest's enemy, one on
## one, many times over.
##
##   SAVES=/tmp/x godot --headless --path . -s res://tools/playtest.gd -- 1
##   godot --headless --path . -s res://tools/duel.gd -- /tmp/x
##
## "plain" eats when at half health. "nimble" also steps off glowing ground.

const TRIALS := 60
const FOOD_PACKED := 12

func _init() -> void:
	var folders := OS.get_cmdline_user_args()
	var cases := {}  # "quest__enemy" -> [save, ...]
	for folder in folders:
		for name in DirAccess.get_files_at(folder):
			if name.ends_with(".json"):
				var save: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder + "/" + name))
				cases.get_or_add(name.trim_suffix(".json"), []).append(save)
	var order := cases.keys()
	order.sort_custom(func(a, b): return _combat(cases[a]) < _combat(cases[b]))
	print("%-34s %6s %5s %6s %7s %6s %6s" % ["quest / enemy", "combat", "hp", "plain", "nimble", "food", "secs"])
	for key in order:
		var enemy: String = key.get_slice("__", 1)
		var only := OS.get_environment("ONLY")
		if only != "" and not enemy in only.split(","):
			continue
		var plain := _trials(cases[key], enemy, false)
		var nimble := _trials(cases[key], enemy, true) if DB.table("npcs")[enemy].has("slam") else plain
		var p: PlayerState = Sim.new(1).add_player(1, "x", cases[key][0])
		print("%-34s %6d %5d %5d%% %6d%% %6.1f %6.0f" % [key.replace("__", " / "), _combat(cases[key]), p.level("vitality"),
			plain.wins, nimble.wins, nimble.food, nimble.secs])
	quit()

func _combat(saves: Array) -> int:
	var sum := 0
	for save in saves:
		sum += Sim.new(1).add_player(1, "x", save).combat_level()
	return sum / saves.size()

func _trials(saves: Array, enemy: String, dodge: bool) -> Dictionary:
	var wins := 0
	var food := 0
	var ticks := 0
	for i in TRIALS:
		var out := _fight(1000 + i, saves[i % saves.size()], enemy, dodge)
		if out.won:
			wins += 1
			food += out.food
			ticks += out.ticks
	return {"wins": wins * 100 / TRIALS, "food": float(food) / maxi(wins, 1), "secs": ticks * Sim.TICK / maxi(wins, 1)}

func _rearm(p: PlayerState, style: String) -> void:
	p.xp[style] = p.xp.attack
	var best := ""
	for id in DB.table("items"):
		var d := DB.item(id)
		if d.get("style", "") != style or not d.has("slot") or d.get("quest", false):
			continue
		if int(d.req.get(style, 1)) <= p.level(style) and (best == "" or d.power + d.accuracy > DB.item(best).power + DB.item(best).accuracy):
			best = id
	p.equip.weapon = best
	var spell := OS.get_environment("SPELL")
	if style == "sorcery" and spell != "" and p.level("sorcery") >= int(DB.table("spells")[spell].level):
		p.spell = spell
	if DB.item(best).get("two_handed", false):
		p.equip.erase("shield")
	p.inv.fill(null)  # room for the ammunition and the food
	p.add_item(DB.item(best).ammo, 100000)

func _fight(seed_value: int, save: Dictionary, enemy: String, dodge: bool) -> Dictionary:
	var sim := Sim.new(seed_value)
	var p := sim.add_player(1, "x", save)
	# STYLE=archery or STYLE=sorcery hands each character the best bow or
	# sceptre they could use, their skill in it raised to their Attack.
	var style := OS.get_environment("STYLE")
	if style != "":
		_rearm(p, style)
	var foe := {}
	for n in sim.npcs.values():
		if n.type == enemy and foe.is_empty():
			foe = n
	for n in sim.npcs.values():
		if n.id != foe.id and DB.table("npcs")[n.type].hostile:
			n.alive = false
			n.respawn_at = 1 << 30
	var map: GameMap = sim.maps[foe.map]
	p.map_id = foe.map
	p.pos = foe.pos
	for d in GameMap.DIRS:
		if map.walkable(foe.pos + d):
			p.pos = foe.pos + d
			break
	p.hp = p.level("vitality")
	# The same pack for everyone: trout, or sturgeon once it can be cooked.
	for i in p.inv.size():
		if p.inv[i] != null and DB.item(p.inv[i][0]).has("heal"):
			p.inv[i] = null
	var meal := "cooked_sturgeon" if p.combat_level() >= 30 else "cooked_trout"
	p.add_item(meal, mini(FOOD_PACKED, p.free_slots()))
	var eaten := 0
	for t in 1500:
		if p.hp * 2 <= p.level("vitality"):
			for i in p.inv.size():
				if p.inv[i] != null and DB.item(p.inv[i][0]).has("heal"):
					var before := p.count(p.inv[i][0])
					sim.command(1, {"t": "item", "slot": i, "action": "eat"})
					eaten += before - p.count(meal)
					break
		var danger: Array = []
		for h in sim.hazards:
			danger.append_array(h.tiles)
		if dodge and p.pos in danger and p.action.get("kind", "") != "tile":
			var best := p.pos
			var score := 1 << 30
			for x in range(-3, 4):
				for y in range(-3, 4):
					var at := p.pos + Vector2i(x, y)
					var cost := Sim._distance(at, p.pos) * 10 + Sim._distance(at, foe.home)
					if map.walkable(at) and not at in danger and cost < score:
						best = at
						score = cost
			sim.command(1, {"t": "walk", "x": best.x, "y": best.y})
		elif p.action.is_empty() and foe.alive:
			sim.command(1, {"t": "interact", "kind": "npc", "id": foe.id, "action": "attack"})
		sim.tick()
		var died: bool = p.events.any(func(e): return e.t == "msg" and e.text.begins_with("You wake"))
		sim.clear_events()
		if died:
			return {"won": false, "food": eaten, "ticks": t}
		if not foe.alive:
			return {"won": true, "food": eaten, "ticks": t}
	return {"won": false, "food": eaten, "ticks": 1500}
