# SPDX-License-Identifier: MIT
## Headless rule tests.  godot --headless --path . -s res://tests/test_game.gd
extends SceneTree

const World := preload("res://src/world.gd")
const Heroes := preload("res://src/heroes.gd")
const Bot := preload("res://tests/bot.gd")

var failures := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", what)


func mission(id: int) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/missions/m%02d.json" % id))


## A tiny empty corridor for testing one rule at a time.
func lab(heroes: Array, extra := {}) -> Object:
	var data := {"length": 1200, "theme": "temple", "ledges": [[0, 600]], "require": {"terminals": 9},
		"boss": {"kind": "commander", "name": "X", "short": "X", "hp": 10}}
	data.merge(extra, true)
	var w = World.new()
	w.setup(data, heroes)
	for p in w.players:
		p.inv = 0.0
	return w


func run(w, seconds: float, held := {}) -> void:
	for i in int(seconds * 60):
		w.step([held, held, held], 1.0 / 60.0)


func _init() -> void:
	_rules()
	_act_two_rules()
	_act_three_rules()
	_act_four_rules()
	_act_five_rules()
	_act_six_rules()
	for id in range(1, 31):
		_playthrough(id, [mission(id).character], true)
	_playthrough(1, ["moshe", "jacob", "sean"], true)
	_playthrough(10, ["moshe", "jacob", "sean"], true)
	_playthrough(14, ["moshe", "jacob", "sean"], true)
	_playthrough(19, ["jacob", "sean"], true)
	_playthrough(25, ["moshe", "jacob", "sean"], true)
	_playthrough(28, ["moshe", "jacob", "sean"], true)
	_playthrough(30, ["moshe", "jacob", "sean"], true)
	for id in range(1, 31):
		_playthrough(id, [mission(id).character], false)
	print("failures: ", failures)
	quit(1 if failures > 0 else 0)


func _rules() -> void:
	# Doorways conceal and supply.
	var w = lab(["moshe"], {"doors": [{"x": 40, "floor": 0, "type": "rifle"}]})
	run(w, 0.1, {"up": true})
	var p = w.players[0]
	check(p.door == 0 and p.rifle == 40, "up enters a door and takes its supply")
	w._hurt_player(p, 3, 100.0)
	check(p.hp == p.max_hp, "hidden players cannot be hurt")
	run(w, 0.5)
	run(w, 0.1, {"down": true})
	check(p.door == -1, "down leaves the door")

	# Tactical jumps between storeys.
	w = lab(["moshe"])
	p = w.players[0]
	run(w, 0.02, {"up": true, "jump": true})
	run(w, 1.2)
	check(p.y == World.UPPER and p.grounded, "up+jump reaches the upper walk (y=%s)" % p.y)
	run(w, 0.02, {"down": true, "jump": true})
	run(w, 1.0)
	check(p.y == World.GROUND, "down+jump drops back (y=%s)" % p.y)

	# Crouching passes under high shots; standing does not.
	w = lab(["moshe"])
	p = w.players[0]
	w._bullet(p.x + 60, p.y - 30, -135.0, 0.0, false, 1, "enemy", {"x": p.x + 60})
	run(w, 1.0, {"down": true})
	check(p.hp == p.max_hp, "a crouch ducks a high shot")
	w._bullet(p.x + 60, p.y - 30, -135.0, 0.0, false, 1, "enemy", {"x": p.x + 60})
	run(w, 1.0)
	check(p.hp == p.max_hp - 1, "standing takes a high shot")

	# Ammunition is limited and the blade takes over.
	w = lab(["moshe"])
	p = w.players[0]
	p.pistol = 2
	for i in 4:
		run(w, 0.05, {"fire": true})
		run(w, 0.5)
	check(p.pistol == 0 and w.stats.shots == 2, "two cells make two shots")

	# A shield trooper needs a low shot from the front.
	w = lab(["moshe"])
	var e = w.spawn_enemy("trooper", 180.0, World.GROUND, -1)
	e.cool = 99.0
	w._bullet(150, World.GROUND - 27, 270.0, 0.0, true, 1, "bolt", w.players[0])
	run(w, 0.3)
	check(e.hp == 5, "the shield stops a standing shot")
	e.x = 180.0
	w._bullet(150, World.GROUND - 15, 270.0, 0.0, true, 1, "bolt", w.players[0])
	run(w, 0.3)
	check(e.hp == 4, "a crouching shot gets under the shield")

	# The three specials.
	w = lab(["moshe", "jacob", "sean"], {"doors": [{"x": 200, "floor": 0, "type": "hidden"}]})
	for q in w.players:
		q.energy = 100.0
	e = w.spawn_enemy("trooper", 250.0, World.GROUND, -1)
	run(w, 0.05, {"special": true})
	check(w.players[0].resonance > 0, "Prophetic Resonance activates")
	check(w.players[1].bastion > 0, "Bastion activates")
	check(e.stun > 0 and not e.shield and w.doors[0].revealed, "Open Current stuns and reveals")

	# Camouflage hides Sean.
	w = lab(["sean"])
	run(w, 0.05, {"tech": true})
	check(w.players[0].camo and w._seen({"x": 100.0, "y": World.GROUND}, 200.0) == null, "camouflage")

	# Co-op revival.
	w = lab(["moshe", "jacob"])
	w.players[1].x = w.players[0].x + 4
	w._hurt_player(w.players[1], 99, 0.0)
	check(w.players[1].down, "a player can be downed")
	for i in 90:
		w.step([{"up": true}, {}], 1.0 / 60.0)
	check(not w.players[1].down and w.players[1].hp > 0, "an ally can revive them")

	# Falling alone returns you to the checkpoint.
	w = lab(["moshe"])
	w._hurt_player(w.players[0], 99, 0.0)
	run(w, 2.5)
	check(not w.players[0].down and w.stats.continues == 1, "continue from checkpoint")


func _act_two_rules() -> void:
	var beam := {"x": 40, "floor": 0, "type": "laser", "on": 1.0, "off": 1.0, "link": 0}
	var w = lab(["moshe"], {"hazards": [beam], "terminals": [[900, 0]]})
	var p = w.players[0]
	run(w, 0.4)
	check(p.hp == p.max_hp, "a dormant beam is harmless")
	run(w, 1.0)
	check(p.hp == p.max_hp - 1, "a live beam hurts once")
	w.terminals[0].on = true
	check(w.hazard_state(w.hazards[0]) == "off", "a console cuts the beam's power")

	w = lab(["moshe"], {"scroll": 40.0, "doors": [{"x": 60, "floor": 0, "type": "plain"}]})
	run(w, 0.1, {"up": true})
	run(w, 8.0)
	check(w.cam > 150.0, "forced scrolling advances by itself")
	check(w.players[0].door == -1 and w.players[0].x >= w.cam, "a hidden player is carried along")

	w = lab(["sean"])
	var t = w.spawn_enemy("turret", 150.0, World.GROUND, -1)
	w.players[0].energy = 100.0
	run(w, 0.05, {"special": true})
	check(t.dead, "Open Current breaks turrets")


func _act_three_rules() -> void:
	var w = lab(["moshe"], {"doors": [{"x": 40, "floor": 0, "type": "false"}]})
	var p = w.players[0]
	run(w, 0.1, {"up": true})
	check(p.door == -1 and p.hp == p.max_hp - 1 and w.enemies.size() == 1, "a false door is a trap")

	w = lab(["moshe"], {"loops": [{"at": 200, "to": 60, "until": 1}], "terminals": [[900, 0]]})
	p = w.players[0]
	run(w, 3.0, {"right": true})
	check(w.looped >= 1 and p.x < 200.0, "the path repeats while the anchor holds")
	w.terminals[0].on = true
	run(w, 3.0, {"right": true})
	check(p.x > 200.0, "breaking the anchor opens the path")

	w = lab(["moshe"])
	var h = w.spawn_enemy("hatchling", 110.0, World.GROUND, -1)
	h.stun = 9.0
	w._bullet(60, World.GROUND - 27, 270.0, 0.0, true, 1, "bolt", w.players[0])
	run(w, 0.5)
	check(not h.dead, "a standing shot passes over a hatchling")
	w._bullet(60, World.GROUND - 15, 270.0, 0.0, true, 1, "bolt", w.players[0])
	run(w, 0.5)
	check(h.dead, "a crouching shot hits it")


func _act_four_rules() -> void:
	var w = lab(["moshe"], {"gravity": 0.55})
	var p = w.players[0]
	run(w, 0.02, {"up": true, "jump": true})
	run(w, 2.0)
	check(p.y == World.UPPER and p.grounded, "low gravity still reaches the upper walk")

	w = lab(["moshe"], {"belts": [[0, 400, 0, 30]]})
	var x: float = w.players[0].x
	run(w, 1.0)
	check(absf(w.players[0].x - x - 30.0) < 2.0, "a conveyor carries you")

	w = lab(["moshe"], {"echo": {"delay": 1.0}})
	p = w.players[0]
	run(w, 2.0)
	check(w.enemies.any(func(e): return e.type == "echo") and p.hp < p.max_hp, "standing still meets your echo")

	w = lab(["jacob"], {"tag": ["jacob", "sean"], "pylons": [[60, 0]], "terminals": [[900, 0, "sean"]]})
	p = w.players[0]
	p.x = 40.0
	p.hp = 7
	run(w, 0.05, {"swap": true})
	check(p.hero == "sean" and p.reserve[0].hero == "jacob" and p.reserve[0].hp == 7, "tagging swaps disciples")
	run(w, 1.0)
	p.pistol = 0
	run(w, 0.05, {"fire": true})
	check(w.pylons[0].hp == 8, "Sean cannot break a pylon")
	run(w, 0.05, {"swap": true})
	for i in 4:
		run(w, 0.8)
		run(w, 0.05, {"fire": true})
	check(w.pylons[0].hp <= 0, "Jacob can")
	w._hurt_player(p, 99, 0.0)
	p.inv = 0.0
	run(w, 1.5)
	check(not p.down and p.hero == "sean", "the partner steps in")


func _act_five_rules() -> void:
	var w = lab(["moshe"], {"pylons": [[90, 0, "suppress"]]})
	var p = w.players[0]
	p.energy = 90.0
	run(w, 0.05, {"special": true})
	check(p.resonance <= 0.0, "an obelisk suppresses the special")
	for i in 8:
		run(w, 0.05, {"fire": true})
		run(w, 0.5)
	check(w.pylons[0].hp <= 0, "shots break an obelisk")

	w = lab(["moshe"], {"lulls": [[0, 300, 0]]})
	p = w.players[0]
	run(w, 3.0)
	var x: float = p.x
	run(w, 0.5, {"right": true})
	check(p.lull >= 2.5 and absf(p.x - x) < 1.0, "comfort holds you still")
	run(w, 0.05, {"jump": true})
	run(w, 1.0, {"right": true})
	check(p.x > x + 20.0, "jumping wakes you")

	w = lab(["jacob"], {"ceasefire": true, "require": {"terminals": 1}, "terminals": [[900, 0]]})
	var a = w.spawn_enemy("pleiad", 250.0, World.GROUND, 1)
	var b = w.spawn_enemy("legionnaire", 320.0, World.GROUND, -1)
	w.players[0].camo = true
	run(w, 8.0)
	check(a.dead or b.dead, "the two armies fight each other")
	a = w.spawn_enemy("pleiad", 250.0, World.GROUND, 1)
	w.terminals[0].on = true
	run(w, 0.1)
	check(w.truce and a.peace and w._targets().is_empty(), "the beacons bring a ceasefire")

	w = lab(["moshe"], {"pylons": [[1100, 0, "projector"]]})
	w.mission.boss = {"kind": "impostor", "name": "X", "short": "X", "hp": 10}
	w._start_boss()
	run(w, 0.1)
	w._damage_target(w.boss, 5, null)
	check(w.boss.hp == 10, "projectors shield the impostor")
	w.pylons[0].hp = 0
	run(w, 0.1)
	w._damage_target(w.boss, 5, null)
	check(w.boss.hp == 5, "and without them it can be hurt")

	w = lab(["moshe"])
	w.mission.boss = {"kind": "warmaster", "name": "X", "short": "X", "hp": 10}
	w._start_boss()
	w._damage_target(w.boss, 20, null)
	check(not w.boss.dead and w.boss.hp == 5, "the warmaster rises once")


func _act_six_rules() -> void:
	var w = lab(["moshe"], {"blessed": true, "tag": ["moshe", "jacob", "sean"]})
	var p = w.players[0]
	check(p.hp == 8 and p.energy == 100.0 and p.reserve.size() == 2, "the blessing and two partners")
	var order: Array = [p.hero]
	for i in 3:
		run(w, 1.0)
		run(w, 0.05, {"swap": true})
		order.append(p.hero)
	check(order == ["moshe", "jacob", "sean", "moshe"], "tagging cycles all three (%s)" % str(order))

	w = lab(["moshe"], {"collapse": 2.0, "require": {"terminals": 1}, "terminals": [[900, 0]]})
	run(w, 2.5)
	check(w.stats.continues == 1 and w.integrity > 50.0, "a collapsed world restarts from the checkpoint")

	w = lab(["moshe"], {"pylons": [[90, 0, "core"]], "require": {"pylons": 1}})
	for i in 8:
		run(w, 0.05, {"fire": true})
		run(w, 0.5)
	check(w.pylons_broken() == 1, "shots silence a core")


## god keeps the bot alive to prove the mission can be finished at all.
func _playthrough(id: int, heroes: Array, god: bool) -> void:
	var whole := mission(id)
	for index in whole.get("parts", [{}]).size():
		var m := whole.duplicate()
		var team := heroes
		if m.has("parts"):
			m.merge(m.parts[index], true)
			if team.size() == 1:
				team = [m.character]
		_play(id, m, team, god)


func _play(id: int, m: Dictionary, heroes: Array, god: bool) -> void:
	var w = World.new()
	w.setup(m, heroes, 3)
	var bots: Array = []
	for h in heroes:
		bots.append(Bot.new())
	var limit := 60 * 60 * 12
	var frames := 0
	while w.phase != "cleared" and frames < limit:
		var held: Array = []
		for i in heroes.size():
			held.append(bots[i].inputs(w, w.players[i]))
		if god:
			for p in w.players:
				if not p.down:
					p.hp = p.max_hp
			if w.phase == "defense":
				w.altar_hp = 100.0
		w.step(held, 1.0 / 60.0)
		w.events.clear()
		frames += 1
	var p = w.players[0]
	print("mission %d %s %s: %s in %ds, kills %d, hits taken %d, continues %d, phase %s, x %d y %d, %s" % [
		id, "+".join(heroes), "god" if god else "mortal", "cleared" if w.phase == "cleared" else "NOT CLEARED",
		frames / 60, w.stats.kills, w.stats.damage, w.stats.continues, w.phase, p.x, p.y, w.objective_text()])
	if god:
		check(w.phase == "cleared", "mission %d can be completed by %s" % [id, "+".join(heroes)])
