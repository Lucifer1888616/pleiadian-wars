extends Node
## Menu, camera, mouse picking and the link between a session and the screen.

var net: Net
var args := {}
var session: Node
var menu: MainMenu
var view: WorldView
var hud: Hud
var _offline := false
var audio: GameAudio
var camera: Camera3D
var yaw := 0.0
var pitch := 52.0
var distance := 13.0
var _focus := Vector3.ZERO
var _snap_camera := true
var _dragging := false

func _ready() -> void:
	get_tree().auto_accept_quit = false
	audio = GameAudio.new()
	add_child(audio)
	_show_menu()
	# Command-line shortcuts, handy for testing:
	#   -- --offline            start or continue a single-player game
	#   -- --connect=HOST --name=N --password=P
	if args.has("offline"):
		_start_offline(true)
	elif args.has("connect"):
		_start_online(args.connect, int(args.get("port", Net.DEFAULT_PORT)), args.get("name", "Cadet"), args.get("password", "test1234"))

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if session is LocalSession:
			session.save_game()
		get_tree().quit()

func _show_menu(message: String = "") -> void:
	for node in [session, view, hud, camera, menu]:
		if node:
			remove_child(node)
			node.queue_free()
	session = null
	view = null
	hud = null
	camera = null
	audio.music("")
	menu = MainMenu.new()
	add_child(menu)
	menu.setup(Store.read("user://client.json"))
	menu.status(message)

func _build_game() -> void:
	view = WorldView.new()
	add_child(view)
	camera = Camera3D.new()
	camera.fov = 45
	add_child(camera)
	camera.current = true
	hud = Hud.new()
	hud.view = view
	hud.camera = camera
	hud.audio = audio
	hud.offline = _offline
	add_child(hud)
	hud.command.connect(func(cmd): session.send(cmd))
	hud.quit_to_menu.connect(func(): _show_menu.call_deferred())
	hud.log_line("Left-click to act. Right-click for options. Arrow keys or middle-drag turn the camera; wheel zooms.", Color("#1f6a48"))
	_snap_camera = true
	if menu:
		remove_child(menu)
		menu.queue_free()
		menu = null

func _start_offline(continue_game: bool) -> void:
	_offline = true
	_build_game()
	session = LocalSession.new()
	add_child(session)
	session.snapshot_received.connect(_on_snapshot)
	session.start(continue_game)

## Moshe Reed's story: offline, with its own save.
func _start_prophet() -> void:
	_offline = true
	_build_game()
	session = LocalSession.new()
	add_child(session)
	session.snapshot_received.connect(_on_snapshot)
	session.start(FileAccess.file_exists(LocalSession.REED_PATH), "reed")

func _start_online(address: String, port: int, player_name: String, password: String) -> void:
	_offline = false
	Store.write("user://client.json", {"address": address, "port": port, "name": player_name})
	var remote := RemoteSession.new()
	remote.net = net
	session = remote
	add_child(remote)
	remote.joined.connect(_build_game)
	remote.snapshot_received.connect(_on_snapshot)
	remote.failed.connect(func(reason): _show_menu.call_deferred(reason))
	remote.start(address, port, player_name, password)

func _on_snapshot(s: Dictionary) -> void:
	if view == null:
		return
	var old_map := view.map.id if view.map else ""
	view.apply(s)
	if old_map != s.map:
		_snap_camera = true
		audio.music(s.map)
		if old_map != "":
			audio.play("gate")
	for event in s.events:
		match event.t:
			"hit":
				audio.play("hit" if event.dmg > 0 else "miss")
			"level":
				audio.play("level")
			"quest":
				audio.play("quest")
			"xp":
				if event.skill not in ["attack", "strength", "defense", "vitality", "archery", "sorcery", "devotion", "navigation"]:
					audio.play("gain")
	hud.apply(s)

func _process(delta: float) -> void:
	if menu and not menu.play_offline.is_connected(_start_offline):
		menu.play_offline.connect(_start_offline, CONNECT_DEFERRED)
		menu.play_online.connect(_start_online, CONNECT_DEFERRED)
		menu.play_prophet.connect(_start_prophet, CONNECT_DEFERRED)
	if camera == null or view.map == null:
		return
	if not hud.typing():
		yaw += (float(Input.is_key_pressed(KEY_LEFT)) - float(Input.is_key_pressed(KEY_RIGHT))) * delta * 110.0
		pitch = clampf(pitch + (float(Input.is_key_pressed(KEY_UP)) - float(Input.is_key_pressed(KEY_DOWN))) * delta * 60.0, 30.0, 75.0)
	var me: Dictionary = view.movers.get("p%d" % view.me, {})
	if not me.is_empty():
		_focus = me.node.position if _snap_camera else _focus.lerp(me.node.position, minf(delta * 8.0, 1.0))
		_snap_camera = false
	var dir := Vector3(0, sin(deg_to_rad(pitch)), cos(deg_to_rad(pitch))).rotated(Vector3.UP, deg_to_rad(yaw))
	# Keep the player centred in the area left of the side panel.
	var right := dir.cross(Vector3.UP).normalized() * -1.0
	var shift := right * (Hud.PANEL_W / 2.0) * (distance * 0.83 / get_viewport().get_visible_rect().size.y)
	camera.position = _focus + shift + dir * distance + Vector3(0, 0.6, 0)
	camera.look_at(_focus + shift + Vector3(0, 0.6, 0))
	var hovered := _pick(get_viewport().get_mouse_position())
	hud.hover_text = hovered[0][0] if not hovered.is_empty() and get_viewport().gui_get_hovered_control() == null else ""

func _tile_at(mouse: Vector2) -> Vector2i:
	var hit = Plane(Vector3.UP, 0.0).intersects_ray(camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
	if hit == null:
		return Vector2i(-1, -1)
	return Vector2i(floori(hit.x), floori(hit.z))

## Everything under the pointer as [[label, callable], ...], best first.
func _pick(mouse: Vector2) -> Array:
	var found: Array = []  # [distance in pixels, label, callable]
	var send := func(cmd: Dictionary) -> Callable:
		return func(): session.send(cmd)
	var near := func(at: Vector3, radius: float) -> float:
		if camera.is_position_behind(at):
			return -1.0
		var d := camera.unproject_position(at).distance_to(mouse)
		return d if d < radius * 13.0 / distance else -1.0
	var examine := func(text: String) -> Callable:
		return func(): hud.log_line(text)
	var extra: Array = []
	for key in view.movers:
		if key == "p%d" % view.me:
			continue
		var m: Dictionary = view.movers[key]
		var d: float = near.call(m.node.position + Vector3(0, 0.8 * m.node.scale.y, 0), 34.0 * m.node.scale.y)
		if d < 0:
			continue
		var id: int = m.data.id
		if key.begins_with("p"):
			var trade: Callable = send.call({"t": "interact", "kind": "player", "id": id})
			var who: String = m.data.name
			var key_name := who.to_lower()
			extra.append(["%s %s" % ["Stop ignoring" if hud.ignored.has(key_name) else "Ignore", who], func():
				if hud.ignored.erase(key_name):
					hud.log_line("You will see %s's messages again." % who)
				else:
					hud.ignored[key_name] = true
					hud.log_line("Hiding %s's messages until you leave." % who)])
			if m.data.pvp and hud.snapshot.you.pvp:
				found.append([d, "Attack %s (level %d)" % [m.data.name, m.data.level], send.call({"t": "interact", "kind": "player", "id": id, "action": "attack"})])
				found.append([d + 0.1, "Trade with %s" % m.data.name, trade])
			else:
				found.append([d, "Trade with %s" % m.data.name, trade])
		else:
			var def: Dictionary = DB.table("npcs")[m.data.type]
			var verb := "attack" if def.hostile else "talk"
			found.append([d, "%s %s" % [verb.capitalize(), def.name], send.call({"t": "interact", "kind": "npc", "id": id, "action": verb})])
			extra.append(["Examine %s" % def.name, examine.call("%s, level %d." % [def.name, def.level] if def.hostile else def.name + ".")])
	for id in view.loot:
		var g: Dictionary = view.loot[id].data
		var d: float = near.call(WorldView.world_pos(g.pos) + Vector3(0, 0.1, 0), 24.0)
		if d >= 0:
			var label: String = DB.item(g.item).name + (" x%d" % g.qty if g.qty > 1 else "")
			found.append([d + 6.0, "Take %s" % label, send.call({"t": "interact", "kind": "ground", "id": g.id})])
	for obj in view.map.objects:
		var def: Dictionary = DB.table("objects")[obj.type]
		var d: float = near.call(WorldView.world_pos(obj.pos) + Vector3(0, 0.45, 0), 36.0)
		if d >= 0:
			found.append([d + 4.0, "%s %s" % [def.action, def.name], send.call({"t": "interact", "kind": "object", "id": obj.id})])
			extra.append(["Examine %s" % def.name, examine.call(def.name + (". Requires %s level %d." % [Skills.title(def.skill), def.level] if def.has("skill") else "."))])
	found.sort_custom(func(a, b): return a[0] < b[0])
	var entries: Array = []
	for f in found:
		entries.append([f[1], f[2]])
	var tile := _tile_at(mouse)
	if tile.x >= 0:
		entries.append(["Walk here", func():
			view.mark(tile)
			session.send({"t": "walk", "x": tile.x, "y": tile.y})])
	entries.append_array(extra)
	return entries

func _unhandled_input(event: InputEvent) -> void:
	if camera == null or view.map == null:
		return
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if event.pressed:
					var entries := _pick(event.position)
					if not entries.is_empty():
						entries[0][1].call()
			MOUSE_BUTTON_RIGHT:
				if event.pressed:
					var entries := _pick(event.position)
					if not entries.is_empty():
						hud.open_menu(entries)
			MOUSE_BUTTON_MIDDLE:
				_dragging = event.pressed
			MOUSE_BUTTON_WHEEL_UP:
				distance = maxf(distance - 1.0, 7.0)
			MOUSE_BUTTON_WHEEL_DOWN:
				distance = minf(distance + 1.0, 24.0)
	elif event is InputEventMouseMotion and _dragging:
		yaw -= event.relative.x * 0.4
		pitch = clampf(pitch + event.relative.y * 0.3, 30.0, 75.0)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER:
			hud.focus_chat()
		elif event.keycode == KEY_M:
			hud.toggle_map()
		elif event.keycode == KEY_ESCAPE:
			if hud.info_open():
				hud.close_info()
			else:
				session.send({"t": "close"})
