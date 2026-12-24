# SPDX-License-Identifier: MIT
## Texture cache and the pixel font.
extends RefCounted

static var _cache := {}

const WHITE := Color(1, 1, 1)
const GOLD := Color("ffdb24")
const JADE := Color("49ffb6")
const RED := Color("ff4949")
const DIM := Color("9292b6")


static func tex(path: String) -> Texture2D:
	if not _cache.has(path):
		_cache[path] = load("res://assets/" + path + ".png")
	return _cache[path]


static func text_width(s: String) -> int:
	return s.length() * 6 - 1


## Draw upper-case pixel text. align: 0 left, 1 centred, 2 right.
static func text(c: CanvasItem, pos: Vector2, s: String, color := WHITE, align := 0, scale := 1) -> void:
	var font := tex("ui/font")
	var up := s.to_upper()
	var x: float = pos.x - [0.0, text_width(up) * scale / 2.0, float(text_width(up) * scale)][align]
	x = round(x)
	for pass_i in 2:
		var off := Vector2(1, 1) * scale if pass_i == 0 else Vector2.ZERO
		var col := Color(0, 0, 0, color.a) if pass_i == 0 else color
		for i in up.length():
			var n := up.unicode_at(i) - 32
			if n <= 0 or n >= 64:
				continue
			c.draw_texture_rect_region(font, Rect2(Vector2(x + i * 6 * scale, pos.y) + off, Vector2(5, 7) * scale),
				Rect2((n % 16) * 6, int(n / 16) * 8, 5, 7), col)


static func wrap(s: String, chars: int) -> Array:
	var lines: Array = []
	var line := ""
	for word in s.split(" "):
		if line != "" and line.length() + 1 + word.length() > chars:
			lines.append(line)
			line = word
		else:
			line = word if line == "" else line + " " + word
	if line != "":
		lines.append(line)
	return lines
