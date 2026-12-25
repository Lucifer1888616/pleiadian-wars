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
			poly.call([[24, 2], [30, 2], [30, 8], [14, 24], [8, 18]], c)
			poly.call([[24, 2], [30, 2], [11, 21], [8, 18]], c.lightened(0.28))
			poly.call([[4, 16], [8, 12], [20, 24], [16, 28]], c.darkened(0.3))
			poly.call([[8, 21], [11, 24], [5, 31], [1, 27]], Color("#6a4a2a"))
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
			# a full helm seen a little from the side
			poly.call([[7, 29], [5, 12], [11, 4], [21, 3], [27, 11], [26, 29], [18, 31]], c)
			poly.call([[5, 12], [11, 4], [21, 3], [27, 11], [17, 10]], c.lightened(0.3))
			poly.call([[8, 14], [26, 13], [26, 17], [8, 18]], Color("#120e10"))
			poly.call([[15, 10], [19, 10], [18, 31], [15, 30]], c.lightened(0.18))
			for i in 3:
				draw_line(o + Vector2(20 + i * 2, 21), o + Vector2(20 + i * 2, 25), Color(0, 0, 0, 0.6), 1.0)
		"body":
			# a platebody: shoulder caps, a ridged breast and a fauld
			poly.call([[8, 6], [13, 3], [16, 7], [19, 3], [24, 6], [23, 22], [9, 22]], c)
			poly.call([[2, 9], [8, 4], [11, 11], [6, 17], [2, 15]], c.lightened(0.22))
			poly.call([[30, 9], [24, 4], [21, 11], [26, 17], [30, 15]], c.darkened(0.12))
			poly.call([[9, 22], [23, 22], [26, 30], [6, 30]], c.darkened(0.22))
			poly.call([[9, 6], [16, 9], [16, 21], [10, 20]], c.lightened(0.18))
		"legs":
			# platelegs: a belt, two tapered plates and knee cops
			poly.call([[7, 3], [25, 3], [27, 30], [19, 30], [16, 13], [13, 30], [5, 30]], c)
			poly.call([[7, 3], [25, 3], [25, 7], [7, 7]], c.darkened(0.3))
			poly.call([[8, 18], [13, 15], [13, 22], [7, 23]], c.lightened(0.3))
			poly.call([[19, 15], [24, 18], [25, 23], [19, 22]], c.lightened(0.15))
		"dagger":
			poly.call([[24, 5], [27, 8], [15, 22], [10, 19]], c)
			poly.call([[7, 17], [17, 25], [14, 28], [4, 20]], Color("#8a6a3a"))
		"curve":
			poly.call([[7, 26], [9, 16], [18, 7], [30, 3], [26, 13], [17, 17], [12, 28]], c)
		"axe":
			poly.call([[6, 27], [20, 11], [23, 14], [10, 30]], Color("#8a6a3a"))
			poly.call([[14, 6], [24, 2], [31, 14], [24, 19], [23, 13]], c)
		"hammer":
			poly.call([[6, 27], [18, 14], [21, 17], [10, 30]], Color("#8a6a3a"))
			poly.call([[13, 8], [21, 2], [30, 13], [23, 20]], c)
		"spear":
			poly.call([[3, 29], [21, 9], [24, 12], [6, 31]], Color("#8a6a3a"))
			poly.call([[20, 6], [31, 1], [27, 13], [23, 11]], c)
		"bow":
			poly.call([[8, 2], [20, 8], [25, 16], [20, 24], [8, 30], [18, 22], [20, 16], [18, 10]], c)
		"staff":
			poly.call([[5, 29], [20, 10], [23, 12], [8, 31]], Color("#8a6a3a"))
			poly.call([[24, 1], [30, 8], [23, 14], [18, 7]], c)
		"pickaxe":
			poly.call([[7, 28], [20, 13], [23, 16], [11, 31]], Color("#8a6a3a"))
			poly.call([[8, 5], [21, 6], [30, 14], [31, 24], [25, 14], [17, 10]], c)
		"net":
			poly.call([[6, 6], [27, 10], [24, 28], [9, 25]], c.darkened(0.3))
			for i in 4:
				draw_line(o + Vector2(8 + i * 5, 7 + i), o + Vector2(10 + i * 4, 26), c, 1.0)
				draw_line(o + Vector2(7, 9 + i * 5), o + Vector2(26, 13 + i * 4), c, 1.0)
		"arrow":
			for d in [0, 7]:
				poly.call([[4 + d, 27], [20 + d, 9], [22 + d, 11], [6 + d, 29]], c)
				poly.call([[19 + d, 5], [27 + d, 3], [25 + d, 12]], Color("#8a8f96"))
		"gloves":
			poly.call([[8, 30], [7, 14], [10, 6], [14, 6], [15, 13], [17, 5], [21, 5], [22, 14], [28, 12], [24, 22], [21, 30]], c)
		"boots":
			poly.call([[9, 3], [19, 3], [20, 19], [30, 23], [30, 29], [8, 29]], c)
		"cape":
			poly.call([[10, 3], [22, 3], [29, 29], [23, 26], [16, 30], [9, 26], [3, 29]], c)
		"amulet":
			draw_arc(o + Vector2(16, 10), 9.0, 0.0, PI, 12, Color("#d8c080"), 2.0)
			poly.call([[16, 15], [23, 22], [16, 30], [9, 22]], c)
		"ring":
			draw_arc(o + Vector2(16, 19), 8.0, 0.0, TAU, 18, c, 4.0)
			poly.call([[16, 5], [21, 11], [16, 15], [11, 11]], c.lightened(0.3))
		"log":
			poly.call([[3, 18], [22, 7], [29, 16], [10, 28]], c)
			poly.call([[22, 7], [29, 10], [29, 16], [25, 17]], c.lightened(0.4))
		"herb":
			poly.call([[15, 30], [15, 14], [18, 14], [18, 30]], Color("#5a7a3a"))
			poly.call([[16, 17], [5, 12], [9, 4], [16, 11]], c)
			poly.call([[17, 17], [28, 12], [24, 3], [17, 11]], c.lightened(0.2))
		"potion":
			poly.call([[13, 3], [20, 3], [20, 11], [27, 21], [23, 30], [10, 30], [6, 21], [13, 11]], c)
		"hide":
			poly.call([[5, 6], [13, 9], [20, 5], [28, 8], [25, 17], [29, 27], [19, 25], [12, 29], [4, 25], [8, 16]], c)
		"bone":
			poly.call([[5, 24], [9, 20], [21, 8], [23, 3], [29, 9], [24, 11], [12, 23], [11, 29]], c)
		"scroll":
			poly.call([[7, 5], [27, 5], [25, 27], [5, 27]], c)
			for i in 4:
				draw_line(o + Vector2(10, 10 + i * 4), o + Vector2(22, 10 + i * 4), Color(0, 0, 0, 0.45), 1.0)
		"shield":
			# a kite shield, lit from the left, with its star
			poly.call([[5, 8], [9, 3], [16, 1], [23, 3], [27, 8], [24, 20], [16, 31], [8, 20]], c.darkened(0.15))
			poly.call([[8, 9], [16, 5], [16, 26], [10, 18]], c.lightened(0.18))
			poly.call([[16, 5], [24, 9], [22, 18], [16, 26]], c)
			poly.call([[16, 8], [18, 12], [22, 13], [18, 15], [16, 19], [14, 15], [10, 13], [14, 12]], c.lightened(0.5))
	if qty > 1:
		var label := str(qty) if qty < 100000 else "%dK" % (qty / 1000)
		if qty >= 10000000:
			label = "%dM" % (qty / 1000000)
		draw_string_outline(font, Vector2(3, 13), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color.BLACK)
		draw_string(font, Vector2(3, 13), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#ffe14a"))
