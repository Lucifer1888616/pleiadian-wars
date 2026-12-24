class_name MainMenu
extends Control
## Title screen.

signal play_offline(continue_game: bool)
signal play_online(address: String, port: int, player_name: String, password: String)

var _status: Label

func setup(last: Dictionary) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = Hud.make_theme()
	var bg := ColorRect.new()
	bg.color = Color("#0d0f22")
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(centre)
	var panel := PanelContainer.new()
	centre.add_child(panel)
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 340
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)
	var title := Hud._label("THE PLEIADIAN WARS", Hud.GOLD)
	title.add_theme_font_size_override("font_size", 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	col.add_child(Hud._label("Single player"))
	col.add_child(Hud._button("Continue", func(): play_offline.emit(true)))
	col.get_child(-1).disabled = not FileAccess.file_exists(LocalSession.SAVE_PATH)
	var fresh := Hud._button("New game", func(): pass)
	col.add_child(fresh)
	var armed := {"on": false}
	fresh.pressed.connect(func():
		if FileAccess.file_exists(LocalSession.SAVE_PATH) and not armed.on:
			armed.on = true
			fresh.text = "Click again to erase your saved game"
		else:
			play_offline.emit(false))
	col.add_child(HSeparator.new())
	col.add_child(Hud._label("Multiplayer (a new name creates a character)"))
	var fields := {}
	for f in [["address", "Server address", last.get("address", "127.0.0.1")], ["port", "Port", str(int(last.get("port", Net.DEFAULT_PORT)))],
			["name", "Character name", last.get("name", "")], ["password", "Password", ""]]:
		var edit := LineEdit.new()
		edit.placeholder_text = f[1]
		edit.text = f[2]
		edit.secret = f[0] == "password"
		col.add_child(edit)
		fields[f[0]] = edit
	var connect_now := func():
		status("Connecting...")
		play_online.emit(fields.address.text.strip_edges(), int(fields.port.text), fields.name.text.strip_edges(), fields.password.text)
	fields.password.text_submitted.connect(func(_t): connect_now.call())
	col.add_child(Hud._button("Connect", connect_now))
	_status = Hud._label("", Color("#ff9a7a"), 340)
	col.add_child(_status)

func status(text: String) -> void:
	_status.text = text
