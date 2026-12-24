class_name MainMenu
extends Control
## Title screen: the Lady among her columns, and the ways in.

signal play_offline(continue_game: bool)
signal play_prophet
signal play_online(address: String, port: int, player_name: String, password: String)

var _status: Label
var _camera: Camera3D
var _time := 0.0

func _backdrop() -> void:
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	holder.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(holder)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	holder.add_child(viewport)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#16283a")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#b8c8d8")
	env.environment.ambient_light_energy = 0.55
	viewport.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, 24, 0)
	sun.light_color = Color("#ffe8c0")
	viewport.add_child(sun)
	var b := Models.Builder.new()
	for x in range(-9, 10):
		for z in range(-7, 6):
			b.box(Vector3(x, -0.06, z), Vector3(0.98, 0.1, 0.98), Color("#6fae62") if absi(x) > 2 else Color("#d8d0b8"))
	for x in [-4.0, 4.0]:
		for z in [-1.0, -3.5]:
			Models.structure(b, "column", Vector3(x, 0, z))
		Models.structure(b, "banner_emerald", Vector3(x * 0.6, 0, -2.6))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 26:
		var x := rng.randf_range(5.5, 9.0) * (1 if i % 2 else -1)
		Models.prop(b, "palm" if i % 3 == 0 else "oak", Vector3(x, 0, rng.randf_range(-6.0, 3.0)), Color("#3f9a55"), rng)
	viewport.add_child(b.node())
	viewport.add_child(Models.statue())
	_camera = Camera3D.new()
	_camera.fov = 44
	viewport.add_child(_camera)
	_orbit()

func _orbit() -> void:
	var a := sin(_time * 0.12) * 0.22
	_camera.position = Vector3(sin(a) * 9.5, 3.3, cos(a) * 9.5)
	# Aim left of the statue so it stands clear of the menu.
	_camera.look_at(Vector3(-2.1, 2.3, 0))

func _process(delta: float) -> void:
	_time += delta
	if _camera:
		_orbit()

func setup(last: Dictionary) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = Hud.make_theme()
	_backdrop()
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(PRESET_CENTER_LEFT)
	panel.offset_left = 30
	panel.offset_right = 420
	panel.offset_top = -270
	panel.offset_bottom = 270
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)
	for line in [["THE PLEIADIAN WARS", 27], ["Kingdoms of Min-Hapi", 18]]:
		var title := Hud._label(line[0], Hud.GOLD)
		title.add_theme_font_size_override("font_size", line[1])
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
	var prophet := Hud._button("The Prophet's Road (play as Moshe Reed)", func(): play_prophet.emit())
	if not Store.read(LocalSession.UNLOCKS).get("reed", false):
		prophet.disabled = true
		prophet.text = "The Prophet's Road: meet Moshe Reed to unlock"
	col.add_child(prophet)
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
	_status = Hud._label("", Color("#ff9a7a"), 360)
	col.add_child(_status)

func status(text: String) -> void:
	_status.text = text
