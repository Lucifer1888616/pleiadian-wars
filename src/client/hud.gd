class_name Hud
extends Control
## All 2D interface: side panel, chat, windows and overhead labels.

signal command(cmd: Dictionary)
signal quit_to_menu

const PANEL_W := 236
const BROWN := Color("#4a3f31")
const DARK := Color("#2b251d")
const GOLD := Color("#ffd35a")

var minimap: Minimap
var audio: GameAudio
var snapshot := {}
var view: WorldView
var camera: Camera3D
var tab := "inventory"
var hover_text := ""

var _tab_box: VBoxContainer
var _status: Label
var _run: Button
var _log: RichTextLabel
var _chat: LineEdit
var _window: PanelContainer
var _info: PanelContainer  # map and skill guide: local, the server never knows
var _info_key := ""
var _dialogue: PanelContainer
var _menu: PopupMenu
var _menu_actions: Array = []
var _tab_stamp := ""
var _ui_stamp := ""
var _hits: Array = []
var _says: Array = []
var ignored := {}  # lower-case names whose chat is hidden, this session only
var _drops: Array = []  # floating experience gains
var _banner := {"text": "", "life": 0.0}

static func style(color: Color, border: Color = Color("#8a7759"), width: int = 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = border
	s.set_border_width_all(width)
	s.set_content_margin_all(6)
	return s

static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 13
	t.set_stylebox("panel", "PanelContainer", style(BROWN))
	t.set_stylebox("normal", "Button", style(DARK, Color("#6e5f47"), 1))
	t.set_stylebox("hover", "Button", style(Color("#3d3428"), GOLD, 1))
	t.set_stylebox("pressed", "Button", style(Color("#6b2f22"), GOLD, 1))
	t.set_stylebox("disabled", "Button", style(DARK.darkened(0.2), Color("#4a4035"), 1))
	t.set_stylebox("normal", "LineEdit", style(DARK, Color("#6e5f47"), 1))
	t.set_color("font_color", "Label", Color("#f3e7c9"))
	return t

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	theme = make_theme()

	var side := PanelContainer.new()
	side.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE)
	side.offset_left = -PANEL_W
	add_child(side)
	var col := VBoxContainer.new()
	side.add_child(col)
	minimap = Minimap.new()
	minimap.size_flags_horizontal = SIZE_SHRINK_CENTER
	minimap.walk_to.connect(func(t): command.emit({"t": "walk", "x": t.x, "y": t.y}))
	col.add_child(minimap)
	_status = Label.new()
	col.add_child(_status)
	var row := HBoxContainer.new()
	col.add_child(row)
	_run = _button("Run", func(): command.emit({"t": "run", "on": not snapshot.you.run}))
	_run.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(_run)
	row.add_child(_button("Map", toggle_map))
	row.add_child(_button("Menu", func(): quit_to_menu.emit()))
	var tabs := GridContainer.new()
	tabs.columns = 3
	col.add_child(tabs)
	for entry in [["inventory", "Items"], ["equipment", "Worn"], ["skills", "Skills"], ["quests", "Quests"], ["combat", "Combat"], ["sound", "Audio"]]:
		var key: String = entry[0]
		var b := _button(entry[1], func():
			tab = key
			_tab_stamp = ""
			_refresh_tab())
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		tabs.add_child(b)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_tab_box = VBoxContainer.new()
	_tab_box.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(_tab_box)

	var chat_panel := PanelContainer.new()
	chat_panel.set_anchors_preset(PRESET_BOTTOM_LEFT)
	chat_panel.offset_top = -164
	chat_panel.offset_bottom = 0
	chat_panel.offset_right = 480
	add_child(chat_panel)
	var chat_col := VBoxContainer.new()
	chat_panel.add_child(chat_col)
	_log = RichTextLabel.new()
	_log.size_flags_vertical = SIZE_EXPAND_FILL
	_log.scroll_following = true
	chat_col.add_child(_log)
	_chat = LineEdit.new()
	_chat.placeholder_text = "Press Enter to chat"
	_chat.max_length = 120
	_chat.text_submitted.connect(func(text):
		if text.strip_edges() != "":
			command.emit({"t": "chat", "text": text})
		_chat.clear()
		_chat.release_focus())
	chat_col.add_child(_chat)

	_dialogue = PanelContainer.new()
	_dialogue.set_anchors_preset(PRESET_BOTTOM_LEFT)
	_dialogue.offset_top = -250
	_dialogue.offset_right = 600
	_dialogue.visible = false
	add_child(_dialogue)

	_window = PanelContainer.new()
	_window.visible = false
	add_child(_window)

	_info = PanelContainer.new()
	_info.visible = false
	add_child(_info)

	_menu = PopupMenu.new()
	_menu.id_pressed.connect(func(i): _menu_actions[i].call())
	add_child(_menu)

func typing() -> bool:
	return _chat.has_focus()

func focus_chat() -> void:
	_chat.grab_focus()

func info_open() -> bool:
	return _info.visible

func close_info() -> void:
	_info.visible = false
	_info_key = ""

## Opens a local window; asking for the one already showing closes it.
func _open_info(key: String, title: String, body: Control) -> void:
	if _info_key == key:
		close_info()
		body.free()
		return
	_info_key = key
	_clear(_info)
	var col := VBoxContainer.new()
	_info.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var label := _label(title, GOLD)
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(label)
	head.add_child(_button("Close", close_info))
	col.add_child(body)
	_info.visible = true
	_place.call_deferred(_info)

func toggle_map() -> void:
	if snapshot.is_empty():
		return
	var at := minimap.centre
	var region := RegionMap.new(view.map, at)
	var pile: Dictionary = snapshot.get("pile", {})
	if not pile.is_empty() and pile.map == view.map.id:
		region.pile = pile.pos
	region.walk_to.connect(func(t): command.emit({"t": "walk", "x": t.x, "y": t.y}))
	_open_info("map", view.map.def.name, region)

func show_guide(skill: String) -> void:
	var level := Skills.level_for_xp(snapshot.you.xp[skill])
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(440, 300)
	var list := VBoxContainer.new()
	scroll.add_child(list)
	for entry in Guide.unlocks(skill):
		var color := Color("#f3e7c9") if level >= entry[0] else Color("#9a8f7a")
		list.add_child(_label("%2d   %s" % [entry[0], entry[1]], color, 420))
	_open_info("skill:" + skill, "%s (level %d)" % [Skills.title(skill), level], scroll)

## entries: [[label, Callable], ...]
func open_menu(entries: Array) -> void:
	_menu.clear()
	_menu_actions.clear()
	for e in entries:
		_menu.add_item(e[0], _menu_actions.size())
		_menu_actions.append(e[1])
	_menu.reset_size()
	_menu.position = Vector2i(get_viewport().get_screen_transform() * get_global_mouse_position())
	_menu.popup()

func log_line(text: String, color: Color = Color("#f3e7c9")) -> void:
	_log.push_color(color)
	_log.add_text(("\n" if _log.get_parsed_text() != "" else "") + text)
	_log.pop()

static func _button(text: String, pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = FOCUS_NONE
	b.pressed.connect(pressed)
	return b

static func _label(text: String, color: Color = Color("#f3e7c9"), wrap: float = 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	if wrap > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = wrap
	return l

static func _grid(columns: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", 2)
	g.add_theme_constant_override("v_separation", 2)
	return g

static func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

# ------------------------------------------------------------------ updates

func apply(s: Dictionary) -> void:
	# The map is of one region, so it closes when you leave.
	if _info_key == "map" and not snapshot.is_empty() and snapshot.map != s.map:
		close_info()
	snapshot = s
	var you: Dictionary = s.you
	var me: Dictionary = {}
	for p in s.players:
		if p.id == you.id:
			me = p
	_status.text = "HP %d/%d   Resonance %d/%d\nEnergy %d%%   Combat level %d\n%s" % [you.hp, me.get("max_hp", you.hp),
		you.resonance, you.max_resonance, you.energy, you.level, view.map.def.name]
	_run.text = "Run: on" if you.run else "Run: off"
	var pile: Dictionary = s.get("pile", {})
	if not pile.is_empty():
		_status.text += "\nDropped items: %d:%02d left (%s)" % [pile.seconds / 60, pile.seconds % 60,
			"here" if pile.map == s.map else DB.table("maps")[pile.map].name.get_slice(",", 0)]
	for event in s.events:
		match event.t:
			"msg":
				log_line(event.text)
			"chat":
				if ignored.has(event.from.to_lower()):
					continue
				log_line("%s: %s" % [event.from, event.text], Color("#7fd8ff"))
				_says.append({"name": event.from, "text": event.text, "life": 4.0})
			"xp":
				_add_drop(event.skill, event.amount)
			"level":
				_banner = {"text": "Level up!  %s %d" % [Skills.title(event.skill), event.level], "life": 3.0}
			"hit":
				_hits.append({"tile": Vector2i(event.x, event.y), "dmg": event.dmg, "life": 0.9})
	minimap.view = view
	minimap.snapshot = s
	minimap.centre = me.get("pos", minimap.centre)
	minimap.queue_redraw()
	_refresh_tab()
	_refresh_windows()

func _add_drop(skill: String, amount: int) -> void:
	for drop in _drops:
		if drop.skill == skill and drop.life > 1.3:
			drop.amount += amount
			return
	_drops.append({"skill": skill, "amount": amount, "life": 1.6})

func _inventory_entries(slot: int, item: String) -> Array:
	var def := DB.item(item)
	var entries: Array = []
	var ui: Dictionary = snapshot.you.ui
	var send := func(cmd: Dictionary) -> Callable:
		return func(): command.emit(cmd)
	var item_cmd := func(action: String) -> Callable:
		return send.call({"t": "item", "slot": slot, "action": action})
	var amounts := [["1", 1], ["10", 10], ["All", 1000000000]]
	match ui.type:
		"bank":
			for a in amounts:
				entries.append(["Deposit %s" % a[0], send.call({"t": "bank", "op": "deposit", "slot": slot, "qty": a[1]})])
		"shop":
			for a in amounts.slice(0, 2):
				entries.append(["Sell %s (%d each)" % [a[0], Sim.sell_price(item)], send.call({"t": "shop", "op": "sell", "slot": slot, "qty": a[1]})])
		"trade":
			for a in amounts:
				entries.append(["Offer %s" % a[0], send.call({"t": "trade", "op": "offer", "slot": slot, "qty": a[1]})])
		_:
			if def.has("slot"):
				entries.append(["Equip", item_cmd.call("equip")])
			if def.has("heal"):
				entries.append(["Eat", item_cmd.call("eat")])
			entries.append(["Drop", item_cmd.call("drop")])
			entries.append(["Drop all of these", send.call({"t": "drop_all", "slot": slot})])
	entries.append(["Examine", func(): log_line("%s. Worth about %d stellar marks." % [def.name, def.value])])
	return entries

func _refresh_tab() -> void:
	if snapshot.is_empty():
		return
	var you: Dictionary = snapshot.you
	var data = {"inventory": [you.inv, you.ui.type], "equipment": [you.equip, you.look], "skills": you.xp,
		"quests": [you.quests, you.inv], "combat": [you.protect, you.stance, you.retaliate],
		"sound": [audio.music_on, audio.sound_on]}[tab]
	var stamp := tab + var_to_str(data)
	if stamp == _tab_stamp:
		return
	_tab_stamp = stamp
	_clear(_tab_box)
	match tab:
		"inventory":
			var grid := _grid(4)
			_tab_box.add_child(grid)
			for i in PlayerState.INV_SIZE:
				var held = you.inv[i]
				var slot := ItemSlot.new(held[0] if held else "", held[1] if held else 0, i)
				slot.draggable = true
				slot.dragged_onto.connect(func(from): command.emit({"t": "swap", "a": from, "b": i}))
				if held:
					var item: String = held[0]
					slot.picked.connect(func(button):
						var entries := _inventory_entries(i, item)
						if button == MOUSE_BUTTON_LEFT and Input.is_key_pressed(KEY_SHIFT) and snapshot.you.ui.type == "":
							command.emit({"t": "item", "slot": i, "action": "drop"})
						elif button == MOUSE_BUTTON_LEFT:
							entries[0][1].call()
						else:
							open_menu(entries))
				grid.add_child(slot)
		"equipment":
			var bonus := {"power": 0, "accuracy": 0, "defence": 0}
			var grid := _grid(1)
			_tab_box.add_child(grid)
			for part in PlayerState.EQUIP_SLOTS:
				var item: String = you.equip.get(part, "")
				var row := HBoxContainer.new()
				var slot := ItemSlot.new(item, 1, -1, part)
				slot.picked.connect(func(_b): command.emit({"t": "unequip", "slot": part}))
				row.add_child(slot)
				row.add_child(_label(DB.item(item).name if item != "" else "-", Color("#f3e7c9"), 150))
				grid.add_child(row)
				if item != "":
					for key in bonus:
						bonus[key] += int(DB.item(item).get(key, 0))
			_tab_box.add_child(_label("Accuracy +%d   Power +%d\nDefence +%d\nClick an item to remove it." % [bonus.accuracy, bonus.power, bonus.defence]))
			_tab_box.add_child(_label("Appearance", GOLD))
			for part in PlayerState.LOOKS:
				var key: String = part
				var next: int = (you.look[key] + 1) % PlayerState.LOOKS[key].size()
				_tab_box.add_child(_button("Change %s" % key, func(): command.emit({"t": "look", "part": key, "index": next})))
		"skills":
			var total := 0
			for skill in Skills.NAMES:
				var xp: int = you.xp[skill]
				var level := Skills.level_for_xp(xp)
				total += level
				var key: String = skill
				var l := _button("%s  %d" % [Skills.title(skill), level], func(): show_guide(key))
				l.alignment = HORIZONTAL_ALIGNMENT_LEFT
				l.tooltip_text = "%d xp" % xp if level == 99 else "%d xp\nNext level at %d" % [xp, Skills.xp_for_level(level + 1)]
				_tab_box.add_child(l)
			_tab_box.add_child(_label("Total level: %d" % total, GOLD))
		"quests":
			for id in DB.table("quests"):
				var q: Dictionary = DB.table("quests")[id]
				var state: Dictionary = you.quests.get(id, {})
				var color := Color("#ff6a5a")
				var text := "Not started."
				if not state.is_empty():
					if state.done:
						color = Color("#5ee06a")
						text = "Complete."
					else:
						color = GOLD
						var stage: Dictionary = q.stages[state.stage]
						text = stage.journal
						if stage.has("kill"):
							text += " (%d/%d)" % [state.kills, stage.kill.count]
						for item in stage.get("bring", {}):
							var have := 0
							for held in you.inv:
								if held != null and held[0] == item:
									have += held[1]
							text += "\n%s: %d/%d" % [DB.item(item).name, mini(have, stage.bring[item]), stage.bring[item]]
				_tab_box.add_child(_label(q.name, color, 200))
				_tab_box.add_child(_label(text, Color("#d8ccae"), 200))
		"sound":
			_tab_box.add_child(_button("Music: %s" % ("on" if audio.music_on else "off"), func(): audio.toggle_music()))
			_tab_box.add_child(_button("Sounds: %s" % ("on" if audio.sound_on else "off"), func(): audio.toggle_sound()))
		"combat":
			_tab_box.add_child(_label("Stance", GOLD))
			for entry in [["accurate", "Accurate: weapon xp"], ["balanced", "Balanced: both"], ["defensive", "Defensive: Guard xp"]]:
				var key: String = entry[0]
				_tab_box.add_child(_button("%s%s" % ["> " if you.stance == key else "", entry[1]],
					func(): command.emit({"t": "stance", "style": key})))
			_tab_box.add_child(_button("Auto-retaliate: %s" % ("on" if you.retaliate else "off"),
				func(): command.emit({"t": "retaliate", "on": not snapshot.you.retaliate})))
			_tab_box.add_child(_label("Wards", GOLD))
			for entry in [["blade", "Blade ward", 1], ["photonic", "Photonic ward", 5], ["disciplines", "Discipline ward", 10]]:
				var key: String = entry[0]
				var b := _button("%s%s (lv %d)" % ["> " if you.protect == key else "", entry[1], entry[2]],
					func(): command.emit({"t": "protect", "style": key}))
				_tab_box.add_child(b)
			_tab_box.add_child(_label("A ward blocks most damage of its style and drains resonance. Levels refer to Contemplation.", Color("#d8ccae"), 200))

# ------------------------------------------------------------------ windows

func _refresh_windows() -> void:
	var ui: Dictionary = snapshot.you.ui
	var stamp := var_to_str(ui)
	if ui.type == "shop" or ui.type == "craft":
		stamp += var_to_str(snapshot.you.inv)
	if stamp == _ui_stamp:
		return
	_ui_stamp = stamp
	_clear(_window)
	_clear(_dialogue)
	_dialogue.visible = ui.type == "dialogue"
	_window.visible = ui.type in ["bank", "shop", "craft", "trade"]
	if _dialogue.visible:
		var col := VBoxContainer.new()
		_dialogue.add_child(col)
		col.add_child(_label(DB.table("npcs")[ui.npc].name, GOLD))
		col.add_child(_label(ui.text, Color("#f3e7c9"), 570))
		for i in ui.options.size():
			col.add_child(_button(ui.options[i].text, func(): command.emit({"t": "dialogue", "choice": i})))
	if not _window.visible:
		return
	var col := VBoxContainer.new()
	_window.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var title := _label("", GOLD)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_button("Close", func(): command.emit({"t": "close"})))
	match ui.type:
		"bank":
			title.text = "Commonwealth vault"
			var scroll := ScrollContainer.new()
			scroll.custom_minimum_size = Vector2(440, 280)
			col.add_child(scroll)
			var grid := _grid(8)
			scroll.add_child(grid)
			for item in ui.items:
				var slot := ItemSlot.new(item, ui.items[item])
				var id: String = item
				slot.picked.connect(func(button):
					var take := func(qty: int) -> Callable:
						return func(): command.emit({"t": "bank", "op": "withdraw", "item": id, "qty": qty})
					if button == MOUSE_BUTTON_LEFT:
						take.call(1).call()
					else:
						open_menu([["Withdraw 1", take.call(1)], ["Withdraw 10", take.call(10)], ["Withdraw All", take.call(1000000000)]]))
				grid.add_child(slot)
			col.add_child(_button("Deposit inventory", func(): command.emit({"t": "bank", "op": "deposit_all"})))
			col.add_child(_label("Click to withdraw or deposit one; right-click for more."))
		"shop":
			var shop: Dictionary = DB.table("shops")[ui.shop]
			title.text = shop.name
			var grid := _grid(5)
			col.add_child(grid)
			for item in shop.stock:
				var id: String = item
				var cell := VBoxContainer.new()
				var slot := ItemSlot.new(id, 1)
				var buy := func(qty: int) -> Callable:
					return func(): command.emit({"t": "shop", "op": "buy", "item": id, "qty": qty})
				slot.picked.connect(func(button):
					if button == MOUSE_BUTTON_LEFT:
						buy.call(1).call()
					else:
						open_menu([["Buy 1", buy.call(1)], ["Buy 10", buy.call(10)], ["Buy 100", buy.call(100)]]))
				cell.add_child(slot)
				cell.add_child(_label("%d" % Sim.buy_price(id), GOLD))
				grid.add_child(cell)
			col.add_child(_label("Click to buy. Click your own items to sell."))
		"craft":
			title.text = DB.table("objects")[ui.station].name
			var list: Array = DB.table("recipes")[ui.station]
			for i in list.size():
				var r: Dictionary = list[i]
				var needs: Array = []
				for item in r.inputs:
					needs.append("%d %s" % [r.inputs[item], DB.item(item).name.to_lower()])
				var b := _button("%s  (%s %d): %s" % [r.name, Skills.title(r.skill), r.level, ", ".join(needs)],
					func(): command.emit({"t": "craft", "index": i}))
				b.alignment = HORIZONTAL_ALIGNMENT_LEFT
				col.add_child(b)
		"trade":
			title.text = "Trading with %s" % ui.with
			col.add_child(_label("Check both offers carefully." if ui.stage == 2 else "Click your items to offer them."))
			var row := HBoxContainer.new()
			col.add_child(row)
			for side in [["Your offer", ui.mine, true], ["Their offer", ui.theirs, false]]:
				var box := VBoxContainer.new()
				box.custom_minimum_size = Vector2(220, 180)
				box.add_child(_label(side[0], GOLD))
				var grid := _grid(4)
				box.add_child(grid)
				for item in side[1]:
					var slot := ItemSlot.new(item, side[1][item])
					var id: String = item
					if side[2] and ui.stage == 1:
						slot.picked.connect(func(_b): command.emit({"t": "trade", "op": "remove", "item": id}))
					grid.add_child(slot)
				if ui.stage == 2:
					for item in side[1]:
						box.add_child(_label("%d x %s" % [side[1][item], DB.item(item).name], Color("#f3e7c9"), 210))
				row.add_child(box)
			col.add_child(_label("The other player has accepted." if ui.their_ok else ("Waiting for the other player." if ui.ok else " ")))
			var buttons := HBoxContainer.new()
			col.add_child(buttons)
			var accept := _button("Confirm trade" if ui.stage == 2 else "Accept", func(): command.emit({"t": "trade", "op": "accept", "stage": ui.stage}))
			accept.disabled = ui.ok
			buttons.add_child(accept)
			buttons.add_child(_button("Decline", func(): command.emit({"t": "trade", "op": "decline"})))
	_window.reset_size()
	_place.call_deferred(_window)

func _place(window: Control) -> void:
	window.reset_size()
	window.position = ((Vector2(size.x - PANEL_W, size.y - 160) - window.size) / 2.0).max(Vector2(4, 4))

# ----------------------------------------------------------------- overhead

func _process(delta: float) -> void:
	_banner.life -= delta
	for list in [_hits, _says, _drops]:
		for i in range(list.size() - 1, -1, -1):
			list[i].life -= delta
			if list[i].life <= 0.0:
				list.remove_at(i)
	queue_redraw()

func _text(at: Vector2, text: String, color: Color, size_px: int = 12) -> void:
	var font := get_theme_default_font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var p := at - Vector2(w / 2.0, 0)
	draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 4, Color.BLACK)
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)

func _screen(at: Vector3) -> Vector2:
	if camera.is_position_behind(at):
		return Vector2(-1000, -1000)
	return camera.unproject_position(at)

func _draw() -> void:
	if view == null or camera == null or snapshot.is_empty():
		return
	for key in view.movers:
		var m: Dictionary = view.movers[key]
		var d: Dictionary = m.data
		var tall := 2.15 if key.begins_with("n") and DB.table("npcs")[d.type].look == "mantid" else 1.75
		var at := _screen(m.node.position + Vector3(0, tall * m.node.scale.y, 0))
		var max_hp := 0
		if key.begins_with("p"):
			max_hp = d.max_hp
			var title := "%s (level %d)" % [d.name, d.level]
			if d.protect != "":
				title += " [%s ward]" % d.protect
			_text(at, title, Color.WHITE)
			for say in _says:
				if say.name == d.name:
					_text(at - Vector2(0, 18), say.text, Color("#ffff40"), 15)
		else:
			var def: Dictionary = DB.table("npcs")[d.type]
			max_hp = int(def.hp) if def.hostile else 0
			# Enemy names and levels show on hover, as in the old style.
			if not def.hostile:
				_text(at, def.name, Color("#ffff70"), 11)
		if max_hp > 0 and d.hp < max_hp:
			var bar := Rect2(at + Vector2(-20, 3), Vector2(40, 5))
			draw_rect(bar, Color("#d02020"))
			draw_rect(Rect2(bar.position, Vector2(40.0 * d.hp / max_hp, 5)), Color("#20c030"))
	var mid := (size.x - PANEL_W) / 2.0
	for drop in _drops:
		_text(Vector2(size.x - PANEL_W - 80, 60 + drop.life * 60), "+%d %s" % [drop.amount, Skills.title(drop.skill)], Color.WHITE, 13)
	if _banner.life > 0.0:
		_text(Vector2(mid, 90), _banner.text, GOLD, 24)
	if snapshot.you.pvp:
		_text(Vector2(mid, 24), "CONTESTED ZONE: other players may attack you", Color("#ff5060"), 15)
	for hit in _hits:
		var at := _screen(WorldView.world_pos(hit.tile) + Vector3(0, 0.9, 0))
		draw_circle(at, 11, Color("#b01818") if hit.dmg > 0 else Color("#2455c8"))
		_text(at + Vector2(0, 4), str(hit.dmg), Color.WHITE, 13)
	if hover_text != "":
		draw_string_outline(get_theme_default_font(), Vector2(8, 20), hover_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color.BLACK)
		draw_string(get_theme_default_font(), Vector2(8, 20), hover_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, GOLD)
