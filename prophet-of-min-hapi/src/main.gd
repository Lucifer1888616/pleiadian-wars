# SPDX-License-Identifier: MIT
extends Node2D
## Screens and flow: title, menus, disciple select, briefing, stage, results.

const A := preload("res://src/assets.gd")
const Heroes := preload("res://src/heroes.gd")
const World := preload("res://src/world.gd")
const View := preload("res://src/stage_view.gd")
const Controls := preload("res://src/controls.gd")
const Audio := preload("res://src/audio.gd")

const SAVE_PATH := "user://save.json"

var audio := Audio.new()
var screen := "title"
var t := 0.0
var choice := 0
var prev := {}
var save := {"unlocked": 1, "crt": false, "music": 7, "sfx": 8, "best": {}}
var campaign: Array = []
var missions := {}

var mode := "story"            # story or arcade
var player_count := 1
var mission_id := 1
var picks: Array = ["moshe", "jacob", "sean"]
var picking := 0

var world = null
var paused := false
var shake := 0.0
var message := ""
var message_t := 0.0
var lines: Array = []
var line := 0
var typed := 0.0
var after_lines := ""
var part := 0                 # stage of a mission in several parts
var carried := {}             # results from the earlier parts
var crt: ColorRect


func _ready() -> void:
	add_child(audio)
	_load_save()
	campaign = JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign.json"))
	for id in range(1, 31):
		var path := "res://data/missions/m%02d.json" % id
		if FileAccess.file_exists(path):
			missions[id] = JSON.parse_string(FileAccess.get_file_as_string(path))
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	crt = ColorRect.new()
	crt.size = Vector2(320, 224)
	crt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/crt.gdshader")
	crt.material = mat
	layer.add_child(crt)
	_apply_settings()
	prev = Controls.menu()
	_goto("title")


func _load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if d is Dictionary:
		save.merge(d, true)


func _write_save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(save))


func _apply_settings() -> void:
	crt.visible = save.crt
	audio.set_volumes(int(save.music), int(save.sfx))


func _goto(s: String) -> void:
	screen = s
	t = 0.0
	choice = 0
	paused = false
	match s:
		"title", "menu", "coop", "options", "select", "missions":
			audio.play_music("title")
		"briefing", "outro", "ending":
			audio.play_music("temple")
		"tableau", "credits":
			audio.play_music("title")


func _show_lines(kind: String, list: Array, then: String) -> void:
	lines = list
	line = 0
	typed = 0.0
	after_lines = then
	_goto(kind)


func _built(id: int) -> bool:
	return missions.has(id)


## The current mission, with the current part's layout laid over it.
func _data() -> Dictionary:
	var d: Dictionary = missions[mission_id].duplicate()
	if d.has("parts"):
		d.merge(d.parts[part], true)
	return d


func _parts() -> int:
	return missions[mission_id].get("parts", [null]).size()


func _start_mission() -> void:
	part = 0
	carried = {}
	_show_lines("briefing", _data().briefing, "game")


func _start_stage() -> void:
	world = World.new()
	var data := _data()
	var heroes: Array = picks.slice(0, player_count)
	# Alone, each part of a split operation belongs to its own disciple.
	if data.has("parts") and player_count == 1:
		heroes = [data.character]
	world.setup(data, heroes, randi())
	_goto("game")
	audio.play_music(data.get("music", "mission"))
	message = "MISSION %d - %s" % [mission_id, missions[mission_id].title]
	message_t = 3.0
	if missions[mission_id].has("tag"):
		message = "TAG YOUR PARTNER: Q OR TAB (PAD: BACK)"
		message_t = 6.0


# ------------------------------------------------------------------ update ---
func _physics_process(dt: float) -> void:
	t += dt
	var held := Controls.menu()
	var hit := {}
	for k in held:
		if not prev.get(k, false):
			hit[k] = true
	prev = held
	if screen == "game":
		_update_game(hit, dt)
	else:
		_update_screen(hit, dt)
	queue_redraw()


func _move_choice(hit: Dictionary, count: int) -> void:
	if hit.has("down"):
		choice = (choice + 1) % count
		audio.sfx("blip")
	if hit.has("up"):
		choice = (choice + count - 1) % count
		audio.sfx("blip")


func _menu_items() -> Array:
	match screen:
		"menu":
			return ["STORY CAMPAIGN", "MISSION SELECT", "PLAYERS: %d" % player_count, "HOW TO PLAY", "OPTIONS", "QUIT"]
		"options":
			return ["CRT FILTER: %s" % ("ON" if save.crt else "OFF"), "MUSIC: %d" % save.music,
				"SOUND: %d" % save.sfx, "FULL SCREEN", "BACK"]
	return []


func _update_screen(hit: Dictionary, dt: float) -> void:
	match screen:
		"title":
			if (hit.has("ok") or hit.has("start")) and t > 0.3:
				audio.sfx("select")
				_goto("menu")
		"menu":
			_move_choice(hit, _menu_items().size())
			if choice == 2 and (hit.has("left") or hit.has("right")):
				player_count = wrapi(player_count + (1 if hit.has("right") else -1), 1, 4)
				audio.sfx("blip")
			if hit.has("back"):
				_goto("title")
			elif hit.has("ok"):
				audio.sfx("select")
				match choice:
					0:
						mode = "story"
						mission_id = 1
						while _built(mission_id + 1) and mission_id < int(save.unlocked):
							mission_id += 1
						_choose_disciples()
					1:
						mode = "arcade"
						_goto("missions")
					2:
						player_count = player_count % 3 + 1
					3: _goto("help")
					4: _goto("options")
					5: get_tree().quit()
		"options":
			_move_choice(hit, 5)
			var step := int(hit.has("right")) - int(hit.has("left"))
			if step != 0 and choice == 1:
				save.music = clampi(int(save.music) + step, 0, 10)
			if step != 0 and choice == 2:
				save.sfx = clampi(int(save.sfx) + step, 0, 10)
				audio.sfx("pickup")
			if hit.has("ok"):
				match choice:
					0: save.crt = not save.crt
					3:
						var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
						DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
					4: hit["back"] = true
			if step != 0 or hit.has("ok"):
				_apply_settings()
				_write_save()
			if hit.has("back"):
				_goto("menu")
		"help":
			if hit.has("ok") or hit.has("back"):
				_goto("menu")
		"missions":
			# choice indexes all thirty missions; only built ones start.
			if hit.has("down"): choice = (choice + 1) % 30
			if hit.has("up"): choice = (choice + 29) % 30
			if hit.has("right"): choice = (choice + 5) % 30
			if hit.has("left"): choice = (choice + 25) % 30
			if hit.has("back"):
				_goto("menu")
			elif hit.has("ok"):
				if _built(choice + 1):
					mission_id = choice + 1
					audio.sfx("select")
					_choose_disciples()
				else:
					audio.sfx("empty")
		"select":
			var allowed := _roster()
			var i := maxi(0, allowed.find(picks[picking]))
			if hit.has("left"): i = (i + allowed.size() - 1) % allowed.size()
			if hit.has("right"): i = (i + 1) % allowed.size()
			if picks[picking] != allowed[i]:
				picks[picking] = allowed[i]
				audio.sfx("blip")
			if hit.has("back"):
				_goto("menu")
			elif hit.has("ok") and t > 0.2:
				audio.sfx("select")
				picking += 1
				t = 0.0
				if picking >= player_count:
					_start_mission()
		"briefing", "outro", "ending":
			typed += dt * 48.0
			if hit.has("back"):
				_finish_lines()
			elif hit.has("ok") and t > 0.2:
				if typed < String(lines[line][1]).length():
					typed = 999.0
				else:
					line += 1
					typed = 0.0
					audio.sfx("blip")
					if line >= lines.size():
						line = lines.size() - 1
						_finish_lines()
		"results":
			if hit.has("ok") and t > 1.0:
				audio.sfx("select")
				if mission_id == 30:
					_show_lines("ending", missions[30].epilogue, "tableau")
				elif mission_id % 5 == 0:
					_goto("act_end")
				else:
					_next_mission()
		"act_end":
			if hit.has("ok") and t > 0.5:
				_next_mission()
		"tableau":
			if hit.has("ok") and t > 3.0:
				_goto("credits")
		"credits":
			if hit.has("ok") and t > 1.0:
				_goto("menu")


func _next_mission() -> void:
	if not _built(mission_id + 1):
		_goto("menu")
		return
	mission_id += 1
	if mode == "story":
		_choose_disciples()
	else:
		_goto("missions")


## Story missions star their canonical disciple; co-op and arcade let you choose.
func _choose_disciples() -> void:
	var lead: String = missions[mission_id].character
	var allowed := _roster()
	picks = [lead]
	for h in allowed:
		if h != lead:
			picks.append(h)
	while picks.size() < 3:
		picks.append(allowed[picks.size() % allowed.size()])
	if player_count == 1 and (allowed.size() == 1 or mode == "story" and mission_id < 4):
		_start_mission()
		return
	picking = 0
	_goto("select")


## Some missions limit who can deploy. A lone-hero mission still lets co-op friends join.
func _roster() -> Array:
	var allowed: Array = missions[mission_id].get("roster", Heroes.ORDER)
	if allowed.size() == 1 and player_count > 1:
		return Heroes.ORDER
	return allowed


func _finish_lines() -> void:
	match after_lines:
		"game":
			_start_stage()
		"results":
			_goto("results")
		"tableau":
			_goto("tableau")


func _update_game(hit: Dictionary, dt: float) -> void:
	if paused:
		_move_choice(hit, 3)
		if hit.has("back") or hit.has("start"):
			paused = false
		elif hit.has("ok"):
			match choice:
				0: paused = false
				1: _start_stage()
				2: _goto("menu")
		return
	# Only Esc, P or Start pause: the pad's B button is also fire.
	if hit.has("start") and world.phase != "cleared":
		paused = true
		choice = 0
		return
	var inputs: Array = []
	for i in player_count:
		inputs.append(Controls.held(i, player_count))
	world.step(inputs, dt)
	shake = maxf(0.0, shake - dt)
	message_t -= dt
	for e in world.events:
		match e.type:
			"sfx": audio.sfx(e.value)
			"music": audio.play_music(e.value)
			"msg":
				message = e.value
				message_t = 2.2
			"shake": shake = maxf(shake, e.value)
	world.events.clear()
	if world.phase == "cleared" and world.cleared_time > 3.0:
		for k in carried:
			if k == "time":
				world.time += carried[k]
			else:
				world.stats[k] += carried[k]
		carried = {}
		if part < _parts() - 1:
			carried = world.stats.duplicate()
			carried.time = world.time
			part += 1
			_show_lines("briefing", _data().briefing, "game")
			return
		save.unlocked = maxi(int(save.unlocked), mission_id + 1)
		var key := str(mission_id)
		save.best[key] = maxi(int(save.best.get(key, 0)), world.stats.score)
		_write_save()
		_show_lines("outro", missions[mission_id].outro, "results")


# -------------------------------------------------------------------- draw ---
func _draw() -> void:
	draw_rect(Rect2(0, 0, 320, 224), Color.BLACK)
	match screen:
		"title": _draw_title()
		"menu": _draw_list("THE SEVENFOLD RESISTANCE", _menu_items(), "")
		"options": _draw_list("OPTIONS", _menu_items(), "LEFT AND RIGHT ADJUST VOLUME")
		"help": _draw_help()
		"missions": _draw_missions()
		"select": _draw_select()
		"briefing", "outro", "ending": _draw_lines()
		"tableau": _draw_tableau()
		"credits": _draw_credits()
		"game": _draw_game()
		"results": _draw_results()
		"act_end": _draw_act_end()


func _backdrop(dim := 0.0) -> void:
	draw_texture(A.tex("bg/far_temple"), Vector2(-fmod(t * 6.0, 512.0), 0))
	draw_texture(A.tex("bg/far_temple"), Vector2(512 - fmod(t * 6.0, 512.0), 0))
	if dim > 0.0:
		draw_rect(Rect2(0, 0, 320, 224), Color(0, 0, 0, dim))


func _goddess(pos: Vector2, alpha := 1.0) -> void:
	var f := 1 if fmod(t, 1.6) > 0.8 else 0
	if fmod(t, 4.3) > 4.15:
		f = 2
	draw_texture_rect_region(A.tex("ui/minhapi"), Rect2(pos.round(), Vector2(144, 168)), Rect2(f * 144, 0, 144, 168),
		Color(1, 1, 1, alpha))


func _draw_title() -> void:
	_backdrop()
	_goddess(Vector2(88, 33 + sin(t * 1.3) * 2.0))
	A.text(self, Vector2(160, 7), "THE PLEIADIAN WARS", A.GOLD, 1, 2)
	A.text(self, Vector2(160, 26), "PROPHET OF MIN-HAPI", A.JADE, 1, 2)
	draw_rect(Rect2(0, 198, 320, 26), Color(0, 0, 0, 0.75))
	if fmod(t, 1.0) < 0.65:
		A.text(self, Vector2(160, 202), "PRESS ENTER OR START", A.WHITE, 1)
	A.text(self, Vector2(160, 214), "THE SEVENFOLD RESISTANCE", A.DIM, 1)


func _draw_list(title: String, items: Array, foot: String) -> void:
	_backdrop(0.45)
	draw_texture(A.tex("ui/emblem"), Vector2(128, 8))
	A.text(self, Vector2(160, 78), title, A.GOLD, 1)
	for i in items.size():
		var y := 98 + i * 16
		if i == choice:
			draw_rect(Rect2(70, y - 4, 180, 14), Color(0, 0.45, 0.3, 0.85))
			A.text(self, Vector2(76, y), ">", A.GOLD)
		A.text(self, Vector2(160, y), items[i], A.WHITE, 1)
	A.text(self, Vector2(160, 212), foot if foot != "" else "ARROWS CHOOSE   ENTER CONFIRMS", A.DIM, 1)


func _draw_help() -> void:
	_backdrop(0.7)
	A.text(self, Vector2(160, 6), "HOW TO PLAY", A.GOLD, 1)
	var rows := [
		["", "1 PLAYER", "PAD"], ["MOVE", "ARROWS / WASD", "STICK"], ["JUMP", "Z / K", "A"],
		["FIRE, BLADE", "X / J", "X"], ["TECHNIQUE", "V / I", "Y"], ["SPECIAL", "C / L", "RB"],
		["PAUSE", "ESC / P", "START"], ["TAG PARTNER", "Q / TAB", "BACK"]]
	for i in rows.size():
		A.text(self, Vector2(12, 20 + i * 11), rows[i][0], A.JADE)
		A.text(self, Vector2(110, 20 + i * 11), rows[i][1])
		A.text(self, Vector2(240, 20 + i * 11), rows[i][2])
	var tips := [
		"UP AT A DOOR: HIDE. ICONS MARK SUPPLIES.",
		"UP + JUMP: LEAP TO THE UPPER WALK.",
		"DOWN + JUMP: DROP BELOW.",
		"CROUCH UNDER HIGH SHOTS. WAIT OUT BEAMS.",
		"HOLD UP AT A WARD, OR BESIDE A FALLEN ALLY.",
		"UP + FIRE: HEAVY WEAPON.",
		"P2: ARROWS  , FIRE  . JUMP  / SPECIAL",
		"P3: T F G H  R FIRE  Y JUMP  U SPECIAL"]
	for i in tips.size():
		A.text(self, Vector2(160, 106 + i * 13), tips[i], A.WHITE if i < 6 else A.DIM, 1)
	A.text(self, Vector2(160, 214), "ENTER RETURNS", A.GOLD, 1)


func _draw_missions() -> void:
	_backdrop(0.7)
	var act := choice / 5
	A.text(self, Vector2(160, 8), "MISSION SELECT", A.GOLD, 1)
	A.text(self, Vector2(160, 24), "ACT %s  %s" % [["I", "II", "III", "IV", "V", "VI"][act], campaign[act].act], A.JADE, 1)
	for i in 5:
		var id := act * 5 + i + 1
		var y := 46 + i * 24
		var on := id - 1 == choice
		draw_rect(Rect2(14, y - 6, 292, 20), Color(0, 0.45, 0.3, 0.85) if on else Color(0, 0, 0, 0.6))
		A.text(self, Vector2(20, y), "%02d" % id, A.GOLD)
		A.text(self, Vector2(38, y), String(campaign[act].missions[i].title).left(34), A.WHITE if _built(id) else A.DIM)
		if not _built(id):
			A.text(self, Vector2(300, y), "PLANNED", A.DIM, 2)
		elif save.best.has(str(id)):
			A.text(self, Vector2(300, y), "OK", A.JADE, 2)
	A.text(self, Vector2(160, 180), "LEFT AND RIGHT CHANGE ACT", A.DIM, 1)
	A.text(self, Vector2(160, 196), "ENTER PLAYS   ESC RETURNS", A.DIM, 1)


func _draw_select() -> void:
	_backdrop(0.65)
	var hero: String = picks[mini(picking, 2)]
	var h: Dictionary = Heroes.HEROES[hero]
	A.text(self, Vector2(160, 6), "PLAYER %d - CHOOSE A DISCIPLE" % (picking + 1), A.GOLD, 1)
	for i in 3:
		var x := 52 + i * 84
		var on: bool = Heroes.ORDER[i] == hero
		draw_rect(Rect2(x - 2, 18, 52, 60), A.JADE if on else Color(0.2, 0.2, 0.3))
		draw_texture_rect_region(A.tex("ui/portraits"), Rect2(x, 20, 48, 56), Rect2(i * 48, 0, 48, 56),
			Color.WHITE if on else Color(0.45, 0.45, 0.5))
	View.frame(self, hero, "walk%d" % (int(t * 8) % 6), Vector2(36, 150), 1)
	A.text(self, Vector2(160, 84), h.name, A.WHITE, 1)
	A.text(self, Vector2(160, 95), h.title, A.JADE, 1)
	var i := 0
	for k in h.ratings:
		var y := 110 + i * 11
		A.text(self, Vector2(70, y), k, A.DIM)
		for n in 10:
			draw_rect(Rect2(136 + n * 9, y, 7, 7), A.GOLD if n < h.ratings[k] else Color(0.2, 0.2, 0.3))
		i += 1
	A.text(self, Vector2(160, 170), "SPECIAL: " + h.special, A.WHITE, 1)
	A.text(self, Vector2(160, 182), "TECHNIQUE: " + h.tech, A.WHITE, 1)
	A.text(self, Vector2(160, 194), "UP+FIRE: " + h.heavy, A.WHITE, 1)
	A.text(self, Vector2(160, 212), "LEFT / RIGHT, THEN ENTER", A.DIM, 1)


func _draw_lines() -> void:
	var who: String = lines[line][0]
	var m: Dictionary = _data()
	draw_texture(A.tex("bg/far_temple"), Vector2(0, 0))
	if screen == "outro" or mission_id == 1:
		for k in 2:
			draw_texture(A.tex("bg/wall_temple"), Vector2(k * 256, 16), Color(0.55, 0.55, 0.65))
	if who == "minhapi":
		_goddess(Vector2(88, 6))
	elif who == "narrator":
		draw_texture_rect(A.tex("ui/emblem"), Rect2(96, 24, 128, 128), false)
	else:
		var idx: int = {"moshe": 0, "jacob": 1, "sean": 2, "commander": 3, "zhakareth": 4, "pale": 5, "khyrr": 6, "aion": 7, "interrogator": 8, "counterfeit": 9, "impostor": 10, "seraph": 11, "warmaster": 12, "nekhar": 13}[who]
		draw_rect(Rect2(110, 40, 100, 116), A.RED if who in ["commander", "zhakareth", "khyrr", "interrogator", "counterfeit", "impostor", "seraph", "warmaster", "nekhar"] else A.JADE)
		draw_texture_rect_region(A.tex("ui/portraits"), Rect2(112, 42, 96, 112), Rect2(idx * 48, 0, 48, 56))
	draw_rect(Rect2(4, 160, 312, 60), Color(0, 0, 0, 0.88))
	draw_rect(Rect2(4, 160, 312, 60), A.GOLD, false, 1.0)
	var names := {"minhapi": "MIN-HAPI", "moshe": "MOSHE REED", "jacob": "SIR JACOB", "sean": "MASTER SEAN",
		"commander": "IMPERIAL COMMANDER", "zhakareth": "HIGH INQUISITOR ZHA'KARETH",
		"pale": "THE PALE ARCHITECT", "khyrr": "ARCHITECT KHYRR'ZETH",
		"aion": "AION-7", "interrogator": "SOVEREIGN INTERROGATOR", "counterfeit": "THE COUNTERFEIT PROPHET",
		"impostor": "THE EMERALD IMPOSTOR", "seraph": "THE FALSE SERAPH", "warmaster": "THE ETERNAL WARMASTER",
		"nekhar": "NEKHAR-6, GOD OF PERPETUITY", "narrator": ""}
	A.text(self, Vector2(12, 165), names[who], A.RED if who in ["commander", "zhakareth", "khyrr", "interrogator", "counterfeit", "impostor", "seraph", "warmaster", "nekhar"] else A.JADE)
	var shown := 0
	var wrapped := A.wrap(lines[line][1], 49)
	for i in wrapped.size():
		var s: String = wrapped[i]
		var left := int(typed) - shown
		if left > 0:
			A.text(self, Vector2(12, 177 + i * 10), s.left(left))
		shown += s.length() + 1
	A.text(self, Vector2(312, 165), "%d/%d" % [line + 1, lines.size()], A.DIM, 2)
	if screen == "briefing" and line == 0:
		draw_rect(Rect2(0, 0, 320, 12), Color(0, 0, 0, 0.8))
		A.text(self, Vector2(160, 2), "MISSION %d - %s" % [mission_id, m.place], A.GOLD, 1)


func _draw_game() -> void:
	View.draw_world(self, world, shake)
	View.draw_hud(self, world)
	if message_t > 0.0:
		var rows := A.wrap(message, 50)
		for i in rows.size():
			A.text(self, Vector2(160, 52 + i * 10), rows[i], A.GOLD, 1)
	if world.phase == "cleared":
		A.text(self, Vector2(160, 90), "MISSION COMPLETE", A.JADE, 1, 2)
	if paused:
		draw_rect(Rect2(0, 0, 320, 224), Color(0, 0, 0, 0.65))
		A.text(self, Vector2(160, 56), "PAUSED", A.GOLD, 1, 2)
		var items := ["RESUME", "RESTART MISSION", "QUIT TO MENU"]
		for i in 3:
			A.text(self, Vector2(160, 96 + i * 16), ("> %s <" if i == choice else "%s") % items[i],
				A.JADE if i == choice else A.WHITE, 1)


func _draw_results() -> void:
	_backdrop(0.6)
	var m: Dictionary = missions[mission_id]
	A.text(self, Vector2(160, 12), "MISSION %d COMPLETE" % mission_id, A.GOLD, 1, 2)
	var s: Dictionary = world.stats
	var rows := [["TIME", "%d:%02d" % [int(world.time) / 60, int(world.time) % 60]], ["SCORE", str(s.score)],
		["ENEMIES", str(s.kills)], ["RESCUED", "%d/%d" % [world.rescued(), world.captives.size()]],
		["SACRED CACHES", str(s.secrets)], ["CONTINUES", str(s.continues)]]
	for i in rows.size():
		A.text(self, Vector2(70, 44 + i * 13), rows[i][0], A.DIM)
		A.text(self, Vector2(250, 44 + i * 13), rows[i][1], A.WHITE, 2)
	A.text(self, Vector2(160, 130), "OPTIONAL OBJECTIVES", A.JADE, 1)
	var done := optional_done(m, world)
	for i in m.optional.size():
		A.text(self, Vector2(20, 146 + i * 13), "[%s] %s" % ["*" if done[i] else " ", m.optional[i]],
			A.GOLD if done[i] else A.DIM)
	A.text(self, Vector2(160, 208), "ENTER CONTINUES", A.WHITE, 1)


static func optional_done(m: Dictionary, w) -> Array:
	var out: Array = []
	for o in m.optional:
		if o.contains("CONTINUE"):
			out.append(w.stats.continues == 0)
		elif o.contains("FALLEN"):
			out.append(w.stats.get("fallen", w.stats.kills) <= 25)
		elif o.contains("CACHE"):
			var hidden: int = w.doors.filter(func(d): return d.type == "hidden").size()
			out.append(w.stats.secrets >= hidden)
		else:
			out.append(w.rescued() == w.captives.size())
	return out


## The three disciples before Min-Hapi as seven stars light the Emerald Realm.
func _draw_tableau() -> void:
	draw_texture(A.tex("bg/far_current"), Vector2.ZERO)
	for k in 7:
		var lit := clampf(t * 2.2 - k, 0.0, 1.0)
		if lit <= 0.0:
			continue
		var at := Vector2(34 + k * 42, 34 - sin(k / 6.0 * PI) * 20.0).round()
		var glow := 3.0 + sin(t * 3.0 + k) * 1.0
		draw_line(at, at + Vector2(0, 170), Color(1.0, 0.95, 0.6, 0.07 * lit), 6.0)
		for d in [Vector2(1, 0), Vector2(0, 1)]:
			draw_line(at - d * glow * 2.0 * lit, at + d * glow * 2.0 * lit, Color(1, 1, 0.75, lit), 1.0)
		draw_circle(at, 2.0 * lit, Color(1, 1, 1, lit))
	_goddess(Vector2(88, 24))
	draw_rect(Rect2(0, 190, 320, 34), Color(0.0, 0.14, 0.14, 0.9))
	View.frame(self, "moshe", "idle%d" % (int(t * 2) % 2), Vector2(160, 214), 1)
	View.frame(self, "jacob", "idle0", Vector2(96, 214), 1)
	View.frame(self, "sean", "idle0", Vector2(226, 214), -1)
	if t > 3.0:
		A.text(self, Vector2(160, 215), "ENTER", A.GOLD, 1)


func _draw_credits() -> void:
	_backdrop(0.7)
	draw_texture(A.tex("ui/emblem"), Vector2(128, 6))
	var rows := [["THE PLEIADIAN WARS", A.GOLD], ["PROPHET OF MIN-HAPI", A.JADE], ["", A.DIM],
		["BASED ON THE PLEIADIAN WARS:", A.WHITE], ["THE BLACK CUBE OF MARS, VOLUMES 1-3", A.WHITE],
		["BY THE LOGOS / MOSHE REED", A.GOLD], ["STORY MATERIAL: CC BY-SA 4.0", A.DIM], ["", A.DIM],
		["CODE, ART AND MUSIC: MIT", A.DIM], ["", A.DIM], ["THE WATERS FLOW FREELY.", A.JADE]]
	for i in rows.size():
		A.text(self, Vector2(160, 76 + i * 12), rows[i][0], rows[i][1], 1)
	A.text(self, Vector2(160, 212), "ENTER RETURNS TO THE MENU", A.WHITE, 1)


func _draw_act_end() -> void:
	_backdrop()
	_goddess(Vector2(88, 24))
	var act := (mission_id - 1) / 5
	A.text(self, Vector2(160, 8), "ACT %s COMPLETE" % ["I", "II", "III", "IV", "V", "VI"][act], A.GOLD, 1, 2)
	draw_rect(Rect2(0, 192, 320, 32), Color(0, 0, 0, 0.8))
	A.text(self, Vector2(160, 196), ["THE SEVENFOLD RESISTANCE IS FORMED.",
		"THE STOLEN TECHNOLOGIES COME HOME.",
		"THE ROAD TO NEKHAR-6 IS KNOWN.",
		"THE PROPHET IS UNBOUND.",
		"THE ARTIFICIAL WORLDS ARE OPENING."][mini(act, 4)], A.JADE, 1)
	var next := "THE NEXT ACT IS PLANNED."
	if _built(mission_id + 1):
		next = "NEXT: %s" % campaign[act + 1].act
	A.text(self, Vector2(160, 210), next, A.DIM, 1)
