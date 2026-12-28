class_name Icons
extends RefCounted
## Item sprites: each is drawn from a few shapes into a small picture, then lit
## from the upper left, outlined in near-black and given a shadow. Our own
## drawings, painted when first needed.

const SIZE := 36
const GRID := 32.0  # the units the shapes below are written in
const WOOD := Color("#7a5632")
const GRIP := Color("#4a3322")
const BRASS := Color("#c8a040")
const INK := Color("#140f0c")

static var _made := {}

static func texture(id: String) -> ImageTexture:
	if not _made.has(id):
		_made[id] = ImageTexture.create_from_image(paint(id))
	return _made[id]

## Where the trim lies on each piece: the edges, then a middle line, then a star.
static func _edging(s: Array, def: Dictionary) -> void:
	var c := Color(def.edge)
	var grade := int(def.grade)
	var bands: Array = {"head": [[8, 9, 24, 9], [9, 27, 23, 27]], "body": [[3, 10, 8, 5], [29, 10, 24, 5], [8, 28, 24, 28]],
		"legs": [[8, 5, 24, 5], [6.5, 28, 13, 28], [19, 28, 25.5, 28]], "hands": [[11, 24, 23, 24], [11, 28, 22, 28]],
		"feet": [[13, 6, 21, 6], [13, 27, 30, 27]], "shield": [[6, 8, 16, 2], [16, 2, 26, 8], [6, 9, 9, 20], [26, 9, 23, 20], [9, 20, 16, 30], [23, 20, 16, 30]]}[def.slot]
	for b in bands:
		_l(s, b[0], b[1], b[2], b[3], 2.6, c)
	if grade >= 2 and def.slot in ["head", "body", "shield"]:
		_l(s, 16, 6, 16, 24, 2.2, c)
	if grade >= 2 and def.slot == "legs":
		_l(s, 11, 9, 9.5, 25, 1.8, c)
		_l(s, 21, 9, 22.5, 25, 1.8, c)
	if grade >= 3:
		var star: Array = []
		for i in 14:
			var at := Vector2(16, 14) + Vector2.from_angle(TAU * i / 14.0 - PI / 2.0) * (5.0 if i % 2 == 0 else 2.2)
			star.append([at.x, at.y])
		_p(s, star, c)

static func paint(id: String) -> Image:
	var def := DB.item(id)
	var shapes: Array = []  # [points, colour], later ones over earlier
	_shapes(shapes, id, def, Color(def.color))
	if def.has("edge") and def.has("slot"):
		_edging(shapes, def)
	var flat: Array = []
	flat.resize(SIZE * SIZE)
	var part := PackedInt32Array()
	part.resize(SIZE * SIZE)
	for n in shapes.size():
		var pts: PackedVector2Array = shapes[n][0]
		for y in SIZE:
			for x in SIZE:
				if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5) * (GRID / SIZE), pts):
					flat[y * SIZE + x] = shapes[n][1]
					part[y * SIZE + x] = n + 1
	var at := func(x: int, y: int) -> int:
		return 0 if x < 0 or y < 0 or x >= SIZE or y >= SIZE else part[y * SIZE + x]
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	# the shadow first, then the rim of ink, then the thing itself
	for y in SIZE:
		for x in SIZE:
			if at.call(x - 2, y - 2) != 0:
				img.set_pixel(x, y, Color(0, 0, 0, 0.4))
	for y in SIZE:
		for x in SIZE:
			if at.call(x, y) == 0:
				if at.call(x - 1, y) != 0 or at.call(x + 1, y) != 0 or at.call(x, y - 1) != 0 or at.call(x, y + 1) != 0:
					img.set_pixel(x, y, INK)
				continue
			var c: Color = flat[y * SIZE + x]
			# light along upper and left edges, shade along lower and right
			var mine: int = at.call(x, y)
			if at.call(x - 1, y) != mine or at.call(x, y - 1) != mine:
				c = c.lightened(0.3)
			elif at.call(x + 1, y) != mine or at.call(x, y + 1) != mine:
				c = c.darkened(0.32)
			else:
				# a slow fall of light across the face, with a little grain
				c = c.lightened(maxf(0.0, (30.0 - x - y) / 160.0)).darkened(maxf(0.0, (x + y - 40.0) / 150.0))
				if (x * 7 + y * 13) % 11 == 0:
					c = c.darkened(0.08)
			img.set_pixel(x, y, c)
	return img

# ------------------------------------------------------------------ strokes

static func _p(into: Array, points: Array, color: Color) -> void:
	var pts := PackedVector2Array()
	for p in points:
		pts.append(Vector2(p[0], p[1]))
	into.append([pts, color])

## A stroke of some width from one point to another.
static func _l(into: Array, ax: float, ay: float, bx: float, by: float, w: float, color: Color) -> void:
	var a := Vector2(ax, ay)
	var b := Vector2(bx, by)
	var side := (b - a).orthogonal().normalized() * w / 2.0
	into.append([PackedVector2Array([a + side, b + side, b - side, a - side]), color])

static func _o(into: Array, x: float, y: float, rx: float, ry: float, color: Color, sides: int = 12) -> void:
	var pts := PackedVector2Array()
	for i in sides:
		var t := TAU * i / sides
		pts.append(Vector2(x + cos(t) * rx, y + sin(t) * ry))
	into.append([pts, color])

## A curve of strokes through the points given.
static func _bend(into: Array, points: Array, w: float, color: Color) -> void:
	for i in points.size() - 1:
		_l(into, points[i][0], points[i][1], points[i + 1][0], points[i + 1][1], w, color)
		if i > 0:
			_o(into, points[i][0], points[i][1], w / 2.0, w / 2.0, color, 6)

# ------------------------------------------------------------------- things

static func _shapes(s: Array, id: String, def: Dictionary, c: Color) -> void:
	var family: String = def.get("family", "")
	var dark := c.darkened(0.3)
	var pale := c.lightened(0.3)
	match def.icon:
		"dagger", "blade":
			var tip: float = {"dagger": 8.0, "shortsword": 5.0, "longsword": 1.0, "bastard": 1.0, "greatsword": 0.5}.get(family, 3.0)
			var wide: float = {"dagger": 4.5, "shortsword": 5.0, "longsword": 4.5, "bastard": 6.0, "greatsword": 8.0}.get(family, 5.0)
			var base := Vector2(12, 20)
			var point := Vector2(31 - tip, 1 + tip)
			var side := Vector2(0.707, 0.707) * wide / 2.0
			var neck := point.lerp(base, 0.2)
			_p(s, [[point.x, point.y], [neck.x + side.x, neck.y + side.y], [base.x + side.x, base.y + side.y], [base.x - side.x, base.y - side.y], [neck.x - side.x, neck.y - side.y]], c)
			_l(s, base.x + 1, base.y - 1, point.x - 3, point.y + 3, 1.3, dark)
			var guard := 7.5 if family in ["greatsword", "bastard"] else 6.0
			_l(s, base.x - guard * 0.7, base.y - guard * 0.7, base.x + guard * 0.7, base.y + guard * 0.7, 2.8, BRASS)
			_l(s, base.x, base.y, 5, 27, 3.0, GRIP)
			_o(s, 4.5, 27.5, 2.4, 2.4, BRASS, 8)
		"curve":
			_l(s, 5, 28, 12, 21, 3.2, GRIP)
			_l(s, 8, 17, 16, 25, 2.8, BRASS)
			if family == "khopesh":
				_l(s, 12, 21, 18, 15, 3.6, c)
				_bend(s, [[18, 15], [17, 9], [21, 4], [27, 3], [30, 7]], 4.6, c)
			else:
				_p(s, [[11, 19], [19, 9], [25, 3], [31, 2], [30, 9], [26, 10], [22, 16], [15, 23]], c)
				_l(s, 15, 19, 27, 5, 1.2, dark)
		"axe":
			_l(s, 5, 29, 23, 9, 3.0, WOOD)
			_l(s, 6, 28, 11, 23, 3.6, GRIP)
			if family == "battleaxe":
				_p(s, [[18, 9], [11, 4], [16, 1], [23, 4], [22, 9]], c)
				_p(s, [[24, 10], [29, 5], [31, 12], [30, 19], [23, 14]], c)
				_o(s, 22.5, 9.5, 2.2, 2.2, BRASS, 8)
			else:
				_p(s, [[19, 8], [25, 3], [31, 9], [29, 17], [24, 14], [23, 12]], c)
				_l(s, 26, 6, 29, 13, 1.2, pale)
		"hammer":
			_l(s, 5, 29, 21, 11, 3.0, WOOD)
			_l(s, 6, 28, 11, 23, 3.6, GRIP)
			if family == "mace":
				for spike in [[23, 0], [31, 9], [15, 4], [28, 17], [31, 1]]:
					_l(s, 23, 9, spike[0], spike[1], 2.0, pale)
				_o(s, 23, 9, 6.0, 6.0, c, 10)
				_o(s, 21.5, 7.5, 2.0, 2.0, pale, 8)
			else:
				_p(s, [[14, 6], [20, 1], [31, 13], [25, 18]], c)
				_l(s, 17, 4, 28, 16, 1.4, dark)
				_o(s, 22, 10, 1.8, 1.8, BRASS, 8)
		"spear":
			_l(s, 2, 30, 24, 8, 2.6, WOOD)
			if family == "halberd":
				_p(s, [[18, 10], [13, 5], [17, 2], [23, 6], [22, 9]], c)
				_p(s, [[21, 13], [27, 18], [29, 14], [26, 9]], dark)
				_p(s, [[21, 8], [31, 1], [25, 12]], c)
			elif family == "glaive":
				_p(s, [[18, 14], [17, 7], [23, 2], [31, 1], [29, 6], [24, 11]], c)
				_l(s, 20, 11, 28, 4, 1.2, dark)
				_l(s, 15, 14, 21, 20, 2.2, BRASS)
			else:
				_p(s, [[31, 1], [28, 10], [23, 12], [20, 9], [22, 4]], c)
				_l(s, 22, 10, 29, 3, 1.2, dark)
				_l(s, 18, 11, 23, 16, 2.6, Color("#a83a30"))
		"bow":
			if family == "crossbow":
				_l(s, 4, 28, 22, 10, 4.2, WOOD)
				_bend(s, [[12, 4], [19, 5], [24, 8], [27, 13], [28, 20]], 3.0, c)
				_l(s, 12, 4, 15, 17, 1.0, Color("#e8e0d0"))
				_l(s, 15, 17, 28, 20, 1.0, Color("#e8e0d0"))
				_l(s, 15, 17, 26, 6, 1.6, Color("#b8b8c0"))
				_l(s, 9, 25, 12, 28, 2.0, GRIP)
			else:
				var reach := 0.0 if family == "longbow" else 3.0
				var top := Vector2(5 + reach, 3 + reach)
				var bottom := Vector2(29 - reach, 27 - reach)
				_l(s, top.x, top.y, bottom.x, bottom.y, 1.0, Color("#e8e0d0"))
				_bend(s, [[top.x, top.y], [15, 4 + reach * 0.5], [23, 9], [28 - reach * 0.5, 17], [bottom.x, bottom.y]], 3.2 if family == "longbow" else 2.8, c)
				_l(s, 21, 8, 24, 11, 4.4, GRIP)
		"staff":
			_l(s, 4, 30, 21, 11, 2.8, WOOD if family == "quarterstaff" else c.darkened(0.45))
			if family == "quarterstaff":
				_l(s, 4, 30, 8, 26, 3.6, BRASS)
				_l(s, 18, 14, 27, 4, 3.0, WOOD)
				_l(s, 24, 7, 28, 3, 3.8, BRASS)
			else:
				_bend(s, [[21, 13], [17, 7], [21, 2]], 2.2, BRASS)
				_bend(s, [[21, 13], [28, 15], [30, 9]], 2.2, BRASS)
				_o(s, 24, 8, 5.0, 5.0, c, 10)
				_o(s, 22.5, 6.5, 1.6, 1.6, Color.WHITE, 8)
		"helm":
			if def.get("kind", "") == "cloth":
				_p(s, [[6, 30], [5, 14], [10, 5], [17, 2], [24, 6], [27, 15], [26, 30], [20, 24], [12, 24]], c)
				_p(s, [[10, 14], [16, 9], [22, 14], [21, 23], [11, 23]], c.darkened(0.6))
			else:
				_p(s, [[7, 28], [5, 13], [9, 6], [16, 3], [23, 5], [27, 12], [27, 27], [20, 30], [13, 30]], c)
				_p(s, [[5, 13], [9, 6], [16, 3], [23, 5], [27, 12], [17, 10]], pale)
				_p(s, [[8, 14], [26, 13], [26, 17], [8, 18]], INK)
				_p(s, [[15, 10], [19, 10], [18.5, 30], [15, 29]], pale)
				_l(s, 16, 3, 24, 0.5, 2.4, Color("#a83a30"))
				for x in [21.0, 23.5]:
					_l(s, x, 21, x, 26, 1.0, INK)
				for x in [9.5, 12.0]:
					_l(s, x, 21, x, 26, 1.0, INK)
		"rod":
			_l(s, 5, 29, 27, 3, 2.6, c)
			_l(s, 27, 3, 27, 20, 1.0, Color("#e8e0d0"))
			_o(s, 27, 22, 2.2, 2.6, Color("#c8303a"), 6)
			_o(s, 9, 24, 3.2, 3.2, BRASS, 8)
		"harpoon":
			_l(s, 4, 30, 24, 8, 2.6, WOOD)
			_p(s, [[20, 6], [30, 2], [26, 12], [24, 9]], c)
			_l(s, 22, 10, 26, 14, 1.6, c)
		"pot":
			_p(s, [[5, 14], [10, 8], [22, 8], [27, 14], [27, 27], [5, 27]], c)
			for x in [9, 16, 23]:
				_l(s, x, 9, x, 27, 1.4, INK)
			_l(s, 5, 19, 27, 19, 1.4, INK)
		"bait":
			_p(s, [[7, 18], [25, 18], [23, 29], [9, 29]], Color("#7a5a3a"))
			_bend(s, [[10, 17], [13, 11], [16, 16], [19, 9], [23, 16]], 2.4, c)
		"tinderbox":
			_p(s, [[5, 13], [24, 10], [28, 14], [28, 25], [9, 29], [5, 25]], c)
			_p(s, [[5, 13], [24, 10], [28, 14], [9, 17]], c.lightened(0.3))
			_l(s, 9, 17, 9, 29, 1.4, INK)
			_p(s, [[17, 1], [20, 6], [19, 10], [15, 10], [14, 6]], Color("#ff8a20"))
			_p(s, [[17, 4], [18.5, 7], [17, 10], [15.5, 7]], Color("#ffe060"))
		"edging":
			# a coil of bright braid with a loose end
			_o(s, 16, 16, 12.0, 10.0, c, 10)
			_o(s, 16, 16, 5.0, 4.0, INK, 8)
			_bend(s, [[6, 18], [10, 23], [17, 25], [24, 22], [26, 16]], 1.2, c.darkened(0.35))
			_bend(s, [[24, 22], [28, 27], [31, 26]], 2.6, c)
		"body":
			var kind: String = def.get("kind", "")
			if kind == "plate":
				_p(s, [[9, 7], [13, 4], [16, 7], [19, 4], [23, 7], [22, 22], [10, 22]], c)
				_p(s, [[2, 9], [7, 4], [12, 8], [10, 14], [5, 16], [2, 13]], pale)
				_p(s, [[30, 9], [25, 4], [20, 8], [22, 14], [27, 16], [30, 13]], c)
				_p(s, [[10, 22], [22, 22], [25, 29], [16, 27], [7, 29]], dark)
				_l(s, 16, 8, 16, 21, 1.2, pale)
				_l(s, 10, 22, 22, 22, 1.8, GRIP)
			else:
				var long := kind == "cloth"
				_p(s, [[10, 4], [13, 3], [16, 7], [19, 3], [22, 4], [30, 11], [26, 16], [22, 13], [23, 30 if long else 26], [9, 30 if long else 26], [10, 13], [6, 16], [2, 11]], c)
				_l(s, 16, 8, 16, 27 if long else 24, 1.0, dark)
				_l(s, 9.5, 19, 22.5, 19, 2.0, GRIP)
				_o(s, 16, 19, 1.6, 1.6, BRASS, 8)
		"legs":
			_p(s, [[8, 4], [24, 4], [26, 30], [19, 30], [16, 14], [13, 30], [6, 30]], c)
			_l(s, 8, 5.5, 24, 5.5, 3.0, GRIP)
			_o(s, 16, 5.5, 1.6, 1.6, BRASS, 8)
			if def.get("kind", "") == "plate":
				_o(s, 10.5, 18, 3.4, 2.8, pale, 8)
				_o(s, 21.5, 18, 3.4, 2.8, pale, 8)
				_l(s, 6, 28, 13, 28, 2.4, dark)
				_l(s, 19, 28, 26, 28, 2.4, dark)
			else:
				_l(s, 16, 8, 16, 14, 1.0, dark)
		"gloves":
			_p(s, [[11, 30], [9, 21], [4, 15], [7, 12], [11, 17], [11, 6], [14, 5], [15, 14], [16, 3], [19, 3], [19, 14], [21, 5], [24, 6], [23, 15], [25, 10], [28, 11], [25, 21], [22, 30]], c)
			_l(s, 11, 26, 22.5, 26, 2.6, dark)
		"boots":
			_p(s, [[5, 6], [13, 6], [14, 19], [20, 22], [20, 27], [4, 27]], dark)
			_p(s, [[13, 4], [21, 4], [22, 18], [30, 23], [30, 29], [12, 29]], c)
			_l(s, 13, 6, 21, 6, 2.4, pale)
			_l(s, 12, 28.5, 30, 28.5, 1.6, INK)
		"shield":
			_p(s, [[5, 8], [9, 3], [16, 1], [23, 3], [27, 8], [24, 20], [16, 31], [8, 20]], dark)
			_p(s, [[8, 9], [11, 5], [16, 4], [21, 5], [24, 9], [22, 19], [16, 27], [10, 19]], c)
			_p(s, [[16, 8], [18, 13], [22, 14], [18, 16], [16, 22], [14, 16], [10, 14], [14, 13]], pale)
			_o(s, 16, 14.5, 1.8, 1.8, BRASS, 8)
		"cape":
			_p(s, [[10, 4], [22, 4], [26, 13], [30, 28], [25, 27], [21, 30], [16, 27], [11, 30], [7, 27], [2, 28], [6, 13]], c)
			for x in [[12, 9, 9, 27], [16, 9, 16, 26], [20, 9, 23, 27]]:
				_l(s, x[0], x[1], x[2], x[3], 1.4, dark)
			_l(s, 10, 5, 22, 5, 2.6, pale)
			_o(s, 16, 5.5, 2.0, 2.0, BRASS, 8)
			if def.has("mastery"):
				_o(s, 16, 17, 3.0, 3.0, Color("#f0d060"), 5)
		"amulet":
			_bend(s, [[6, 3], [8, 11], [12, 16], [16, 18], [20, 16], [24, 11], [26, 3]], 1.8, BRASS)
			_o(s, 16, 23, 7.0, 7.5, BRASS, 8)
			_o(s, 16, 23, 4.4, 4.8, c, 8)
			_o(s, 14.6, 21.4, 1.3, 1.3, Color.WHITE, 6)
		"ring":
			var band := c if c.s < 0.6 else BRASS
			_o(s, 16, 20, 10.0, 9.0, band, 16)
			_o(s, 16, 20.5, 5.6, 5.0, Color(0, 0, 0, 0), 14)
			_p(s, [[16, 4], [22, 10], [16, 15], [10, 10]], c.lightened(0.15))
			_o(s, 14.5, 8.5, 1.3, 1.3, Color.WHITE, 6)
		"coin":
			if id == "relic":
				_p(s, [[11, 30], [9, 26], [12, 24], [10, 13], [13, 9], [12, 5], [16, 2], [20, 5], [19, 9], [22, 13], [20, 24], [23, 26], [21, 30]], c)
				_l(s, 13, 16, 19, 16, 1.6, dark)
				_o(s, 16, 6, 1.4, 1.4, Color("#3fd0b0"), 6)
			else:
				for coin in [[10, 25], [21, 26], [11, 21], [20, 21], [15, 16], [16, 11]]:
					_o(s, coin[0], coin[1], 7.0, 3.6, c.darkened(0.25), 12)
					_o(s, coin[0], coin[1] - 1.2, 6.4, 3.0, c, 12)
		"arrow":
			for d in [[0, 0], [4, 3], [-4, -3]]:
				var x: float = d[0]
				var y: float = d[1]
				_l(s, 7 + x, 26 + y, 23 + x, 8 + y, 1.6, c)
				_p(s, [[27 + x, 3 + y], [24.5 + x, 11 + y], [20 + x, 7 + y]], Color("#a8adb8"))
				_p(s, [[11 + x, 22 + y], [5 + x, 22 + y], [3 + x, 27 + y], [8 + x, 26 + y]], Color("#e8e0d0"))
				_p(s, [[11 + x, 22 + y], [11 + x, 28 + y], [6 + x, 31 + y], [7 + x, 26 + y]], Color("#c84030"))
		"log":
			_p(s, [[4, 17], [20, 6], [28, 17], [12, 28]], c.darkened(0.15))
			_o(s, 8, 22.5, 5.6, 6.6, c.darkened(0.15), 10)
			_o(s, 24, 11.5, 5.6, 6.6, c.lightened(0.35), 10)
			_o(s, 24, 11.5, 3.2, 3.8, c.lightened(0.1), 10)
			_o(s, 24, 11.5, 1.1, 1.3, dark, 6)
			_l(s, 8, 19, 18, 12, 1.0, dark)
			_l(s, 12, 24, 22, 17, 1.0, dark)
		"ore":
			_p(s, [[3, 24], [6, 14], [13, 9], [17, 4], [25, 8], [30, 17], [28, 26], [19, 30], [9, 29]], Color("#6f6a64"))
			_p(s, [[8, 16], [14, 12], [17, 17], [12, 21]], c)
			_p(s, [[18, 8], [24, 11], [22, 17], [18, 14]], c)
			_p(s, [[17, 21], [25, 19], [27, 24], [20, 27]], c)
			_p(s, [[6, 23], [10, 24], [9, 27]], c)
		"bar":
			_p(s, [[3, 19], [9, 12], [29, 12], [23, 19]], pale)
			_p(s, [[3, 19], [23, 19], [22, 27], [4, 27]], c)
			_p(s, [[23, 19], [29, 12], [29, 19], [22, 27]], dark)
		"fish":
			var long := 1.5 if "sturgeon" in id or "tuna" in id else 0.0
			_p(s, [[22, 14], [31, 6], [29, 16], [31, 26], [22, 18]], dark)
			_p(s, [[13, 10], [20, 5], [19, 11]], dark)
			_p(s, [[2 - long, 17], [7, 11], [15, 8 - long], [23, 13], [25, 16], [23, 19], [15, 24 + long], [7, 22]], c)
			_p(s, [[4, 19], [13, 19], [22, 18], [15, 23], [8, 21]], pale)
			_o(s, 7.5, 15, 1.7, 1.7, INK, 8)
			_bend(s, [[11, 12], [13, 16], [11, 21]], 1.0, dark)
			if id.begins_with("cooked"):
				for x in [13.0, 17.0, 21.0]:
					_l(s, x, 11, x - 3, 20, 1.4, Color("#5a3018"))
		"food":
			if id.begins_with("raw"):
				_p(s, [[6, 13], [13, 7], [22, 8], [28, 15], [25, 24], [15, 27], [7, 23]], c)
				_l(s, 10, 17, 22, 13, 1.6, Color("#f0d8c8"))
				_l(s, 12, 23, 23, 19, 1.6, Color("#f0d8c8"))
			elif "pie" in id:
				_o(s, 16, 20, 13.0, 7.5, c.darkened(0.3), 16)
				_o(s, 16, 17, 12.0, 6.5, c, 16)
				_l(s, 8, 17, 24, 17, 1.4, dark)
				_l(s, 16, 12, 16, 22, 1.4, dark)
			elif "bread" in id or "loaf" in id:
				_p(s, [[3, 21], [6, 13], [13, 10], [23, 11], [29, 16], [28, 24], [20, 27], [7, 26]], c)
				for x in [11.0, 17.0, 23.0]:
					_l(s, x, 12, x - 3, 19, 1.8, pale)
			elif "fruit" in id:
				_o(s, 16, 19, 10.0, 10.0, c, 12)
				_l(s, 16, 10, 18, 4, 2.0, WOOD)
				_p(s, [[18, 7], [25, 4], [22, 10]], Color("#4a8a3a"))
			else:
				_o(s, 19, 14, 10.0, 9.0, c, 12)
				_l(s, 13, 20, 5, 28, 3.0, Color("#e8e0c8"))
				_o(s, 5, 28, 2.6, 2.6, Color("#e8e0c8"), 8)
		"herb":
			if id == "feather":
				_p(s, [[5, 29], [8, 18], [16, 8], [27, 3], [26, 13], [18, 22]], c)
				_l(s, 4, 30, 25, 6, 1.2, dark)
			elif id in ["barley", "wheat", "flax"]:
				for stalk in [[9, 6], [16, 3], [23, 7]]:
					_l(s, 16, 30, stalk[0], stalk[1] + 6, 1.4, Color("#8a7a30"))
					for k in 3:
						_o(s, stalk[0] - 1.6, stalk[1] + k * 3.2, 1.7, 2.4, c, 6)
						_o(s, stalk[0] + 1.6, stalk[1] + 1.6 + k * 3.2, 1.7, 2.4, c, 6)
				_l(s, 11, 23, 21, 23, 2.6, Color("#a83a30"))
			else:
				_l(s, 16, 30, 16, 12, 1.8, Color("#4a6a2a"))
				_p(s, [[16, 23], [6, 21], [3, 12], [12, 15]], c)
				_p(s, [[16, 20], [26, 18], [30, 9], [21, 12]], c)
				_p(s, [[16, 14], [11, 7], [16, 2], [21, 7]], pale)
		"hide":
			if id == "wool":
				for puff in [[10, 18], [17, 13], [23, 19], [15, 23], [21, 12], [11, 12]]:
					_o(s, puff[0], puff[1], 6.0, 6.0, c, 9)
			elif id == "linen":
				_p(s, [[5, 9], [23, 6], [27, 23], [9, 27]], c)
				_l(s, 7, 15, 24, 12, 1.0, dark)
				_l(s, 8, 21, 26, 18, 1.0, dark)
			else:
				_p(s, [[5, 5], [11, 9], [16, 5], [21, 9], [28, 5], [26, 13], [30, 19], [24, 20], [27, 28], [19, 25], [16, 30], [13, 25], [5, 28], [8, 20], [2, 19], [6, 13]], c)
				_o(s, 16, 17, 6.0, 7.0, pale, 10)
		"bone":
			_l(s, 8, 24, 24, 8, 4.0, c)
			for knob in [[6, 22], [10, 26], [22, 6], [26, 10]]:
				_o(s, knob[0], knob[1], 3.4, 3.4, c, 8)
		"potion":
			var glass := Color("#cfe4e8")
			_p(s, [[13, 8], [19, 8], [19, 12], [26, 20], [24, 29], [8, 29], [6, 20], [13, 12]], glass)
			_p(s, [[9, 20], [23, 20], [24, 21], [22.5, 27], [9.5, 27], [8, 21]], c)
			_l(s, 11, 19, 10, 25, 1.4, Color.WHITE)
			_p(s, [[12, 3], [20, 3], [19.5, 8], [12.5, 8]], WOOD)
		"shard":
			_p(s, [[16, 1], [23, 11], [20, 26], [15, 31], [9, 22], [10, 10]], c)
			_p(s, [[16, 1], [17, 13], [10, 10]], pale)
			_p(s, [[17, 13], [23, 11], [20, 26]], dark)
			_p(s, [[25, 20], [29, 26], [24, 30], [22, 25]], c)
		"book":
			# a closed book, spine to the left, a star on the cover
			_p(s, [[6, 6], [24, 3], [28, 7], [28, 27], [10, 30], [6, 26]], c)
			_p(s, [[10, 27], [28, 24], [28, 27], [10, 30]], Color("#e8dcc0"))
			_l(s, 8, 6, 8, 27, 2.6, c.darkened(0.3))
			var star: Array = []
			for i in 14:
				var at := Vector2(18, 15) + Vector2.from_angle(TAU * i / 14.0 - PI / 2.0) * (6.5 if i % 2 == 0 else 2.8)
				star.append([at.x, at.y])
			_p(s, star, BRASS)
		"note":
			# a slip of paper with a small picture of what it stands for
			_p(s, [[5, 3], [23, 3], [28, 8], [28, 29], [5, 29]], Color("#e8d8b0"))
			_p(s, [[23, 3], [28, 8], [23, 8]], Color("#b8a070"))
			var goods := DB.item(def.note_of)
			var small: Array = []
			_shapes(small, def.note_of, goods, Color(goods.color))
			for shape in small:
				var pts := PackedVector2Array()
				for v in shape[0]:
					pts.append(v * 0.6 + Vector2(7, 8))
				s.append([pts, shape[1]])
		"scroll":
			if "seal" in id:
				_p(s, [[9, 3], [15, 3], [14, 17], [8, 15]], dark)
				_p(s, [[23, 3], [17, 3], [18, 17], [24, 15]], dark)
				_o(s, 16, 21, 9.0, 9.0, c, 12)
				_o(s, 16, 21, 4.0, 4.0, pale, 7)
			else:
				_p(s, [[8, 6], [24, 6], [24, 27], [8, 27]], Color("#e8d8b0"))
				_l(s, 6, 6, 26, 6, 4.0, Color("#c8b080"))
				_l(s, 6, 27, 26, 27, 4.0, Color("#c8b080"))
				for y in [12.0, 16.0, 20.0]:
					_l(s, 11, y, 21, y, 1.1, c.darkened(0.45))
		"net":
			_l(s, 3, 29, 13, 19, 2.6, WOOD)
			_o(s, 20, 13, 11.0, 11.0, c.darkened(0.4), 12)
			_o(s, 20, 13, 8.6, 8.6, Color(0, 0, 0, 0), 12)
			for k in [-6.0, -2.0, 2.0, 6.0]:
				_l(s, 20 + k, 5, 20 + k, 21, 0.9, c)
				_l(s, 12, 13 + k, 28, 13 + k, 0.9, c)
		"pickaxe":
			_l(s, 6, 28, 22, 10, 3.0, WOOD)
			_p(s, [[6, 8], [14, 4], [23, 6], [28, 12], [28, 21], [31, 26], [24, 22], [23, 14], [17, 9]], Color("#9a9ea8"))
			_o(s, 22, 10, 2.0, 2.0, GRIP, 8)
		_:
			_o(s, 16, 16, 10.0, 10.0, c)
