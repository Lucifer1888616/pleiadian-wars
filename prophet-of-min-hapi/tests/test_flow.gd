# SPDX-License-Identifier: MIT
## Drives the real screens with key events: title to a running mission.
##   godot --headless --path . -s res://tests/test_flow.gd
extends SceneTree

var main: Node
var failures := 0


func _init() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", what)


func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func tap(code: Key) -> void:
	key(code, true)
	await wait(3)
	key(code, false)
	await wait(25)


func _run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await wait(30)
	main.save = {"unlocked": 1, "crt": false, "music": 0, "sfx": 0, "best": {}}
	main._apply_settings()
	await tap(KEY_ENTER)
	check(main.screen == "menu", "title opens the menu (%s)" % main.screen)
	await tap(KEY_ENTER)
	check(main.screen == "briefing" and main.mission_id == 1, "story starts Mission 1 (%s)" % main.screen)
	await tap(KEY_ESCAPE)
	check(main.screen == "game" and main.world != null, "the briefing can be skipped (%s)" % main.screen)
	var x: float = main.world.players[0].x
	key(KEY_D, true)
	await wait(40)
	key(KEY_D, false)
	check(main.world.players[0].x > x + 20, "D walks right")
	var shots: int = main.world.stats.shots
	await tap(KEY_J)
	check(main.world.stats.shots > shots and not main.paused, "J fires")
	await tap(KEY_ESCAPE)
	check(main.paused, "Escape pauses")
	await tap(KEY_ESCAPE)
	check(not main.paused, "Escape resumes")

	# Three players, each with their own keys.
	main.player_count = 3
	main.picks = ["moshe", "jacob", "sean"]
	main.mission_id = 1
	main._start_stage()
	var before: Array = main.world.players.map(func(p): return p.x)
	for k in [KEY_D, KEY_RIGHT, KEY_H]:
		key(k, true)
	await wait(30)
	for k in [KEY_D, KEY_RIGHT, KEY_H]:
		key(k, false)
	for i in 3:
		check(main.world.players[i].x > before[i] + 10, "player %d moves" % (i + 1))
	print("flow failures: ", failures)
	quit(1 if failures > 0 else 0)
