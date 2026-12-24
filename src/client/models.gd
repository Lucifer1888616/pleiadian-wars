class_name Models
extends RefCounted
## Every mesh in the game, built in code from flat-shaded, vertex-coloured
## solids with a small generated pixel texture. No imported art.

## Skin shades per species; the player's skin choice picks one.
const SPECIES_SKIN := {
	"pleiadian": ["#f4ded0", "#fbece2", "#e8d0cc", "#dce4f4", "#f0d8c0"],
	"amphibinoid": ["#5c7a4a", "#6f8f55", "#8a5a3c", "#3f6a5a", "#5a5a3a"],
	"mantid": ["#d8d8b0", "#efe9d2", "#a8c098", "#c0b088", "#98b0a0"],
	"machine": ["#8a909c", "#b8a878", "#5a6478", "#a87858", "#c0c8d0"],
	"emerald_kin": ["#3fae72", "#2f8f5c", "#56c488", "#1f7a50", "#7ad0a0"],
}

static var _material: StandardMaterial3D

static func material() -> StandardMaterial3D:
	if _material == null:
		var rng := RandomNumberGenerator.new()
		rng.seed = 2007
		var image := Image.create(32, 32, false, Image.FORMAT_RGB8)
		for x in 32:
			for y in 32:
				var v := rng.randf_range(0.82, 1.0) - (0.07 if (x / 4 + y / 4) % 5 == 0 else 0.0)
				image.set_pixel(x, y, Color(v, v, v))
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.albedo_texture = ImageTexture.create_from_image(image)
		_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_material.uv1_triplanar = true
		_material.uv1_scale = Vector3(1.4, 1.4, 1.4)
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
			# Baked ambient occlusion: things darken a little near the ground.
			st.set_color(shade.darkened(clampf(0.16 - v.y * 0.22, 0.0, 0.16)))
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

	## The seven-rayed emblem of Min-Hapi, upright and facing +Z.
	func emblem(at: Vector3, radius: float, color: Color) -> void:
		frustum(at + Vector3(0, -radius * 0.25, 0), radius * 0.3, radius * 0.3, radius * 0.5, 6, color)
		for i in 7:
			var a := TAU * i / 7.0
			var tip := at + Vector3(sin(a), cos(a), 0) * radius
			var side := Vector3(cos(a), -sin(a), 0) * radius * 0.13
			var back := Vector3(0, 0, radius * 0.2)
			var inside := (at + tip) / 2.0
			tri(at + side + back, at - side + back, tip + back * 0.5, color, inside - back)
			tri(at + side + back, tip + back * 0.5, at + side, color, inside)
			tri(at - side + back, tip + back * 0.5, at - side, color, inside)

	func node() -> MeshInstance3D:
		var m := MeshInstance3D.new()
		m.mesh = st.commit()
		m.material_override = Models.material()
		return m

# ------------------------------------------------------------------ people

static func _part(parent: Node3D, pivot: Vector3, part: String, build: Callable) -> Node3D:
	var holder := Node3D.new()
	holder.name = part
	holder.position = pivot
	var b := Builder.new()
	build.call(b)
	holder.add_child(b.node())
	parent.add_child(holder)
	return holder

static func _worn(equip: Dictionary, slot: String) -> Dictionary:
	return DB.item(equip[slot]) if equip.has(slot) else {}

## A figure facing +Z. Limbs are separate nodes so they can swing.
## look: a species or a creature kind. extra: hood, crown, staff, trim, robe.
static func character(look: String, colors: Dictionary, equip: Dictionary = {}, extra: Dictionary = {}) -> Node3D:
	match look:
		"wolf":
			return _wolf(Color(colors.get("skin", "#6a6a72")))
		"scarab":
			return _scarab(Color(colors.get("skin", "#1f6a6a")))
		"minhapi":
			return minhapi()
	var root := Node3D.new()
	var skin := Color(colors.get("skin", "#d8ad88"))
	var cloth := Color(colors.get("cloth", "#8a6a48"))
	var hair := Color(colors.get("hair", "#4a3426"))
	var eyes := Color(colors.get("eyes", "#3a2a1a"))
	var mantid := look == "mantid"
	var lizard := look == "amphibinoid"
	var bony := look == "skeleton"
	var tall: float = {"mantid": 1.14, "pleiadian": 1.08, "goblin": 0.85}.get(look, 1.0)
	var thin: float = {"mantid": 0.55, "amphibinoid": 1.2, "skeleton": 0.45, "machine": 1.15, "goblin": 0.9, "knight": 1.2}.get(look, 1.0)
	var hip: float = {"mantid": 0.78, "goblin": 0.48, "pleiadian": 0.72}.get(look, 0.66)
	var body := _worn(equip, "body")
	var legwear := _worn(equip, "legs")
	var gloves := _worn(equip, "hands")
	var boots := _worn(equip, "feet")
	# The plain starting tunic takes the colour the player chose.
	var chest := cloth if body.is_empty() or equip.body == "traveller_tunic" else Color(body.color)
	var leg_colour := cloth.darkened(0.3) if legwear.is_empty() or equip.legs == "traveller_hose" else Color(legwear.color)
	var plate: bool = body.get("kind", "") == "plate"
	var trim := Color(body.trim) if body.has("trim") else Color(extra.get("trim", "#00000000"))
	if bony:
		chest = skin
		leg_colour = skin
	for side in [-1, 1]:
		_part(root, Vector3(side * 0.12, hip, 0), "leg_l" if side < 0 else "leg_r", func(b: Builder):
			b.frustum(Vector3(0, -hip + 0.08, 0), 0.065 * thin, 0.1 * thin, hip - 0.08, 5, leg_colour)
			var boot := Color(boots.color) if not boots.is_empty() else leg_colour.darkened(0.35)
			b.box(Vector3(0, -hip + 0.06, 0.05), Vector3(0.16 * maxf(thin, 0.6), 0.12, 0.25), boot)
			if not boots.is_empty():
				b.frustum(Vector3(0, -hip + 0.11, 0), 0.095 * thin, 0.11 * thin, 0.15, 5, boot))
		_part(root, Vector3(side * 0.27 * clampf(thin, 0.8, 1.2), hip + 0.5 * tall, 0), "arm_l" if side < 0 else "arm_r", func(b: Builder):
			b.frustum(Vector3(0, -0.3, 0), 0.055 * thin, 0.085 * thin, 0.34, 5, chest.darkened(0.08))
			if plate:
				b.frustum(Vector3(side * 0.02, -0.02, 0), 0.12, 0.05, 0.12, 6, chest.lightened(0.12))
			var glove := Color(gloves.color) if not gloves.is_empty() else skin
			b.frustum(Vector3(0, -0.46, 0), 0.042 * thin, 0.055 * thin, 0.18, 5, skin)
			b.frustum(Vector3(0, -0.57, 0), 0.055 * maxf(thin, 0.6), 0.05 * maxf(thin, 0.6), 0.12, 5, glove)
			if side > 0 and equip.has("ring"):
				b.box(Vector3(0.05, -0.52, 0.03), Vector3(0.03, 0.03, 0.03), Color(DB.item(equip.ring).color))
			if side > 0 and equip.has("weapon"):
				_weapon(b, equip.weapon)
			if side > 0 and extra.has("staff"):
				var wood := Color("#6a4a2a")
				b.box(Vector3(0.02, -0.38, 0.1), Vector3(0.05, 1.45, 0.05), wood)
				b.emblem(Vector3(0.02, 0.44, 0.1), 0.13, Color(extra.staff))
			if side < 0 and equip.has("shield"):
				var sc := Color(DB.item(equip.shield).color)
				b.box(Vector3(-0.1, -0.42, 0.06), Vector3(0.05, 0.46, 0.36), sc)
				b.box(Vector3(-0.135, -0.42, 0.06), Vector3(0.03, 0.14, 0.12), Color("#e0b83a")))
	_part(root, Vector3(0, hip, 0), "torso", func(b: Builder):
		var neck := 0.54 * tall
		if bony:
			b.box(Vector3(0, neck * 0.5, 0), Vector3(0.07, neck, 0.07), skin.darkened(0.15))
			for i in 4:
				b.box(Vector3(0, 0.18 + i * 0.09, 0.02), Vector3(0.3 - i * 0.02, 0.04, 0.17), skin)
		else:
			b.frustum(Vector3(0, -0.04, 0), 0.19 * thin, 0.27 * thin, 0.58 * tall, 6, chest, 0.0, 0.62)
			b.box(Vector3(0, 0.02, 0), Vector3(0.38 * thin, 0.07, 0.24 * thin), chest.darkened(0.45))
		if trim.a > 0.0:
			b.box(Vector3(0, neck * 0.45, 0.16 * thin), Vector3(0.13, neck * 0.9, 0.03), trim)
			b.emblem(Vector3(0, neck * 0.62, 0.19 * thin), 0.09, trim.lightened(0.4))
		if extra.get("robe", false):
			b.frustum(Vector3(0, -hip + 0.1, 0), 0.31, 0.2, hip - 0.06, 8, cloth.darkened(0.12), 0.0, 0.75)
			b.frustum(Vector3(0, -hip + 0.1, 0), 0.32, 0.31, 0.06, 8, Color(extra.get("trim", "#d8b13c")), 0.0, 0.75)
		if equip.has("cape"):
			var cape := Color(DB.item(equip.cape).color)
			b.box(Vector3(0, neck * 0.1, -0.2 * thin), Vector3(0.44 * thin, neck * 1.55, 0.05), cape)
			b.box(Vector3(0, neck * 0.86, -0.14 * thin), Vector3(0.5 * thin, 0.09, 0.14), cape.darkened(0.2))
		if equip.has("neck"):
			b.box(Vector3(0, neck * 0.8, 0.18 * thin), Vector3(0.09, 0.09, 0.04), Color(DB.item(equip.neck).color))
		_head(b, look, neck, skin, hair, eyes, equip, extra))
	return root

static func _head(b: Builder, look: String, neck: float, skin: Color, hair: Color, eyes: Color, equip: Dictionary, extra: Dictionary) -> void:
	var helm := _worn(equip, "head")
	var covered := not helm.is_empty() or extra.has("hood")
	match look:
		"mantid":
			b.frustum(Vector3(0, neck, 0), 0.06, 0.05, 0.14, 5, skin)
			b.frustum(Vector3(0, neck + 0.12, 0.02), 0.07, 0.27, 0.3, 3, skin, PI / 2.0, 0.7)
			for x in [-0.14, 0.14]:
				b.frustum(Vector3(x, neck + 0.3, 0.14), 0.08, 0.03, 0.12, 5, Color("#141021"))
				b.frustum(Vector3(x * 0.5, neck + 0.4, 0.05), 0.012, 0.004, 0.24, 3, skin.darkened(0.3))
		"amphibinoid":
			b.frustum(Vector3(0, neck, 0.02), 0.17, 0.15, 0.24, 6, skin, 0.0, 0.85)
			b.box(Vector3(0, neck + 0.09, 0.19), Vector3(0.19, 0.11, 0.18), skin.darkened(0.08))
			for x in [-0.09, 0.09]:
				b.box(Vector3(x, neck + 0.18, 0.14), Vector3(0.05, 0.045, 0.04), Color("#ffb020"))
			if not covered:
				for i in 3:
					b.frustum(Vector3(0, neck + 0.2, -0.02 - i * 0.07), 0.035, 0.0, 0.12 - i * 0.02, 4, skin.darkened(0.3))
			b.frustum(Vector3(0, -0.14, -0.2), 0.11, 0.07, 0.16, 5, skin)
			b.box(Vector3(0, -0.2, -0.38), Vector3(0.09, 0.09, 0.34), skin.darkened(0.1))
		"machine":
			b.box(Vector3(0, neck + 0.16, 0), Vector3(0.27, 0.26, 0.25), skin)
			b.box(Vector3(0, neck + 0.18, 0.13), Vector3(0.2, 0.06, 0.02), Color("#7fe8ff"))
			b.frustum(Vector3(0, neck + 0.29, 0), 0.03, 0.01, 0.12, 4, Color("#d8a83a"))
		"skeleton":
			b.box(Vector3(0, neck + 0.16, 0), Vector3(0.22, 0.2, 0.22), skin)
			b.box(Vector3(0, neck + 0.04, 0.03), Vector3(0.15, 0.07, 0.15), skin.darkened(0.1))
			for x in [-0.055, 0.055]:
				b.box(Vector3(x, neck + 0.18, 0.11), Vector3(0.06, 0.06, 0.02), Color("#120c10"))
		_:
			b.frustum(Vector3(0, neck, 0), 0.11, 0.145, 0.13, 6, skin)
			b.frustum(Vector3(0, neck + 0.13, 0), 0.145, 0.1, 0.14, 6, skin)
			var iris := Color("#ffcf3a") if look == "goblin" else (Color("#3d5bd8") if look == "pleiadian" else eyes)
			for x in [-0.055, 0.055]:
				b.box(Vector3(x, neck + 0.14, 0.135), Vector3(0.035, 0.028, 0.02), iris)
			if look == "goblin":
				for x in [-0.2, 0.2]:
					b.box(Vector3(x, neck + 0.14, 0), Vector3(0.14, 0.07, 0.03), skin.darkened(0.1))
				b.box(Vector3(0, neck + 0.1, 0.17), Vector3(0.05, 0.05, 0.08), skin.darkened(0.15))
			elif not covered:
				b.frustum(Vector3(0, neck + 0.21, -0.02), 0.165, 0.07, 0.11, 6, hair)
				b.box(Vector3(0, neck + 0.07, -0.13), Vector3(0.24, 0.27 if look == "pleiadian" else 0.2, 0.07), hair)
	if not helm.is_empty():
		var colour := Color(helm.color)
		if helm.get("kind", "") == "cloth":
			_hood(b, neck, colour)
		else:
			b.frustum(Vector3(0, neck + 0.19, 0), 0.18, 0.1, 0.16, 6, colour)
			b.box(Vector3(0, neck + 0.19, 0.15), Vector3(0.28, 0.035, 0.04), colour.darkened(0.25))
			b.box(Vector3(0, neck + 0.12, 0.155), Vector3(0.04, 0.14, 0.03), colour)
			b.box(Vector3(0, neck + 0.37, 0), Vector3(0.035, 0.07, 0.26), Color(helm.get("trim", "#%s" % colour.lightened(0.3).to_html(false))))
	elif extra.has("hood"):
		_hood(b, neck, Color(extra.hood))
	if extra.has("crown"):
		var gold := Color("#f2c84a")
		b.frustum(Vector3(0, neck + 0.27, 0), 0.155, 0.17, 0.07, 8, gold)
		for i in 7:
			var a := TAU * i / 7.0
			b.frustum(Vector3(sin(a) * 0.14, neck + 0.33, cos(a) * 0.14), 0.035, 0.0, 0.09, 4, gold)
		b.box(Vector3(0, neck + 0.31, 0.17), Vector3(0.05, 0.05, 0.03), Color(extra.crown))

static func _hood(b: Builder, neck: float, colour: Color) -> void:
	b.frustum(Vector3(0, neck + 0.22, -0.02), 0.19, 0.04, 0.15, 7, colour)
	b.box(Vector3(0, neck + 0.1, -0.15), Vector3(0.32, 0.34, 0.07), colour.darkened(0.1))
	for x in [-0.16, 0.16]:
		b.box(Vector3(x, neck + 0.12, -0.02), Vector3(0.05, 0.28, 0.22), colour)

static func _weapon(b: Builder, id: String) -> void:
	var def := DB.item(id)
	var c := Color(def.color)
	var wood := Color("#6a4a2a")
	var grip := Color("#3a2c22")
	var family: String = def.get("family", "shortsword")
	var y := -0.54
	match family:
		"dagger", "shortsword", "longsword", "bastard", "greatsword":
			var length: float = {"dagger": 0.24, "shortsword": 0.44, "longsword": 0.68, "bastard": 0.78, "greatsword": 0.95}[family]
			var width: float = 0.11 if family == "greatsword" else 0.07
			b.box(Vector3(0, y, 0.02), Vector3(0.05, 0.05, 0.14), grip)
			b.box(Vector3(0, y, 0.1), Vector3(0.05, 0.22, 0.04), Color("#e0b83a"))
			b.box(Vector3(0, y, 0.12 + length / 2.0), Vector3(0.035, width, length), c)
			b.box(Vector3(0, y, 0.14 + length), Vector3(0.03, width * 0.5, 0.06), c.lightened(0.2))
		"scimitar", "khopesh":
			b.box(Vector3(0, y, 0.02), Vector3(0.05, 0.05, 0.16), grip)
			b.box(Vector3(0, y, 0.26), Vector3(0.035, 0.07, 0.3), c)
			b.box(Vector3(0, y + (0.08 if family == "khopesh" else 0.04), 0.5), Vector3(0.035, 0.09, 0.22), c)
			b.box(Vector3(0, y + (0.03 if family == "khopesh" else 0.1), 0.66), Vector3(0.035, 0.08, 0.14), c.lightened(0.15))
		"battleaxe", "warhammer", "mace":
			var reach := 0.42 if family == "mace" else 0.66
			b.box(Vector3(0, y, reach / 2.0), Vector3(0.05, 0.05, reach), wood)
			if family == "battleaxe":
				for side in [-1, 1]:
					b.box(Vector3(0, y + side * 0.12, reach - 0.06), Vector3(0.035, 0.18, 0.2), c)
			elif family == "warhammer":
				b.box(Vector3(0, y, reach), Vector3(0.16, 0.32, 0.17), c)
			else:
				b.frustum(Vector3(0, y - 0.1, reach), 0.06, 0.11, 0.1, 6, c)
				b.frustum(Vector3(0, y, reach), 0.11, 0.06, 0.1, 6, c)
		"spear", "halberd", "glaive":
			b.box(Vector3(0, y, 0.34), Vector3(0.045, 0.045, 1.35), wood)
			b.box(Vector3(0, y, 1.11), Vector3(0.035, 0.09, 0.2), c)
			if family == "halberd":
				b.box(Vector3(0, y + 0.12, 0.93), Vector3(0.035, 0.2, 0.18), c)
			elif family == "glaive":
				b.box(Vector3(0, y + 0.05, 1.0), Vector3(0.035, 0.13, 0.42), c)
		"shortbow", "longbow", "crossbow":
			if family == "crossbow":
				b.box(Vector3(0, y, 0.2), Vector3(0.07, 0.07, 0.46), wood)
				b.box(Vector3(0, y, 0.4), Vector3(0.6, 0.035, 0.05), c)
			else:
				var half := 0.62 if family == "longbow" else 0.45
				b.box(Vector3(0, y, 0.16), Vector3(0.045, half, 0.045), c)
				for side in [-1, 1]:
					b.box(Vector3(0, y + side * (half / 2.0 + 0.08), 0.1), Vector3(0.035, 0.2, 0.035), c.darkened(0.15))
				b.box(Vector3(0, y, 0.06), Vector3(0.008, half + 0.34, 0.008), Color("#e8e0d0"))
		_:  # staves and sceptres
			b.box(Vector3(0, y + 0.1, 0.1), Vector3(0.05, 1.15, 0.05), wood)
			if family == "scepter":
				b.frustum(Vector3(0, y + 0.66, 0.1), 0.0, 0.09, 0.1, 5, c)
				b.frustum(Vector3(0, y + 0.76, 0.1), 0.09, 0.0, 0.14, 5, c.lightened(0.25))

static func _wolf(fur: Color) -> Node3D:
	var root := Node3D.new()
	_part(root, Vector3(0, 0.42, 0), "torso", func(b: Builder):
		b.box(Vector3(0, 0.02, -0.05), Vector3(0.34, 0.3, 0.72), fur)
		b.box(Vector3(0, 0.2, 0.4), Vector3(0.26, 0.26, 0.26), fur.lightened(0.08))
		b.box(Vector3(0, 0.15, 0.6), Vector3(0.13, 0.11, 0.2), fur.darkened(0.15))
		for x in [-0.09, 0.09]:
			b.frustum(Vector3(x, 0.32, 0.36), 0.05, 0.0, 0.13, 4, fur.darkened(0.2))
			b.box(Vector3(x * 0.8, 0.23, 0.54), Vector3(0.04, 0.035, 0.02), Color("#ffcf3a"))
		b.box(Vector3(0, 0.12, -0.5), Vector3(0.11, 0.11, 0.34), fur.darkened(0.1)))
	for leg in [["leg_l", -0.13, 0.24], ["leg_r", 0.13, 0.24], ["arm_l", -0.13, -0.32], ["arm_r", 0.13, -0.32]]:
		_part(root, Vector3(leg[1], 0.36, leg[2]), leg[0], func(b: Builder):
			b.frustum(Vector3(0, -0.36, 0), 0.04, 0.07, 0.38, 5, fur.darkened(0.25)))
	return root

static func _scarab(shell: Color) -> Node3D:
	var root := Node3D.new()
	_part(root, Vector3(0, 0.26, 0), "torso", func(b: Builder):
		b.frustum(Vector3(0, -0.06, 0), 0.42, 0.22, 0.3, 8, shell, 0.0, 1.2)
		b.box(Vector3(0, 0.25, 0), Vector3(0.03, 0.02, 0.8), Color("#e0b83a"))
		b.box(Vector3(0, 0.04, 0.55), Vector3(0.26, 0.16, 0.2), shell.darkened(0.3))
		for x in [-0.1, 0.1]:
			b.box(Vector3(x, 0.08, 0.72), Vector3(0.04, 0.04, 0.2), Color("#c8b060")))
	for leg in [["leg_l", -0.36, 0.22], ["leg_r", 0.36, 0.22], ["arm_l", -0.36, -0.24], ["arm_r", 0.36, -0.24]]:
		_part(root, Vector3(leg[1], 0.2, leg[2]), leg[0], func(b: Builder):
			b.box(Vector3(leg[1] * 0.25, -0.09, 0), Vector3(0.22, 0.05, 0.07), shell.darkened(0.45)))
	return root

# ---------------------------------------------------------------- Min-Hapi

## Deep emerald, seven arms (three matched pairs and one at the centre), long
## black hair, golden eyes lined in kohl, Atef crown, white linen, broad collar.
## Each arm is its own node, arm_0 to arm_6.
static func minhapi() -> Node3D:
	var root := Node3D.new()
	var skin := Color("#0f8a55")
	var linen := Color("#f4f1e4")
	var gold := Color("#f2c84a")
	var lapis := Color("#2a4fb8")
	var turquoise := Color("#2fc4b8")
	var black := Color("#0c0a10")
	_part(root, Vector3.ZERO, "torso", func(b: Builder):
		for x in [-0.1, 0.1]:
			b.frustum(Vector3(x, 0.02, 0), 0.055, 0.085, 0.62, 6, skin)
			b.box(Vector3(x, 0.03, 0.05), Vector3(0.12, 0.06, 0.2), skin.darkened(0.15))
			b.frustum(Vector3(x, 0.1, 0), 0.075, 0.075, 0.05, 6, gold)
		# linen over the pelvis, with a long ceremonial panel
		b.frustum(Vector3(0, 0.56, 0), 0.25, 0.17, 0.3, 8, linen, 0.0, 0.7)
		b.box(Vector3(0, 0.45, 0.17), Vector3(0.13, 0.55, 0.025), linen)
		b.box(Vector3(0, 0.84, 0), Vector3(0.37, 0.06, 0.26), gold)
		b.box(Vector3(0, 0.84, 0.14), Vector3(0.09, 0.09, 0.02), turquoise)
		# waist and a linen covering over the chest
		b.frustum(Vector3(0, 0.86, 0), 0.14, 0.17, 0.2, 8, skin, 0.0, 0.7)
		b.frustum(Vector3(0, 1.05, 0), 0.18, 0.22, 0.34, 8, linen, 0.0, 0.66)
		# broad collar in three rings
		b.frustum(Vector3(0, 1.36, 0), 0.25, 0.2, 0.04, 10, lapis, 0.0, 0.75)
		b.frustum(Vector3(0, 1.39, 0), 0.2, 0.15, 0.04, 10, turquoise, 0.0, 0.75)
		b.frustum(Vector3(0, 1.42, 0), 0.15, 0.09, 0.04, 10, gold, 0.0, 0.75)
		# head, face and hair
		b.frustum(Vector3(0, 1.44, 0), 0.065, 0.06, 0.08, 8, skin)
		b.frustum(Vector3(0, 1.51, 0), 0.095, 0.14, 0.12, 8, skin)
		b.frustum(Vector3(0, 1.63, 0), 0.14, 0.12, 0.13, 8, skin)
		for x in [-0.055, 0.055]:
			b.box(Vector3(x, 1.65, 0.125), Vector3(0.05, 0.026, 0.02), Color("#ffd23a"))
			b.box(Vector3(x, 1.668, 0.128), Vector3(0.07, 0.01, 0.02), black)
			b.box(Vector3(x * 1.75, 1.648, 0.115), Vector3(0.04, 0.009, 0.02), black)
		b.box(Vector3(0, 1.57, 0.135), Vector3(0.06, 0.018, 0.02), Color("#0a5a38"))
		b.box(Vector3(0, 1.45, -0.13), Vector3(0.3, 0.62, 0.08), black)
		for x in [-0.155, 0.155]:
			b.box(Vector3(x, 1.48, -0.01), Vector3(0.055, 0.52, 0.17), black)
		# Atef crown: white centre, two feathers, golden band and disc
		b.frustum(Vector3(0, 1.75, 0), 0.14, 0.12, 0.05, 10, gold)
		b.frustum(Vector3(0, 1.8, 0), 0.1, 0.035, 0.36, 8, linen)
		b.frustum(Vector3(0, 2.16, 0), 0.05, 0.02, 0.07, 8, gold)
		for x in [-0.13, 0.13]:
			b.box(Vector3(x, 1.97, -0.01), Vector3(0.085, 0.38, 0.03), gold)
			b.box(Vector3(x * 1.12, 2.19, -0.01), Vector3(0.065, 0.1, 0.03), turquoise)
		b.box(Vector3(0, 1.8, 0.14), Vector3(0.05, 0.08, 0.04), lapis))
	# Three pairs fanned high, middle and low; the seventh reaches forward.
	var poses := [[-1, 1.3, 2.35], [1, 1.3, 2.35], [-1, 1.24, 1.6], [1, 1.24, 1.6], [-1, 1.16, 0.75], [1, 1.16, 0.75]]
	for i in 6:
		var side: float = poses[i][0]
		var angle: float = poses[i][2]  # from hanging straight down
		var arm := _part(root, Vector3(side * 0.19, poses[i][1], -0.02 * (i / 2)), "arm_%d" % i, func(b: Builder):
			b.frustum(Vector3(0, -0.3, 0), 0.04, 0.062, 0.31, 6, skin)
			b.frustum(Vector3(0, -0.56, 0), 0.03, 0.04, 0.27, 6, skin)
			b.frustum(Vector3(0, -0.34, 0), 0.05, 0.05, 0.05, 6, gold)
			b.frustum(Vector3(0, -0.55, 0), 0.04, 0.04, 0.045, 6, gold)
			b.box(Vector3(0, -0.62, 0), Vector3(0.075, 0.11, 0.045), skin.lightened(0.06)))
		arm.rotation.z = side * angle
	var central := _part(root, Vector3(0, 1.12, 0.14), "arm_6", func(b: Builder):
		b.frustum(Vector3(0, -0.24, 0), 0.04, 0.055, 0.25, 6, skin)
		b.frustum(Vector3(0, -0.46, 0), 0.03, 0.04, 0.23, 6, skin)
		b.frustum(Vector3(0, -0.45, 0), 0.042, 0.042, 0.045, 6, gold)
		b.box(Vector3(0, -0.5, 0), Vector3(0.08, 0.11, 0.05), skin.lightened(0.06)))
	central.rotation.x = -1.25
	_part(root, Vector3(0, 0.0, 0), "staff", func(b: Builder):
		b.box(Vector3(0, 0.66, 0.62), Vector3(0.035, 1.3, 0.035), gold)
		b.emblem(Vector3(0, 1.42, 0.61), 0.14, gold)
		b.box(Vector3(0, 0.04, 0.62), Vector3(0.14, 0.05, 0.1), turquoise))
	return root

# ----------------------------------------------------------------- objects

static func object(model: String, color: Color, spent: bool = false) -> MeshInstance3D:
	var b := Builder.new()
	var stone := Color("#8a8478")
	var wood := Color("#7a5636")
	var iron := Color("#4a4e58")
	match model:
		"rock":
			b.frustum(Vector3.ZERO, 0.46, 0.22, 0.48, 6, stone)
			b.frustum(Vector3(0.2, 0, 0.14), 0.24, 0.08, 0.3, 5, stone.darkened(0.15))
			if not spent:
				for p in [Vector3(0, 0.42, 0), Vector3(-0.22, 0.22, 0.18), Vector3(0.24, 0.24, 0.16)]:
					b.frustum(p, 0.11, 0.02, 0.15, 4, color.lightened(0.15))
		"crystal":
			b.frustum(Vector3.ZERO, 0.4, 0.3, 0.12, 6, stone)
			if not spent:
				for p in [[0.0, 0.0, 1.0], [-0.22, 0.12, 0.6], [0.22, -0.08, 0.72]]:
					b.frustum(Vector3(p[0], 0.1, p[1]), 0.12 * p[2], 0.14 * p[2], 0.55 * p[2], 5, color)
					b.frustum(Vector3(p[0], 0.1 + 0.55 * p[2], p[1]), 0.14 * p[2], 0.0, 0.25 * p[2], 5, color.lightened(0.3))
		"pool", "spring":
			b.frustum(Vector3(0, -0.02, 0), 0.5, 0.48, 0.06, 8, Color("#3f7fae"))
			for p in [Vector3(-0.15, 0.04, 0.1), Vector3(0.18, 0.04, -0.12), Vector3(0.05, 0.04, 0.2)]:
				b.frustum(p, 0.08, 0.0, 0.07, 3, color)
			if model == "spring":
				for i in 7:
					b.frustum(Vector3(sin(TAU * i / 7.0) * 0.52, 0, cos(TAU * i / 7.0) * 0.52), 0.11, 0.07, 0.16, 5, stone.lightened(0.2))
		"oak", "yew":
			b.frustum(Vector3.ZERO, 0.17, 0.11, 0.7 if not spent else 0.22, 6, wood)
			if not spent:
				var high := 1.25 if model == "yew" else 1.0
				b.frustum(Vector3(0, 0.6, 0), 0.25, 0.62, 0.4 * high, 7, color.darkened(0.1))
				b.frustum(Vector3(0, 0.6 + 0.4 * high, 0), 0.62, 0.1, 0.6 * high, 7, color)
		"deer":
			if not spent:
				b.box(Vector3(0, 0.45, 0), Vector3(0.24, 0.26, 0.55), color)
				b.box(Vector3(0, 0.68, 0.3), Vector3(0.14, 0.26, 0.14), color)
				b.box(Vector3(0, 0.82, 0.38), Vector3(0.15, 0.14, 0.24), color.lightened(0.1))
				for x in [-0.08, 0.08]:
					b.box(Vector3(x, 1.0, 0.33), Vector3(0.03, 0.22, 0.03), Color("#d8ccb0"))
					for z in [-0.2, 0.2]:
						b.box(Vector3(x, 0.17, z), Vector3(0.05, 0.34, 0.05), color.darkened(0.2))
			b.box(Vector3(0.1, 0.02, -0.3), Vector3(0.1, 0.03, 0.12), Color("#5a4a3a"))
		"crop", "herb":
			b.box(Vector3(0, 0.03, 0), Vector3(0.94, 0.06, 0.94), Color("#6a4a30"))
			if not spent:
				for x in [-0.26, 0.0, 0.26]:
					for z in [-0.26, 0.0, 0.26]:
						if model == "crop":
							b.box(Vector3(x, 0.24, z), Vector3(0.04, 0.38, 0.04), Color("#8a9a40"))
							b.frustum(Vector3(x, 0.4, z), 0.06, 0.02, 0.16, 4, color)
						else:
							b.frustum(Vector3(x, 0.05, z), 0.03, 0.13, 0.17, 5, color)
		"ruin":
			b.box(Vector3(0, 0.07, 0), Vector3(0.86, 0.14, 0.86), color.darkened(0.35))
			b.frustum(Vector3(-0.26, 0.14, -0.22), 0.12, 0.1, 0.7, 6, color)
			b.frustum(Vector3(0.24, 0.14, -0.2), 0.12, 0.11, 0.34, 6, color)
			if not spent:
				b.box(Vector3(0.08, 0.2, 0.2), Vector3(0.34, 0.12, 0.2), color.lightened(0.15))
		"obelisk":
			b.box(Vector3(0, 0.08, 0), Vector3(0.6, 0.16, 0.6), color.darkened(0.3))
			b.frustum(Vector3(0, 0.16, 0), 0.24, 0.16, 0.9, 4, color, PI / 4.0)
			b.frustum(Vector3(0, 1.06, 0), 0.16, 0.0, 0.18, 4, Color("#f2c84a"), PI / 4.0)
			for i in 3:
				b.box(Vector3(0, 0.4 + i * 0.2, 0.17 - i * 0.012), Vector3(0.14, 0.04, 0.02), color.darkened(0.55))
		"chest":
			b.box(Vector3(0, 0.2, 0), Vector3(0.68, 0.36, 0.46), color)
			b.box(Vector3(0, 0.44 if not spent else 0.6, 0 if not spent else -0.24), Vector3(0.72, 0.14, 0.5), color.darkened(0.25))
			b.box(Vector3(0, 0.28, 0.24), Vector3(0.12, 0.14, 0.04), Color("#e3b341"))
		"vault":
			b.box(Vector3(0, 0.3, 0), Vector3(0.9, 0.56, 0.6), wood)
			b.box(Vector3(0, 0.66, 0), Vector3(0.96, 0.18, 0.66), wood.darkened(0.2))
			for x in [-0.3, 0.3]:
				b.box(Vector3(x, 0.38, 0), Vector3(0.09, 0.78, 0.7), color)
			b.emblem(Vector3(0, 0.4, 0.33), 0.14, color)
		"furnace":
			b.frustum(Vector3.ZERO, 0.5, 0.4, 0.85, 8, stone)
			b.box(Vector3(0, 0.3, 0.4), Vector3(0.34, 0.3, 0.12), Color("#1a1210"))
			b.box(Vector3(0, 0.22, 0.45), Vector3(0.26, 0.1, 0.06), color)
			b.frustum(Vector3(0, 0.85, 0), 0.22, 0.14, 0.45, 6, stone.darkened(0.2))
		"anvil":
			b.frustum(Vector3.ZERO, 0.24, 0.2, 0.3, 8, wood)
			b.box(Vector3(0, 0.36, 0), Vector3(0.18, 0.12, 0.24), iron)
			b.box(Vector3(0, 0.49, 0), Vector3(0.26, 0.14, 0.6), color)
			b.frustum(Vector3(0, 0.45, 0.38), 0.08, 0.02, 0.09, 4, color)
		"range":
			b.box(Vector3(0, 0.25, 0), Vector3(0.9, 0.5, 0.6), color)
			b.box(Vector3(0, 0.53, 0), Vector3(0.96, 0.08, 0.66), iron)
			b.frustum(Vector3(-0.2, 0.57, 0), 0.14, 0.17, 0.14, 8, iron.darkened(0.3))
			b.frustum(Vector3(0.22, 0.57, 0), 0.09, 0.0, 0.2, 4, Color("#ffb13c"))
		"bench", "site":
			if model == "site":
				for p in [Vector3(-0.2, 0.08, 0.1), Vector3(0.22, 0.12, -0.14), Vector3(0.05, 0.06, 0.3)]:
					b.box(p, Vector3(0.34, p.y * 2.0, 0.26), color)
				b.box(Vector3(0, 0.3, -0.05), Vector3(0.7, 0.07, 0.1), wood)
			else:
				b.box(Vector3(0, 0.52, 0), Vector3(0.94, 0.1, 0.6), color)
				for x in [-0.4, 0.4]:
					b.box(Vector3(x, 0.24, 0), Vector3(0.08, 0.48, 0.5), wood.darkened(0.2))
				b.box(Vector3(-0.2, 0.63, 0), Vector3(0.22, 0.12, 0.2), iron)
		"loom":
			for x in [-0.4, 0.4]:
				b.box(Vector3(x, 0.55, 0), Vector3(0.08, 1.1, 0.1), wood)
			b.box(Vector3(0, 1.06, 0), Vector3(0.9, 0.08, 0.12), wood)
			b.box(Vector3(0, 0.6, 0), Vector3(0.7, 0.72, 0.03), color.lightened(0.35))
			b.box(Vector3(0, 0.34, 0.02), Vector3(0.7, 0.18, 0.04), Color("#2f7a52"))
		"cauldron":
			b.frustum(Vector3(0, 0.06, 0), 0.24, 0.4, 0.3, 8, color)
			b.frustum(Vector3(0, 0.36, 0), 0.4, 0.34, 0.14, 8, color)
			b.frustum(Vector3(0, 0.47, 0), 0.3, 0.3, 0.04, 8, Color("#5fe08a"))
			b.frustum(Vector3(0, 0, 0), 0.3, 0.1, 0.08, 5, Color("#ff8a3a"))
		"altar", "prayer":
			b.box(Vector3(0, 0.1, 0), Vector3(0.96, 0.2, 0.7), stone.lightened(0.35))
			b.box(Vector3(0, 0.42, 0), Vector3(0.7, 0.44, 0.46), Color("#eae4d0"))
			b.box(Vector3(0, 0.68, 0), Vector3(0.86, 0.09, 0.6), color)
			if model == "prayer":
				b.emblem(Vector3(0, 1.06, 0), 0.3, Color("#f2c84a"))
				for x in [-0.32, 0.32]:
					b.frustum(Vector3(x, 0.72, 0.1), 0.04, 0.04, 0.22, 6, Color("#f4f1e4"))
					b.frustum(Vector3(x, 0.94, 0.1), 0.035, 0.0, 0.1, 4, Color("#ffd23a"))
			else:
				b.frustum(Vector3(0, 0.73, 0), 0.0, 0.14, 0.18, 4, color.lightened(0.3))
				b.frustum(Vector3(0, 0.91, 0), 0.14, 0.0, 0.22, 4, color.lightened(0.3))
		"shrine_wisdom", "shrine_sovereignty", "shrine_compassion", "shrine_discernment", "shrine_courage", "shrine_regeneration", "shrine_liberation":
			b.frustum(Vector3.ZERO, 0.46, 0.4, 0.14, 7, stone.lightened(0.35))
			b.frustum(Vector3(0, 0.14, 0), 0.16, 0.1, 0.7, 7, Color("#eae4d0"))
			_symbol(b, model.trim_prefix("shrine_"), Vector3(0, 1.1, 0))
		"lectern":
			b.frustum(Vector3.ZERO, 0.28, 0.22, 0.1, 6, stone)
			b.box(Vector3(0, 0.42, 0), Vector3(0.14, 0.66, 0.14), wood)
			b.box(Vector3(0, 0.8, 0), Vector3(0.6, 0.07, 0.42), wood.darkened(0.2))
			for x in [-0.14, 0.14]:
				b.box(Vector3(x, 0.855, 0), Vector3(0.26, 0.04, 0.34), color)
				for i in 3:
					b.box(Vector3(x, 0.878, -0.09 + i * 0.09), Vector3(0.19, 0.008, 0.025), Color("#4a3a2a"))
		"offering":
			b.box(Vector3(0, 0.45, 0), Vector3(0.9, 0.08, 0.55), wood)
			for x in [-0.36, 0.36]:
				b.box(Vector3(x, 0.21, 0), Vector3(0.1, 0.42, 0.4), wood.darkened(0.25))
			b.box(Vector3(0, 0.5, 0), Vector3(0.94, 0.015, 0.3), Color("#1f8a5e"))
			b.frustum(Vector3(-0.22, 0.5, 0), 0.1, 0.16, 0.08, 8, color)
			b.frustum(Vector3(0.2, 0.5, 0.05), 0.09, 0.06, 0.12, 6, Color("#d8a060"))
		"cage":
			b.box(Vector3(0, 0.04, 0), Vector3(0.86, 0.08, 0.86), wood.darkened(0.3))
			b.box(Vector3(0, 1.16, 0), Vector3(0.86, 0.08, 0.86), color)
			for x in [-0.39, -0.13, 0.13, 0.39]:
				for z in [-0.39, 0.39]:
					b.box(Vector3(x, 0.6, z), Vector3(0.05, 1.1, 0.05), color)
					b.box(Vector3(z, 0.6, x), Vector3(0.05, 1.1, 0.05), color)
			b.box(Vector3(0, 0.6, 0.43), Vector3(0.14, 0.16, 0.05), Color("#d8a83a"))
		"face":
			b.box(Vector3(0, 0.1, 0), Vector3(0.8, 0.2, 0.8), Color("#3a3038"))
			b.frustum(Vector3(0, 0.2, 0), 0.34, 0.26, 1.5, 4, Color("#17121c"), PI / 4.0)
			b.box(Vector3(0, 1.3, 0.22), Vector3(0.24, 0.06, 0.04), color)
			for x in [-0.09, 0.09]:
				b.box(Vector3(x, 1.12, 0.23), Vector3(0.07, 0.07, 0.04), color)
			b.box(Vector3(0, 0.86, 0.245), Vector3(0.06, 0.22, 0.03), color)
			b.frustum(Vector3(0, 1.7, 0), 0.26, 0.0, 0.34, 4, Color("#2a1c30"), PI / 4.0)
		"waypost":
			for x in [-0.55, 0.55]:
				b.box(Vector3(x, 0.75, 0), Vector3(0.18, 1.5, 0.18), wood)
				b.frustum(Vector3(x, 1.5, 0), 0.15, 0.0, 0.2, 4, color)
			b.box(Vector3(0, 1.34, 0), Vector3(1.3, 0.22, 0.1), wood.darkened(0.2))
			b.emblem(Vector3(0, 1.34, 0.07), 0.1, color)
			b.box(Vector3(0, 0.9, 0), Vector3(0.7, 0.45, 0.06), Color("#1f8a5e"))
		"beam":
			for x in [-0.4, 0.4]:
				b.box(Vector3(x, 0.14, 0), Vector3(0.14, 0.28, 0.2), wood.darkened(0.2))
			b.box(Vector3(0, 0.33, 0), Vector3(1.0, 0.09, 0.16), color)
		"den":
			for i in 5:
				b.box(Vector3(-0.3 + i * 0.15, 0.015, -0.3 + i * 0.14 + (0.08 if i % 2 else -0.08)), Vector3(0.11, 0.03, 0.14), color.darkened(0.4))
			b.frustum(Vector3(0.28, 0, -0.26), 0.2, 0.08, 0.18, 6, stone.darkened(0.2))
		"rift":
			b.frustum(Vector3(0, 0.3, 0), 0.0, 0.3, 0.6, 4, color)
			b.frustum(Vector3(0, 0.9, 0), 0.3, 0.0, 0.6, 4, color.lightened(0.35))
			for i in 4:
				b.box(Vector3(sin(i * 1.7) * 0.42, 0.5 + i * 0.22, cos(i * 1.7) * 0.42), Vector3(0.08, 0.08, 0.08), color.lightened(0.5))
	return b.node()

## Each arm's ceremonial symbol, crowning its shrine.
static func _symbol(b: Builder, arm: String, at: Vector3) -> void:
	var gold := Color("#f2c84a")
	match arm:
		"wisdom":  # a lamp
			b.frustum(at + Vector3(0, -0.14, 0), 0.08, 0.2, 0.14, 7, gold)
			b.frustum(at, 0.08, 0.0, 0.3, 5, Color("#ffd23a"))
		"sovereignty":  # an unbroken ring around a standing point
			for i in 10:
				b.box(at + Vector3(sin(TAU * i / 10.0) * 0.24, cos(TAU * i / 10.0) * 0.24, 0), Vector3(0.1, 0.1, 0.07), Color("#8a5ad0"))
			b.frustum(at + Vector3(0, -0.1, 0), 0.07, 0.0, 0.22, 4, gold)
		"compassion":  # an open hand
			var rose := Color("#f0a8b8")
			b.box(at + Vector3(0, -0.04, 0), Vector3(0.26, 0.2, 0.07), rose)
			for i in 4:
				b.box(at + Vector3(-0.098 + i * 0.065, 0.14, 0), Vector3(0.05, 0.17, 0.06), rose)
			b.box(at + Vector3(-0.19, 0.01, 0), Vector3(0.11, 0.06, 0.06), rose)
		"discernment":  # an eye
			b.box(at, Vector3(0.46, 0.04, 0.06), Color("#141021"))
			b.frustum(at, 0.22, 0.0, 0.14, 4, Color("#f4f1e4"), 0.0, 0.3)
			b.frustum(at + Vector3(0, -0.14, 0), 0.0, 0.22, 0.14, 4, Color("#f4f1e4"), 0.0, 0.3)
			b.box(at + Vector3(0, 0, 0.06), Vector3(0.09, 0.11, 0.05), Color("#2a7fd8"))
		"courage":  # a shield
			b.box(at + Vector3(0, 0.05, 0), Vector3(0.36, 0.24, 0.07), Color("#c8442a"))
			b.frustum(at + Vector3(0, -0.22, 0), 0.0, 0.25, 0.15, 4, Color("#c8442a"), PI / 4.0, 0.2)
			b.emblem(at + Vector3(0, 0.05, 0.05), 0.09, gold)
		"regeneration":  # a sprout
			b.box(at + Vector3(0, -0.02, 0), Vector3(0.05, 0.4, 0.05), Color("#3f8a42"))
			for x in [-0.12, 0.12]:
				b.box(at + Vector3(x, 0.08 + x * 0.35, 0), Vector3(0.2, 0.09, 0.05), Color("#5fd07a"))
			b.frustum(at + Vector3(0, 0.18, 0), 0.07, 0.0, 0.14, 5, Color("#8dffc0"))
		"liberation":  # a ring with its lower arc broken open
			for i in 12:
				if i in [5, 6, 7]:
					continue
				b.box(at + Vector3(sin(TAU * i / 12.0) * 0.24, cos(TAU * i / 12.0) * 0.24, 0), Vector3(0.09, 0.09, 0.07), Color("#f4f4ff"))
			b.frustum(at + Vector3(0, -0.34, 0), 0.0, 0.07, 0.12, 4, gold)

# ------------------------------------------------------------- architecture

## Buildings and monuments, added to the region's single static mesh.
static func structure(b: Builder, kind: String, at: Vector3) -> void:
	var stone := Color("#a8a69c")
	var timber := Color("#5a3e28")
	match kind:
		"house":
			b.box(at + Vector3(0, 0.12, 0), Vector3(2.9, 0.24, 2.9), Color("#77746c"))
			b.box(at + Vector3(0, 0.9, 0), Vector3(2.7, 1.4, 2.7), Color("#e0d4b4"))
			for x in [-1.33, -0.45, 0.45, 1.33]:
				b.box(at + Vector3(x, 0.9, 1.37), Vector3(0.1, 1.4, 0.06), timber)
			for y in [0.3, 1.55]:
				b.box(at + Vector3(0, y, 1.37), Vector3(2.76, 0.11, 0.07), timber)
			b.box(at + Vector3(0, 0.7, 1.39), Vector3(0.55, 1.0, 0.05), timber.darkened(0.3))
			for x in [-0.9, 0.9]:
				b.box(at + Vector3(x, 0.98, 1.39), Vector3(0.42, 0.42, 0.05), Color("#f0c870"))
			b.frustum(at + Vector3(0, 1.62, 0), 2.25, 0.12, 1.35, 4, Color("#8a4a34"), PI / 4.0)
			b.box(at + Vector3(0.75, 2.45, -0.5), Vector3(0.3, 0.8, 0.3), Color("#77746c"))
		"tower":
			var c := at + Vector3(0.5, 0, 0.5)
			b.frustum(c, 1.05, 0.9, 3.0, 8, stone, PI / 8.0)
			b.frustum(c + Vector3(0, 3.0, 0), 1.12, 1.12, 0.22, 8, stone.darkened(0.12), PI / 8.0)
			for i in 8:
				b.box(c + Vector3(sin(TAU * i / 8.0) * 1.0, 3.36, cos(TAU * i / 8.0) * 1.0), Vector3(0.26, 0.28, 0.26), stone)
			b.frustum(c + Vector3(0, 3.22, 0), 0.8, 0.0, 1.2, 8, Color("#2a6a5a"))
			b.box(c + Vector3(0, 1.8, 0.96), Vector3(0.12, 0.45, 0.06), Color("#1a1a20"))
		"well":
			b.frustum(at, 0.45, 0.45, 0.5, 8, stone)
			b.frustum(at + Vector3(0, 0.5, 0), 0.32, 0.32, 0.03, 8, Color("#3f7fae"))
			for x in [-0.4, 0.4]:
				b.box(at + Vector3(x, 0.8, 0), Vector3(0.09, 1.0, 0.09), timber)
			b.frustum(at + Vector3(0, 1.3, 0), 0.65, 0.05, 0.45, 4, Color("#8a4a34"), PI / 4.0)
		"fence":
			b.box(at + Vector3(0, 0.3, 0), Vector3(0.1, 0.6, 0.1), timber)
			for y in [0.25, 0.48]:
				b.box(at + Vector3(0, y, 0), Vector3(1.0, 0.06, 0.05), timber.lightened(0.1))
		"column":
			var marble := Color("#e4dcc4")
			b.box(at + Vector3(0, 0.1, 0), Vector3(0.7, 0.2, 0.7), marble.darkened(0.15))
			b.frustum(at + Vector3(0, 0.2, 0), 0.25, 0.2, 2.1, 8, marble)
			b.frustum(at + Vector3(0, 2.3, 0), 0.22, 0.38, 0.24, 8, Color("#2f9a6a"))
			b.box(at + Vector3(0, 2.62, 0), Vector3(0.72, 0.16, 0.72), marble)
		"banner_emerald", "banner_sapphire":
			var cloth := Color("#1f8a5e") if kind == "banner_emerald" else Color("#2257b8")
			b.box(at + Vector3(0, 1.1, 0), Vector3(0.08, 2.2, 0.08), timber)
			b.box(at + Vector3(0, 2.12, 0), Vector3(0.72, 0.06, 0.06), Color("#f2c84a"))
			b.box(at + Vector3(0, 1.58, 0.05), Vector3(0.62, 1.0, 0.03), cloth)
			if kind == "banner_emerald":
				b.emblem(at + Vector3(0, 1.65, 0.09), 0.22, Color("#f2c84a"))
			else:
				for i in 3:
					b.box(at + Vector3(sin(i * 2.0) * 0.07, 1.4 + i * 0.22, 0.08), Vector3(0.36, 0.08, 0.02), Color("#f2c84a"))
		"tent":
			var hide := Color("#4a3430")
			b.frustum(at, 1.6, 0.05, 1.7, 4, hide, PI / 4.0, 0.7)
			b.box(at + Vector3(0, 1.75, 0), Vector3(0.07, 0.3, 0.07), timber)
			b.box(at + Vector3(0, 0.45, 0.75), Vector3(0.5, 0.9, 0.05), Color("#140c10"))
		"ruin_house":
			var old := Color("#6a5e58")
			b.box(at + Vector3(0, 0.1, 0), Vector3(2.9, 0.2, 2.9), old.darkened(0.3))
			b.box(at + Vector3(-1.3, 0.8, 0), Vector3(0.25, 1.4, 2.7), old)
			b.box(at + Vector3(-0.5, 0.55, -1.3), Vector3(1.6, 0.9, 0.25), old.darkened(0.1))
			b.box(at + Vector3(1.3, 0.35, 0.6), Vector3(0.25, 0.5, 1.3), old)
			b.box(at + Vector3(-1.3, 1.65, -0.9), Vector3(0.28, 0.45, 0.6), old.darkened(0.2))
			b.box(at + Vector3(0.3, 0.3, 0.2), Vector3(1.6, 0.12, 0.14), timber.darkened(0.3))
		"palisade":
			for i in 3:
				var x := -0.33 + i * 0.33
				b.frustum(at + Vector3(x, 0, 0), 0.17, 0.15, 1.3, 6, timber.lightened(0.05 * i))
				b.frustum(at + Vector3(x, 1.3, 0), 0.15, 0.0, 0.3, 6, timber.lightened(0.2))
		"black_cube":
			b.box(at + Vector3(0, 0.2, 0), Vector3(3.0, 0.4, 3.0), Color("#2a222e"))
			# It hangs above its plinth, and nothing holds it.
			b.box(at + Vector3(0, 2.3, 0), Vector3(2.2, 2.2, 2.2), Color("#0e0a12"))
			for i in 6:
				b.box(at + Vector3(-0.75 + i * 0.3, 2.3, 1.12), Vector3(0.08, 0.6 - absf(i - 2.5) * 0.12, 0.02), Color("#d8283a"))
		"banner_black":
			b.box(at + Vector3(0, 1.1, 0), Vector3(0.08, 2.2, 0.08), timber.darkened(0.3))
			b.box(at + Vector3(0, 2.12, 0), Vector3(0.72, 0.06, 0.06), Color("#8a2030"))
			b.box(at + Vector3(0, 1.58, 0.05), Vector3(0.62, 1.0, 0.03), Color("#17121c"))
			b.box(at + Vector3(0, 1.65, 0.08), Vector3(0.28, 0.28, 0.02), Color("#c8283a"))
		"temple":
			# A back wall, a colonnade and a lintel: open in front, so it can be seen into.
			var sand := Color("#e4d4a8")
			b.box(at + Vector3(0, 0.12, 0.5), Vector3(7.0, 0.24, 2.0), sand.darkened(0.15))
			b.box(at + Vector3(0, 1.5, 0), Vector3(6.8, 2.8, 0.5), sand)
			for i in 6:
				var x := -3.0 + i * 1.2
				b.frustum(at + Vector3(x, 0.24, 0.9), 0.22, 0.18, 2.3, 8, sand.lightened(0.1))
				b.frustum(at + Vector3(x, 2.54, 0.9), 0.2, 0.32, 0.22, 8, Color("#2f9a6a"))
			b.box(at + Vector3(0, 2.95, 0.6), Vector3(7.0, 0.3, 1.1), sand)
			b.box(at + Vector3(0, 2.95, 1.17), Vector3(7.0, 0.1, 0.03), Color("#2257b8"))
			b.emblem(at + Vector3(0, 3.55, 1.0), 0.42, Color("#f2c84a"))
		"monastery":
			var plaster := Color("#d8d0bc")
			b.box(at + Vector3(0, 0.95, 0), Vector3(4.8, 1.9, 2.7), plaster)
			b.frustum(at + Vector3(0, 1.9, 0), 3.5, 0.3, 1.1, 4, Color("#2a6a5a"), PI / 4.0, 0.6)
			for x in [-1.6, 0.0, 1.6]:
				b.box(at + Vector3(x, 0.62, 1.37), Vector3(0.62, 1.2, 0.05), Color("#2a2420"))
				b.frustum(at + Vector3(x, 1.22, 1.36), 0.36, 0.0, 0.3, 4, Color("#2a2420"), 0.0, 0.1)
			b.box(at + Vector3(2.0, 2.3, 0), Vector3(0.8, 1.6, 0.8), plaster.darkened(0.08))
			b.frustum(at + Vector3(2.0, 3.1, 0), 0.7, 0.0, 0.8, 4, Color("#2a6a5a"), PI / 4.0)
			b.emblem(at + Vector3(2.0, 2.6, 0.43), 0.24, Color("#f2c84a"))
		"throne":
			var gold := Color("#d8a83a")
			b.box(at + Vector3(0, 0.1, 0), Vector3(1.5, 0.2, 1.3), stone)
			b.box(at + Vector3(0, 0.45, -0.05), Vector3(0.8, 0.5, 0.7), gold)
			b.box(at + Vector3(0, 1.25, -0.36), Vector3(0.86, 1.4, 0.16), gold.darkened(0.15))
			b.box(at + Vector3(0, 1.2, -0.27), Vector3(0.5, 0.9, 0.04), Color("#7a1f2a"))
		"pylon":
			var sand := Color("#d8c090")
			var c := at + Vector3(0.5, 0, 0)
			b.frustum(c, 1.25, 0.85, 3.0, 4, sand, PI / 4.0, 0.55)
			b.box(c + Vector3(0, 3.1, 0), Vector3(1.4, 0.2, 0.8), sand.lightened(0.1))
			b.box(c + Vector3(0, 2.2, 0.45), Vector3(0.8, 0.16, 0.05), Color("#2257b8"))
			b.box(c + Vector3(0, 1.5, 0.52), Vector3(0.18, 0.9, 0.05), Color("#f2c84a"))
		"obelisk_tall":
			b.box(at + Vector3(0, 0.15, 0), Vector3(0.9, 0.3, 0.9), stone)
			b.frustum(at + Vector3(0, 0.3, 0), 0.34, 0.2, 3.2, 4, Color("#d8c090"), PI / 4.0)
			b.frustum(at + Vector3(0, 3.5, 0), 0.2, 0.0, 0.35, 4, Color("#f2c84a"), PI / 4.0)

## The sanctuary's great statue: a plinth with the Lady upon it.
static func statue() -> Node3D:
	var root := Node3D.new()
	var b := Builder.new()
	b.box(Vector3(0, 0.15, 0), Vector3(2.9, 0.3, 1.9), Color("#cfc8b0"))
	b.box(Vector3(0, 0.55, 0), Vector3(2.0, 0.5, 1.5), Color("#e4dcc4"))
	b.emblem(Vector3(0, 0.55, 0.78), 0.22, Color("#f2c84a"))
	root.add_child(b.node())
	var lady := minhapi()
	lady.name = "lady"
	lady.position.y = 0.8
	lady.scale = Vector3.ONE * 1.75
	root.add_child(lady)
	return root

static func prop(b: Builder, model: String, at: Vector3, color: Color, rng: RandomNumberGenerator) -> void:
	var s := rng.randf_range(0.75, 1.25)
	var turn := rng.randf_range(0.0, TAU)
	var trunk := Color("#6a4a30")
	match model:
		"pine":
			b.frustum(at, 0.12 * s, 0.09 * s, 0.45 * s, 5, trunk, turn)
			for i in 3:
				b.frustum(at + Vector3(0, (0.35 + i * 0.35) * s, 0), (0.55 - i * 0.12) * s, 0.0, 0.62 * s, 6, color.lightened(i * 0.06), turn)
		"oak":
			b.frustum(at, 0.14 * s, 0.1 * s, 0.6 * s, 5, trunk, turn)
			b.frustum(at + Vector3(0, 0.5 * s, 0), 0.2 * s, 0.5 * s, 0.34 * s, 6, color.darkened(0.12), turn)
			b.frustum(at + Vector3(0, 0.84 * s, 0), 0.5 * s, 0.08, 0.46 * s, 6, color, turn)
		"palm":
			b.frustum(at, 0.11 * s, 0.07 * s, 1.3 * s, 5, Color("#8a6a40"), turn)
			for i in 6:
				var a := turn + TAU * i / 6.0
				var tip := Vector3(cos(a), -0.25, sin(a)) * 0.75 * s
				var top := at + Vector3(0, 1.32 * s, 0)
				var side := Vector3(-sin(a), 0, cos(a)) * 0.14 * s
				b.tri(top + side, top - side, top + tip, color, top + Vector3(0, -1, 0))
				b.tri(top + side, top + tip, top + Vector3(0, 0.12, 0), color.lightened(0.1), top + Vector3(0, -1, 0))
		"dead_tree":
			b.frustum(at, 0.16 * s, 0.05 * s, 1.2 * s, 5, color, turn)
			for i in 3:
				var a := turn + TAU * i / 3.0
				var from := at + Vector3(0, (0.55 + i * 0.22) * s, 0)
				var tip := from + Vector3(cos(a) * 0.5, 0.35, sin(a) * 0.5) * s
				var side := Vector3(-sin(a), 0, cos(a)) * 0.05
				b.tri(from + side, from - side, tip, color.darkened(0.1), from + Vector3(0, -1, 0))
				b.tri(from + Vector3(0, 0.1, 0), from + side, tip, color, from + Vector3(0, -1, 0))
		"black_spire":
			b.frustum(at, 0.34 * s, 0.1 * s, 1.3 * s, 4, color, turn)
			b.frustum(at + Vector3(0, 1.3 * s, 0), 0.1 * s, 0.0, 0.5 * s, 4, Color("#6a1c30"), turn)
		"crystal_reed":
			for i in 4:
				var off := Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
				b.frustum(at + off, 0.05 * s, 0.0, rng.randf_range(0.5, 1.3) * s, 4, color.lightened(i * 0.08), turn)
		"bones":
			b.box(at + Vector3(0, 0.05, 0), Vector3(0.5 * s, 0.07, 0.08), color.darkened(0.15))
			b.box(at + Vector3(0.1, 0.1, 0.12), Vector3(0.14 * s, 0.14 * s, 0.14 * s), color)
			b.frustum(at + Vector3(-0.2, 0, -0.15), 0.22 * s, 0.08, 0.34 * s, 5, Color("#4a4640"), turn)

static func loot(item_id: String) -> MeshInstance3D:
	var b := Builder.new()
	var color := Color(DB.item(item_id).color)
	b.frustum(Vector3(0, 0.02, 0), 0.17, 0.03, 0.2, 4, color)
	b.box(Vector3(0.16, 0.05, 0.08), Vector3(0.1, 0.1, 0.1), color.darkened(0.2))
	return b.node()
