class_name Widgets
extends RefCounted
## Small hand-drawn controls for the period interface.

## A tab or command button showing a drawn icon; its name is the tooltip.
class IconButton extends Button:
	var icon_name := ""
	var active := false

	func _init(name_of: String, label: String) -> void:
		icon_name = name_of
		tooltip_text = label
		custom_minimum_size = Vector2(40, 32)
		focus_mode = Control.FOCUS_NONE

	func _draw() -> void:
		var c := size / 2.0
		var poly := func(points: Array, color: Color):
			var p := PackedVector2Array()
			for v in points:
				p.append(c + Vector2(v[0], v[1]))
			draw_colored_polygon(p, color)
			p.append(p[0])
			draw_polyline(p, Color(0, 0, 0, 0.85), 1.0)
		if active:
			draw_rect(Rect2(Vector2(2, 2), size - Vector2(4, 4)), Color(0.55, 0.16, 0.1, 0.55))
		var gold := Color("#f2c84a")
		var steel := Color("#c8d0d8")
		var leather := Color("#a8743c")
		match icon_name:
			"inventory":
				poly.call([[-9, -4], [9, -4], [11, 11], [-11, 11]], leather)
				poly.call([[-9, -4], [9, -4], [7, 2], [-7, 2]], leather.darkened(0.25))
				draw_arc(c + Vector2(0, -5), 5.0, PI, TAU, 10, leather.lightened(0.2), 2.0)
			"equipment":
				poly.call([[-10, 10], [-10, -3], [0, -12], [10, -3], [10, 10], [4, 10], [4, 1], [-4, 1], [-4, 10]], steel)
			"skills":
				for i in 3:
					var h: int = [8, 15, 21][i]
					poly.call([[-10 + i * 7, 11 - h], [-5 + i * 7, 11 - h], [-5 + i * 7, 11], [-10 + i * 7, 11]], [Color("#d8443a"), Color("#4ab84a"), Color("#4a7ad8")][i])
			"quests":
				poly.call([[-9, -11], [9, -11], [8, 11], [-10, 11]], Color("#e8d8b0"))
				for i in 4:
					draw_line(c + Vector2(-5, -6 + i * 5), c + Vector2(5, -6 + i * 5), Color("#5a4426"), 1.0)
			"combat":
				for s in [-1, 1]:
					poly.call([[s * 11, -11], [s * 7, -11], [s * -6, 4], [s * -3, 7]], steel)
					poly.call([[s * -9, 2], [s * -2, 9], [s * -4, 11], [s * -11, 4]], leather)
			"emotes":
				draw_circle(c + Vector2(0, -6), 5.0, Color("#e8c090"))
				poly.call([[-3, 0], [3, 0], [4, 8], [-4, 8]], Color("#3a8a5a"))
				poly.call([[-3, 1], [-11, -7], [-8, -9], [-1, -2]], Color("#e8c090"))
				poly.call([[3, 1], [11, -7], [8, -9], [1, -2]], Color("#e8c090"))
				poly.call([[-4, 8], [-7, 12], [-4, 12], [0, 8]], Color("#4a3322"))
				poly.call([[4, 8], [7, 12], [4, 12], [0, 8]], Color("#4a3322"))
			"music":
				draw_circle(c + Vector2(-5, 7), 4.0, Color("#f0e0b0"))
				draw_circle(c + Vector2(7, 4), 4.0, Color("#f0e0b0"))
				poly.call([[-3, 7], [-1, 7], [-1, -9], [-3, -9]], Color("#f0e0b0"))
				poly.call([[9, 4], [11, 4], [11, -12], [9, -12]], Color("#f0e0b0"))
				poly.call([[-3, -9], [11, -12], [11, -8], [-3, -5]], Color("#f0e0b0"))
			"magic":
				poly.call([[0, -12], [4, -3], [12, -2], [5, 3], [8, 12], [0, 6], [-8, 12], [-5, 3], [-12, -2], [-4, -3]], Color("#6ab8f0"))
				poly.call([[0, -5], [3, 0], [0, 5], [-3, 0]], Color("#e8f6ff"))
			"devotion":
				for i in 7:
					var a := TAU * i / 7.0 - PI / 2.0
					draw_line(c, c + Vector2(cos(a), sin(a)) * 12.0, gold, 2.5)
				draw_circle(c, 4.0, Color("#1f8a5e"))
			"audio":
				poly.call([[-10, -4], [-4, -4], [3, -11], [3, 11], [-4, 4], [-10, 4]], steel)
				for r in [6.0, 10.0]:
					draw_arc(c + Vector2(3, 0), r, -0.8, 0.8, 8, gold, 1.5)
			"map":
				draw_circle(c, 11.0, Color("#3f7ac0"))
				poly.call([[-7, -5], [-1, -8], [2, -2], [-3, 1], [-8, 0]], Color("#4a9a4a"))
				poly.call([[2, 2], [8, 0], [6, 8], [1, 7]], Color("#4a9a4a"))
				draw_arc(c, 11.0, 0.0, TAU, 20, Color.BLACK, 1.0)
			"logout":
				poly.call([[-7, -11], [5, -11], [5, 11], [-7, 11]], leather.darkened(0.2))
				draw_circle(c + Vector2(1, 1), 1.8, gold)
				poly.call([[6, -4], [13, 0], [6, 4]], Color("#d8443a"))

## A round gauge with its number: hit points, devotion, run energy.
class Orb extends Button:
	var fill := 1.0
	var number := 0
	var colour := Color.RED
	var glyph := ""
	var lit := false

	func _init(kind: String, liquid: Color, label: String) -> void:
		glyph = kind
		colour = liquid
		tooltip_text = label
		custom_minimum_size = Vector2(52, 36)
		focus_mode = Control.FOCUS_NONE
		flat = true

	func set_value(value: int, maximum: int) -> void:
		number = value
		fill = clampf(float(value) / maxf(1.0, maximum), 0.0, 1.0)
		queue_redraw()

	func _draw() -> void:
		var c := Vector2(size.x - 18.0, size.y / 2.0)
		draw_circle(c, 17.0, Color("#14100a"))
		draw_circle(c, 15.0, Color("#2a241c"))
		# The liquid stands as high as the value.
		var r := 14.0
		for row in range(int(-r), int(r) + 1):
			if (r - row) / (2.0 * r) <= fill:
				var w := sqrt(maxf(0.0, r * r - row * row))
				draw_line(c + Vector2(-w, row), c + Vector2(w, row), colour.lightened(0.1 if row < -4 else 0.0).darkened(0.25 if row > 6 else 0.0), 1.2)
		draw_arc(c, 16.0, 0.0, TAU, 28, Color("#b89a50") if not lit else Color("#ffffff"), 2.0, true)
		match glyph:
			"heart":
				draw_circle(c + Vector2(-3, -2), 3.4, Color.WHITE)
				draw_circle(c + Vector2(3, -2), 3.4, Color.WHITE)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -1), c + Vector2(6, -1), c + Vector2(0, 7)]), Color.WHITE)
			"star":
				for i in 7:
					var a := TAU * i / 7.0 - PI / 2.0
					draw_line(c, c + Vector2(cos(a), sin(a)) * 8.0, Color.WHITE, 1.6)
			"boot":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-4, -7), c + Vector2(1, -7), c + Vector2(2, 1), c + Vector2(7, 3), c + Vector2(7, 6), c + Vector2(-4, 6)]), Color.WHITE)
		var font := get_theme_default_font()
		var text := str(number)
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var at := Vector2(c.x - 19.0 - w, c.y + 5.0)
		var tone := Color("#40e040") if fill > 0.5 else (Color("#ffe030") if fill > 0.25 else Color("#ff4040"))
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color.BLACK)
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, tone)

## North is where the needle points; click it to face north again.
class Compass extends Button:
	var yaw := 0.0

	func _init() -> void:
		tooltip_text = "Look north"
		custom_minimum_size = Vector2(34, 34)
		focus_mode = Control.FOCUS_NONE
		flat = true

	func _draw() -> void:
		var c := size / 2.0
		draw_circle(c, 16.0, Color("#14100a"))
		draw_circle(c, 14.0, Color("#c8b888"))
		var up := Vector2(0, -1).rotated(deg_to_rad(yaw))
		var side := up.orthogonal() * 3.5
		draw_colored_polygon(PackedVector2Array([c + up * 13.0, c + side, c - side]), Color("#c83a2a"))
		draw_colored_polygon(PackedVector2Array([c - up * 13.0, c - side, c + side]), Color("#5a5a60"))
		var font := get_theme_default_font()
		draw_string_outline(font, c + up * 7.0 + Vector2(-4, 4), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color.BLACK)
		draw_string(font, c + up * 7.0 + Vector2(-4, 4), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
