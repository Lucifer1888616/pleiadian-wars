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

## Collects triangles by texture, then commits them as one mesh. With `smooth`
## set, round shapes are shaded across their faces, as models of the period were.
class Builder:
	var parts := {}  # texture -> SurfaceTool
	var tex := "grain"
	var fixed := ""  # one texture for everything: fewer draw calls
	var smooth := false
	var rng := RandomNumberGenerator.new()

	func _init() -> void:
		rng.seed = 7

	func _surface() -> SurfaceTool:
		var kind := fixed if fixed != "" else tex
		if not parts.has(kind):
			parts[kind] = SurfaceTool.new()
			parts[kind].begin(Mesh.PRIMITIVE_TRIANGLES)
		return parts[kind]

	## `axis` is the centre line used for rounded shading.
	func tri(a: Vector3, b: Vector3, c: Vector3, color: Color, inside: Vector3, axis: Variant = null) -> void:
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
		var st := _surface()
		# Flat things vary a little face to face; rounded ones don't.
		var shade := color.darkened(0.0 if axis != null else rng.randf_range(0.0, 0.05))
		for v in [a, b, c]:
			var normal := n
			if axis != null:
				var radial: Vector3 = v - Vector3(axis.x, v.y, axis.z)
				if radial.length_squared() > 1e-6:
					normal = (radial.normalized() + Vector3(0, n.y, 0)).normalized()
			# Baked ambient occlusion: things darken a little near the ground.
			st.set_color(shade.darkened(clampf(0.16 - v.y * 0.22, 0.0, 0.16)))
			st.set_normal(normal)
			st.add_vertex(v)

	## A lumpy low-poly ball, for leaf clumps, boulders and heads.
	func blob(centre: Vector3, radius: Vector3, color: Color, sides: int = 7, lumpy: float = 0.14) -> void:
		var rings := [[-1.0, 0.0], [-0.62, 0.78], [0.05, 1.0], [0.68, 0.73], [1.0, 0.0]]
		var turn := rng.randf() * TAU
		var grid: Array = []
		for ring in rings:
			var row: Array = []
			for i in sides:
				var a := TAU * i / sides + turn
				var jitter := 1.0 + rng.randf_range(-lumpy, lumpy) * (1.0 if ring[1] > 0.0 else 0.0)
				row.append(centre + Vector3(cos(a) * ring[1] * jitter * radius.x, ring[0] * radius.y, sin(a) * ring[1] * jitter * radius.z))
			grid.append(row)
		for r in rings.size() - 1:
			for i in sides:
				var j := (i + 1) % sides
				var lower := color.darkened(0.24 - r * 0.08)
				tri(grid[r][i], grid[r][j], grid[r + 1][j], lower, centre, centre)
				tri(grid[r][i], grid[r + 1][j], grid[r + 1][i], lower, centre, centre)

	## A rounded surface through elliptical rings, each [centre, x radius,
	## z radius], from one end to the other. Faces pointing further forward
	## than `front` are left open (2 closes it all round).
	func loft(rings: Array, sides: int, color: Color, front: float = 2.0, caps: bool = true) -> void:
		var grid: Array = []
		for ring in rings:
			var row: Array = []
			for i in sides:
				var a := TAU * i / sides
				row.append(ring[0] + Vector3(sin(a) * ring[1], 0, cos(a) * ring[2]))
			grid.append(row)
		for r in rings.size() - 1:
			var inside: Vector3 = (rings[r][0] + rings[r + 1][0]) / 2.0
			for i in sides:
				var j := (i + 1) % sides
				if cos(TAU * (i + 0.5) / sides) > front:
					continue
				tri(grid[r][i], grid[r][j], grid[r + 1][j], color, inside, inside)
				tri(grid[r][i], grid[r + 1][j], grid[r + 1][i], color, inside, inside)
		if caps and front > 1.0:
			for end in [0, rings.size() - 1]:
				var other: Vector3 = rings[1 if end == 0 else end - 1][0]
				for i in sides:
					tri(rings[end][0], grid[end][i], grid[end][(i + 1) % sides], color, other)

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
			if smooth and sides > 4:
				tri(lo[i], lo[j], hi[j], color, mid, mid)
				tri(lo[i], hi[j], hi[i], color, mid, mid)
			else:
				quad(lo[i], lo[j], hi[j], hi[i], color, mid)
			tri(base + Vector3(0, h, 0), hi[i], hi[j], color.lightened(0.08), mid)
			tri(base, lo[i], lo[j], color.darkened(0.2), mid)

	## A tapered rod from one point to another: branches, legs, horns, tails.
	func rod(a: Vector3, z: Vector3, r0: float, r1: float, sides: int, color: Color) -> void:
		var along := (z - a).normalized()
		var side := along.cross(Vector3.UP if absf(along.y) < 0.95 else Vector3.RIGHT).normalized()
		var other := along.cross(side)
		var mid := (a + z) / 2.0
		var lo: Array[Vector3] = []
		var hi: Array[Vector3] = []
		for i in sides:
			var dir := side * cos(TAU * i / sides) + other * sin(TAU * i / sides)
			lo.append(a + dir * r0)
			hi.append(z + dir * r1)
		for i in sides:
			var j := (i + 1) % sides
			tri(lo[i], lo[j], hi[j], color, mid, mid if smooth else null)
			tri(lo[i], hi[j], hi[i], color, mid, mid if smooth else null)
			tri(a, lo[i], lo[j], color.darkened(0.2), mid)
			tri(z, hi[i], hi[j], color.lightened(0.06), mid)

	## A roof with a ridge running along X: two slopes and two gable ends.
	func gable(base: Vector3, width: float, depth: float, rise: float, color: Color, end_color: Color, over: float = 0.22) -> void:
		var inside := base + Vector3(0, rise * 0.3, 0)
		var w := width / 2.0 + over
		var d := depth / 2.0 + over
		var ridge_l := base + Vector3(-w, rise, 0)
		var ridge_r := base + Vector3(w, rise, 0)
		for side in [-1, 1]:
			var eave_l := base + Vector3(-w, -0.08, side * d)
			var eave_r := base + Vector3(w, -0.08, side * d)
			var was := tex
			tex = "roof"
			quad(eave_l, eave_r, ridge_r, ridge_l, color, inside)
			tex = was
			box((eave_l + eave_r) / 2.0, Vector3(w * 2.0, 0.07, 0.08), color.darkened(0.3))
		for x in [-width / 2.0, width / 2.0]:
			var was := tex
			tex = "grain"
			tri(base + Vector3(x, 0, -depth / 2.0), base + Vector3(x, 0, depth / 2.0), base + Vector3(x, rise * 0.86, 0), end_color, base)
			tex = was
		box(base + Vector3(0, rise, 0), Vector3(w * 2.0 + 0.04, 0.1, 0.14), color.darkened(0.35))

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

	## With `origin` the mesh is built around that point, which distance
	## culling then measures from.
	func node() -> MeshInstance3D:
		var mesh := ArrayMesh.new()
		for kind in parts:
			parts[kind].commit(mesh)
			mesh.surface_set_material(mesh.get_surface_count() - 1, Textures.material(kind))
		var m := MeshInstance3D.new()
		m.mesh = mesh
		return m

# ------------------------------------------------------------------ people

static func _part(parent: Node3D, pivot: Vector3, part: String, build: Callable) -> Node3D:
	var holder := Node3D.new()
	holder.name = part
	holder.position = pivot
	var b := Builder.new()
	b.smooth = true
	b.fixed = "skin" if part == "head" else "cloth"
	build.call(b)
	var mesh := b.node()
	# Past the fog there is nothing to see.
	mesh.visibility_range_end = 48.0
	holder.add_child(mesh)
	parent.add_child(holder)
	return holder

static func _worn(equip: Dictionary, slot: String) -> Dictionary:
	return DB.item(equip[slot]) if equip.has(slot) else {}

## A figure facing +Z, about seven heads tall. Limbs are separate nodes so they
## can swing, with knees and elbows below them.
## look: a species or a creature kind. extra: hood, crown, staff, trim, robe.
static func character(look: String, colors: Dictionary, equip: Dictionary = {}, extra: Dictionary = {}) -> Node3D:
	match look:
		"cow", "sheep", "deer":
			return _beast(look, Color(colors.get("skin", "#8a5a3a")))
		"chicken":
			return _chicken(Color(colors.get("skin", "#f4f0e6")))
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
	var bony := look == "skeleton"
	var tall: float = {"mantid": 1.14, "pleiadian": 1.07, "goblin": 0.8}.get(look, 1.0)
	var thin: float = {"mantid": 0.62, "amphibinoid": 1.2, "machine": 1.15, "goblin": 0.95, "knight": 1.18}.get(look, 1.0)
	var hip: float = {"mantid": 0.9, "goblin": 0.56, "pleiadian": 0.86}.get(look, 0.8)
	var body := _worn(equip, "body")
	var legwear := _worn(equip, "legs")
	var gloves := _worn(equip, "hands")
	var boots := _worn(equip, "feet")
	# The plain starting tunic takes the colour the player chose.
	var chest := cloth if body.is_empty() or equip.body == "traveller_tunic" else Color(body.color)
	var leg_colour := cloth.darkened(0.34) if legwear.is_empty() or equip.legs == "traveller_hose" else Color(legwear.color)
	var plate: bool = body.get("kind", "") == "plate"
	var trim := Color(body.trim) if body.has("trim") else Color(extra.get("trim", "#00000000"))
	var thigh := hip * 0.5
	var shin := hip - thigh
	var upper := 0.27 * tall
	var fore := 0.24 * tall
	var boot := Color(boots.color) if not boots.is_empty() else Color("#4a3426")
	if look in ["goblin", "mantid"] and boots.is_empty():
		boot = skin.darkened(0.2)
	var armoured_legs: bool = legwear.get("kind", "") == "plate"

	for side in [-1, 1]:
		var leg := _part(root, Vector3(side * 0.092 * maxf(thin, 0.8), hip, 0), "leg_l" if side < 0 else "leg_r", func(b: Builder):
			if bony:
				_bone(b, Vector3.ZERO, Vector3(0, -thigh, 0.01), skin)
				return
			b.fixed = "metal" if armoured_legs else "cloth"
			b.loft([[Vector3(0, 0.03, 0), 0.078 * thin, 0.082 * thin], [Vector3(0, -thigh * 0.3, 0), 0.083 * thin, 0.088 * thin],
				[Vector3(0, -thigh * 0.75, 0), 0.062 * thin, 0.066 * thin], [Vector3(0, -thigh - 0.015, 0), 0.055 * thin, 0.06 * thin]], 8, leg_colour))
		_part(leg, Vector3(0, -thigh, 0), "knee", func(b: Builder):
			var fat := maxf(thin, 0.62)
			if bony:
				_bone(b, Vector3.ZERO, Vector3(0, -shin + 0.05, 0), skin)
				b.box(Vector3(0, -shin + 0.025, 0.05), Vector3(0.08, 0.035, 0.18), skin)
				return
			b.fixed = "metal" if armoured_legs else "cloth"
			# calf and shin
			b.loft([[Vector3(0, 0.02, 0), 0.055 * thin, 0.06 * thin], [Vector3(0, -shin * 0.28, -0.012), 0.06 * thin, 0.068 * thin],
				[Vector3(0, -shin * 0.66, -0.004), 0.044 * thin, 0.047 * thin], [Vector3(0, -shin + 0.06, 0), 0.036 * thin, 0.039 * thin]], 8, leg_colour.darkened(0.04))
			if armoured_legs:
				b.loft([[Vector3(0, 0.055, 0.035), 0.02, 0.012], [Vector3(0, 0.0, 0.048), 0.058, 0.035], [Vector3(0, -0.055, 0.035), 0.02, 0.012]], 8, leg_colour.lightened(0.18))
			if not boots.is_empty():
				var top := -shin * 0.45
				b.loft([[Vector3(0, top, -0.008), 0.062 * fat, 0.068 * fat], [Vector3(0, top - 0.03, -0.008), 0.056 * fat, 0.062 * fat],
					[Vector3(0, -shin + 0.07, 0), 0.047 * fat, 0.052 * fat]], 8, boot)
				b.loft([[Vector3(0, top + 0.015, -0.008), 0.066 * fat, 0.072 * fat], [Vector3(0, top - 0.015, -0.008), 0.066 * fat, 0.072 * fat]], 8, boot.darkened(0.25))
			# the foot: sole, instep and ankle
			b.loft([[Vector3(0, -shin, 0.038), 0.055 * fat, 0.118], [Vector3(0, -shin + 0.03, 0.04), 0.058 * fat, 0.12],
				[Vector3(0, -shin + 0.062, 0.026), 0.05 * fat, 0.092], [Vector3(0, -shin + 0.1, 0.0), 0.042 * fat, 0.05]], 8, boot)
			b.loft([[Vector3(0, -shin - 0.002, 0.038), 0.06 * fat, 0.124], [Vector3(0, -shin + 0.018, 0.038), 0.06 * fat, 0.124]], 8, boot.darkened(0.45)))

		var arm := _part(root, Vector3(side * (0.198 * clampf(thin, 0.85, 1.2) + 0.012), hip + 0.43 * tall, 0), "arm_l" if side < 0 else "arm_r", func(b: Builder):
			if bony:
				_bone(b, Vector3.ZERO, Vector3(side * 0.02, -upper, 0), skin)
				return
			b.fixed = "metal" if plate else "cloth"
			var fat := maxf(thin, 0.62)
			b.loft([[Vector3(-side * 0.05, 0.048, 0), 0.02 * fat, 0.035 * fat], [Vector3(-side * 0.018, 0.025, 0), 0.052 * fat, 0.06 * fat],
				[Vector3(side * 0.004, -0.055, 0), 0.057 * fat, 0.061 * fat], [Vector3(side * 0.016, -upper * 0.72, 0), 0.046 * fat, 0.048 * fat],
				[Vector3(side * 0.018, -upper - 0.01, 0), 0.042 * fat, 0.044 * fat]], 8, chest.darkened(0.05))
			if plate:
				for i in 3:
					var y := 0.035 - i * 0.042
					b.loft([[Vector3(side * 0.022, y + 0.028, 0), 0.06 - i * 0.004, 0.068 - i * 0.004],
						[Vector3(side * 0.03, y - 0.022, 0), 0.092 - i * 0.008, 0.092 - i * 0.008]], 8, chest.lightened(0.18 - i * 0.05)))
		var elbow := _part(arm, Vector3(side * 0.018, -upper, 0), "elbow", func(b: Builder):
			var fat := maxf(thin, 0.62)
			var glove := Color(gloves.color) if not gloves.is_empty() else skin
			if bony:
				_bone(b, Vector3.ZERO, Vector3(0, -fore, 0), skin)
			else:
				# sleeve to mid-forearm unless gloved or armoured
				b.fixed = "metal" if plate else "cloth"
				b.loft([[Vector3(0, 0.02, 0), 0.043 * fat, 0.045 * fat], [Vector3(0, -fore * 0.45, 0), 0.043 * fat, 0.044 * fat],
					[Vector3(0, -fore * 0.52, 0), 0.045 * fat, 0.046 * fat]], 8, chest.darkened(0.1))
				b.loft([[Vector3(0, -fore * 0.5, 0), 0.036 * fat, 0.038 * fat], [Vector3(0, -fore + 0.01, 0), 0.026 * fat, 0.028 * fat]], 9, skin)
				if not gloves.is_empty():
					b.loft([[Vector3(0, -fore * 0.6, 0), 0.048 * fat, 0.05 * fat], [Vector3(0, -fore + 0.01, 0), 0.031 * fat, 0.033 * fat]], 8, glove)
			# a hand: palm, four fingers and a thumb
			var wrist := -fore
			b.loft([[Vector3(0, wrist + 0.012, 0), 0.022 * fat, 0.03 * fat], [Vector3(0, wrist - 0.03, 0), 0.026 * fat, 0.044 * fat],
				[Vector3(0, wrist - 0.058, 0), 0.02 * fat, 0.042 * fat]], 8, glove)
			for i in 4:
				var z := (i - 1.5) * 0.021 * fat
				var long := 0.052 if i == 1 or i == 2 else 0.042
				b.rod(Vector3(0, wrist - 0.052, z), Vector3(-side * 0.012, wrist - 0.052 - long, z), 0.0115 * fat, 0.008 * fat, 4, glove.darkened(0.04 * (i % 2)))
			b.rod(Vector3(-side * 0.012, wrist - 0.015, 0.03 * fat), Vector3(-side * 0.03, wrist - 0.065, 0.055 * fat), 0.015 * fat, 0.009 * fat, 4, glove)
			if side > 0 and equip.has("ring"):
				b.box(Vector3(side * 0.024, wrist - 0.06, 0.012), Vector3(0.012, 0.014, 0.024), Color(DB.item(equip.ring).color)))
		# Things held are laid out about a grip at y = -0.54; put that in the hand.
		var grip := Vector3(0, 0.54 - fore - 0.045, 0)
		if side < 0 and equip.has("shield"):
			var shield := _part(elbow, grip, "shield", func(b: Builder):
				var sc := Color(DB.item(equip.shield).color)
				b.fixed = "metal"
				b.smooth = false
				# a heater shield: flat top, sides drawing in to a point
				var rim: Array[Vector2] = [Vector2(-0.18, -0.27), Vector2(0.18, -0.27), Vector2(0.18, -0.47), Vector2(0.11, -0.64),
					Vector2(0, -0.75), Vector2(-0.11, -0.64), Vector2(-0.18, -0.47)]
				var outer := Vector3(-0.105, -0.46, 0.05)
				var inner := Vector3(-0.07, -0.46, 0.05)
				for i in rim.size():
					var u: Vector2 = rim[i]
					var v: Vector2 = rim[(i + 1) % rim.size()]
					var fu := Vector3(-0.09, u.y, 0.05 + u.x)
					var fv := Vector3(-0.09, v.y, 0.05 + v.x)
					var bu := Vector3(-0.065, u.y, 0.05 + u.x)
					var bv := Vector3(-0.065, v.y, 0.05 + v.x)
					b.tri(outer, fu, fv, sc.darkened(0.05 * (i % 2)), inner)
					b.tri(inner, bu, bv, sc.darkened(0.3), outer)
					b.quad(fu, fv, bv, bu, sc.lightened(0.18), Vector3(-0.078, -0.46, 0.05))
				b.box(Vector3(-0.11, -0.47, 0.05), Vector3(0.012, 0.42, 0.035), Color("#e0b83a"))
				b.box(Vector3(-0.11, -0.4, 0.05), Vector3(0.012, 0.035, 0.3), Color("#e0b83a"))
				b.blob(Vector3(-0.112, -0.44, 0.05), Vector3(0.028, 0.06, 0.06), Color("#e0b83a"), 8, 0.0))
			shield.rotation.x = 0.08
		if side > 0 and (equip.has("weapon") or extra.has("staff")):
			_part(elbow, grip, "weapon", func(b: Builder):
				b.smooth = false
				b.fixed = "metal"
				if equip.has("weapon"):
					_weapon(b, equip.weapon)
				if extra.has("staff"):
					b.box(Vector3(0.02, -0.38, 0.06), Vector3(0.042, 1.5, 0.042), Color("#6a4a2a"))
					b.emblem(Vector3(0.02, 0.46, 0.06), 0.13, Color(extra.staff)))

	var neck := 0.53 * tall
	var torso := _part(root, Vector3(0, hip, 0), "torso", func(b: Builder):
		var y := tall
		if bony:
			b.fixed = "grain"
			# spine, hips and a cage of curved ribs
			for i in 9:
				b.blob(Vector3(0, i * neck / 8.0, -0.035), Vector3(0.028, neck / 22.0, 0.03), skin.darkened(0.14), 6, 0.0)
			b.loft([[Vector3(0, -0.05, 0), 0.06, 0.04], [Vector3(0, 0.02, 0), 0.11, 0.06], [Vector3(0, 0.05, 0), 0.1, 0.05]], 8, skin.darkened(0.08))
			for i in 5:
				var h := 0.22 + i * 0.058
				var out := 0.135 - absf(i - 2.0) * 0.012
				for side in [-1, 1]:
					b.rod(Vector3(0, h, -0.045), Vector3(side * out, h - 0.015, 0.0), 0.014, 0.013, 4, skin)
					b.rod(Vector3(side * out, h - 0.015, 0.0), Vector3(side * 0.02, h - 0.05, 0.085), 0.013, 0.01, 4, skin)
			b.box(Vector3(0, 0.33, 0.085), Vector3(0.028, 0.2, 0.018), skin.darkened(0.06))
			b.rod(Vector3(-0.2, neck - 0.05, 0), Vector3(0.2, neck - 0.05, 0), 0.02, 0.02, 4, skin)
			b.rod(Vector3(0, neck - 0.05, -0.02), Vector3(0, neck + 0.03, 0), 0.022, 0.022, 5, skin)
		else:
			b.fixed = "metal" if plate else "cloth"
			b.loft([[Vector3(0, -0.09, 0), 0.11 * thin, 0.08 * thin], [Vector3(0, -0.03, -0.004), 0.155 * thin, 0.108 * thin],
				[Vector3(0, 0.05, 0), 0.135 * thin, 0.092 * thin]], 10, leg_colour)
			# waist, ribs, chest and the slope of the shoulders
			b.loft([[Vector3(0, 0.03, 0), 0.14 * thin, 0.098 * thin], [Vector3(0, 0.13 * y, 0), 0.134 * thin, 0.092 * thin],
				[Vector3(0, 0.3 * y, 0.008), 0.178 * thin, 0.118 * thin], [Vector3(0, 0.4 * y, 0.004), 0.198 * thin, 0.114 * thin],
				[Vector3(0, 0.47 * y, -0.004), 0.175 * thin, 0.096 * thin], [Vector3(0, 0.515 * y, -0.006), 0.085 * thin, 0.072 * thin],
				[Vector3(0, 0.535 * y, -0.006), 0.05 * thin, 0.052 * thin]], 10, chest)
			b.loft([[Vector3(0, neck - 0.04, -0.004), 0.05 * maxf(thin, 0.8), 0.052 * maxf(thin, 0.8)], [Vector3(0, neck + 0.075, 0.004), 0.044 * maxf(thin, 0.8), 0.046 * maxf(thin, 0.8)]], 8, skin)
			b.loft([[Vector3(0, neck - 0.015, -0.004), 0.072 * thin, 0.068 * thin], [Vector3(0, neck + 0.012, -0.002), 0.058 * thin, 0.058 * thin]], 10, chest.darkened(0.3))
			if plate:
				b.loft([[Vector3(0, 0.17 * y, 0.014), 0.142 * thin, 0.1 * thin], [Vector3(0, 0.33 * y, 0.022), 0.188 * thin, 0.12 * thin],
					[Vector3(0, 0.44 * y, 0.012), 0.188 * thin, 0.11 * thin]], 10, chest.lightened(0.1))
				b.box(Vector3(0, 0.31 * y, 0.14 * thin), Vector3(0.016, 0.26 * y, 0.016), chest.darkened(0.2))
			elif not extra.get("robe", false) and look != "goblin":
				# the tunic's skirt
				b.loft([[Vector3(0, 0.03, 0), 0.145 * thin, 0.102 * thin], [Vector3(0, -0.08, 0), 0.172 * thin, 0.126 * thin],
					[Vector3(0, -0.175, 0), 0.19 * thin, 0.138 * thin]], 10, chest.darkened(0.08), 2.0, false)
			# belt and buckle
			b.loft([[Vector3(0, 0.022, 0), 0.149 * thin, 0.106 * thin], [Vector3(0, 0.072, 0), 0.147 * thin, 0.104 * thin]], 10, chest.darkened(0.55))
			b.box(Vector3(0, 0.047, 0.108 * thin), Vector3(0.05, 0.042, 0.012), Color("#c8a040"))
		if trim.a > 0.0:
			b.box(Vector3(0, neck * 0.47, 0.128 * thin), Vector3(0.075, neck * 0.82, 0.014), trim)
			b.emblem(Vector3(0, neck * 0.62, 0.15 * thin), 0.06, trim.lightened(0.4))
		if extra.get("robe", false):
			b.loft([[Vector3(0, 0.04, 0), 0.146 * thin, 0.104 * thin], [Vector3(0, -hip * 0.45, 0), 0.2, 0.155],
				[Vector3(0, -hip + 0.08, 0), 0.25, 0.2]], 14, cloth.darkened(0.12), 2.0, false)
			b.loft([[Vector3(0, -hip + 0.13, 0), 0.247, 0.197], [Vector3(0, -hip + 0.075, 0), 0.257, 0.207]], 14, Color(extra.get("trim", "#d8b13c")), 2.0, false)
		if extra.has("apron"):
			var hide := Color(extra.apron)
			b.box(Vector3(0, -0.11, 0.148 * thin), Vector3(0.21, 0.29, 0.014), hide)
			b.box(Vector3(0, neck * 0.5, 0.134 * thin), Vector3(0.14, 0.21, 0.014), hide)
			b.box(Vector3(0, -0.07, 0.158 * thin), Vector3(0.1, 0.07, 0.008), hide.darkened(0.25))
			for x in [-0.06, 0.06]:
				b.rod(Vector3(x, neck * 0.69, 0.13 * thin), Vector3(x * 0.6, neck, 0.045), 0.008, 0.008, 4, hide.darkened(0.2))
		if extra.has("pouch"):
			var leather := Color(extra.pouch)
			b.loft([[Vector3(0.15 * thin, 0.03, 0.09), 0.018, 0.015], [Vector3(0.16 * thin, -0.02, 0.1), 0.05, 0.035],
				[Vector3(0.162 * thin, -0.075, 0.1), 0.044, 0.032], [Vector3(0.162 * thin, -0.095, 0.1), 0.015, 0.012]], 9, leather)
		if equip.has("cape"):
			# Cloth that falls in folds and flares at the hem.
			var cape := Color(DB.item(equip.cape).color)
			for i in 8:
				var points: Array = []
				for k in [i, i + 1]:
					var u: float = k / 8.0 - 0.5
					var fold: float = 0.022 if k % 2 == 0 else -0.006
					points.append([Vector3(u * 0.34 * thin, neck * 0.9, -0.1 * thin - (0.25 - u * u) * 0.07),
						Vector3(u * 0.42 * thin, neck * 0.4, -0.145 * thin - fold),
						Vector3(u * 0.55 * thin, -hip * 0.62, -0.21 - fold * 2.0)])
				for j in 2:
					var tone := cape.darkened(0.05 * (i % 2) + 0.05 * j)
					b.quad(points[0][j], points[1][j], points[1][j + 1], points[0][j + 1], tone, points[0][j] + Vector3(0, -0.2, 0.5))
					b.quad(points[0][j] + Vector3(0, 0, 0.006), points[1][j] + Vector3(0, 0, 0.006), points[1][j + 1] + Vector3(0, 0, 0.006),
						points[0][j + 1] + Vector3(0, 0, 0.006), tone.darkened(0.28), points[0][j] + Vector3(0, -0.2, -0.7))
			b.loft([[Vector3(0, neck * 0.89, -0.03), 0.18 * thin, 0.1], [Vector3(0, neck * 0.96, -0.02), 0.09 * thin, 0.075]], 10, cape.darkened(0.18), 0.55, false)
		if equip.has("neck"):
			var gem := Color(DB.item(equip.neck).color)
			for side in [-1, 1]:
				b.rod(Vector3(side * 0.055, neck - 0.01, 0.055), Vector3(0, neck * 0.79, 0.132 * thin), 0.006, 0.006, 3, Color("#d8b13c"))
			b.blob(Vector3(0, neck * 0.775, 0.138 * thin), Vector3(0.028, 0.033, 0.016), gem, 7, 0.0))

	# The head is modelled at a larger size and fitted to the neck.
	var head := _part(torso, Vector3(0, neck + 0.045, 0), "head", func(b: Builder):
		var style := absi(hash(hair.to_html() + cloth.to_html())) % 3
		if look == "pleiadian" or extra.get("robe", false):
			style = 1
		_head(b, look, 0.0, skin, hair, eyes, equip, extra, style)
		if extra.has("beard"):
			var beard := Color(extra.beard)
			b.loft([[Vector3(0, -0.085, 0.11), 0.012, 0.012], [Vector3(0, -0.03, 0.1), 0.062, 0.04], [Vector3(0, 0.025, 0.072), 0.105, 0.07],
				[Vector3(0, 0.072, 0.048), 0.128, 0.088]], 10, beard, 2.0, false)
			for side in [-1, 1]:
				b.rod(Vector3(0, 0.082, 0.145), Vector3(side * 0.068, 0.052, 0.128), 0.017, 0.004, 5, beard.darkened(0.06)))
	head.scale = Vector3.ONE * 0.8
	return root

## A long bone with knuckled ends.
static func _bone(b: Builder, from: Vector3, to: Vector3, color: Color) -> void:
	b.fixed = "grain"
	b.rod(from, to, 0.022, 0.018, 6, color)
	b.blob(from, Vector3(0.034, 0.03, 0.034), color.darkened(0.06), 7, 0.08)
	b.blob(to, Vector3(0.03, 0.028, 0.03), color.darkened(0.06), 7, 0.08)

## The head, from the chin at y = `neck` to the crown about 0.29 above it.
static func _head(b: Builder, look: String, neck: float, skin: Color, hair: Color, eyes: Color, equip: Dictionary, extra: Dictionary, style: int = 0) -> void:
	var helm := _worn(equip, "head")
	var covered := not helm.is_empty() or extra.has("hood")
	var at := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, neck + y, z)
	b.fixed = "skin"
	match look:
		"mantid":
			b.loft([[at.call(0, 0.0, 0.01), 0.04, 0.04], [at.call(0, 0.07, 0.03), 0.052, 0.06], [at.call(0, 0.17, 0.02), 0.15, 0.085],
				[at.call(0, 0.235, 0.0), 0.175, 0.08], [at.call(0, 0.27, -0.01), 0.08, 0.05]], 10, skin)
			for x in [-1, 1]:
				b.blob(at.call(x * 0.115, 0.205, 0.062), Vector3(0.062, 0.042, 0.048), Color("#141021"), 10, 0.0)
				b.blob(at.call(x * 0.1, 0.22, 0.104), Vector3(0.012, 0.01, 0.008), Color("#b8c8ff"), 5, 0.0)
				b.rod(at.call(x * 0.05, 0.26, 0.02), at.call(x * 0.13, 0.46, 0.08), 0.01, 0.003, 4, skin.darkened(0.3))
				b.rod(at.call(x * 0.025, 0.035, 0.07), at.call(x * 0.008, -0.02, 0.1), 0.016, 0.003, 4, skin.darkened(0.35))
		"amphibinoid":
			b.loft([[at.call(0, -0.01, 0.0), 0.08, 0.08], [at.call(0, 0.06, 0.04), 0.14, 0.15], [at.call(0, 0.13, 0.02), 0.145, 0.14],
				[at.call(0, 0.2, -0.01), 0.11, 0.1], [at.call(0, 0.235, -0.02), 0.04, 0.04]], 12, skin)
			b.loft([[at.call(0, 0.045, 0.15), 0.085, 0.045], [at.call(0, 0.075, 0.16), 0.09, 0.048]], 10, skin.darkened(0.14))
			for x in [-1, 1]:
				b.blob(at.call(x * 0.095, 0.17, 0.1), Vector3(0.045, 0.04, 0.042), skin.lightened(0.08), 9, 0.0)
				b.blob(at.call(x * 0.1, 0.173, 0.135), Vector3(0.026, 0.026, 0.012), Color("#ffb020"), 8, 0.0)
				b.box(at.call(x * 0.1, 0.173, 0.148), Vector3(0.008, 0.034, 0.004), Color("#141008"))
				b.box(at.call(x * 0.03, 0.11, 0.165), Vector3(0.014, 0.01, 0.008), skin.darkened(0.5))
			if not covered:
				for i in 3:
					b.frustum(at.call(0, 0.215 - i * 0.012, -0.02 - i * 0.055), 0.028, 0.0, 0.085 - i * 0.015, 4, skin.darkened(0.3))
		"machine":
			b.fixed = "metal"
			b.loft([[at.call(0, 0.01, 0.01), 0.08, 0.08], [at.call(0, 0.06, 0), 0.12, 0.12], [at.call(0, 0.2, 0), 0.13, 0.13],
				[at.call(0, 0.27, 0), 0.07, 0.07]], 12, skin)
			b.box(at.call(0, 0.15, 0.128), Vector3(0.18, 0.038, 0.016), Color("#7fe8ff"))
			for x in [-0.13, 0.13]:
				b.blob(at.call(x, 0.13, 0), Vector3(0.022, 0.045, 0.045), skin.darkened(0.25), 8, 0.0)
			b.rod(at.call(0, 0.27, 0), at.call(0, 0.38, 0), 0.012, 0.006, 5, Color("#d8a83a"))
		"skeleton":
			b.fixed = "grain"
			b.loft([[at.call(0, 0.09, 0.0), 0.085, 0.09], [at.call(0, 0.15, -0.005), 0.12, 0.128], [at.call(0, 0.23, -0.012), 0.115, 0.12],
				[at.call(0, 0.275, -0.015), 0.06, 0.065]], 12, skin)
			b.loft([[at.call(0, 0.0, 0.055), 0.045, 0.045], [at.call(0, 0.04, 0.045), 0.068, 0.06]], 10, skin.darkened(0.08))
			for x in [-1, 1]:
				b.blob(at.call(x * 0.047, 0.148, 0.11), Vector3(0.031, 0.029, 0.018), Color("#140d10"), 9, 0.0)
				b.box(at.call(x * 0.085, 0.09, 0.07), Vector3(0.03, 0.025, 0.05), skin.darkened(0.04))
			b.tri(at.call(0, 0.118, 0.13), at.call(-0.018, 0.082, 0.118), at.call(0.018, 0.082, 0.118), Color("#1a1012"), at.call(0, 0.1, 0))
			for i in 6:
				b.box(at.call(-0.035 + i * 0.014, 0.05, 0.108), Vector3(0.011, 0.022, 0.008), Color("#e8e0c8"))
		_:
			var goblin := look == "goblin"
			# skull, cheek and jaw in one surface
			b.loft([[at.call(0, 0.004, 0.052), 0.034, 0.04], [at.call(0, 0.032, 0.03), 0.076, 0.086], [at.call(0, 0.08, 0.012), 0.108, 0.114],
				[at.call(0, 0.14, 0.0), 0.126, 0.128], [at.call(0, 0.2, -0.006), 0.128, 0.132], [at.call(0, 0.252, -0.014), 0.103, 0.11],
				[at.call(0, 0.282, -0.018), 0.05, 0.056]], 12, skin)
			var iris := Color("#ffcf3a") if goblin else (Color("#3d5bd8") if look == "pleiadian" else eyes)
			for x in [-1, 1]:
				# eye, iris, lid and brow
				b.blob(at.call(x * 0.046, 0.14, 0.119), Vector3(0.022, 0.0125, 0.012), Color("#eee8e0"), 8, 0.0)
				b.blob(at.call(x * 0.045, 0.14, 0.131), Vector3(0.0095, 0.0105, 0.004), iris, 8, 0.0)
				b.box(at.call(x * 0.045, 0.14, 0.1355), Vector3(0.007, 0.008, 0.002), Color("#141010"))
				b.rod(at.call(x * 0.022, 0.151, 0.131), at.call(x * 0.071, 0.152, 0.121), 0.0055, 0.0045, 4, skin.darkened(0.16))
				b.rod(at.call(x * 0.018, 0.166, 0.136), at.call(x * 0.08, 0.17, 0.118), 0.0085, 0.005, 4, hair.darkened(0.15) if not goblin else skin.darkened(0.3))
				if not goblin:
					b.blob(at.call(x * 0.129, 0.125, -0.006), Vector3(0.014, 0.036, 0.024), skin.darkened(0.05), 8, 0.0)
					b.blob(at.call(x * 0.14, 0.125, 0.0), Vector3(0.005, 0.019, 0.011), skin.darkened(0.25), 6, 0.0)
			# the nose: bridge, tip and wings
			var long := 0.03 if goblin else 0.0
			b.rod(at.call(0, 0.153, 0.126), at.call(0, 0.098, 0.151 + long), 0.009, 0.017, 6, skin.darkened(0.03))
			b.blob(at.call(0, 0.097, 0.145 + long), Vector3(0.024, 0.013, 0.015), skin.darkened(0.06), 8, 0.0)
			# lips
			b.rod(at.call(-0.032, 0.064, 0.112), at.call(0, 0.067, 0.127), 0.004, 0.0065, 4, skin.darkened(0.3))
			b.rod(at.call(0, 0.067, 0.127), at.call(0.032, 0.064, 0.112), 0.0065, 0.004, 4, skin.darkened(0.3))
			b.blob(at.call(0, 0.053, 0.115), Vector3(0.024, 0.008, 0.01), skin.darkened(0.14), 8, 0.0)
			if goblin:
				for x in [-1, 1]:
					b.rod(at.call(x * 0.11, 0.14, -0.01), at.call(x * 0.34, 0.23, -0.07), 0.05, 0.003, 5, skin.darkened(0.08))
					b.rod(at.call(x * 0.028, 0.055, 0.12), at.call(x * 0.034, 0.09, 0.132), 0.009, 0.001, 4, Color("#e8e0c0"))
			elif not covered:
				_hair(b, neck, hair, style)
	if not helm.is_empty():
		var colour := Color(helm.color)
		b.fixed = "metal"
		if helm.get("kind", "") == "cloth":
			_hood(b, neck, colour)
		else:
			# a domed helm with a brow band, nasal and cheek guards
			b.loft([[at.call(0, 0.175, -0.008), 0.143, 0.148], [at.call(0, 0.235, -0.012), 0.132, 0.138], [at.call(0, 0.295, -0.016), 0.085, 0.09],
				[at.call(0, 0.325, -0.018), 0.02, 0.022]], 12, colour)
			b.loft([[at.call(0, 0.165, -0.008), 0.149, 0.154], [at.call(0, 0.195, -0.009), 0.147, 0.152]], 12, colour.darkened(0.22))
			b.loft([[at.call(0, 0.03, -0.02), 0.13, 0.13], [at.call(0, 0.175, -0.008), 0.142, 0.147]], 12, colour.darkened(0.08), 0.35, false)
			b.box(at.call(0, 0.13, 0.148), Vector3(0.022, 0.085, 0.014), colour)
			b.box(at.call(0, 0.33, -0.018), Vector3(0.018, 0.04, 0.2), Color(helm.get("trim", "#%s" % colour.lightened(0.3).to_html(false))))
	elif extra.has("hood"):
		_hood(b, neck, Color(extra.hood))
	if extra.has("crown"):
		b.fixed = "metal"
		var gold := Color("#f2c84a")
		b.loft([[at.call(0, 0.232, -0.01), 0.136, 0.142], [at.call(0, 0.285, -0.012), 0.145, 0.152]], 12, gold, 2.0, false)
		for i in 8:
			var a := TAU * i / 8.0
			b.rod(at.call(sin(a) * 0.14, 0.28, -0.012 + cos(a) * 0.147), at.call(sin(a) * 0.155, 0.355, -0.012 + cos(a) * 0.162), 0.022, 0.002, 4, gold)
		b.blob(at.call(0, 0.26, 0.138), Vector3(0.022, 0.024, 0.012), Color(extra.crown), 8, 0.0)

## Hair that follows the skull: 0 cropped, 1 to the shoulders, 2 tied back.
static func _hair(b: Builder, neck: float, hair: Color, style: int) -> void:
	var at := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, neck + y, z)
	# the crown, down to the hairline
	b.loft([[at.call(0, 0.205, -0.01), 0.139, 0.143], [at.call(0, 0.256, -0.016), 0.116, 0.123], [at.call(0, 0.293, -0.02), 0.062, 0.07],
		[at.call(0, 0.303, -0.022), 0.012, 0.014]], 12, hair)
	# the sides and back, leaving the face clear
	var low: float = {0: 0.085, 1: -0.045, 2: 0.07}[style]
	b.loft([[at.call(0, low, -0.028), 0.112 if style != 1 else 0.14, 0.115], [at.call(0, low + 0.055, -0.022), 0.13 if style != 1 else 0.15, 0.134],
		[at.call(0, 0.14, -0.012), 0.14, 0.142], [at.call(0, 0.207, -0.01), 0.139, 0.143]], 12, hair.darkened(0.06), 0.4, false)
	# a fringe swept to one side
	b.rod(at.call(-0.06, 0.252, 0.095), at.call(0.092, 0.205, 0.105), 0.03, 0.012, 6, hair.lightened(0.05))
	b.rod(at.call(-0.06, 0.252, 0.095), at.call(-0.108, 0.19, 0.08), 0.028, 0.008, 6, hair)
	if style == 2:
		b.blob(at.call(0, 0.19, -0.155), Vector3(0.045, 0.045, 0.04), hair.darkened(0.15), 9, 0.1)
		b.loft([[at.call(0, 0.18, -0.17), 0.038, 0.03], [at.call(0, 0.07, -0.2), 0.045, 0.032], [at.call(0, -0.05, -0.185), 0.008, 0.008]], 9, hair)

static func _hood(b: Builder, neck: float, colour: Color) -> void:
	var at := func(y: float, z: float) -> Vector3: return Vector3(0, neck + y, z)
	b.loft([[at.call(0.235, -0.012), 0.156, 0.165], [at.call(0.295, -0.025), 0.112, 0.125], [at.call(0.34, -0.055), 0.03, 0.04]], 12, colour)
	b.loft([[at.call(-0.055, -0.035), 0.19, 0.15], [at.call(0.03, -0.035), 0.152, 0.146], [at.call(0.13, -0.022), 0.158, 0.16],
		[at.call(0.236, -0.012), 0.156, 0.165]], 12, colour.darkened(0.08), 0.45, false)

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
			b.box(Vector3(0, y, 0.12 + length * 0.42), Vector3(0.035, width, length * 0.84), c)
			b.box(Vector3(0, y, 0.12 + length * 0.42), Vector3(0.04, width * 0.22, length * 0.78), c.darkened(0.2))
			# a true point
			b.rod(Vector3(0, y, 0.12 + length * 0.84), Vector3(0, y, 0.18 + length), width * 0.52, 0.003, 4, c.lightened(0.12))
			b.blob(Vector3(0, y, -0.055), Vector3(0.035, 0.035, 0.035), Color("#e0b83a"), 5, 0.0)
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
	_part(root, Vector3(0, 0.46, 0), "torso", func(b: Builder):
		b.blob(Vector3(0, 0.02, 0.18), Vector3(0.22, 0.21, 0.28), fur, 8, 0.05)
		b.blob(Vector3(0, -0.02, -0.24), Vector3(0.17, 0.16, 0.26), fur.darkened(0.06), 8, 0.05)
		b.blob(Vector3(0, 0.1, 0.14), Vector3(0.14, 0.14, 0.24), fur.darkened(0.2), 7, 0.2)  # ruff
		b.rod(Vector3(0, 0.1, 0.34), Vector3(0, 0.27, 0.5), 0.13, 0.1, 6, fur)
		b.blob(Vector3(0, 0.3, 0.53), Vector3(0.13, 0.12, 0.13), fur.lightened(0.05), 7, 0.04)
		b.rod(Vector3(0, 0.29, 0.6), Vector3(0, 0.25, 0.8), 0.075, 0.035, 5, fur.lightened(0.1))
		b.rod(Vector3(0, 0.23, 0.58), Vector3(0, 0.17, 0.74), 0.045, 0.02, 4, fur.darkened(0.35))  # jaw
		b.blob(Vector3(0, 0.26, 0.81), Vector3(0.033, 0.03, 0.03), Color("#14100e"), 5, 0.0)
		for x in [-0.075, 0.075]:
			b.rod(Vector3(x, 0.38, 0.5), Vector3(x * 1.35, 0.54, 0.47), 0.05, 0.004, 4, fur.darkened(0.25))
			b.box(Vector3(x * 0.8, 0.33, 0.645), Vector3(0.035, 0.028, 0.02), Color("#ffcf3a"))
		b.rod(Vector3(0, 0.05, -0.44), Vector3(0, -0.08, -0.72), 0.075, 0.09, 5, fur.darkened(0.12))
		b.rod(Vector3(0, -0.08, -0.72), Vector3(0, -0.2, -0.86), 0.09, 0.005, 5, fur.darkened(0.2)))
	for leg in [["leg_l", -0.13, 0.26], ["leg_r", 0.13, 0.26], ["arm_l", -0.12, -0.34], ["arm_r", 0.12, -0.34]]:
		var rear: bool = leg[2] < 0.0
		_part(root, Vector3(leg[1], 0.42, leg[2]), leg[0], func(b: Builder):
			var knee := Vector3(0, -0.2, -0.07 if rear else 0.03)
			b.rod(Vector3.ZERO, knee, 0.085 if rear else 0.07, 0.042, 5, fur.darkened(0.1))
			b.rod(knee, Vector3(0, -0.4, 0.02), 0.042, 0.035, 5, fur.darkened(0.25))
			b.box(Vector3(0, -0.405, 0.05), Vector3(0.09, 0.05, 0.12), fur.darkened(0.35)))
	return root

## Cows, sheep and deer share a frame and differ in their coats and heads.
static func _beast(kind: String, coat: Color) -> Node3D:
	var root := Node3D.new()
	var high: float = {"cow": 0.66, "sheep": 0.5, "deer": 0.66}[kind]
	var dark := Color("#3a2a20") if kind != "sheep" else Color("#2a2624")
	_part(root, Vector3(0, high, 0), "torso", func(b: Builder): _beast_body(b, kind, coat, dark))
	for leg in [["leg_l", -0.15, 0.27], ["leg_r", 0.15, 0.27], ["arm_l", -0.15, -0.3], ["arm_r", 0.15, -0.3]]:
		var thick: float = {"cow": 0.085, "sheep": 0.052, "deer": 0.055}[kind]
		_part(root, Vector3(leg[1], high - 0.14, leg[2]), leg[0], func(b: Builder):
			var foot := -(high - 0.14)
			var limb := coat if kind != "sheep" else dark
			b.rod(Vector3.ZERO, Vector3(0, foot * 0.55, 0), thick, thick * 0.65, 5, limb.darkened(0.06))
			b.rod(Vector3(0, foot * 0.55, 0), Vector3(0, foot + 0.05, 0), thick * 0.62, thick * 0.5, 5, limb.darkened(0.16))
			b.box(Vector3(0, foot + 0.035, 0.012), Vector3(thick * 1.3, 0.07, thick * 1.5), dark))
	return root

static func _beast_body(b: Builder, kind: String, coat: Color, dark: Color) -> void:
	match kind:
		"cow":
			b.blob(Vector3(0, 0.04, -0.02), Vector3(0.34, 0.3, 0.55), coat, 9, 0.04)
			b.blob(Vector3(0.14, 0.12, -0.18), Vector3(0.24, 0.2, 0.26), Color("#f0ead8"), 7, 0.25)
			b.blob(Vector3(-0.17, 0.02, 0.22), Vector3(0.2, 0.2, 0.2), Color("#f0ead8"), 7, 0.3)
			b.blob(Vector3(0, -0.23, -0.2), Vector3(0.13, 0.09, 0.14), Color("#e8a8a0"), 6, 0.05)
			b.rod(Vector3(0, 0.12, 0.42), Vector3(0, 0.24, 0.64), 0.19, 0.14, 7, coat)
			b.blob(Vector3(0, 0.26, 0.7), Vector3(0.17, 0.17, 0.18), coat, 8, 0.03)
			b.box(Vector3(0, 0.17, 0.85), Vector3(0.21, 0.14, 0.13), Color("#d8a890"))
			for x in [-0.07, 0.07]:
				b.box(Vector3(x, 0.18, 0.92), Vector3(0.035, 0.035, 0.015), dark)
				b.box(Vector3(x * 1.7, 0.32, 0.84), Vector3(0.04, 0.035, 0.02), Color("#14100e"))
				b.rod(Vector3(x * 1.6, 0.4, 0.7), Vector3(x * 3.4, 0.52, 0.72), 0.04, 0.008, 5, Color("#e8e0c8"))
				b.rod(Vector3(x * 2.0, 0.31, 0.66), Vector3(x * 3.8, 0.28, 0.62), 0.045, 0.03, 4, coat.darkened(0.15))
			b.rod(Vector3(0, 0.18, -0.56), Vector3(0, -0.2, -0.66), 0.028, 0.02, 4, coat.darkened(0.2))
			b.blob(Vector3(0, -0.24, -0.67), Vector3(0.05, 0.08, 0.05), dark, 5, 0.2)
		"sheep":
			b.blob(Vector3(0, 0.03, -0.02), Vector3(0.3, 0.27, 0.42), coat, 9, 0.14)
			for i in 9:
				var a := TAU * i / 9.0
				b.blob(Vector3(cos(a) * 0.21, 0.09 + 0.08 * sin(a * 2.0), sin(a) * 0.3), Vector3(0.12, 0.11, 0.12), coat.darkened(0.04 * (i % 3)), 6, 0.2)
			b.blob(Vector3(0, 0.13, 0.46), Vector3(0.12, 0.13, 0.14), dark, 7, 0.03)
			b.blob(Vector3(0, 0.24, 0.43), Vector3(0.11, 0.07, 0.1), coat, 6, 0.2)
			for x in [-0.055, 0.055]:
				b.box(Vector3(x, 0.15, 0.595), Vector3(0.028, 0.028, 0.012), Color("#e8e0c8"))
				b.rod(Vector3(x * 2.0, 0.19, 0.44), Vector3(x * 4.0, 0.13, 0.42), 0.035, 0.015, 4, dark)
			b.blob(Vector3(0, 0.1, -0.45), Vector3(0.07, 0.08, 0.06), coat, 6, 0.2)
		"deer":
			b.blob(Vector3(0, 0.02, 0), Vector3(0.2, 0.2, 0.38), coat, 9, 0.03)
			b.rod(Vector3(0, 0.08, 0.26), Vector3(0, 0.42, 0.45), 0.11, 0.07, 6, coat)
			b.blob(Vector3(0, 0.46, 0.5), Vector3(0.09, 0.09, 0.11), coat.lightened(0.06), 7, 0.03)
			b.rod(Vector3(0, 0.44, 0.56), Vector3(0, 0.4, 0.7), 0.055, 0.03, 5, coat.lightened(0.12))
			for x in [-0.05, 0.05]:
				b.box(Vector3(x, 0.49, 0.585), Vector3(0.025, 0.025, 0.012), Color("#14100e"))
				b.rod(Vector3(x * 1.3, 0.52, 0.47), Vector3(x * 3.0, 0.62, 0.45), 0.035, 0.006, 4, coat.darkened(0.15))
				var beam := Vector3(x * 3.2, 0.8, 0.4)
				b.rod(Vector3(x, 0.54, 0.48), beam, 0.022, 0.016, 4, Color("#d8ccb0"))
				b.rod(beam, beam + Vector3(x * 2.0, 0.14, 0.1), 0.016, 0.004, 4, Color("#d8ccb0"))
				b.rod(beam, beam + Vector3(x * 0.5, 0.18, -0.08), 0.016, 0.004, 4, Color("#d8ccb0"))
			b.blob(Vector3(0, 0.08, -0.39), Vector3(0.06, 0.08, 0.05), Color("#f0ead8"), 5, 0.1)

static func _chicken(feathers: Color) -> Node3D:
	var root := Node3D.new()
	_part(root, Vector3(0, 0.24, 0), "torso", func(b: Builder):
		b.blob(Vector3(0, 0.02, -0.02), Vector3(0.14, 0.13, 0.18), feathers, 8, 0.06)
		for x in [-0.12, 0.12]:
			b.blob(Vector3(x, 0.05, -0.03), Vector3(0.04, 0.08, 0.13), feathers.darkened(0.12), 6, 0.1)
		b.rod(Vector3(0, 0.08, 0.1), Vector3(0, 0.22, 0.17), 0.065, 0.045, 6, feathers)
		b.blob(Vector3(0, 0.25, 0.18), Vector3(0.062, 0.062, 0.065), feathers, 6, 0.02)
		b.rod(Vector3(0, 0.245, 0.23), Vector3(0, 0.23, 0.31), 0.028, 0.003, 4, Color("#e8a428"))
		b.box(Vector3(0, 0.33, 0.17), Vector3(0.022, 0.06, 0.09), Color("#d8322a"))
		b.box(Vector3(0, 0.19, 0.23), Vector3(0.02, 0.05, 0.025), Color("#d8322a"))
		for x in [-0.052, 0.052]:
			b.box(Vector3(x, 0.265, 0.21), Vector3(0.016, 0.016, 0.016), Color("#14100e"))
		for i in 3:
			b.rod(Vector3((i - 1) * 0.04, 0.05, -0.15), Vector3((i - 1) * 0.09, 0.22 + 0.02 * (i % 2), -0.3), 0.03, 0.006, 4, feathers.darkened(0.18)))
	for leg in [["leg_l", -0.06], ["leg_r", 0.06]]:
		_part(root, Vector3(leg[1], 0.13, 0), leg[0], func(b: Builder):
			b.rod(Vector3.ZERO, Vector3(0, -0.12, 0), 0.014, 0.012, 4, Color("#e8a428"))
			for toe in [Vector3(-0.04, -0.125, 0.05), Vector3(0, -0.125, 0.065), Vector3(0.04, -0.125, 0.05)]:
				b.rod(Vector3(0, -0.12, 0), toe, 0.01, 0.004, 3, Color("#e8a428")))
	return root

static func _scarab(shell: Color) -> Node3D:
	var root := Node3D.new()
	_part(root, Vector3(0, 0.3, 0), "torso", func(b: Builder):
		b.fixed = "metal"
		b.blob(Vector3(0, 0.02, -0.14), Vector3(0.36, 0.24, 0.42), shell, 10, 0.03)
		b.box(Vector3(0, 0.26, -0.14), Vector3(0.022, 0.02, 0.7), Color("#e0b83a"))
		b.blob(Vector3(0, 0.0, 0.3), Vector3(0.24, 0.16, 0.17), shell.darkened(0.2), 9, 0.03)
		b.blob(Vector3(0, -0.02, 0.5), Vector3(0.14, 0.1, 0.11), shell.darkened(0.35), 7, 0.05)
		for x in [-0.08, 0.08]:
			b.box(Vector3(x, 0.04, 0.59), Vector3(0.05, 0.045, 0.02), Color("#ff9a2a"))
			b.rod(Vector3(x, -0.05, 0.57), Vector3(x * 2.0, -0.1, 0.75), 0.035, 0.02, 4, Color("#c8b060"))
			b.rod(Vector3(x * 2.0, -0.1, 0.75), Vector3(x * 0.5, -0.12, 0.84), 0.02, 0.003, 4, Color("#c8b060"))
			b.rod(Vector3(x * 0.7, 0.07, 0.56), Vector3(x * 2.6, 0.24, 0.72), 0.012, 0.004, 3, shell.darkened(0.5))
		# the middle pair of six legs
		for x in [-1, 1]:
			b.rod(Vector3(x * 0.3, -0.04, 0.04), Vector3(x * 0.56, 0.04, 0.06), 0.04, 0.03, 4, shell.darkened(0.45))
			b.rod(Vector3(x * 0.56, 0.04, 0.06), Vector3(x * 0.68, -0.28, 0.1), 0.03, 0.01, 4, shell.darkened(0.5)))
	for leg in [["leg_l", -1, 0.26], ["leg_r", 1, 0.26], ["arm_l", -1, -0.28], ["arm_r", 1, -0.28]]:
		var x: int = leg[1]
		_part(root, Vector3(x * 0.26, 0.26, leg[2]), leg[0], func(b: Builder):
			var lean: float = 0.14 if leg[2] > 0.0 else -0.16
			var knee := Vector3(x * 0.26, 0.08, lean)
			b.rod(Vector3.ZERO, knee, 0.045, 0.032, 4, shell.darkened(0.45))
			b.rod(knee, Vector3(x * 0.38, -0.25, lean * 1.7), 0.032, 0.01, 4, shell.darkened(0.5)))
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
	b.tex = {"rock": "rock", "oak": "plank", "yew": "plank", "bench": "plank", "vault": "plank", "chest": "plank", "waypost": "plank",
		"loom": "plank", "beam": "plank", "furnace": "brick", "range": "brick", "altar": "brick", "prayer": "brick", "anvil": "metal",
		"cauldron": "metal", "cage": "metal", "face": "rock", "obelisk": "rock", "ruin": "brick", "site": "rock"}.get(model, "grain")
	match model:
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
			b.smooth = true
			if spent:
				# a stump with its rings, and chips about it
				b.rod(Vector3.ZERO, Vector3(0, 0.24, 0), 0.22, 0.17, 7, wood)
				b.frustum(Vector3(0, 0.241, 0), 0.14, 0.14, 0.012, 7, Color("#c8a468"))
				b.frustum(Vector3(0, 0.248, 0), 0.07, 0.07, 0.012, 7, Color("#a88450"))
				for i in 4:
					b.box(Vector3(sin(i * 2.1) * 0.34, 0.025, cos(i * 2.1) * 0.34), Vector3(0.1, 0.04, 0.07), Color("#c8a468"))
			elif model == "yew":
				_broadleaf(b, Vector3.ZERO, 1.12, 1.3, color, wood.darkened(0.15), 1.25)
				for p in [Vector3(0.3, 1.25, 0.3), Vector3(-0.35, 1.5, 0.15), Vector3(0.1, 1.75, -0.3), Vector3(-0.1, 1.2, 0.4)]:
					b.blob(p, Vector3(0.045, 0.045, 0.045), Color("#c8322a"), 5, 0.0)
			else:
				_broadleaf(b, Vector3.ZERO, 1.0, 0.6, color, wood)
		"rock":
			b.tex = "rock"
			# a cluster of angular crags
			for c in [[Vector3(0, 0, -0.02), 0.34, 0.6, 0.3], [Vector3(0.27, 0, 0.14), 0.22, 0.34, 1.5], [Vector3(-0.27, 0, 0.1), 0.2, 0.3, 2.6], [Vector3(-0.08, 0, 0.3), 0.14, 0.18, 0.9]]:
				var base: Vector3 = c[0]
				var r: float = c[1]
				var h: float = c[2]
				b.frustum(base, r * 1.15, r * 0.82, h * 0.55, 5, stone.darkened(0.1), c[3])
				b.frustum(base + Vector3(0, h * 0.55, 0), r * 0.82, r * 0.3, h * 0.45, 5, stone.lightened(0.05), c[3])
			if not spent:
				# ore breaking through the faces
				b.tex = "metal"
				var bright := color.lightened(0.2)
				for p in [Vector3(0.04, 0.55, 0.12), Vector3(-0.2, 0.34, 0.24), Vector3(0.3, 0.3, 0.27), Vector3(0.16, 0.34, -0.26), Vector3(-0.3, 0.24, -0.06), Vector3(0.0, 0.24, 0.34)]:
					b.blob(p, Vector3(0.085, 0.07, 0.085), bright, 5, 0.45)
		"deer":
			if not spent:
				b.blob(Vector3(0, 0.55, -0.02), Vector3(0.19, 0.19, 0.36), color, 8, 0.03)
				b.rod(Vector3(0, 0.6, 0.24), Vector3(0, 0.92, 0.42), 0.1, 0.065, 6, color)
				b.blob(Vector3(0, 0.96, 0.46), Vector3(0.085, 0.085, 0.1), color.lightened(0.06), 7, 0.03)
				b.rod(Vector3(0, 0.94, 0.52), Vector3(0, 0.9, 0.66), 0.05, 0.028, 5, color.lightened(0.12))
				b.blob(Vector3(0, 0.6, -0.39), Vector3(0.055, 0.07, 0.05), Color("#f0ead8"), 5, 0.1)
				for x in [-0.05, 0.05]:
					b.box(Vector3(x, 0.99, 0.54), Vector3(0.024, 0.024, 0.012), Color("#14100e"))
					var beam := Vector3(x * 3.2, 1.3, 0.36)
					b.rod(Vector3(x, 1.03, 0.44), beam, 0.02, 0.014, 4, Color("#d8ccb0"))
					b.rod(beam, beam + Vector3(x * 2.0, 0.13, 0.09), 0.014, 0.004, 4, Color("#d8ccb0"))
					b.rod(beam, beam + Vector3(x * 0.4, 0.17, -0.08), 0.014, 0.004, 4, Color("#d8ccb0"))
				for x in [-0.12, 0.12]:
					for z in [-0.24, 0.22]:
						b.rod(Vector3(x, 0.48, z), Vector3(x, 0.24, z + 0.03), 0.055, 0.032, 5, color.darkened(0.08))
						b.rod(Vector3(x, 0.24, z + 0.03), Vector3(x, 0.02, z), 0.03, 0.024, 5, color.darkened(0.2))
			# tracks in the earth
			for i in 3:
				b.box(Vector3(0.28 - i * 0.05, 0.012, -0.36 + i * 0.3), Vector3(0.09, 0.02, 0.11), Color("#5a4a3a"))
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
			b.tex = "plank"
			b.box(Vector3(0, 0.2, 0), Vector3(0.68, 0.36, 0.46), color)
			var lid_at := Vector3(0, 0.38, 0) if not spent else Vector3(0, 0.5, -0.24)
			b.box(lid_at + Vector3(0, 0.04, 0), Vector3(0.72, 0.08, 0.5), color.darkened(0.18))
			b.box(lid_at + Vector3(0, 0.11, 0), Vector3(0.72, 0.08, 0.36), color.darkened(0.25))
			b.tex = "metal"
			for x in [-0.25, 0.25]:
				b.box(Vector3(x, 0.2, 0), Vector3(0.07, 0.38, 0.48), Color("#4a4e58"))
				b.box(lid_at + Vector3(x, 0.09, 0), Vector3(0.07, 0.13, 0.48), Color("#4a4e58"))
			b.box(Vector3(0, 0.3, 0.24), Vector3(0.12, 0.14, 0.04), Color("#e3b341"))
			if spent:
				b.blob(Vector3(0, 0.38, 0), Vector3(0.24, 0.07, 0.15), Color("#e3b341"), 7, 0.3)
		"vault":
			b.box(Vector3(0, 0.3, 0), Vector3(0.9, 0.56, 0.6), wood)
			b.box(Vector3(0, 0.66, 0), Vector3(0.96, 0.18, 0.66), wood.darkened(0.2))
			for x in [-0.3, 0.3]:
				b.box(Vector3(x, 0.38, 0), Vector3(0.09, 0.78, 0.7), color)
			b.emblem(Vector3(0, 0.4, 0.33), 0.14, color)
		"furnace":
			b.tex = "brick"
			b.frustum(Vector3.ZERO, 0.54, 0.5, 0.18, 8, stone.darkened(0.15))
			b.frustum(Vector3(0, 0.18, 0), 0.48, 0.38, 0.66, 8, stone)
			b.frustum(Vector3(0, 0.84, 0), 0.4, 0.42, 0.08, 8, stone.darkened(0.2))
			b.frustum(Vector3(0, 0.92, 0), 0.24, 0.15, 0.55, 6, stone.darkened(0.2))
			b.box(Vector3(0, 1.49, 0), Vector3(0.34, 0.08, 0.34), stone.darkened(0.3))
			# the mouth, with coals in it and an arch over it
			b.box(Vector3(0, 0.34, 0.41), Vector3(0.34, 0.3, 0.1), Color("#1a1210"))
			b.box(Vector3(0, 0.52, 0.45), Vector3(0.44, 0.09, 0.08), stone.lightened(0.15))
			b.tex = "metal"
			for i in 4:
				b.blob(Vector3(-0.11 + i * 0.073, 0.24, 0.46), Vector3(0.05, 0.035, 0.035), color.lightened(0.15 * (i % 2)), 5, 0.3)
			for x in [-0.2, 0.2]:
				b.box(Vector3(x, 0.34, 0.47), Vector3(0.05, 0.34, 0.04), Color("#3a3c44"))
		"anvil":
			b.tex = "plank"
			b.frustum(Vector3.ZERO, 0.26, 0.21, 0.3, 8, wood)
			b.tex = "metal"
			b.box(Vector3(0, 0.33, 0), Vector3(0.3, 0.06, 0.36), iron.darkened(0.15))
			b.box(Vector3(0, 0.4, 0), Vector3(0.14, 0.1, 0.2), iron)
			b.box(Vector3(0, 0.51, -0.04), Vector3(0.24, 0.12, 0.5), color)
			b.box(Vector3(0, 0.575, -0.04), Vector3(0.22, 0.012, 0.48), color.lightened(0.3))
			b.rod(Vector3(0, 0.52, 0.21), Vector3(0, 0.53, 0.46), 0.085, 0.006, 6, color)
			# a hammer left leaning
			b.rod(Vector3(0.22, 0.02, 0.1), Vector3(0.17, 0.42, 0.0), 0.022, 0.022, 4, wood)
			b.box(Vector3(0.17, 0.44, 0.0), Vector3(0.09, 0.09, 0.17), iron.lightened(0.15))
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
static func structure(b: Builder, kind: String, at: Vector3, roof: Builder = null) -> void:
	var stone := Color("#a8a69c")
	var timber := Color("#5a3e28")
	var was := b.tex
	match kind:
		"house":
			var pick := absi(hash(Vector2i(int(at.x), int(at.z))))
			var plaster: Color = [Color("#e0d4b4"), Color("#d8c4a0"), Color("#c8b89c"), Color("#e4dcc8")][pick % 4]
			var tiles: Color = [Color("#8a4a34"), Color("#7a3c30"), Color("#4a5a6a"), Color("#b89a4a")][(pick / 4) % 4]
			var stone_walls := (pick / 16) % 3 == 0
			b.tex = "brick"
			b.box(at + Vector3(0, 0.14, 0), Vector3(2.92, 0.28, 2.92), Color("#77746c"))
			b.tex = "brick" if stone_walls else "grain"
			b.box(at + Vector3(0, 0.98, 0), Vector3(2.66, 1.42, 2.66), Color("#a49c8c") if stone_walls else plaster)
			b.tex = "plank"
			for x in [-1.33, 1.33]:
				for z in [-1.33, 1.33]:
					b.box(at + Vector3(x, 0.98, z), Vector3(0.14, 1.46, 0.14), timber)
			for y in [0.34, 1.66]:
				for z in [-1.34, 1.34]:
					b.box(at + Vector3(0, y, z), Vector3(2.74, 0.11, 0.07), timber)
				for x in [-1.34, 1.34]:
					b.box(at + Vector3(x, y, 0), Vector3(0.07, 0.11, 2.74), timber)
			if not stone_walls:
				for x in [-0.45, 0.45]:
					b.box(at + Vector3(x, 0.98, 1.34), Vector3(0.09, 1.4, 0.06), timber)
				for side in [-1, 1]:
					b.rod(at + Vector3(side * 1.28, 0.38, 1.36), at + Vector3(side * 0.5, 1.6, 1.36), 0.045, 0.045, 4, timber)
			# door in its frame, with a step and an iron ring
			b.box(at + Vector3(0, 0.78, 1.36), Vector3(0.66, 1.06, 0.06), timber.darkened(0.25))
			b.box(at + Vector3(0, 0.77, 1.39), Vector3(0.52, 0.98, 0.05), Color("#6a4426"))
			b.box(at + Vector3(0.16, 0.74, 1.43), Vector3(0.07, 0.07, 0.03), Color("#c8a040"))
			b.tex = "brick"
			b.box(at + Vector3(0, 0.16, 1.55), Vector3(0.8, 0.14, 0.3), Color("#8a877e"))
			b.tex = "plank"
			for face in [[Vector3(-0.9, 1.05, 1.36), true], [Vector3(0.9, 1.05, 1.36), true], [Vector3(-1.36, 1.05, 0.2), false], [Vector3(1.36, 1.05, 0.2), false]]:
				var c: Vector3 = at + face[0]
				var front: bool = face[1]
				var wide := Vector3(1, 0, 0) if front else Vector3(0, 0, 1)
				var deep := Vector3(0, 0, 1) if front else Vector3(1, 0, 0)
				b.box(c, wide * 0.5 + deep * 0.05 + Vector3(0, 0.5, 0), timber.darkened(0.2))
				b.box(c, wide * 0.38 + deep * 0.07 + Vector3(0, 0.38, 0), Color("#f0c870"))
				b.box(c, wide * 0.035 + deep * 0.09 + Vector3(0, 0.38, 0), timber)
				b.box(c, wide * 0.38 + deep * 0.09 + Vector3(0, 0.035, 0), timber)
				for k in [-0.34, 0.34]:
					b.box(c + wide * k, wide * 0.14 + deep * 0.06 + Vector3(0, 0.48, 0), Color("#3f6a4a") if pick % 2 else Color("#7a4a30"))
				b.box(c + Vector3(0, -0.3, 0), wide * 0.56 + deep * 0.12 + Vector3(0, 0.06, 0), timber)
			var top: Builder = roof if roof else b
			top.gable(at + Vector3(0, 1.72, 0), 2.7, 2.7, 1.25, tiles, plaster)
			top.tex = "brick"
			top.box(at + Vector3(0.75, 2.62, -0.55), Vector3(0.32, 0.95, 0.32), Color("#77746c"))
			top.box(at + Vector3(0.75, 3.12, -0.55), Vector3(0.4, 0.08, 0.4), Color("#5a574f"))
		"tower":
			var c := at + Vector3(0.5, 0, 0.5)
			b.tex = "brick"
			b.frustum(c, 1.05, 0.9, 3.0, 8, stone, PI / 8.0)
			b.frustum(c + Vector3(0, 3.0, 0), 1.12, 1.12, 0.22, 8, stone.darkened(0.12), PI / 8.0)
			for i in 8:
				b.box(c + Vector3(sin(TAU * i / 8.0) * 1.0, 3.36, cos(TAU * i / 8.0) * 1.0), Vector3(0.26, 0.28, 0.26), stone)
			b.tex = "roof"
			b.frustum(c + Vector3(0, 3.22, 0), 0.8, 0.0, 1.2, 8, Color("#2a6a5a"))
			for y in [1.1, 2.2]:
				for k in [0.0, PI / 2.0, PI, PI * 1.5]:
					var out := Vector3(sin(k), 0, cos(k))
					b.box(c + out * (0.96 if y < 2.0 else 0.91) + Vector3(0, y, 0), Vector3(0.12 + absf(out.z) * 0.04, 0.42, 0.12 + absf(out.x) * 0.04), Color("#1a1a20"))
			b.box(c + Vector3(0, 0.45, 0.99), Vector3(0.6, 0.9, 0.08), Color("#4a2e1a"))
			b.box(c + Vector3(0, 4.75, 0), Vector3(0.05, 0.75, 0.05), timber)
			b.tri(c + Vector3(0, 5.1, 0), c + Vector3(0, 4.82, 0), c + Vector3(0.6, 4.96, 0), Color("#1f8a5e"), c + Vector3(0.2, 4.9, -1))
			b.tri(c + Vector3(0, 5.1, 0), c + Vector3(0, 4.82, 0), c + Vector3(0.6, 4.96, 0), Color("#1f8a5e"), c + Vector3(0.2, 4.9, 1))
		"well":
			b.tex = "brick"
			b.frustum(at, 0.45, 0.45, 0.5, 8, stone)
			b.frustum(at + Vector3(0, 0.5, 0), 0.32, 0.32, 0.03, 8, Color("#3f7fae"))
			for x in [-0.4, 0.4]:
				b.box(at + Vector3(x, 0.8, 0), Vector3(0.09, 1.0, 0.09), timber)
			b.frustum(at + Vector3(0, 1.3, 0), 0.65, 0.05, 0.45, 4, Color("#8a4a34"), PI / 4.0)
		"fence":
			b.tex = "plank"
			b.box(at + Vector3(0, 0.3, 0), Vector3(0.1, 0.6, 0.1), timber)
			for y in [0.25, 0.48]:
				b.box(at + Vector3(0, y, 0), Vector3(1.0, 0.06, 0.05), timber.lightened(0.1))
		"column":
			b.tex = "grain"
			var marble := Color("#e4dcc4")
			b.box(at + Vector3(0, 0.1, 0), Vector3(0.7, 0.2, 0.7), marble.darkened(0.15))
			b.frustum(at + Vector3(0, 0.2, 0), 0.25, 0.2, 2.1, 8, marble)
			b.frustum(at + Vector3(0, 2.3, 0), 0.22, 0.38, 0.24, 8, Color("#2f9a6a"))
			b.box(at + Vector3(0, 2.62, 0), Vector3(0.72, 0.16, 0.72), marble)
		"banner_emerald", "banner_sapphire":
			b.tex = "cloth"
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
			b.tex = "cloth"
			var hide := Color("#4a3430")
			b.frustum(at, 1.6, 0.05, 1.7, 4, hide, PI / 4.0, 0.7)
			b.box(at + Vector3(0, 1.75, 0), Vector3(0.07, 0.3, 0.07), timber)
			b.box(at + Vector3(0, 0.45, 0.75), Vector3(0.5, 0.9, 0.05), Color("#140c10"))
		"ruin_house":
			b.tex = "brick"
			var old := Color("#6a5e58")
			b.box(at + Vector3(0, 0.1, 0), Vector3(2.9, 0.2, 2.9), old.darkened(0.3))
			b.box(at + Vector3(-1.3, 0.8, 0), Vector3(0.25, 1.4, 2.7), old)
			b.box(at + Vector3(-0.5, 0.55, -1.3), Vector3(1.6, 0.9, 0.25), old.darkened(0.1))
			b.box(at + Vector3(1.3, 0.35, 0.6), Vector3(0.25, 0.5, 1.3), old)
			b.box(at + Vector3(-1.3, 1.65, -0.9), Vector3(0.28, 0.45, 0.6), old.darkened(0.2))
			b.box(at + Vector3(0.3, 0.3, 0.2), Vector3(1.6, 0.12, 0.14), timber.darkened(0.3))
		"palisade":
			b.tex = "plank"
			for i in 3:
				var x := -0.33 + i * 0.33
				b.frustum(at + Vector3(x, 0, 0), 0.17, 0.15, 1.3, 6, timber.lightened(0.05 * i))
				b.frustum(at + Vector3(x, 1.3, 0), 0.15, 0.0, 0.3, 6, timber.lightened(0.2))
		"black_cube":
			b.tex = "rock"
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
			b.tex = "brick"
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
			b.tex = "grain"
			var plaster := Color("#d8d0bc")
			b.box(at + Vector3(0, 0.95, 0), Vector3(4.8, 1.9, 2.7), plaster)
			b.tex = "roof"
			b.frustum(at + Vector3(0, 1.9, 0), 3.5, 0.3, 1.1, 4, Color("#2a6a5a"), PI / 4.0, 0.6)
			for x in [-1.6, 0.0, 1.6]:
				b.box(at + Vector3(x, 0.62, 1.37), Vector3(0.62, 1.2, 0.05), Color("#2a2420"))
				b.frustum(at + Vector3(x, 1.22, 1.36), 0.36, 0.0, 0.3, 4, Color("#2a2420"), 0.0, 0.1)
			b.box(at + Vector3(2.0, 2.3, 0), Vector3(0.8, 1.6, 0.8), plaster.darkened(0.08))
			b.frustum(at + Vector3(2.0, 3.1, 0), 0.7, 0.0, 0.8, 4, Color("#2a6a5a"), PI / 4.0)
			b.emblem(at + Vector3(2.0, 2.6, 0.43), 0.24, Color("#f2c84a"))
		"throne":
			b.tex = "metal"
			var gold := Color("#d8a83a")
			b.box(at + Vector3(0, 0.1, 0), Vector3(1.5, 0.2, 1.3), stone)
			b.box(at + Vector3(0, 0.45, -0.05), Vector3(0.8, 0.5, 0.7), gold)
			b.box(at + Vector3(0, 1.25, -0.36), Vector3(0.86, 1.4, 0.16), gold.darkened(0.15))
			b.box(at + Vector3(0, 1.2, -0.27), Vector3(0.5, 0.9, 0.04), Color("#7a1f2a"))
		"pylon":
			b.tex = "brick"
			var sand := Color("#d8c090")
			var c := at + Vector3(0.5, 0, 0)
			b.frustum(c, 1.25, 0.85, 3.0, 4, sand, PI / 4.0, 0.55)
			b.box(c + Vector3(0, 3.1, 0), Vector3(1.4, 0.2, 0.8), sand.lightened(0.1))
			b.box(c + Vector3(0, 2.2, 0.45), Vector3(0.8, 0.16, 0.05), Color("#2257b8"))
			b.box(c + Vector3(0, 1.5, 0.52), Vector3(0.18, 0.9, 0.05), Color("#f2c84a"))
		"obelisk_tall":
			b.tex = "brick"
			b.box(at + Vector3(0, 0.15, 0), Vector3(0.9, 0.3, 0.9), stone)
			b.frustum(at + Vector3(0, 0.3, 0), 0.34, 0.2, 3.2, 4, Color("#d8c090"), PI / 4.0)
			b.frustum(at + Vector3(0, 3.5, 0), 0.2, 0.0, 0.35, 4, Color("#f2c84a"), PI / 4.0)
	b.tex = was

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

## A broadleaf tree: flared roots, a bent trunk, boughs, and leaf on each bough.
static func _broadleaf(b: Builder, at: Vector3, s: float, turn: float, leaf: Color, trunk: Color, high: float = 1.0) -> void:
	b.tex = "plank"
	var lean := Vector3(cos(turn), 0, sin(turn)) * 0.07 * s
	var knee := at + lean + Vector3(0, 0.48 * s, 0)
	var fork := at + Vector3(0, 0.9 * s * high, 0)
	b.rod(at, knee, 0.17 * s, 0.12 * s, 6, trunk)
	b.rod(knee, fork, 0.12 * s, 0.09 * s, 6, trunk.lightened(0.04))
	for i in 3:
		var a := turn + TAU * i / 3.0 + 0.4
		var out := Vector3(cos(a), 0, sin(a))
		b.rod(at + Vector3(0, 0.2 * s, 0), at + out * 0.34 * s, 0.085 * s, 0.015, 4, trunk.darkened(0.12))
	for i in 3:
		var a := turn + TAU * i / 3.0
		var out := Vector3(cos(a), 0, sin(a))
		var end := fork + (out * 0.42 + Vector3(0, 0.18 + 0.11 * i, 0)) * s
		b.tex = "plank"
		b.rod(fork - Vector3(0, 0.18 * s, 0), end, 0.07 * s, 0.025 * s, 4, trunk)
		b.tex = "leaf"
		b.blob(end + Vector3(0, 0.08 * s, 0), Vector3(0.39, 0.29, 0.39) * s, leaf.lightened(0.07 * i - 0.07), 7, 0.24)
	b.tex = "leaf"
	b.blob(fork + Vector3(0, 0.56 * s * high, 0), Vector3(0.52, 0.42 * high, 0.52) * s, leaf.lightened(0.05), 8, 0.22)

## A fir: tiers of boughs with drooping, ragged tips.
static func _fir(b: Builder, at: Vector3, s: float, turn: float, leaf: Color, trunk: Color) -> void:
	b.tex = "plank"
	b.rod(at, at + Vector3(0, 0.75 * s, 0), 0.13 * s, 0.08 * s, 6, trunk)
	b.tex = "leaf"
	for tier in 4:
		var r := (0.74 - tier * 0.14) * s
		var y := (0.44 + tier * 0.37) * s
		var top := at + Vector3(0, y + 0.55 * s, 0)
		var rim: Array[Vector3] = []
		for i in 12:
			var a := turn + TAU * i / 12.0 + tier * 0.26
			var reach := r if i % 2 == 0 else r * 0.68
			rim.append(at + Vector3(cos(a) * reach, y - (0.07 * s if i % 2 == 0 else -0.05 * s), sin(a) * reach))
		var tone := leaf.lightened(tier * 0.045)
		for i in 12:
			var next: Vector3 = rim[(i + 1) % 12]
			b.tri(rim[i], next, top, tone.darkened(0.08 if i % 2 else 0.0), at + Vector3(0, y, 0))
			b.tri(rim[i], next, at + Vector3(0, y + 0.16 * s, 0), tone.darkened(0.35), top)

static func prop(b: Builder, model: String, at: Vector3, color: Color, rng: RandomNumberGenerator) -> void:
	var s := rng.randf_range(0.8, 1.3)
	var turn := rng.randf_range(0.0, TAU)
	var trunk := Color("#6a4a30")
	var was := b.tex
	b.smooth = true
	match model:
		"pine":
			_fir(b, at, s, turn, color, trunk)
		"oak":
			_broadleaf(b, at, s, turn, color, trunk)
		"palm":
			b.tex = "plank"
			var lean := Vector3(cos(turn), 0, sin(turn)) * 0.09 * s
			for i in 4:
				b.frustum(at + lean * i + Vector3(0, i * 0.38 * s, 0), (0.13 - i * 0.012) * s, (0.1 - i * 0.012) * s, 0.4 * s, 6, Color("#8a6a40").darkened(0.06 * (i % 2)), turn)
			var top := at + lean * 4 + Vector3(0, 1.56 * s, 0)
			b.tex = "leaf"
			for i in 7:
				var a := turn + TAU * i / 7.0
				var out := Vector3(cos(a), 0, sin(a))
				var side := Vector3(-sin(a), 0, cos(a)) * 0.15 * s
				var mid := top + out * 0.5 * s + Vector3(0, 0.16 * s, 0)
				var tip := top + out * 1.0 * s - Vector3(0, 0.22 * s, 0)
				b.tri(top, mid + side, mid - side, color, top + Vector3(0, -1, 0))
				b.tri(mid + side, mid - side, tip, color.darkened(0.12), mid + Vector3(0, -1, 0))
			b.blob(top, Vector3(0.11, 0.09, 0.11) * s, Color("#7a5a2a"), 5)
		"dead_tree":
			b.tex = "plank"
			b.frustum(at, 0.18 * s, 0.05 * s, 1.3 * s, 5, color, turn)
			for i in 3:
				var a := turn + TAU * i / 3.0
				var from := at + Vector3(0, (0.55 + i * 0.24) * s, 0)
				var tip := from + Vector3(cos(a) * 0.55, 0.38, sin(a) * 0.55) * s
				var side := Vector3(-sin(a), 0, cos(a)) * 0.06
				b.tri(from + side, from - side, tip, color.darkened(0.1), from + Vector3(0, -1, 0))
				b.tri(from + Vector3(0, 0.12, 0), from + side, tip, color, from + Vector3(0, -1, 0))
				b.tri(from + Vector3(0, 0.12, 0), from - side, tip, color, from + Vector3(0, -1, 0))
		"black_spire":
			b.tex = "rock"
			b.frustum(at, 0.34 * s, 0.1 * s, 1.3 * s, 4, color, turn)
			b.frustum(at + Vector3(0, 1.3 * s, 0), 0.1 * s, 0.0, 0.5 * s, 4, Color("#6a1c30"), turn)
		"crystal_reed":
			b.tex = "metal"
			for i in 4:
				var off := Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
				b.frustum(at + off, 0.06 * s, 0.0, rng.randf_range(0.5, 1.3) * s, 4, color.lightened(i * 0.08), turn)
		"bones":
			b.tex = "grain"
			b.box(at + Vector3(0, 0.05, 0), Vector3(0.5 * s, 0.07, 0.08), color.darkened(0.15))
			b.blob(at + Vector3(0.1, 0.1, 0.12), Vector3(0.1, 0.09, 0.11) * s, color, 6, 0.05)
			b.tex = "rock"
			b.blob(at + Vector3(-0.2, 0.08, -0.15), Vector3(0.24, 0.2, 0.22) * s, Color("#4a4640"), 6, 0.25)
	b.smooth = false
	b.tex = was

## Ground litter: tufts, flowers, stones and the like.
static func decoration(b: Builder, kind: String, at: Vector3, rng: RandomNumberGenerator) -> void:
	var was := b.tex
	var turn := rng.randf() * TAU
	var up := at + Vector3(0, -1, 0)
	var blade := func(off: Vector3, high: float, lean: Vector3, color: Color):
		var side := Vector3(cos(turn), 0, sin(turn)) * 0.035
		b.tri(at + off - side, at + off + side, at + off + lean + Vector3(0, high, 0), color, at + off + Vector3(cos(turn + 1.6), -0.3, sin(turn + 1.6)))
		b.tri(at + off + side, at + off - side, at + off + lean + Vector3(0, high, 0), color.darkened(0.15), at + off - Vector3(cos(turn + 1.6), 0.3, sin(turn + 1.6)))
	b.tex = "grain"
	match kind:
		"tuft", "dry_tuft", "reeds":
			var color := Color("#6fae44") if kind == "tuft" else (Color("#9a8450") if kind == "dry_tuft" else Color("#7a9a48"))
			for i in (7 if kind == "reeds" else 5):
				var off := Vector3(rng.randf_range(-0.14, 0.14), 0, rng.randf_range(-0.14, 0.14))
				var high := rng.randf_range(0.32, 0.6) if kind == "reeds" else rng.randf_range(0.12, 0.26)
				blade.call(off, high, off * 0.5, color.lightened(rng.randf() * 0.15))
				if kind == "reeds" and i < 2:
					b.box(at + off + Vector3(off.x * 0.5, high, off.z * 0.5), Vector3(0.035, 0.11, 0.035), Color("#6a4426"))
		"flower":
			var petal: Color = [Color("#e8d23a"), Color("#d8444a"), Color("#f0f0e8"), Color("#8a6ad8")][rng.randi() % 4]
			for i in 3:
				var off := Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))
				blade.call(off, 0.14, Vector3.ZERO, Color("#4a8a3a"))
				b.box(at + off + Vector3(0, 0.15, 0), Vector3(0.075, 0.03, 0.075), petal)
		"fern", "bush":
			b.tex = "leaf"
			b.smooth = true
			if kind == "fern":
				for i in 6:
					var a := turn + TAU * i / 6.0
					var out := Vector3(cos(a), 0, sin(a))
					var side := Vector3(-sin(a), 0, cos(a)) * 0.07
					b.tri(at + Vector3(0, 0.04, 0), at + out * 0.18 + side + Vector3(0, 0.2, 0), at + out * 0.18 - side + Vector3(0, 0.2, 0), Color("#3f7a46"), up)
					b.tri(at + out * 0.18 + side + Vector3(0, 0.2, 0), at + out * 0.18 - side + Vector3(0, 0.2, 0), at + out * 0.38 + Vector3(0, 0.08, 0), Color("#356a3c"), up)
			else:
				b.blob(at + Vector3(0, 0.16, 0), Vector3(0.28, 0.22, 0.28), Color("#3f8a3a"))
			b.smooth = false
		"pebbles":
			b.tex = "rock"
			for i in 3:
				var off := Vector3(rng.randf_range(-0.22, 0.22), 0.02, rng.randf_range(-0.22, 0.22))
				b.blob(at + off, Vector3(0.08, 0.05, 0.07) * rng.randf_range(0.6, 1.4), Color("#8a8880"), 5, 0.3)
		"mushroom", "glowcap":
			var cap := Color("#b8442a") if kind == "mushroom" else Color("#8dffd0")
			for i in 3:
				var off := Vector3(rng.randf_range(-0.16, 0.16), 0, rng.randf_range(-0.16, 0.16))
				var high := rng.randf_range(0.07, 0.15)
				b.box(at + off + Vector3(0, high / 2.0, 0), Vector3(0.03, high, 0.03), Color("#e8e0c8"))
				b.frustum(at + off + Vector3(0, high, 0), 0.07, 0.0, 0.05, 6, cap)
		"bone":
			b.box(at + Vector3(0, 0.03, 0), Vector3(0.28, 0.035, 0.04), Color("#d8d0b8"))
			b.box(at + Vector3(0.1, 0.03, 0.06), Vector3(0.04, 0.035, 0.16), Color("#c8c0a8"))
	b.tex = was

static func loot(item_id: String) -> MeshInstance3D:
	var b := Builder.new()
	var color := Color(DB.item(item_id).color)
	b.frustum(Vector3(0, 0.02, 0), 0.17, 0.03, 0.2, 4, color)
	b.box(Vector3(0.16, 0.05, 0.08), Vector3(0.1, 0.1, 0.1), color.darkened(0.2))
	return b.node()
