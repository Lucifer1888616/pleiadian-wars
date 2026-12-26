class_name ItemSlot
extends Button
## One inventory-style square with a small hand-drawn icon.

signal picked(button: int)
signal dragged_onto(from_index: int)

var item := ""
var qty := 0
var index := -1
var note := ""
var draggable := false
var wait := ""  # time left before it can be used again

func _init(item_id: String = "", amount: int = 0, slot_index: int = -1, placeholder: String = "") -> void:
	item = item_id
	qty = amount
	index = slot_index
	note = placeholder
	custom_minimum_size = Vector2(52, 46)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	focus_mode = Control.FOCUS_NONE
	if item != "":
		var def := DB.item(item)
		tooltip_text = def.name + (" (heals %d)" % def.heal if def.has("heal") else "")

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		if Rect2(Vector2.ZERO, size).has_point(event.position):
			picked.emit(event.button_index)

func _get_drag_data(_at: Vector2) -> Variant:
	if not draggable or item == "":
		return null
	var preview := ItemSlot.new(item, qty)
	preview.size = size
	set_drag_preview(preview)
	return {"slot": index}

func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return draggable and data is Dictionary and data.has("slot")

func _drop_data(_at: Vector2, data: Variant) -> void:
	dragged_onto.emit(data.slot)

func _draw() -> void:
	var font := get_theme_default_font()
	if item == "":
		if note != "":
			draw_string(font, Vector2(0, size.y / 2 + 4), note, HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, Color(1, 1, 1, 0.3))
		return
	var sprite := Icons.texture(item)
	draw_texture(sprite, (size / 2.0 - Vector2(sprite.get_size()) / 2.0).floor())
	if wait != "":
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55))
		draw_string_outline(font, Vector2(0, size.y / 2 + 5), wait, HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, 4, Color.BLACK)
		draw_string(font, Vector2(0, size.y / 2 + 5), wait, HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, Color.WHITE)
	if qty > 1:
		var label := str(qty) if qty < 100000 else "%dK" % (qty / 1000)
		if qty >= 10000000:
			label = "%dM" % (qty / 1000000)
		draw_string_outline(font, Vector2(3, 13), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color.BLACK)
		draw_string(font, Vector2(3, 13), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#ffe14a"))
