class_name Minimap
extends Control
## The round map: turns with the camera, north marked on the compass. Click to walk.

signal walk_to(tile: Vector2i)

const SCALE := 4.0
const RADIUS := 76.0
const NOWHERE := Vector2i(-1000, -1000)

var goal := NOWHERE  # where the tracked quest leads, on this map
var flag := NOWHERE  # where you last asked to walk

var view: WorldView
var centre := Vector2i.ZERO
var snapshot := {}
var yaw := 0.0  # degrees, the camera's

func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size = Vector2(RADIUS + 6, RADIUS + 6) * 2.0

func _screen(tile: Vector2i) -> Vector2:
	return Vector2(tile - centre) * SCALE  # in the rotated frame, around the middle

func tile_at(local: Vector2) -> Vector2i:
	return centre + Vector2i(((local - size / 2.0).rotated(-deg_to_rad(yaw)) / SCALE).round())

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if event.position.distance_to(size / 2.0) <= RADIUS:
			flag = tile_at(event.position)
			walk_to.emit(flag)

func _near(tile: Vector2i, margin: float = 4.0) -> bool:
	return _screen(tile).length() <= RADIUS - margin

func _dot(tile: Vector2i, color: Color, r: float = 2.5) -> void:
	if _near(tile):
		draw_circle(_screen(tile), r + 0.8, Color.BLACK)
		draw_circle(_screen(tile), r, color)

var _ground: ImageTexture
var _close: Array = []  # the map's objects within reach of the middle
var _painted_felled := 0  # trees down when the ground was last drawn
var _painted_at := NOWHERE
var _painted_map: GameMap

## The ground and what stands fixed on it, painted again only after a move.
func _repaint(map: GameMap, reach: int) -> void:
	_painted_at = centre
	_painted_map = map
	var img := Image.create(reach * 2 + 1, reach * 2 + 1, false, Image.FORMAT_RGBA8)
	for x in range(centre.x - reach, centre.x + reach + 1):
		for y in range(centre.y - reach, centre.y + reach + 1):
			var t := Vector2i(x, y)
			# Round, so it can be turned with the camera.
			if x < 0 or y < 0 or x >= map.size.x or y >= map.size.y or not _near(t, 2.0):
				continue
			var style := map.style_at(t)
			var c := Color(style.ground[hash(t) % style.ground.size()])
			if map.void_tiles.has(t):
				c = Color("#0a0d24")
			elif map.water.has(t):
				c = Color("#3f6fae")
			elif map.walls.has(t):
				c = Color("#e8e8e8")
			elif map.path_tiles.has(t):
				c = Color(style.path)
			elif map.tree_at(t) != "" and not view.felled.has(t):
				c = c.lerp(Color("#123a18"), 0.75)
			elif map.blocked.has(t):
				c = c.darkened(0.32)
			if map.in_pvp(t):
				c = c.lerp(Color("#c0283a"), 0.5)
			img.set_pixel(x - centre.x + reach, y - centre.y + reach, c)
	_ground = ImageTexture.create_from_image(img)
	_close = map.objects.filter(func(o): return _near(o.pos))

func _draw() -> void:
	var mid := size / 2.0
	draw_circle(mid, RADIUS + 5.0, Color("#3a342c"))
	draw_circle(mid, RADIUS, Color.BLACK)
	if view == null or view.map == null or snapshot.is_empty():
		return
	var map := view.map
	var reach := int(RADIUS / SCALE) + 1
	if _painted_at != centre or _painted_map != map or _painted_felled != view.felled.size():
		_painted_felled = view.felled.size()
		_repaint(map, reach)
	draw_set_transform(mid, deg_to_rad(yaw))
	var span := (reach * 2 + 1) * SCALE
	draw_texture_rect(_ground, Rect2(Vector2.ONE * -(reach + 0.5) * SCALE, Vector2.ONE * span), false)
	for s in map.structures:
		if _near(s.pos):
			draw_rect(Rect2(_screen(s.pos) - Vector2(4, 4), Vector2(8, 8)), Color("#2f9a6a") if s.type.ends_with("statue") or s.type == "minhapi_statue" else Color("#8a6a4a"))
	for obj in _close:
		if _near(obj.pos):
			var def: Dictionary = DB.table("objects")[obj.type]
			draw_rect(Rect2(_screen(obj.pos) - Vector2(2.5, 2.5), Vector2(5, 5)), Color(def.color))
			draw_rect(Rect2(_screen(obj.pos) - Vector2(2.5, 2.5), Vector2(5, 5)), Color.BLACK, false)
	for g in snapshot.ground:
		_dot(g.pos, Color("#ff3030"), 2.0)
	for n in snapshot.npcs:
		_dot(n.pos, Color("#ffff30"))
	for p in snapshot.players:
		_dot(p.pos, Color.WHITE)
	if flag != NOWHERE and _near(flag, 0.0):
		# the little red flag at the end of the walk
		var foot := _screen(flag)
		draw_line(foot, foot + Vector2(0, -12), Color.BLACK, 3.0)
		draw_line(foot, foot + Vector2(0, -12), Color("#e8e0d0"), 1.0)
		draw_colored_polygon(PackedVector2Array([foot + Vector2(0, -12), foot + Vector2(9, -9), foot + Vector2(0, -5)]), Color("#e82020"))
	if goal != NOWHERE:
		# A gold diamond, held at the rim while it is out of range.
		var at: Vector2 = _screen(goal).limit_length(RADIUS - 7.0)
		var diamond := PackedVector2Array([at + Vector2(0, -6), at + Vector2(6, 0), at + Vector2(0, 6), at + Vector2(-6, 0)])
		draw_colored_polygon(diamond, Color("#ffd23a"))
		draw_polyline(diamond + PackedVector2Array([diamond[0]]), Color.BLACK, 1.5)
	var pile: Dictionary = snapshot.get("pile", {})
	if not pile.is_empty() and pile.map == map.id:
		# Held at the rim when it is out of range.
		var at: Vector2 = _screen(pile.pos).limit_length(RADIUS - 6.0)
		for d in [Vector2(4, 4), Vector2(4, -4)]:
			draw_line(at - d, at + d, Color.BLACK, 4.0)
			draw_line(at - d, at + d, Color("#ff30ff"), 2.0)
	draw_set_transform(Vector2.ZERO)
	draw_arc(mid, RADIUS + 2.0, 0.0, TAU, 64, Color("#7a6e58"), 4.0, true)
	draw_arc(mid, RADIUS + 5.0, 0.0, TAU, 64, Color("#14100a"), 1.5, true)
