class_name Models
extends RefCounted
## Every mesh in the game, built in code from flat-shaded, vertex-coloured
## solids. No imported art, so nothing here belongs to anyone else.

static var _material: StandardMaterial3D

static func material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		_material.roughness = 1.0
		_material.metallic_specular = 0.0
	return _material

## Collects triangles, then commits them as one mesh (one draw call).
class Builder:
	var st := SurfaceTool.new()
	var rng := RandomNumberGenerator.new()

	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		rng.seed = 7

	func tri(a: Vector3, b: Vector3, c: Vector3, color: Color, inside: Vector3) -> void:
		var n := (b - a).cross(c - a)
		if n.length_squared() < 1e-9:
			return
		var out := (a + b + c) / 3.0 - inside
		# Godot's front faces wind clockwise as seen from outside.
		if n.dot(out) > 0.0:
			var t := b
			b = c
			c = t
		else:
			n = -n
		n = n.normalized()
		# Slight per-face variation gives the hand-painted, faceted look.
		var shade := color.darkened(rng.randf_range(0.0, 0.09))
		for v in [a, b, c]:
			st.set_color(shade)
			st.set_normal(n)
			st.add_vertex(v)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, inside: Vector3) -> void:
		tri(a, b, c, color, inside)
		tri(a, c, d, color, inside)

	## A prism or cone: `sides` faces from radius r0 (bottom) to r1 (top).
	func frustum(base: Vector3, r0: float, r1: float, h: float, sides: int, color: Color, turn: float = 0.0, squash: float = 1.0) -> void:
		var mid := base + Vector3(0, h / 2.0, 0)
		var lo: Array[Vector3] = []
		var hi: Array[Vector3] = []
		for i in sides:
			var a := TAU * i / sides + turn
			var dir := Vector3(cos(a), 0, sin(a) * squash)
			lo.append(base + dir * r0)
			hi.append(base + dir * r1 + Vector3(0, h, 0))
		for i in sides:
			var j := (i + 1) % sides
			quad(lo[i], lo[j], hi[j], hi[i], color, mid)
			tri(base + Vector3(0, h, 0), hi[i], hi[j], color.lightened(0.08), mid)
			tri(base, lo[i], lo[j], color.darkened(0.2), mid)

	func box(center: Vector3, size: Vector3, color: Color) -> void:
		var h := size / 2.0
		var p: Array[Vector3] = []
		for y in [-1, 1]:
			for k in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				p.append(center + Vector3(k[0] * h.x, y * h.y, k[1] * h.z))
		for f in [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]:
			quad(p[f[0]], p[f[1]], p[f[2]], p[f[3]], color, center)

	func node() -> MeshInstance3D:
		var m := MeshInstance3D.new()
		m.mesh = st.commit()
		m.material_override = Models.material()
		return m

# ------------------------------------------------------------------ people

static func _limb(parent: Node3D, pivot: Vector3, part: String, build: Callable) -> void:
	var holder := Node3D.new()
	holder.name = part
	holder.position = pivot
	var b := Builder.new()
	build.call(b)
	holder.add_child(b.node())
	parent.add_child(holder)

## A figure facing +Z. Limbs are separate nodes so they can swing.
static func character(look: String, colors: Dictionary, equip: Dictionary = {}) -> Node3D:
	var root := Node3D.new()
	var skin := Color(colors.get("skin", "#f1d3bd"))
	var cloth := Color(colors.get("cloth", "#dfe8f5"))
	var hair := Color(colors.get("hair", "#e8e4d0"))
	var chest := cloth
	var legs := cloth.darkened(0.25)
	# The cadet uniform takes the wearer's chosen colour; armour keeps its own.
	if equip.has("body") and equip.body != "cadet_tunic":
		chest = Color(DB.item(equip.body).color)
	if equip.has("legs") and equip.legs != "cadet_greaves":
		legs = Color(DB.item(equip.legs).color)
	if look == "drone":
		_limb(root, Vector3(0, 0.9, 0), "body", func(b: Builder):
			b.frustum(Vector3(0, -0.22, 0), 0.08, 0.32, 0.22, 6, skin)
			b.frustum(Vector3(0, 0, 0), 0.32, 0.1, 0.2, 6, skin.darkened(0.15))
			b.box(Vector3(0, 0.0, 0.3), Vector3(0.14, 0.1, 0.08), cloth)
			b.box(Vector3(-0.45, 0.02, 0), Vector3(0.28, 0.04, 0.12), cloth)
			b.box(Vector3(0.45, 0.02, 0), Vector3(0.28, 0.04, 0.12), cloth))
		return root
	var mantid := look == "mantid"
	var lizard := look == "kharzathi"
	var hip := 0.78 if mantid else 0.66
	var tall := 1.14 if mantid else 1.0
	var thin := 0.55 if mantid else (1.2 if lizard else 1.0)
	for side in [-1, 1]:
		_limb(root, Vector3(side * 0.12, hip, 0), "leg_l" if side < 0 else "leg_r", func(b: Builder):
			b.frustum(Vector3(0, -hip + 0.08, 0), 0.065 * thin, 0.1 * thin, hip - 0.08, 5, legs)
			b.box(Vector3(0, -hip + 0.05, 0.05), Vector3(0.15 * thin, 0.1, 0.24), legs.darkened(0.3)))
		_limb(root, Vector3(side * 0.27 * maxf(thin, 0.8), hip + 0.5 * tall, 0), "arm_l" if side < 0 else "arm_r", func(b: Builder):
			b.frustum(Vector3(0, -0.3, 0), 0.055 * thin, 0.085 * thin, 0.34, 5, chest.darkened(0.08))
			b.frustum(Vector3(0, -0.54, 0), 0.04 * thin, 0.055 * thin, 0.26, 5, skin)
			if mantid:
				b.frustum(Vector3(0, -0.72, 0.08), 0.0, 0.05, 0.22, 3, skin.darkened(0.2))
			if side > 0 and equip.has("weapon"):
				_weapon(b, equip.weapon)
			if side < 0 and equip.has("shield"):
				b.box(Vector3(-0.09, -0.44, 0.06), Vector3(0.05, 0.44, 0.34), Color(DB.item(equip.shield).color)))
	_limb(root, Vector3(0, hip, 0), "torso", func(b: Builder):
		b.frustum(Vector3(0, -0.04, 0), 0.19 * thin, 0.27 * thin, 0.58 * tall, 6, chest, 0.0, 0.62)
		b.box(Vector3(0, 0.02, 0), Vector3(0.38 * thin, 0.07, 0.24 * thin), chest.darkened(0.35))
		var neck := 0.54 * tall
		if mantid:
			b.frustum(Vector3(0, neck, 0), 0.06, 0.05, 0.14, 5, skin)
			b.frustum(Vector3(0, neck + 0.12, 0.02), 0.07, 0.27, 0.3, 3, skin, PI / 2.0, 0.7)
			for x in [-0.14, 0.14]:
				b.frustum(Vector3(x, neck + 0.3, 0.14), 0.08, 0.03, 0.12, 5, Color("#141021"))
				b.frustum(Vector3(x * 0.5, neck + 0.4, 0.05), 0.012, 0.004, 0.26, 3, skin.darkened(0.3))
			b.frustum(Vector3(0, -0.2, -0.2), 0.02, 0.16, 0.4, 5, skin.darkened(0.1))
		elif lizard:
			b.frustum(Vector3(0, neck, 0.02), 0.17, 0.15, 0.24, 6, skin, 0.0, 0.85)
			b.box(Vector3(0, neck + 0.09, 0.19), Vector3(0.19, 0.11, 0.18), skin.darkened(0.08))
			for x in [-0.09, 0.09]:
				b.box(Vector3(x, neck + 0.18, 0.14), Vector3(0.05, 0.045, 0.04), Color("#ffb020"))
			for i in 3:
				b.frustum(Vector3(0, neck + 0.2, -0.02 - i * 0.07), 0.035, 0.0, 0.12 - i * 0.02, 4, skin.darkened(0.3))
			b.frustum(Vector3(0, -0.14, -0.2), 0.11, 0.07, 0.16, 5, skin)
			b.box(Vector3(0, -0.2, -0.38), Vector3(0.09, 0.09, 0.34), skin.darkened(0.1))
		else:
			b.frustum(Vector3(0, neck, 0), 0.11, 0.145, 0.13, 6, skin)
			b.frustum(Vector3(0, neck + 0.13, 0), 0.145, 0.1, 0.14, 6, skin)
			for x in [-0.055, 0.055]:
				b.box(Vector3(x, neck + 0.14, 0.135), Vector3(0.035, 0.028, 0.02), Color("#3d5bd8"))
			b.frustum(Vector3(0, neck + 0.21, -0.02), 0.165, 0.07, 0.11, 6, hair)
			b.box(Vector3(0, neck + 0.07, -0.13), Vector3(0.24, 0.27, 0.07), hair)
		if equip.has("head"):
			b.frustum(Vector3(0, neck + 0.19, 0), 0.18, 0.08, 0.17, 6, Color(DB.item(equip.head).color)))
	return root

static func _weapon(b: Builder, id: String) -> void:
	var def := DB.item(id)
	var color := Color(def.color)
	match def.icon:
		"blade":
			b.box(Vector3(0, -0.55, 0.04), Vector3(0.05, 0.05, 0.14), Color("#5a5f70"))
			b.box(Vector3(0, -0.55, 0.46), Vector3(0.035, 0.06, 0.7), color)
		"pistol":
			b.box(Vector3(0, -0.56, 0.14), Vector3(0.07, 0.09, 0.32), Color("#4a5266"))
			b.box(Vector3(0, -0.55, 0.33), Vector3(0.05, 0.05, 0.08), color)
		"focus":
			b.frustum(Vector3(0, -0.66, 0.14), 0.0, 0.09, 0.11, 4, color)
			b.frustum(Vector3(0, -0.55, 0.14), 0.09, 0.0, 0.16, 4, color)

# ----------------------------------------------------------------- objects

static func object(model: String, color: Color, spent: bool = false) -> MeshInstance3D:
	var b := Builder.new()
	var stone := Color("#737886")
	var metal := Color("#59657d")
	match model:
		"rock":
			b.frustum(Vector3.ZERO, 0.46, 0.22, 0.48, 6, stone)
			b.frustum(Vector3(0.2, 0, 0.14), 0.24, 0.08, 0.3, 5, stone.darkened(0.15))
			if not spent:
				for p in [Vector3(0, 0.42, 0), Vector3(-0.22, 0.22, 0.18), Vector3(0.24, 0.24, 0.16)]:
					b.frustum(p, 0.1, 0.02, 0.14, 4, color.lightened(0.15))
		"crystal":
			b.frustum(Vector3.ZERO, 0.4, 0.3, 0.12, 6, stone)
			if not spent:
				for p in [[0.0, 0.0, 1.0], [-0.22, 0.12, 0.6], [0.22, -0.08, 0.72], [0.05, 0.24, 0.45]]:
					b.frustum(Vector3(p[0], 0.1, p[1]), 0.12 * p[2], 0.14 * p[2], 0.55 * p[2], 5, color)
					b.frustum(Vector3(p[0], 0.1 + 0.55 * p[2], p[1]), 0.14 * p[2], 0.0, 0.25 * p[2], 5, color.lightened(0.3))
		"pool":
			b.frustum(Vector3(0, -0.02, 0), 0.5, 0.48, 0.05, 8, Color("#3f7fae"))
			for p in [Vector3(-0.15, 0.04, 0.1), Vector3(0.18, 0.04, -0.12), Vector3(0.05, 0.04, 0.2)]:
				b.frustum(p, 0.09, 0.0, 0.07, 3, color)
		"bush":
			b.frustum(Vector3.ZERO, 0.1, 0.07, 0.2, 5, Color("#6b4f3a"))
			b.frustum(Vector3(0, 0.18, 0), 0.22, 0.4, 0.22, 7, Color("#3f8a52"))
			b.frustum(Vector3(0, 0.4, 0), 0.4, 0.12, 0.25, 7, Color("#4f9e5f"))
			if not spent:
				for i in 6:
					var a := TAU * i / 6.0
					b.box(Vector3(cos(a) * 0.34, 0.44, sin(a) * 0.34), Vector3(0.11, 0.11, 0.11), color)
		"wreck":
			b.box(Vector3(0, 0.16, 0), Vector3(0.3, 0.24, 0.85), metal)
			b.frustum(Vector3(0, 0.26, 0.14), 0.15, 0.05, 0.14, 5, Color("#7fd8ff"))
			b.box(Vector3(-0.34, 0.2, -0.1), Vector3(0.42, 0.05, 0.28), color)
			if not spent:
				b.box(Vector3(0.3, 0.1, -0.16), Vector3(0.34, 0.06, 0.24), color.darkened(0.2))
				b.frustum(Vector3(0, 0.28, -0.3), 0.1, 0.0, 0.34, 4, color)
		"ruin":
			b.box(Vector3(0, 0.07, 0), Vector3(0.86, 0.14, 0.86), color.darkened(0.3))
			b.frustum(Vector3(-0.26, 0.14, -0.22), 0.12, 0.1, 0.78, 6, color)
			b.frustum(Vector3(0.24, 0.14, -0.2), 0.12, 0.11, 0.4, 6, color)
			if not spent:
				b.box(Vector3(0.08, 0.2, 0.2), Vector3(0.34, 0.12, 0.2), color.lightened(0.15))
		"chest":
			b.box(Vector3(0, 0.2, 0), Vector3(0.68, 0.36, 0.46), color)
			b.box(Vector3(0, 0.44 if not spent else 0.6, 0 if not spent else -0.24), Vector3(0.72, 0.14, 0.5), color.darkened(0.25))
			b.box(Vector3(0, 0.28, 0.24), Vector3(0.12, 0.14, 0.04), Color("#e3b341"))
		"forge":
			b.box(Vector3(0, 0.3, 0), Vector3(0.9, 0.6, 0.7), stone)
			b.box(Vector3(0, 0.62, 0), Vector3(0.6, 0.06, 0.42), color)
			b.frustum(Vector3(-0.3, 0.6, -0.2), 0.14, 0.09, 0.7, 6, stone.darkened(0.25))
		"stove":
			b.frustum(Vector3.ZERO, 0.38, 0.34, 0.45, 8, color)
			b.frustum(Vector3(0, 0.45, 0), 0.26, 0.3, 0.16, 8, metal.darkened(0.2))
			b.frustum(Vector3(0, 0.62, 0), 0.08, 0.0, 0.2, 4, Color("#ffb13c"))
		"bench":
			b.box(Vector3(0, 0.52, 0), Vector3(0.94, 0.1, 0.6), Color("#8a6a48"))
			for x in [-0.4, 0.4]:
				b.box(Vector3(x, 0.24, 0), Vector3(0.08, 0.48, 0.5), metal)
			b.box(Vector3(-0.2, 0.63, 0), Vector3(0.22, 0.12, 0.2), color)
			b.frustum(Vector3(0.24, 0.57, 0.05), 0.09, 0.07, 0.2, 6, Color("#e3b341"))
		"shrine":
			b.frustum(Vector3.ZERO, 0.46, 0.4, 0.14, 8, stone.lightened(0.3))
			b.frustum(Vector3(0, 0.14, 0), 0.14, 0.08, 0.62, 6, Color("#e9e4ff"))
			b.frustum(Vector3(0, 0.9, 0), 0.0, 0.18, 0.2, 4, color)
			b.frustum(Vector3(0, 1.1, 0), 0.18, 0.0, 0.26, 4, color)
		"vault":
			b.box(Vector3(0, 0.45, 0), Vector3(0.94, 0.9, 0.62), Color("#d8e2ee"))
			b.box(Vector3(0, 0.98, 0), Vector3(1.0, 0.16, 0.7), color)
			b.frustum(Vector3(0, 0.3, 0.34), 0.22, 0.22, 0.3, 8, color.darkened(0.2))
			b.frustum(Vector3(0, 1.06, 0), 0.16, 0.0, 0.34, 4, color.lightened(0.3))
		"gate":
			for x in [-0.55, 0.55]:
				b.frustum(Vector3(x, 0, 0), 0.19, 0.12, 1.7, 5, stone.lightened(0.15))
				b.frustum(Vector3(x, 1.7, 0), 0.12, 0.0, 0.3, 5, color)
			b.box(Vector3(0, 1.66, 0), Vector3(1.1, 0.16, 0.18), stone)
			b.box(Vector3(0, 0.8, 0), Vector3(0.82, 1.4, 0.05), color.lightened(0.2))
			b.box(Vector3(0, 0.8, 0.02), Vector3(0.45, 0.85, 0.05), color.lightened(0.55))
	return b.node()

static func prop(b: Builder, model: String, at: Vector3, color: Color, rng: RandomNumberGenerator) -> void:
	var s := rng.randf_range(0.75, 1.25)
	var turn := rng.randf_range(0.0, TAU)
	match model:
		"crystal_tree":
			b.frustum(at, 0.13 * s, 0.07 * s, 0.7 * s, 5, Color("#cdd3e8"), turn)
			b.frustum(at + Vector3(0, 0.55 * s, 0), 0.1 * s, 0.46 * s, 0.4 * s, 6, color.darkened(0.12), turn)
			b.frustum(at + Vector3(0, 0.95 * s, 0), 0.46 * s, 0.0, 0.62 * s, 6, color, turn)
		"spire":
			b.frustum(at, 0.4 * s, 0.14 * s, 1.0 * s, 5, color, turn)
			b.frustum(at + Vector3(0, 1.0 * s, 0), 0.14 * s, 0.0, 0.55 * s, 5, color.lightened(0.12), turn)
		"pod":
			b.frustum(at, 0.07 * s, 0.05 * s, 0.55 * s, 5, Color("#d8d0b0"), turn)
			b.frustum(at + Vector3(0, 0.5 * s, 0), 0.08 * s, 0.3 * s, 0.26 * s, 7, Color("#8b79b8"), turn)
			b.frustum(at + Vector3(0, 0.76 * s, 0), 0.3 * s, 0.02, 0.32 * s, 7, color, turn)

static func loot(item_id: String) -> MeshInstance3D:
	var b := Builder.new()
	var color := Color(DB.item(item_id).color)
	b.frustum(Vector3(0, 0.02, 0), 0.17, 0.03, 0.2, 4, color)
	b.box(Vector3(0.16, 0.05, 0.08), Vector3(0.1, 0.1, 0.1), color.darkened(0.2))
	return b.node()
