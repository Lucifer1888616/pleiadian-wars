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

func _init(item_id: String = "", amount: int = 0, slot_index: int = -1, placeholder: String = "") -> void:
	item = item_id
	qty = amount
	index = slot_index
	note = placeholder
	custom_minimum_size = Vector2(52, 46)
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
	var def := DB.item(item)
	var c := Color(def.color)
	var o := size / 2.0 - Vector2(16, 16)
	var poly := func(points: Array, color: Color):
		var pts := PackedVector2Array()
		for p in points:
			pts.append(o + Vector2(p[0], p[1]))
		draw_colored_polygon(pts, color)
		pts.append(pts[0])
		draw_polyline(pts, Color(0, 0, 0, 0.8), 1.0)
	match def.icon:
		"blade":
			poly.call([[25, 2], [30, 2], [30, 7], [13, 24], [8, 19]], c)
			poly.call([[5, 17], [15, 27], [12, 30], [2, 20]], Color("#8a8f9e"))
		"pistol":
			poly.call([[3, 8], [29, 8], [29, 16], [15, 16], [12, 29], [5, 29], [8, 16], [3, 16]], c)
		"focus", "shard":
			poly.call([[16, 1], [25, 13], [16, 31], [7, 13]], c)
			poly.call([[16, 1], [25, 13], [16, 17]], c.lightened(0.35))
		"cell":
			poly.call([[9, 6], [23, 6], [23, 29], [9, 29]], c.darkened(0.2))
			poly.call([[13, 2], [19, 2], [19, 6], [13, 6]], Color("#cfd6e6"))
			poly.call([[13, 11], [19, 11], [19, 24], [13, 24]], c.lightened(0.3))
		"ore":
			poly.call([[3, 26], [7, 12], [17, 6], [27, 12], [30, 25], [20, 30]], c)
			poly.call([[7, 12], [17, 6], [19, 17]], c.lightened(0.3))
		"bar":
			poly.call([[2, 22], [9, 11], [30, 11], [23, 22]], c.lightened(0.2))
			poly.call([[2, 22], [23, 22], [23, 28], [2, 28]], c.darkened(0.15))
		"fish":
			poly.call([[2, 16], [13, 8], [23, 14], [31, 7], [31, 25], [23, 18], [13, 24]], c)
		"food":
			poly.call([[8, 10], [16, 7], [25, 11], [27, 21], [19, 29], [9, 26], [5, 18]], c)
		"coin":
			poly.call([[10, 7], [22, 7], [28, 16], [22, 25], [10, 25], [4, 16]], c)
			poly.call([[16, 10], [21, 16], [16, 22], [11, 16]], c.darkened(0.25))
		"helm":
			poly.call([[5, 26], [6, 12], [16, 4], [26, 12], [27, 26], [20, 26], [20, 17], [12, 17], [12, 26]], c)
		"body":
			poly.call([[2, 8], [11, 4], [16, 8], [21, 4], [30, 8], [27, 17], [23, 15], [23, 29], [9, 29], [9, 15], [5, 17]], c)
		"legs":
			poly.call([[8, 3], [24, 3], [27, 30], [19, 30], [16, 14], [13, 30], [5, 30]], c)
		"shield":
			poly.call([[4, 5], [28, 5], [26, 21], [16, 30], [6, 21]], c)
			poly.call([[10, 10], [22, 10], [16, 22]], c.lightened(0.35))
	if qty > 1:
		var label := str(qty) if qty < 100000 else "%dK" % (qty / 1000)
		if qty >= 10000000:
			label = "%dM" % (qty / 1000000)
		draw_string_outline(font, Vector2(3, 13), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color.BLACK)
		draw_string(font, Vector2(3, 13), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#ffe14a"))
