class_name ChooseMenu
extends Control
## The right-click menu in the manner of the period: a black bar reading
## "Choose Option", the verbs in white and what they act on in its own colour,
## the row under the pointer in yellow. Moving well away closes it.

const ROW := 17
const HEAD := 19
const SLACK := 12  # how far the pointer may stray before the menu goes
const TAN := Color("#5d5447")

var entries: Array = []  # [label, Callable] or [label, Callable, verb, name, colour]
var _hover := -1

func _init() -> void:
	visible = false
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 50

func open(list: Array, at: Vector2) -> void:
	entries = list
	var font := get_theme_default_font()
	var widest := font.get_string_size("Choose Option", HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	for e in entries:
		widest = maxf(widest, font.get_string_size(e[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x)
	size = Vector2(widest + 14, HEAD + ROW * entries.size() + 4)
	# the pointer starts on the header, as it did
	var room := get_viewport_rect().size - size
	position = Vector2(clampf(at.x - size.x / 2.0, 0, maxf(room.x, 0)), clampf(at.y - 4, 0, maxf(room.y, 0)))
	_hover = -1
	visible = true
	queue_redraw()

func close() -> void:
	visible = false

func row_at(point: Vector2) -> int:
	var i := int((point.y - HEAD) / ROW)
	return i if point.y >= HEAD and i < entries.size() and point.x >= 0 and point.x <= size.x else -1

## Chooses a row, by number; anything else just closes.
func pick(i: int) -> void:
	close()
	if i >= 0 and i < entries.size():
		entries[i][1].call()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var under := row_at(event.position)
		if under != _hover:
			_hover = under
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		pick(row_at(event.position))

func _process(_delta: float) -> void:
	if visible and not Rect2(Vector2.ZERO, size).grow(SLACK).has_point(get_local_mouse_position()):
		close()

func _draw() -> void:
	var font := get_theme_default_font()
	draw_rect(Rect2(Vector2.ZERO, size), TAN)
	draw_rect(Rect2(Vector2(1, 1), Vector2(size.x - 2, HEAD - 2)), Color.BLACK)
	draw_string(font, Vector2(5, HEAD - 5), "Choose Option", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, TAN.lightened(0.25))
	draw_rect(Rect2(Vector2(1, HEAD), size - Vector2(2, HEAD + 1)), Color.BLACK, false, 1.0)
	for i in entries.size():
		var e: Array = entries[i]
		var at := Vector2(6, HEAD + ROW * i + 13)
		var parts: Array = [[e[0], Color.WHITE]]
		if e.size() > 4 and str(e[0]).begins_with(str(e[2]) + " "):
			parts = [[str(e[2]) + " ", Color.WHITE], [str(e[0]).substr(str(e[2]).length() + 1), e[4]]]
		for part in parts:
			var colour: Color = Color("#ffff00") if i == _hover else part[1]
			draw_string(font, at + Vector2.ONE, part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.BLACK)
			draw_string(font, at, part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, colour)
			at.x += font.get_string_size(part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
