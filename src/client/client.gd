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
var _swing := Vector2.ZERO  # how fast the camera is turning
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
	hud.online = not _offline
	hud.view = view
	hud.camera = camera
	hud.audio = audio
	hud.offline = _offline
	add_child(hud)
	hud.compass.pressed.connect(func(): yaw = 0.0)
	hud.command.connect(func(cmd):
		session.send(cmd)
		# Ctrl held while clicking a map runs there too.
		if cmd.get("t") == "walk" and Input.is_key_pressed(KEY_CTRL):
			session.send({"t": "dash"}))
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
				if event.skill not in ["attack", "strength", "defense", "vitality", "archery", "sorcery", "devotion", "navigation", "sailing"]:
					audio.play("gain")
	view.set_detail(audio.detail)
	hud.apply(s)
	# Each region of the world has its own tune.
	for p in s.players:
		if p.id == s.you.id:
			var region := view.map.area_at(p.pos, 6)
			audio.music(view.map.id if region == "" else region)

func _process(delta: float) -> void:
	if menu and not menu.play_offline.is_connected(_start_offline):
		menu.play_offline.connect(_start_offline, CONNECT_DEFERRED)
		menu.play_online.connect(_start_online, CONNECT_DEFERRED)
		menu.play_prophet.connect(_start_prophet, CONNECT_DEFERRED)
	if camera == null or view.map == null:
		return
	if not hud.typing():
		# The camera gathers speed and coasts to a stop, as it did.
		var want := Vector2(float(Input.is_key_pressed(KEY_LEFT)) - float(Input.is_key_pressed(KEY_RIGHT)),
			float(Input.is_key_pressed(KEY_UP)) - float(Input.is_key_pressed(KEY_DOWN)))
		_swing = _swing.lerp(want, 1.0 - exp(-delta * 9.0))
		yaw += _swing.x * delta * 130.0
		pitch = clampf(pitch + _swing.y * delta * 65.0, 30.0, 75.0)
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
	view.see_from(distance, camera)
	hud.minimap.yaw = yaw
	hud.compass.yaw = yaw
	hud.minimap.queue_redraw()
	hud.compass.queue_redraw()
	var hovered := _pick(get_viewport().get_mouse_position())
	var over := get_viewport().gui_get_hovered_control()
	if over is ItemSlot and over.item != "":
		hud.hover_parts = hud.describe_item(over)
	else:
		hud.hover_parts = [] if hovered.is_empty() or over != null else _describe(hovered)

## "Talk-to Name / 2 more options", coloured as it was: cyan for things,
## yellow for people, and an enemy's level green to red by how it compares.
func _describe(entries: Array) -> Array:
	var first: Array = entries[0]
	var parts: Array = [[first[0], Color.WHITE]]
	if first.size() > 2:
		parts = [[first[2] + " ", Color.WHITE], [first[3], first[4]]]
		if first.size() > 5:
			parts.append([" (level %d)" % first[5], first[6]])
	if entries.size() > 2:
		parts.append([" / %d more options" % (entries.size() - 1), Color("#d8d8d8")])
	return parts

func _tile_at(mouse: Vector2) -> Vector2i:
	var from := camera.project_ray_origin(mouse)
	var dir := camera.project_ray_normal(mouse)
	# Meet the ground plane, then settle onto the terrain under that point.
	var level := 0.0
	var hit = null
	for i in 5:
		hit = Plane(Vector3.UP, level).intersects_ray(from, dir)
		if hit == null:
			return Vector2i(-1, -1)
		level = maxf(view.terrain.height(hit.x, hit.z), Terrain.WATER_LEVEL)
	return Vector2i(floori(hit.x), floori(hit.z))

const TREE_REMARKS := {"oak": "A tree. It would burn well.", "pine": "Sharp-smelling and sticky with sap.",
	"snow_pine": "Bowed a little under its snow.", "palm": "All trunk, with a tuft on top.",
	"dead_tree": "It gave up some time ago. Still wood."}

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
		if not key.begins_with("p"):
			var kind: Dictionary = DB.table("npcs")[m.data.type]
			var verb := "attack" if kind.hostile else "talk"
			var entry: Array = [d, "%s %s" % [verb.capitalize(), kind.name], send.call({"t": "interact", "kind": "npc", "id": id, "action": verb}),
				"Attack" if kind.hostile else "Talk-to", kind.name, Color("#ffff30")]
			if kind.hostile:
				var gap: int = int(kind.level) - int(hud.snapshot.you.level)
				entry.append_array([int(kind.level), Color("#40ff40") if gap < -3 else (Color("#ffff30") if gap < 3 else Color("#ff4040"))])
			found.append(entry)
			extra.append(["Examine %s" % kind.name, examine.call(kind.examine + (" (Level %d.)" % kind.level if kind.hostile else "")), "Examine", kind.name, Color("#ffff30")])
			continue
		if key.begins_with("p"):
			var trade: Callable = send.call({"t": "interact", "kind": "player", "id": id})
			var who: String = m.data.name
			var key_name := who.to_lower()
			if id != hud.snapshot.you.id:
				var known: bool = hud.snapshot.you.friends.any(func(f): return f.name.to_lower() == key_name)
				extra.append(["Message %s" % who, func(): hud.start_message(who)])
				extra.append(["%s friend %s" % ["Remove" if known else "Add", who], send.call({"t": "friend", "op": "remove" if known else "add", "name": who})])
			extra.append(["%s %s" % ["Stop ignoring" if hud.ignored.has(key_name) else "Ignore", who], func():
				if hud.ignored.erase(key_name):
					hud.log_line("You will see %s's messages again." % who)
				else:
					hud.ignored[key_name] = true
					hud.log_line("Hiding %s's messages until you leave." % who)])
			extra.append(["Follow %s" % m.data.name, send.call({"t": "interact", "kind": "player", "id": id, "action": "follow"})])
			if m.data.pvp and hud.snapshot.you.pvp:
				found.append([d, "Attack %s (level %d)" % [m.data.name, m.data.level], send.call({"t": "interact", "kind": "player", "id": id, "action": "attack"})])
				found.append([d + 0.1, "Trade with %s" % m.data.name, trade])
			else:
				found.append([d, "Trade with %s" % m.data.name, trade])
	# every tree within reach of the pointer can be chopped
	var own: Dictionary = view.movers.get("p%d" % view.me, {})
	if not own.is_empty():
		var here: Vector2i = own.data.pos
		for x in range(here.x - 14, here.x + 15):
			for y in range(here.y - 14, here.y + 15):
				var at := Vector2i(x, y)
				var kind := view.map.tree_at(at)
				if kind == "" or view.felled.has(at):
					continue
				var d: float = near.call(view.ground_at(at) + Vector3(0, 1.1, 0), 30.0)
				if d >= 0:
					var named: String = GameMap.TREES[kind]
					found.append([d + 7.0, "Chop down %s" % named, send.call({"t": "chop", "x": at.x, "y": at.y}), "Chop down", named, Color("#30ffff")])
					extra.append(["Examine %s" % named, examine.call(TREE_REMARKS[kind]), "Examine", named, Color("#30ffff")])
	for id in view.fires:
		var d: float = near.call(view.fires[id].node.position + Vector3(0, 0.3, 0), 30.0)
		if d >= 0:
			found.append([d + 3.0, "Cook at Fire", send.call({"t": "fire", "id": id}), "Cook at", "Fire", Color("#30ffff")])
	for id in view.loot:
		var g: Dictionary = view.loot[id].data
		var d: float = near.call(view.ground_at(g.pos) + Vector3(0, 0.1, 0), 24.0)
		if d >= 0:
			var label: String = DB.item(g.item).name + (" x%d" % g.qty if g.qty > 1 else "")
			found.append([d + 6.0, "Take %s" % label, send.call({"t": "interact", "kind": "ground", "id": g.id}), "Take", label, Color("#ff9040")])
			extra.append(["Examine %s" % label, examine.call(DB.item(g.item).examine), "Examine", label, Color("#ff9040")])
	for id in view.objects:
		var obj: Dictionary = view.map.objects[id]
		var def: Dictionary = DB.table("objects")[obj.type]
		var d: float = near.call(view.ground_at(obj.pos) + Vector3(0, 0.45, 0), 36.0)
		if d >= 0:
			if def.has("methods"):
				# a choice of ways to fish
				for n in def.methods.size():
					var verb: String = def.methods[n].verb
					found.append([d + 4.0 + n * 0.1, "%s %s" % [verb, def.name], send.call({"t": "interact", "kind": "object", "id": obj.id, "action": verb}), verb, def.name, Color("#30ffff")])
			else:
				found.append([d + 4.0, "%s %s" % [def.action, def.name], send.call({"t": "interact", "kind": "object", "id": obj.id}), def.action, def.name, Color("#30ffff")])
			extra.append(["Examine %s" % def.name, examine.call(def.examine + (" (%s level %d.)" % [Skills.title(def.skill), def.level] if def.has("skill") else "")), "Examine", def.name, Color("#30ffff")])
	found.sort_custom(func(a, b): return a[0] < b[0])
	var entries: Array = []
	for f in found:
		entries.append(f.slice(1))
	var tile := _tile_at(mouse)
	if tile.x >= 0:
		entries.append(["Walk here", func():
			view.mark(tile)
			hud.minimap.flag = tile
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
						hud.click_cross(event.position, entries[0][0] != "Walk here")
						entries[0][1].call()
						# Ctrl held: run there, this once.
						if event.ctrl_pressed:
							session.send({"t": "dash"})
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
