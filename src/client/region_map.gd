class_name RegionMap
extends Control
## The whole of the current map at once, with names. Click to walk there; the
## wheel zooms in on whatever is under the pointer.

signal walk_to(tile: Vector2i)

var map: GameMap
var me := Vector2i.ZERO
var pile := Vector2i(-1, -1)  # where your dropped items lie, if on this map
var goal := Vector2i(-1, -1)  # where the tracked quest leads
var goal_text := ""
var found := {}  # names of the places already seen
var scale_of := 9.0
var zoom := 1.0
var pan := Vector2.ZERO  # how far the zoomed picture is slid
const CLOSEST := 6.0
var _image: ImageTexture
var _marks: Array = []  # [name, tile, colour] drawn small, named on pointing
var _hover := -1

func _init(region: GameMap, at: Vector2i, room: Vector2 = Vector2(760, 540)) -> void:
	map = region
	me = at
	scale_of = minf(9.0, minf(room.x / map.size.x, room.y / map.size.y))
	custom_minimum_size = Vector2(map.size) * scale_of
	mouse_filter = MOUSE_FILTER_STOP
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# The ground does not change, so it is painted once for each map: roughly at
	# once, then row by row, so that opening a great map never stalls the game.
	if map.has_meta("picture"):
		_image = map.get_meta("picture")
		_picture = map.get_meta("canvas")
		_next_row = map.get_meta("painted")
	else:
		_picture = Image.create(map.size.x, map.size.y, false, Image.FORMAT_RGB8)
		for x in range(0, map.size.x, ROUGH):
			for y in range(0, map.size.y, ROUGH):
				_picture.fill_rect(Rect2i(x, y, ROUGH, ROUGH), _colour(Vector2i(x + ROUGH / 2, y + ROUGH / 2).min(map.size - Vector2i.ONE)))
		_image = ImageTexture.create_from_image(_picture)
		_next_row = 0
		_keep()
	set_process(_next_row < map.size.y)

const ROUGH := 6  # tiles to a block in the first sketch
const PAINT_USEC := 7000  # painting done in a frame

var _picture: Image
var _next_row := 0

func _keep() -> void:
	map.set_meta("picture", _image)
	map.set_meta("canvas", _picture)
	map.set_meta("painted", _next_row)

func _process(_delta: float) -> void:
	var start := Time.get_ticks_usec()
	while _next_row < map.size.y and Time.get_ticks_usec() - start < PAINT_USEC:
		for x in map.size.x:
			_picture.set_pixel(x, _next_row, _colour(Vector2i(x, _next_row)))
		_next_row += 1
	_image.update(_picture)
	_keep()
	queue_redraw()
	if _next_row >= map.size.y:
		set_process(false)

func _colour(t: Vector2i) -> Color:
	var style := map.ground_at_spot(t)
	if map.void_tiles.has(t):
		return Color("#0a0d24")
	var c := Color(style.ground[0])
	if map.water.has(t):
		c = Color("#3f7fae")
	elif map.walls.has(t):
		c = Color("#eeeeee")
	elif map.path_tiles.has(t):
		c = Color(style.path).lightened(0.25)
	elif map.blocked.has(t):
		c = c.darkened(0.3)
	if map.in_pvp(t):
		c = c.lerp(Color("#c0283a"), 0.5)
	return c

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		walk_to.emit(Vector2i(((event.position + pan) / (scale_of * zoom)).floor()))
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zoom_to(zoom * (1.5 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.5), event.position)
		accept_event()
	elif event is InputEventMouseMotion:
		var under := marker_at(event.position)
		if under != _hover:
			_hover = under
			queue_redraw()

## Zooms, keeping what is under `about` where it is.
func zoom_to(closer: float, about: Vector2) -> void:
	var tile := (about + pan) / (scale_of * zoom)
	zoom = clampf(closer, 1.0, CLOSEST)
	pan = (tile * scale_of * zoom - about).clamp(Vector2.ZERO, custom_minimum_size * (zoom - 1.0))
	_hover = -1
	queue_redraw()

## Where the middle of a tile is drawn.
func spot(tile: Vector2i) -> Vector2:
	return (Vector2(tile) + Vector2(0.5, 0.5)) * scale_of * zoom - pan

## Small things worth finding: places seen, ways in, strongboxes and moorings.
## Indoors the names are few, and are written out instead.
func markers() -> Array:
	var out: Array = []
	if not map.def.has("areas"):
		return out
	for obj in map.objects:
		var def: Dictionary = DB.table("objects")[obj.type]
		if def.has("dest"):
			out.append([def.name, obj.pos, Color("#8dffc0")])
		elif obj.type in ["bank", "mooring"]:
			out.append([def.name, obj.pos, Color("#ffd23a") if obj.type == "bank" else Color("#d8a060")])
	for place in map.def.get("places", []):
		if found.has(place.name):
			var r: Array = place.rect
			out.append([place.name, Vector2i(int(r[0]) + int(r[2]) / 2, int(r[1]) + int(r[3]) / 2), Color("#e8c8ff")])
	return out

## The marker under a point on the map, or -1.
func marker_at(point: Vector2) -> int:
	if _marks.is_empty():
		_marks = markers()
	var best := -1
	var near := 9.0
	for i in _marks.size():
		var d := point.distance_to(spot(_marks[i][1]))
		if d < near:
			best = i
			near = d
	return best

## Region names on the continent; one label per kind of thing indoors.
func labels() -> Array:
	var out: Array = []
	if map.def.has("areas"):
		for id in map.def.areas:
			var rect := map.area_rect(id)
			var name: String = map.def.areas[id].name
			out.append([name.trim_prefix("The ").trim_prefix("Kingdom of "), rect.position + rect.size / 2, Color("#ffffd0")])
		return out
	var seen := {}
	for obj in map.objects:
		var def: Dictionary = DB.table("objects")[obj.type]
		var kind: String = "book" if def.has("book") else obj.type
		if not seen.has(kind):
			seen[kind] = true
			out.append(["Manuscript" if kind == "book" else def.name, obj.pos, Color.WHITE])
	return out

## Where each label goes, as [text, baseline, colour, box]: as near its spot as
## can be without covering another, and never off the map.
func layout(font: Font) -> Array:
	var extent := Vector2(map.size) * scale_of * zoom
	var out: Array = []
	for label in labels():
		var w := font.get_string_size(label[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var home := Vector2(label[1]) * scale_of * zoom + Vector2(-w / 2.0, 4)
		var at := Vector2.ZERO
		for nudge in [Vector2(0, 0), Vector2(0, -13), Vector2(0, 13), Vector2(-0.4 * w, 0), Vector2(0.4 * w, 0), Vector2(0, -26), Vector2(0, 26)]:
			at = home + nudge
			at = Vector2(clampf(at.x, 1, maxf(extent.x - w - 1, 1)), clampf(at.y, 11, extent.y - 2))
			var box := Rect2(at - Vector2(0, 10), Vector2(w, 12))
			if not out.any(func(o): return o[3].intersects(box)):
				break
		out.append([label[0], at, label[2], Rect2(at - Vector2(0, 10), Vector2(w, 12))])
	for label in out:
		label[1] -= pan
		label[3].position -= pan
	return out

func _draw() -> void:
	draw_texture_rect(_image, Rect2(-pan, Vector2(map.size) * scale_of * zoom), false)
	var font := get_theme_default_font()
	if map.def.has("areas"):
		if _marks.is_empty():
			_marks = markers()
		for mark in _marks:
			var at := spot(mark[1])
			draw_rect(Rect2(at - Vector2(2.5, 2.5), Vector2(5, 5)), Color.BLACK)
			draw_rect(Rect2(at - Vector2(1.5, 1.5), Vector2(3, 3)), mark[2])
	else:
		for obj in map.objects:
			draw_rect(Rect2(Vector2(obj.pos) * scale_of * zoom - pan, Vector2.ONE * maxf(2.0, scale_of * zoom * 0.8)), Color(DB.table("objects")[obj.type].color))
	for label in layout(font):
		draw_string_outline(font, label[1], label[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, Color.BLACK)
		draw_string(font, label[1], label[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, label[2])
	if pile.x >= 0:
		var at := spot(pile)
		for d in [Vector2(6, 6), Vector2(6, -6)]:
			draw_line(at - d, at + d, Color.BLACK, 5.0)
			draw_line(at - d, at + d, Color("#ff30ff"), 3.0)
		draw_string_outline(font, at + Vector2(8, 4), "Your items", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, Color.BLACK)
		draw_string(font, at + Vector2(8, 4), "Your items", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#ff80ff"))
	if goal.x >= 0:
		var at := spot(goal)
		var diamond := PackedVector2Array([at + Vector2(0, -8), at + Vector2(8, 0), at + Vector2(0, 8), at + Vector2(-8, 0)])
		draw_colored_polygon(diamond, Color("#ffd23a"))
		draw_polyline(diamond + PackedVector2Array([diamond[0]]), Color.BLACK, 2.0)
		var w := font.get_string_size(goal_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var where := Vector2(clampf(at.x - w / 2.0, 0, size.x - w), at.y + 20 if at.y < size.y - 24 else at.y - 12)
		draw_string_outline(font, where, goal_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 5, Color.BLACK)
		draw_string(font, where, goal_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#ffd23a"))
	draw_circle(spot(me), 5.0, Color("#ff30ff"))
	if _hover >= 0 and _hover < _marks.size():
		var mark: Array = _marks[_hover]
		var at := spot(mark[1])
		var w := font.get_string_size(mark[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var where := Vector2(clampf(at.x - w / 2.0, 2, maxf(size.x - w - 2, 2)), at.y - 10 if at.y > 26 else at.y + 20)
		draw_rect(Rect2(where - Vector2(3, 12), Vector2(w + 6, 16)), Color(0, 0, 0, 0.85))
		draw_string(font, where, mark[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, mark[2])
