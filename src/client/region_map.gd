class_name RegionMap
extends Control
## The whole region at once, with names. Click to walk there.

signal walk_to(tile: Vector2i)

const SCALE := 9.0

var map: GameMap
var me := Vector2i.ZERO
var pile := Vector2i(-1, -1)  # where your dropped items lie, if in this region

func _init(region: GameMap, at: Vector2i) -> void:
	map = region
	me = at
	custom_minimum_size = Vector2(map.size) * SCALE
	mouse_filter = MOUSE_FILTER_STOP

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		walk_to.emit(Vector2i((event.position / SCALE).floor()))

## One label per kind of thing, so clusters don't pile text on text.
func labels() -> Array:
	var seen := {}
	var out: Array = []
	for obj in map.objects:
		var def: Dictionary = DB.table("objects")[obj.type]
		var kind: String = "shrine" if def.has("principle") else ("book" if def.has("book") else obj.type)
		if not seen.has(kind):
			seen[kind] = true
			out.append([{"shrine": "Shrines of the Seven Arms", "book": "Manuscript"}.get(kind, def.name), obj.pos, Color.WHITE])
	for s in map.structures:
		if s.type == "minhapi_statue":
			out.append(["Statue of Min-Hapi", s.pos, Color("#8dffc0")])
	for entry in map.def.npcs:
		if not seen.has(entry[0]):
			seen[entry[0]] = true
			var def: Dictionary = DB.table("npcs")[entry[0]]
			out.append([def.name, Vector2i(int(entry[1]), int(entry[2])), Color("#ff9a6a") if def.hostile else Color("#ffff70")])
	return out

func _draw() -> void:
	for x in map.size.x:
		for y in map.size.y:
			var t := Vector2i(x, y)
			var c := Color(map.def.ground[0])
			if map.water.has(t):
				c = Color("#3f7fae")
			elif map.walls.has(t):
				c = Color("#eeeeee")
			elif map.path_tiles.has(t):
				c = Color(map.def.path)
			elif map.blocked.has(t):
				c = c.darkened(0.3)
			if map.in_pvp(t):
				c = c.lerp(Color("#c0283a"), 0.5)
			draw_rect(Rect2(Vector2(t) * SCALE, Vector2(SCALE, SCALE)), c)
	for s in map.structures:
		var at: Vector2i = s.pos
		draw_rect(Rect2((Vector2(at) + Vector2(0.5, 0.5)) * SCALE - Vector2(3, 3), Vector2(6, 6)), Color("#2f9a6a") if s.type == "minhapi_statue" else Color("#7a5a44"))
	for obj in map.objects:
		draw_rect(Rect2(Vector2(obj.pos) * SCALE, Vector2(SCALE, SCALE)), Color(DB.table("objects")[obj.type].color))
	var font := get_theme_default_font()
	var used: Array[Rect2] = []
	for label in labels():
		var w := font.get_string_size(label[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var at := Vector2(label[1]) * SCALE + Vector2(-w / 2.0, -2)
		at.x = clampf(at.x, 0, size.x - w)
		at.y = maxf(at.y, 11)
		while used.any(func(r): return r.intersects(Rect2(at - Vector2(0, 10), Vector2(w, 11)))):
			at.y += 11
		used.append(Rect2(at - Vector2(0, 10), Vector2(w, 11)))
		draw_string_outline(font, at, label[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, Color.BLACK)
		draw_string(font, at, label[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, label[2])
	if pile.x >= 0:
		var at := (Vector2(pile) + Vector2(0.5, 0.5)) * SCALE
		for d in [Vector2(6, 6), Vector2(6, -6)]:
			draw_line(at - d, at + d, Color.BLACK, 5.0)
			draw_line(at - d, at + d, Color("#ff30ff"), 3.0)
		draw_string_outline(font, at + Vector2(8, 4), "Your items", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, Color.BLACK)
		draw_string(font, at + Vector2(8, 4), "Your items", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#ff80ff"))
	draw_circle((Vector2(me) + Vector2(0.5, 0.5)) * SCALE, 5.0, Color("#ff30ff"))
