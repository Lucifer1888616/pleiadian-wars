# SPDX-License-Identifier: MIT
## Renders real frames to PNG for review.
##   xvfb-run godot --path . --rendering-driver opengl3 -s res://tools/screenshots.gd -- <out_dir>
extends SceneTree

const Bot := preload("res://tests/bot.gd")

var main: Node
var out := "user://shots"


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func shot(name: String) -> void:
	main.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])


## Lets the bot play until `until` is true.
func play(bots: Array, until: Callable) -> void:
	var w = main.world
	for f in 60 * 600:
		if until.call(w):
			return
		var held: Array = []
		for i in bots.size():
			held.append(bots[i].inputs(w, w.players[i]))
		for p in w.players:
			p.hp = p.max_hp
		if w.phase == "defense":
			w.altar_hp = 100.0
		w.step(held, 1.0 / 60.0)
		w.events.clear()


func stage(id: int, heroes: Array) -> Array:
	main.mission_id = id
	main.player_count = heroes.size()
	main.picks = heroes.duplicate()
	main._start_stage()
	main.message_t = 0.0
	var bots: Array = []
	for h in heroes:
		bots.append(Bot.new())
	return bots


func _run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.set_physics_process(false)
	main.t = 0.2
	await shot("01_title")
	main._goto("menu")
	await shot("02_menu")
	main.mission_id = 1
	main._start_mission()
	main.line = 1
	main.typed = 999
	main.t = 0.2
	await shot("03_briefing")
	main._goto("select")
	main.picks = ["moshe", "jacob", "sean"]
	main.picking = 0
	await shot("04_select")

	var b := stage(1, ["moshe"])
	play(b, func(w): return w.time > 2.6)
	await shot("05_m1_start")
	play(b, func(w): return w.players[0].y < 150 and w.players[0].grounded and w.cam > 300)
	await shot("06_m1_upper")
	play(b, func(w): return w.cam > 1200 and w.bullets.size() > 0)
	await shot("07_m1_mid")
	play(b, func(w): return w.phase == "defense" and w.enemies.size() > 1)
	await shot("08_m1_defense")
	play(b, func(w): return w.phase == "boss" and w.boss.hp < w.boss.max_hp - 4)
	main.world.players[0].energy = 100.0
	main.world._special(main.world.players[0])
	main.world.events.clear()
	for i in 6:
		main.world.step([{}], 1.0 / 60.0)
	await shot("09_m1_boss_resonance")

	for id in range(26, 31):
		b = stage(id, [main.missions[id].character])
		play(b, func(w): return w.cam > (900 if id > 5 else 500) and w.enemies.size() > 1)
		await shot("m%02d_a" % id)
		play(b, func(w): return w.phase == "boss" and w.boss.t > 2.5)
		await shot("m%02d_boss" % id)
	main.mission_id = 29
	main._start_mission()
	main.line = 0
	main.typed = 999
	await shot("zha")
	main.mission_id = 30
	main._show_lines("ending", main.missions[30].epilogue, "tableau")
	main.line = 5
	main.typed = 999
	await shot("epilogue")
	main._goto("tableau")
	main.t = 5.0
	await shot("tableau")
	main._goto("credits")
	await shot("credits")

	b = stage(1, ["moshe", "jacob", "sean"])
	play(b, func(w): return w.cam > 700)
	main.world.players[1].energy = 100.0
	main.world._special(main.world.players[1])
	await shot("30_coop")
	main.paused = false
	main.save.crt = true
	main._apply_settings()
	await shot("31_crt")
	main.save.crt = false
	main._goto("results")
	await shot("32_results")
	quit()
