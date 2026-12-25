class_name RegionMap
extends Control
## The whole of the current map at once, with names. Click to walk there.

signal walk_to(tile: Vector2i)

var map: GameMap
var me := Vector2i.ZERO
var pile := Vector2i(-1, -1)  # where your dropped items lie, if on this map
var goal := Vector2i(-1, -1)  # where the tracked quest leads
var goal_text := ""
var found := {}  # names of the places already seen
var scale_of := 9.0
var _image: ImageTexture

func _init(region: GameMap, at: Vector2i) -> void:
	map = region
	me = at
	scale_of = minf(9.0, minf(640.0 / map.size.x, 430.0 / map.size.y))
	custom_minimum_size = Vector2(map.size) * scale_of
	mouse_filter = MOUSE_FILTER_STOP
	var img := Image.create(map.size.x, map.size.y, false, Image.FORMAT_RGB8)
	for x in map.size.x:
		for y in map.size.y:
			var t := Vector2i(x, y)
			var style := map.style_at(t)
			var c := Color(style.ground[0])
			if map.void_tiles.has(t):
				c = Color("#0a0d24")
			elif map.water.has(t):
				c = Color("#3f7fae")
			elif map.walls.has(t):
				c = Color("#eeeeee")
			elif map.path_tiles.has(t):
				c = Color(style.path).lightened(0.25)
			elif map.blocked.has(t):
				c = c.darkened(0.3)
			if map.in_pvp(t):
				c = c.lerp(Color("#c0283a"), 0.5)
			img.set_pixel(x, y, c)
	_image = ImageTexture.create_from_image(img)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		walk_to.emit(Vector2i((event.position / scale_of).floor()))

## Region names on the continent; one label per kind of thing indoors.
func labels() -> Array:
	var out: Array = []
	if map.def.has("areas"):
		for place in map.def.get("places", []):
			if found.has(place.name):
				var r: Array = place.rect
				out.append([place.name, Vector2i(int(r[0]) + int(r[2]) / 2, int(r[1]) + int(r[3]) / 2), Color("#e8c8ff")])
		for id in map.def.areas:
			var rect := map.area_rect(id)
			out.append([map.def.areas[id].name, rect.position + rect.size / 2, Color("#ffffd0")])
		for obj in map.objects:
			var def: Dictionary = DB.table("objects")[obj.type]
			if def.has("dest"):
				out.append([def.name, obj.pos, Color("#8dffc0")])
		return out
	var seen := {}
	for obj in map.objects:
		var def: Dictionary = DB.table("objects")[obj.type]
		var kind: String = "book" if def.has("book") else obj.type
		if not seen.has(kind):
			seen[kind] = true
			out.append(["Manuscript" if kind == "book" else def.name, obj.pos, Color.WHITE])
	return out

func _draw() -> void:
	draw_texture_rect(_image, Rect2(Vector2.ZERO, Vector2(map.size) * scale_of), false)
	for obj in map.objects:
		draw_rect(Rect2(Vector2(obj.pos) * scale_of, Vector2.ONE * maxf(2.0, scale_of * 0.8)), Color(DB.table("objects")[obj.type].color))
	var font := get_theme_default_font()
	var used: Array[Rect2] = []
	for label in labels():
		var w := font.get_string_size(label[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var at := Vector2(label[1]) * scale_of + Vector2(-w / 2.0, -2)
		at.x = clampf(at.x, 0, size.x - w)
		at.y = maxf(at.y, 11)
		while used.any(func(r): return r.intersects(Rect2(at - Vector2(0, 10), Vector2(w, 11)))):
			at.y += 11
		used.append(Rect2(at - Vector2(0, 10), Vector2(w, 11)))
		draw_string_outline(font, at, label[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, Color.BLACK)
		draw_string(font, at, label[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, label[2])
	if pile.x >= 0:
		var at := (Vector2(pile) + Vector2(0.5, 0.5)) * scale_of
		for d in [Vector2(6, 6), Vector2(6, -6)]:
			draw_line(at - d, at + d, Color.BLACK, 5.0)
			draw_line(at - d, at + d, Color("#ff30ff"), 3.0)
		draw_string_outline(font, at + Vector2(8, 4), "Your items", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, Color.BLACK)
		draw_string(font, at + Vector2(8, 4), "Your items", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#ff80ff"))
	if goal.x >= 0:
		var at := (Vector2(goal) + Vector2(0.5, 0.5)) * scale_of
		var diamond := PackedVector2Array([at + Vector2(0, -8), at + Vector2(8, 0), at + Vector2(0, 8), at + Vector2(-8, 0)])
		draw_colored_polygon(diamond, Color("#ffd23a"))
		draw_polyline(diamond + PackedVector2Array([diamond[0]]), Color.BLACK, 2.0)
		var w := font.get_string_size(goal_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var where := Vector2(clampf(at.x - w / 2.0, 0, size.x - w), at.y + 20 if at.y < size.y - 24 else at.y - 12)
		draw_string_outline(font, where, goal_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 5, Color.BLACK)
		draw_string(font, where, goal_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#ffd23a"))
	draw_circle((Vector2(me) + Vector2(0.5, 0.5)) * scale_of, 5.0, Color("#ff30ff"))
