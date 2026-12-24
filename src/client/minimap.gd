class_name Minimap
extends Control
## Click to walk.

signal walk_to(tile: Vector2i)

const SCALE := 4.0
const R := 22  # tiles from the centre to each side

var view: WorldView
var centre := Vector2i.ZERO
var snapshot := {}

func _init() -> void:
	custom_minimum_size = Vector2(R * 2 * SCALE, R * 2 * SCALE)
	clip_contents = true

func _screen(tile: Vector2i) -> Vector2:
	return size / 2.0 + Vector2(tile - centre) * SCALE

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		walk_to.emit(centre + Vector2i(((event.position - size / 2.0) / SCALE).round()))

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	if view == null or view.map == null or snapshot.is_empty():
		return
	var map := view.map
	var half := Vector2(SCALE, SCALE) / 2.0
	for x in range(centre.x - R, centre.x + R + 1):
		for y in range(centre.y - R, centre.y + R + 1):
			if x < 0 or y < 0 or x >= map.size.x or y >= map.size.y:
				continue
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
			draw_rect(Rect2(_screen(t) - half, half * 2), c)
	for s in map.structures:
		var at: Vector2i = s.pos
		draw_rect(Rect2(_screen(at) - Vector2(3, 3), Vector2(6, 6)), Color("#2f9a6a") if s.type.ends_with("statue") or s.type == "minhapi_statue" else Color("#7a5a44"))
	for obj in map.objects:
		var def: Dictionary = DB.table("objects")[obj.type]
		draw_rect(Rect2(_screen(obj.pos) - Vector2(3, 3), Vector2(6, 6)), Color(def.color))
		draw_rect(Rect2(_screen(obj.pos) - Vector2(3, 3), Vector2(6, 6)), Color.BLACK, false)
	var pile: Dictionary = snapshot.get("pile", {})
	if not pile.is_empty() and pile.map == map.id:
		# Held at the edge of the minimap when it is out of range.
		var at := _screen(pile.pos).clamp(Vector2(5, 5), size - Vector2(5, 5))
		for d in [Vector2(4, 4), Vector2(4, -4)]:
			draw_line(at - d, at + d, Color.BLACK, 4.0)
			draw_line(at - d, at + d, Color("#ff30ff"), 2.0)
	for g in snapshot.ground:
		draw_circle(_screen(g.pos), 2.0, Color("#ff3030"))
	for n in snapshot.npcs:
		draw_circle(_screen(n.pos), 2.5, Color("#ffff30"))
	for p in snapshot.players:
		draw_circle(_screen(p.pos), 2.5, Color.WHITE)
