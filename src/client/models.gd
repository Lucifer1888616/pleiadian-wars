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
		# Every face is flat and shows its own shade.
		var shade := Style.facet(Style.vivid(color), (a + b + c) / 3.0)
		for v in [a, b, c]:
			# Baked ambient occlusion: things darken a little near the ground.
			st.set_color(shade.darkened(clampf(0.12 - v.y * 0.22, 0.0, 0.12)))
			st.set_normal(n)
			st.add_vertex(v)

	## A lumpy low-poly ball, for leaf clumps, boulders and heads.
	func blob(centre: Vector3, radius: Vector3, color: Color, sides: int = 7, lumpy: float = 0.14) -> void:
		sides = Style.sides(sides)
		var rings := [[-1.0, 0.0], [-0.42, 0.95], [0.45, 0.86], [1.0, 0.0]]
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
		sides = Style.sides(sides)
		rings = Style.rings(rings)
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

	## A smooth tube along a path of [centre, half width, half height], in any
	## direction. `belly` colours the underside.
	func tube(path: Array, sides: int, color: Color, belly: Variant = null, caps: bool = true, back: Variant = null, patches: Variant = null) -> void:
		sides = Style.sides(sides)
		var under: Color = color if belly == null else belly
		var rings: Array = []
		for k in path.size():
			var along: Vector3 = (path[mini(k + 1, path.size() - 1)][0] - path[maxi(k - 1, 0)][0]).normalized()
			var side := along.cross(Vector3.UP if absf(along.y) < 0.96 else Vector3.FORWARD).normalized()
			var up := side.cross(along).normalized()
			if absf(along.y) < 0.96 and up.y < 0.0:
				up = -up
			var ring: Array = []
			for i in sides:
				var a := TAU * i / sides
				var rx: float = path[k][1]
				var ry: float = path[k][2]
				var point: Vector3 = path[k][0] + side * sin(a) * rx + up * cos(a) * ry
				var normal := (side * sin(a) / maxf(rx, 0.001) + up * cos(a) / maxf(ry, 0.001)).normalized()
				var coat := color.lerp(under, clampf(-cos(a) * 1.6 - 0.2, 0.0, 1.0))
				if back != null:
					coat = coat.lerp(back, clampf(cos(a) * 2.0 - 1.0, 0.0, 1.0))
				if patches != null and sin(point.x * 8.0 + 2.1) * sin(point.y * 7.0 + 0.4) + sin(point.z * 9.0 + point.x * 5.0) * 0.6 > 0.42:
					coat = patches
				ring.append([point, normal, coat])
			rings.append(ring)
		for k in path.size() - 1:
			for i in sides:
				var j := (i + 1) % sides
				_smooth_tri(rings[k][i], rings[k][j], rings[k + 1][j])
				_smooth_tri(rings[k][i], rings[k + 1][j], rings[k + 1][i])
		if caps:
			for end in [0, path.size() - 1]:
				var out: Vector3 = (path[end][0] - path[1 if end == 0 else end - 1][0]).normalized()
				for i in sides:
					var a: Array = rings[end][i]
					var z: Array = rings[end][(i + 1) % sides]
					_smooth_tri([path[end][0], out, a[2]], [a[0], out, a[2]], [z[0], out, z[2]])

	## Three [point, normal, colour] corners, wound to face along their normals.
	func _smooth_tri(a: Array, b: Array, c: Array) -> void:
		var n: Vector3 = (b[0] - a[0]).cross(c[0] - a[0])
		if n.length_squared() < 1e-12:
			return
		var corners := [a, c, b] if n.dot(a[1] + b[1] + c[1]) > 0.0 else [a, b, c]
		var st := _surface()
		var middle: Vector3 = (a[0] + b[0] + c[0]) / 3.0
		var flat := Style.facet(Style.vivid((a[2] as Color).lerp(b[2], 0.5).lerp(c[2], 0.33)), middle)
		var face: Vector3 = (corners[2][0] - corners[0][0]).cross(corners[1][0] - corners[0][0]).normalized()
		for v in corners:
			st.set_color(flat.darkened(clampf(0.12 - v[0].y * 0.22, 0.0, 0.12)))
			st.set_normal(face)
			st.add_vertex(v[0])

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, inside: Vector3) -> void:
		tri(a, b, c, color, inside)
		tri(a, c, d, color, inside)

	## A prism or cone: `sides` faces from radius r0 (bottom) to r1 (top).
	func frustum(base: Vector3, r0: float, r1: float, h: float, sides: int, color: Color, turn: float = 0.0, squash: float = 1.0) -> void:
		sides = Style.sides(sides)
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
			# each course of shingles lifts a little over the one below
			var courses := maxi(int(rise * 6.0), 3)
			var lift := Vector3(0, 0.045, side * 0.012)
			for i in courses:
				var t0 := float(i) / courses
				var t1 := float(i + 1) / courses
				var low_l := eave_l.lerp(ridge_l, t0) + lift
				var low_r := eave_r.lerp(ridge_r, t0) + lift
				var tone := color.darkened(0.09 * (i % 2))
				quad(low_l, low_r, eave_r.lerp(ridge_r, t1), eave_l.lerp(ridge_l, t1), tone, inside)
				quad(eave_l.lerp(ridge_l, t0), eave_r.lerp(ridge_r, t0), low_r, low_l, tone.darkened(0.3), inside)
			tex = was
			box((eave_l + eave_r) / 2.0, Vector3(w * 2.0, 0.07, 0.08), color.darkened(0.3))
		for x in [-width / 2.0, width / 2.0]:
			var was := tex
			tex = "grain"
			tri(base + Vector3(x, 0, -depth / 2.0), base + Vector3(x, 0, depth / 2.0), base + Vector3(x, rise * 0.86, 0), end_color, base)
			tex = "plank"
			var out := signf(x)
			var timber := Color("#5a3e28")
			for side in [-1.0, 1.0]:
				rod(base + Vector3(x + out * over * 0.9, -0.08, side * d), base + Vector3(x + out * over * 0.9, rise, 0), 0.05, 0.05, 4, timber)
			rod(base + Vector3(x + out * 0.01, 0, 0), base + Vector3(x + out * 0.01, rise * 0.82, 0), 0.04, 0.04, 4, timber)
			rod(base + Vector3(x + out * 0.01, rise * 0.36, -depth * 0.26), base + Vector3(x + out * 0.01, rise * 0.36, depth * 0.26), 0.035, 0.035, 4, timber)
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
	if part == "head":
		holder.scale = Vector3.ONE * Style.HEAD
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
		"wraith":
			return _wraith(Color(colors.get("skin", "#dbe4ee")), Color(colors.get("cloth", "#8c9ab0")))
		"troll":
			return _troll(Color(colors.get("skin", "#93a8b8")), Color(colors.get("cloth", "#4c4a52")))
		"guardian":
			return _guardian(colors)
		"crab":
			return _crab(Color(colors.get("skin", "#d8643a")))
		"rat":
			return _rat(Color(colors.get("skin", "#7a6a5a")))
		"bat":
			return _bat(Color(colors.get("skin", "#4a3a5a")))
		"spider":
			return _spider(Color(colors.get("skin", "#2a2430")))
		"boar":
			return _boar(Color(colors.get("skin", "#5a3a28")))
		"bear":
			return _bear(Color(colors.get("skin", "#6a4426")))
		"crystal":
			return _crystal(Color(colors.get("skin", "#8fd8e8")), Color(colors.get("cloth", "#d8f4ff")))
		"crocodile":
			return _crocodile(Color(colors.get("skin", "#4a6a3a")), Color(colors.get("cloth", "#c8c890")))
		"serpent":
			return _serpent(Color(colors.get("skin", "#3a7a4a")), Color(colors.get("cloth", "#d8c878")))
		"pharaoh":
			return _pharaoh(Color(colors.get("skin", "#d8a83a")), Color(colors.get("cloth", "#2257b8")))
		"dragon":
			return _dragon(Color(colors.get("skin", "#7ab0c8")), Color(colors.get("cloth", "#e8f0f4")))
		"husk":
			return _husk(Color(colors.get("skin", "#cfd8ff")), Color(colors.get("cloth", "#232850")))
		"seraph":
			return _seraph(Color(colors.get("skin", "#e8e4f4")), Color(colors.get("cloth", "#d8b13c")))
		"administrator":
			return _administrator(Color(colors.get("skin", "#c8d0b0")), Color(colors.get("cloth", "#141830")))
		"drone":
			return _drone(Color(colors.get("skin", "#b8924a")), Color(colors.get("cloth", "#5a6478")))
		"gearhound":
			return _gearhound(Color(colors.get("skin", "#7a8090")), Color(colors.get("cloth", "#c89838")))
		"automaton":
			return _automaton(Color(colors.get("skin", "#5a6478")), Color(colors.get("cloth", "#d8a83a")))
		"sentinel":
			return _sentinel(Color(colors.get("skin", "#cfd8b0")), Color(colors.get("cloth", "#6fae8a")))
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
				if legwear.has("edge"):
					var edge := Color(legwear.edge)
					b.loft([[Vector3(0, -0.06, 0), 0.068 * thin, 0.076 * thin], [Vector3(0, -0.1, 0), 0.068 * thin, 0.076 * thin]], 8, edge, 2.0, false)
					if int(legwear.grade) >= 2:
						b.box(Vector3(0, -shin * 0.45, 0.064 * thin), Vector3(0.022, shin * 0.5, 0.012), edge)
			if not boots.is_empty():
				var top := -shin * 0.45
				b.loft([[Vector3(0, top, -0.008), 0.062 * fat, 0.068 * fat], [Vector3(0, top - 0.03, -0.008), 0.056 * fat, 0.062 * fat],
					[Vector3(0, -shin + 0.07, 0), 0.047 * fat, 0.052 * fat]], 8, boot)
				b.loft([[Vector3(0, top + 0.015, -0.008), 0.066 * fat, 0.072 * fat], [Vector3(0, top - 0.015, -0.008), 0.066 * fat, 0.072 * fat]], 8, Color(boots.edge) if boots.has("edge") else boot.darkened(0.25))
			# the foot: sole, instep and ankle
			b.loft([[Vector3(0, -shin, 0.038), 0.055 * fat, 0.118], [Vector3(0, -shin + 0.03, 0.04), 0.058 * fat, 0.12],
				[Vector3(0, -shin + 0.062, 0.026), 0.05 * fat, 0.092], [Vector3(0, -shin + 0.1, 0.0), 0.042 * fat, 0.05]], 8, boot)
			b.loft([[Vector3(0, -shin - 0.002, 0.038), 0.06 * fat, 0.124], [Vector3(0, -shin + 0.018, 0.038), 0.06 * fat, 0.124]], 8, boot.darkened(0.45)))

		var arm := _part(root, Vector3(side * (0.215 * clampf(thin, 0.85, 1.2) + 0.012), hip + 0.43 * tall, 0), "arm_l" if side < 0 else "arm_r", func(b: Builder):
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
						[Vector3(side * 0.03, y - 0.022, 0), 0.092 - i * 0.008, 0.092 - i * 0.008]], 8, chest.lightened(0.18 - i * 0.05))
				b.blob(Vector3(side * 0.035, 0.035, 0), Vector3(0.115, 0.085, 0.11), chest.lightened(0.1), 8, 0.0)
				if body.has("edge"):
					# a band round the lowest plate of the shoulder
					b.loft([[Vector3(side * 0.03, -0.052, 0), 0.085, 0.085], [Vector3(side * 0.031, -0.084, 0), 0.089, 0.089]], 8, Color(body.edge), 2.0, false))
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
					if gloves.has("edge"):
						b.loft([[Vector3(0, -fore * 0.57, 0), 0.054 * fat, 0.056 * fat], [Vector3(0, -fore * 0.68, 0), 0.052 * fat, 0.054 * fat]], 8, Color(gloves.edge), 2.0, false)
			var wrist := -fore
			_hand(b, side, wrist, fat, glove)
			if side > 0 and equip.has("ring"):
				b.box(Vector3(side * 0.024, wrist - 0.06, 0.012), Vector3(0.012, 0.014, 0.024), Color(DB.item(equip.ring).color)))
		# Things held are laid out about a grip at y = -0.54; put that in the hand.
		var grip := Vector3(0, 0.54 - fore - 0.045, 0)
		if side < 0 and equip.has("shield"):
			var shield := _part(elbow, grip, "shield", func(b: Builder):
				var sc := Color(DB.item(equip.shield).color)
				b.fixed = "metal"
				b.smooth = false
				# a kite shield: a rounded top drawing down to a long point
				var rim: Array[Vector2] = [Vector2(-0.19, -0.3), Vector2(-0.11, -0.23), Vector2(0, -0.2), Vector2(0.11, -0.23), Vector2(0.19, -0.3),
					Vector2(0.18, -0.48), Vector2(0.1, -0.68), Vector2(0, -0.86), Vector2(-0.1, -0.68), Vector2(-0.18, -0.48)]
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
					var worn := DB.item(equip.shield)
					b.quad(fu, fv, bv, bu, Color(worn.edge) if worn.has("edge") else sc.lightened(0.18), Vector3(-0.078, -0.46, 0.05))
					if worn.has("edge"):
						# the band comes round onto the face
						b.rod(Vector3(-0.1, u.y, 0.05 + u.x * 0.92), Vector3(-0.1, v.y, 0.05 + v.x * 0.92), 0.018, 0.018, 4, Color(worn.edge))
				# a broad paler chevron and a seven-pointed star, our own device
				for wing in [-1.0, 1.0]:
					b.rod(Vector3(-0.112, -0.62, 0.05 + wing * 0.11), Vector3(-0.112, -0.5, 0.05), 0.022, 0.022, 4, sc.lightened(0.35))
				b.blob(Vector3(-0.114, -0.38, 0.05), Vector3(0.02, 0.055, 0.055), sc.lightened(0.45), 7, 0.0))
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
			b.loft([[Vector3(0, 0.03, 0), 0.14 * thin, 0.098 * thin], [Vector3(0, 0.13 * y, 0), 0.12 * thin, 0.087 * thin],
				[Vector3(0, 0.3 * y, 0.008), 0.188 * thin, 0.12 * thin], [Vector3(0, 0.4 * y, 0.004), 0.222 * thin, 0.116 * thin],
				[Vector3(0, 0.47 * y, -0.004), 0.2 * thin, 0.096 * thin], [Vector3(0, 0.515 * y, -0.006), 0.085 * thin, 0.072 * thin],
				[Vector3(0, 0.535 * y, -0.006), 0.05 * thin, 0.052 * thin]], 10, chest)
			b.loft([[Vector3(0, neck - 0.04, -0.004), 0.05 * maxf(thin, 0.8), 0.052 * maxf(thin, 0.8)], [Vector3(0, neck + 0.075, 0.004), 0.044 * maxf(thin, 0.8), 0.046 * maxf(thin, 0.8)]], 8, skin)
			b.loft([[Vector3(0, neck - 0.015, -0.004), 0.072 * thin, 0.068 * thin], [Vector3(0, neck + 0.012, -0.002), 0.058 * thin, 0.058 * thin]], 10, chest.darkened(0.3))
			if plate:
				# a raised collar, and a skirt of plate over the hips
				b.loft([[Vector3(0, 0.5 * y, -0.004), 0.12 * thin, 0.1 * thin], [Vector3(0, 0.575 * y, -0.004), 0.082 * thin, 0.08 * thin]], 10, chest.lightened(0.16))
				b.loft([[Vector3(0, 0.03, 0), 0.158 * thin, 0.114 * thin], [Vector3(0, -0.1, 0), 0.19 * thin, 0.14 * thin]], 10, chest.darkened(0.14), 2.0, false)
				b.loft([[Vector3(0, 0.17 * y, 0.014), 0.142 * thin, 0.1 * thin], [Vector3(0, 0.33 * y, 0.022), 0.188 * thin, 0.12 * thin],
					[Vector3(0, 0.44 * y, 0.012), 0.188 * thin, 0.11 * thin]], 10, chest.lightened(0.1))
				b.box(Vector3(0, 0.31 * y, 0.14 * thin), Vector3(0.016, 0.26 * y, 0.016), chest.darkened(0.2))
				if body.has("edge"):
					var edge := Color(body.edge)
					# collar and hem; then a stripe; then our seven-pointed star
					b.loft([[Vector3(0, 0.55 * y, -0.004), 0.101 * thin, 0.093 * thin], [Vector3(0, 0.582 * y, -0.004), 0.087 * thin, 0.086 * thin]], 10, edge, 2.0, false)
					b.loft([[Vector3(0, -0.065, 0), 0.182 * thin, 0.134 * thin], [Vector3(0, -0.108, 0), 0.198 * thin, 0.147 * thin]], 10, edge, 2.0, false)
					if int(body.grade) >= 2:
						b.box(Vector3(0, 0.3 * y, 0.147 * thin), Vector3(0.04, 0.3 * y, 0.012), edge)
					if int(body.grade) >= 3:
						b.emblem(Vector3(0, 0.37 * y, 0.168 * thin), 0.07, edge)
				if body.has("tabard"):
					var cloth_of := Color(body.tabard)
					# a panel from the breast to below the knee-plates, behind it another
					for face in [1.0, -1.0]:
						b.box(Vector3(0, 0.2 * y, face * 0.15 * thin), Vector3(0.17 * thin, 0.34 * y, 0.008), cloth_of)
						b.box(Vector3(0, -0.14, face * 0.165 * thin), Vector3(0.15 * thin, 0.24, 0.008), cloth_of.darkened(0.08))
					b.emblem(Vector3(0, 0.3 * y, 0.17 * thin), 0.06, Color(body.color))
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
	head.scale = Vector3.ONE * 0.8 * Style.HEAD
	return root

## A long bone with knuckled ends.
static func _bone(b: Builder, from: Vector3, to: Vector3, color: Color) -> void:
	b.fixed = "grain"
	b.rod(from, to, 0.022, 0.018, 6, color)
	b.blob(from, Vector3(0.034, 0.03, 0.034), color.darkened(0.06), 7, 0.08)
	b.blob(to, Vector3(0.03, 0.028, 0.03), color.darkened(0.06), 7, 0.08)

## The head, from the chin at y = `neck` to the crown about 0.29 above it.
## Each knighthood's mark on its helm.
static func _crest(b: Builder, at: Callable, kind: String, edge: Color, plate: Color) -> void:
	match kind:
		"plume":
			for i in 5:
				b.blob(at.call(0, 0.37 + i * 0.028 - i * i * 0.006, 0.03 - i * 0.06), Vector3(0.036, 0.055, 0.052), edge, 6, 0.25)
		"halo":
			for i in 14:
				var a := TAU * i / 14.0
				b.blob(at.call(cos(a) * 0.17, 0.43 + sin(a) * 0.04, sin(a) * 0.14 - 0.02), Vector3(0.026, 0.018, 0.026), edge, 5, 0.0)
		"crest":
			for i in 7:
				var z := 0.1 - i * 0.04
				b.box(at.call(0, 0.36 - absf(i - 3.0) * 0.012, z), Vector3(0.034, 0.085, 0.04), edge)
		"fin":
			for i in 5:
				var z := 0.05 - i * 0.055
				b.frustum(at.call(0, 0.32 - i * 0.02, z), 0.034, 0.0, 0.15 - i * 0.018, 4, edge)
		"wings":
			for x in [-1, 1]:
				for i in 3:
					b.rod(at.call(x * 0.15, 0.17 + i * 0.035, 0.0), at.call(x * (0.3 - i * 0.02), 0.3 + i * 0.07, -0.08), 0.028, 0.004, 4, edge)
		"horns":
			for x in [-1, 1]:
				b.rod(at.call(x * 0.13, 0.23, 0.0), at.call(x * 0.27, 0.29, 0.02), 0.05, 0.032, 6, plate.lightened(0.25))
				b.rod(at.call(x * 0.27, 0.29, 0.02), at.call(x * 0.3, 0.46, 0.07), 0.032, 0.002, 6, edge)
		"gears":
			b.rod(at.call(0, 0.33, -0.01), at.call(0, 0.44, -0.01), 0.018, 0.018, 5, plate.lightened(0.3))
			for i in 8:
				var a := TAU * i / 8.0
				b.box(at.call(cos(a) * 0.085, 0.45 + sin(a) * 0.085, -0.01), Vector3(0.04, 0.04, 0.03), edge)
			b.blob(at.call(0, 0.45, -0.01), Vector3(0.05, 0.05, 0.024), edge.darkened(0.4), 8, 0.0)

static func _head(b: Builder, look: String, neck: float, skin: Color, hair: Color, eyes: Color, equip: Dictionary, extra: Dictionary, style: int = 0) -> void:
	var helm := _worn(equip, "head")
	var covered := not helm.is_empty() or extra.has("hood") or extra.has("bare")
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
			# a carved face: two bold marks and a wedge
			for x in [-1, 1]:
				b.box(at.call(x * 0.048, 0.14, 0.128), Vector3(0.042, 0.026, 0.012), iris.darkened(0.35) if not goblin else iris)
			var long := 0.03 if goblin else 0.0
			b.rod(at.call(0, 0.158, 0.126), at.call(0, 0.082, 0.158 + long), 0.008, 0.028, 3, skin.lightened(0.08))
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
			# a full helm: a closed barrel and dome, a slit to see through, a
			# ridge down the front and breathing holes
			b.loft([[at.call(0, -0.02, 0.01), 0.125, 0.14], [at.call(0, 0.03, 0.012), 0.148, 0.168], [at.call(0, 0.19, 0.004), 0.16, 0.172],
				[at.call(0, 0.27, -0.006), 0.142, 0.152], [at.call(0, 0.32, -0.012), 0.09, 0.1], [at.call(0, 0.34, -0.015), 0.02, 0.022]], 16, colour)
			b.loft([[at.call(0, -0.035, 0.01), 0.14, 0.155], [at.call(0, -0.005, 0.01), 0.142, 0.158]], 16, colour.darkened(0.3))
			b.box(at.call(0, 0.145, 0.17), Vector3(0.2, 0.034, 0.014), Color("#0c0a0c"))
			b.box(at.call(0, 0.185, 0.172), Vector3(0.23, 0.026, 0.022), colour.lightened(0.2))
			if helm.has("edge"):
				var edge := Color(helm.edge)
				b.box(at.call(0, 0.187, 0.176), Vector3(0.24, 0.03, 0.022), edge)
				b.loft([[at.call(0, -0.037, 0.01), 0.146, 0.161], [at.call(0, -0.001, 0.01), 0.148, 0.165]], 16, edge, 2.0, false)
				if int(helm.grade) >= 2:
					b.rod(at.call(0, 0.2, 0.175), at.call(0, 0.345, -0.01), 0.022, 0.018, 4, edge)
				if int(helm.grade) >= 3:
					b.emblem(at.call(0, 0.385, -0.015), 0.07, edge)
			if helm.has("crest"):
				_crest(b, at, helm.crest, Color(helm.edge), colour)
			b.box(at.call(0, 0.08, 0.172), Vector3(0.026, 0.11, 0.022), colour.lightened(0.2))
			for x in [-0.07, -0.042, 0.042, 0.07]:
				for y in [0.035, 0.07]:
					b.box(at.call(x, y, 0.168 - absf(x) * 0.1), Vector3(0.012, 0.018, 0.01), Color("#1a1618"))
			b.box(at.call(0, 0.32, -0.02), Vector3(0.026, 0.05, 0.23), colour.lightened(0.12))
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

## The working tools, held by the same grip as weapons.
static func tool_in_hand(b: Builder, id: String) -> void:
	var def := DB.item(id) if DB.table("items").has(id) else {}
	var c := Color(def.get("color", "#c08a50"))
	var wood := Color("#6a4a2a")
	var cord := Color("#e8e0d0")
	var y := -0.54
	match def.get("tool_for", id):
		"hatchet":
			b.box(Vector3(0, y, 0.24), Vector3(0.05, 0.05, 0.52), wood)
			b.box(Vector3(0, y - 0.11, 0.44), Vector3(0.04, 0.17, 0.16), c)
			b.box(Vector3(0, y - 0.21, 0.44), Vector3(0.03, 0.05, 0.22), c.lightened(0.2))
		"pickaxe":
			b.box(Vector3(0, y, 0.26), Vector3(0.05, 0.05, 0.56), wood)
			b.box(Vector3(0, y, 0.52), Vector3(0.06, 0.2, 0.08), c)
			for side in [-1.0, 1.0]:
				b.rod(Vector3(0, y + side * 0.08, 0.52), Vector3(0, y + side * 0.27, 0.46), 0.04, 0.006, 4, c.lightened(0.1))
		# While fishing the arm is held out level, so from here -y is out over
		# the water and +z is up.
		"fishing_rod", "fly_rod":
			var tip := Vector3(0, y - 0.95, 0.62)
			b.rod(Vector3(0, y + 0.18, -0.1), tip, 0.028, 0.008, 5, wood.lightened(0.2) if id == "fly_rod" else wood)
			b.rod(tip, tip + Vector3(0, -0.16, -1.05), 0.004, 0.004, 3, cord)
		"harpoon":
			var along := Vector3(0, -0.86, -0.5)
			var butt := Vector3(0, y, 0) - along * 0.45
			var neck := Vector3(0, y, 0) + along * 0.72
			b.rod(butt, neck, 0.026, 0.022, 5, wood)
			b.rod(neck, neck + along * 0.3, 0.04, 0.004, 4, c)
			for side in [-1.0, 1.0]:
				b.rod(neck + along * 0.14, neck + Vector3(side * 0.1, 0, 0), 0.018, 0.004, 4, c)
		"fishing_net":
			var hoop := Vector3(0, y - 0.6, -0.14)
			b.rod(Vector3(0, y + 0.08, 0.02), hoop + Vector3(0, 0.17, 0), 0.024, 0.02, 5, wood)
			for i in 8:
				var a := TAU * i / 8.0
				var next := TAU * (i + 1) / 8.0
				var from := hoop + Vector3(cos(a) * 0.17, sin(a) * 0.17, 0)
				b.rod(from, hoop + Vector3(cos(next) * 0.17, sin(next) * 0.17, 0), 0.016, 0.016, 4, wood)
				b.rod(from, hoop + Vector3(0, 0, -0.2), 0.006, 0.006, 3, cord)
		"lobster_pot":
			for x in [-0.16, 0.16]:
				for z in [0.14, 0.44]:
					b.box(Vector3(x, y, z), Vector3(0.025, 0.26, 0.025), wood)
			for h in [-0.13, 0.0, 0.13]:
				for z in [0.14, 0.44]:
					b.box(Vector3(0, y + h, z), Vector3(0.34, 0.02, 0.02), wood.lightened(0.15))
				for x in [-0.16, 0.16]:
					b.box(Vector3(x, y + h, 0.29), Vector3(0.02, 0.02, 0.3), wood.lightened(0.15))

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
			var width: float = 0.14 if family == "greatsword" else 0.095
			b.box(Vector3(0, y, 0.02), Vector3(0.05, 0.05, 0.14), grip)
			b.box(Vector3(0, y, 0.1), Vector3(0.06, 0.24, 0.05), c.darkened(0.25))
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
	root.set_meta("beast", true)
	var pale := fur.lerp(Color("#d8d4c8"), 0.55)
	var torso := _part(root, Vector3(0, 0.48, 0), "torso", func(b: Builder):
		# haunches, tucked waist, deep chest
		b.tube([[Vector3(0, 0.04, -0.43), 0.035, 0.04], [Vector3(0, 0.03, -0.35), 0.12, 0.13], [Vector3(0, 0.02, -0.24), 0.145, 0.16],
			[Vector3(0, 0.02, -0.07), 0.115, 0.125], [Vector3(0, -0.005, 0.12), 0.155, 0.19], [Vector3(0, 0.03, 0.25), 0.15, 0.18],
			[Vector3(0, 0.09, 0.34), 0.11, 0.13]], 12, fur, pale, true, fur.darkened(0.3))
		# tail: thick in the middle, dark at the tip
		b.tube([[Vector3(0, 0.05, -0.4), 0.035, 0.035], [Vector3(0, -0.04, -0.55), 0.072, 0.072], [Vector3(0, -0.15, -0.67), 0.068, 0.068],
			[Vector3(0, -0.25, -0.73), 0.035, 0.035], [Vector3(0, -0.3, -0.75), 0.004, 0.004]], 9, fur.darkened(0.14), pale.darkened(0.1)))
	var head := _part(torso, Vector3(0, 0.08, 0.3), "head", func(b: Builder):
		b.tube([[Vector3(0, -0.02, -0.03), 0.105, 0.13], [Vector3(0, 0.1, 0.08), 0.09, 0.105], [Vector3(0, 0.19, 0.13), 0.085, 0.085]], 10, fur, pale)
		b.tube([[Vector3(0, 0.2, 0.09), 0.07, 0.07], [Vector3(0, 0.215, 0.18), 0.108, 0.095], [Vector3(0, 0.205, 0.26), 0.085, 0.075],
			[Vector3(0, 0.185, 0.33), 0.05, 0.045], [Vector3(0, 0.183, 0.43), 0.036, 0.033], [Vector3(0, 0.182, 0.465), 0.016, 0.018]], 12, fur.lightened(0.04), pale)
		b.tube([[Vector3(0, 0.145, 0.24), 0.05, 0.028], [Vector3(0, 0.125, 0.4), 0.022, 0.016]], 8, pale.darkened(0.15))  # jaw
		b.blob(Vector3(0, 0.197, 0.462), Vector3(0.022, 0.019, 0.018), Color("#14100e"), 8, 0.0)
		for x in [-1, 1]:
			b.tube([[Vector3(x * 0.062, 0.28, 0.17), 0.036, 0.022], [Vector3(x * 0.082, 0.35, 0.16), 0.022, 0.012],
				[Vector3(x * 0.095, 0.41, 0.15), 0.002, 0.002]], 7, fur.darkened(0.2))
			b.tri(Vector3(x * 0.04, 0.29, 0.192), Vector3(x * 0.085, 0.29, 0.188), Vector3(x * 0.09, 0.37, 0.172), Color("#7a5a54"), Vector3(x * 0.07, 0.3, 0.1))
			b.blob(Vector3(x * 0.052, 0.243, 0.262), Vector3(0.016, 0.012, 0.012), Color("#ffc22a"), 7, 0.0)
			b.blob(Vector3(x * 0.054, 0.243, 0.273), Vector3(0.005, 0.009, 0.003), Color("#100c08"), 5, 0.0)
			b.rod(Vector3(x * 0.022, 0.16, 0.4), Vector3(x * 0.022, 0.125, 0.4), 0.007, 0.001, 4, Color("#e8e4d4")))
	head.name = "head"
	for leg in [["leg_l", -0.11, 0.22, false], ["leg_r", 0.11, 0.22, false], ["arm_l", -0.11, -0.28, true], ["arm_r", 0.11, -0.28, true]]:
		var rear: bool = leg[3]
		var upper := _part(root, Vector3(leg[1], 0.44, leg[2]), leg[0], func(b: Builder):
			if rear:
				b.tube([[Vector3(0, 0.08, 0.02), 0.045, 0.085], [Vector3(0, -0.05, 0.04), 0.05, 0.085], [Vector3(0, -0.21, -0.075), 0.028, 0.032]], 8, fur)
			else:
				b.tube([[Vector3(0, 0.09, 0), 0.045, 0.065], [Vector3(0, -0.06, -0.015), 0.04, 0.047], [Vector3(0, -0.21, 0), 0.027, 0.029]], 8, fur, pale))
		_part(upper, Vector3(0, -0.21, -0.075 if rear else 0.0), "knee", func(b: Builder):
			var ankle := Vector3(0, -0.19, 0.055 if rear else 0.012)
			b.tube([[Vector3.ZERO, 0.027, 0.03], [ankle * 0.55 + Vector3(0, 0, -0.012 if rear else 0.0), 0.021, 0.022], [ankle, 0.022, 0.022]], 8, fur.darkened(0.12), pale)
			b.tube([[ankle + Vector3(0, -0.01, -0.02), 0.032, 0.022], [ankle + Vector3(0, -0.022, 0.035), 0.042, 0.026], [ankle + Vector3(0, -0.028, 0.075), 0.022, 0.012]], 8, fur.darkened(0.22))
			for t in [-0.022, 0.0, 0.022]:
				b.rod(ankle + Vector3(t, -0.03, 0.068), ankle + Vector3(t, -0.04, 0.09), 0.007, 0.001, 3, Color("#2a2420")))
	return root

const HOOFED := {
	"cow": {"high": 0.72, "leg": 0.082, "width": 0.17, "front": 0.33, "back": -0.38},
	"sheep": {"high": 0.54, "leg": 0.048, "width": 0.13, "front": 0.23, "back": -0.25},
	"deer": {"high": 0.72, "leg": 0.052, "width": 0.11, "front": 0.24, "back": -0.28},
}

## Cows, sheep and deer share a frame and differ in their coats and heads.
static func _beast(kind: String, coat: Color) -> Node3D:
	var root := Node3D.new()
	root.set_meta("beast", true)
	root.set_meta("graze", 1.0)
	var frame: Dictionary = HOOFED[kind]
	var high: float = frame.high
	var dark := Color("#2a2220")
	var torso := _part(root, Vector3(0, high, 0), "torso", func(b: Builder): _beast_body(b, kind, coat, Vector3.ZERO))
	var neck := _neck_at(kind)
	_part(torso, neck, "head", func(b: Builder): _beast_head(b, kind, coat, Vector3.ZERO))
	for leg in [["leg_l", -1, false], ["leg_r", 1, false], ["arm_l", -1, true], ["arm_r", 1, true]]:
		var rear: bool = leg[2]
		var at := Vector3(leg[1] * float(frame.width), high - 0.1, frame.back if rear else frame.front)
		var r: float = frame.leg
		var long := high - 0.1
		var coat_leg := coat if kind != "sheep" else dark
		var upper := _part(root, at, leg[0], func(b: Builder):
			var knee := Vector3(0, -long * 0.48, -0.05 if rear else 0.0)
			if rear:
				b.tube([[Vector3(0, 0.1, 0.02), r * 0.9, r * 1.7], [Vector3(0, -long * 0.18, 0.02), r, r * 1.6], [knee, r * 0.58, r * 0.66]], 8, coat_leg)
			else:
				b.tube([[Vector3(0, 0.1, 0), r * 0.9, r * 1.35], [Vector3(0, -long * 0.2, 0), r * 0.85, r * 0.95], [knee, r * 0.55, r * 0.6]], 8, coat_leg))
		_part(upper, Vector3(0, -long * 0.48, -0.05 if rear else 0.0), "knee", func(b: Builder):
			var foot := Vector3(0, -long * 0.52 + 0.06, 0.05 if rear else 0.0)
			b.blob(Vector3.ZERO, Vector3(r * 0.66, r * 0.7, r * 0.7), coat_leg.darkened(0.05), 8, 0.0)
			b.tube([[Vector3.ZERO, r * 0.56, r * 0.6], [foot * 0.6, r * 0.42, r * 0.45], [foot, r * 0.52, r * 0.55]], 8, coat_leg.darkened(0.1))
			# a cloven hoof
			for half in [-1, 1]:
				b.tube([[foot + Vector3(half * r * 0.34, 0.012, 0), r * 0.32, r * 0.55], [foot + Vector3(half * r * 0.4, -0.055, r * 0.35), r * 0.42, r * 0.75]], 6, dark))
	return root

static func _neck_at(kind: String) -> Vector3:
	return {"cow": Vector3(0, 0.08, 0.42), "sheep": Vector3(0, 0.06, 0.29), "deer": Vector3(0, 0.07, 0.3)}[kind]

static func _beast_body(b: Builder, kind: String, coat: Color, at: Vector3) -> void:
	var p := func(y: float, z: float) -> Vector3: return at + Vector3(0, y, z)
	match kind:
		"cow":
			var white := Color("#ece6d6")
			var spine := [[p.call(0.08, -0.6), 0.07, 0.1], [p.call(0.05, -0.53), 0.23, 0.25], [p.call(0.02, -0.32), 0.27, 0.29],
				[p.call(-0.04, -0.06), 0.29, 0.31], [p.call(-0.02, 0.2), 0.27, 0.3], [p.call(0.04, 0.39), 0.23, 0.28], [p.call(0.09, 0.5), 0.12, 0.17]]
			var fine: Array = []
			for i in spine.size() - 1:
				for k in 3:
					fine.append([spine[i][0].lerp(spine[i + 1][0], k / 3.0), lerpf(spine[i][1], spine[i + 1][1], k / 3.0), lerpf(spine[i][2], spine[i + 1][2], k / 3.0)])
			fine.append(spine[-1])
			b.tube(fine, 20, coat, coat.lerp(white, 0.5), true, null, white)
			# hip bones, shoulders and the patches of her hide
			for x in [-0.15, 0.15]:
				b.blob(p.call(0.18, -0.42) + Vector3(x, 0, 0), Vector3(0.09, 0.09, 0.11), coat.darkened(0.05), 9, 0.1)
			b.blob(p.call(-0.27, -0.27), Vector3(0.14, 0.09, 0.16), Color("#e4a49c"), 9, 0.04)  # udder
			for x in [-0.06, 0.06]:
				for z in [-0.33, -0.22]:
					b.rod(p.call(-0.32, z) + Vector3(x, 0, 0), p.call(-0.39, z) + Vector3(x, 0, 0), 0.02, 0.012, 5, Color("#d8908a"))
			b.tube([[p.call(0.18, -0.58), 0.028, 0.028], [p.call(0.02, -0.66), 0.022, 0.022], [p.call(-0.3, -0.66), 0.016, 0.016]], 7, coat.darkened(0.1))
			b.tube([[p.call(-0.29, -0.66), 0.012, 0.012], [p.call(-0.37, -0.665), 0.045, 0.045], [p.call(-0.47, -0.66), 0.008, 0.008]], 7, Color("#2a2220"))
		"sheep":
			b.tube([[p.call(0.05, -0.42), 0.06, 0.08], [p.call(0.04, -0.33), 0.2, 0.2], [p.call(0.02, -0.08), 0.24, 0.23],
				[p.call(0.03, 0.17), 0.22, 0.22], [p.call(0.07, 0.31), 0.11, 0.13]], 12, coat.darkened(0.08))
			# the fleece, lock by lock
			var rng := RandomNumberGenerator.new()
			rng.seed = 11
			for i in 46:
				var z := -0.36 + 0.68 * (i % 12) / 11.0
				var a := (i * 2.39996)
				var r := 0.215 - maxf(absf(z + 0.03) - 0.22, 0.0) * 0.6
				if cos(a) < -0.75:
					continue
				b.blob(p.call(0.03 + cos(a) * r, z) + Vector3(sin(a) * r, 0, 0), Vector3.ONE * rng.randf_range(0.062, 0.085), coat.darkened(rng.randf_range(0.0, 0.07)), 7, 0.22)
			b.blob(p.call(0.08, -0.44), Vector3(0.065, 0.08, 0.055), coat, 8, 0.2)
		"deer":
			var pale := Color("#e8dcc0")
			b.tube([[p.call(0.07, -0.42), 0.04, 0.05], [p.call(0.05, -0.35), 0.13, 0.15], [p.call(0.02, -0.2), 0.14, 0.17],
				[p.call(0.0, 0.0), 0.12, 0.15], [p.call(0.01, 0.18), 0.135, 0.18], [p.call(0.07, 0.31), 0.085, 0.12]], 12, coat, coat.lerp(pale, 0.7))
			b.blob(p.call(0.07, -0.385), Vector3(0.1, 0.12, 0.05), pale, 9, 0.06)  # rump patch
			b.tube([[p.call(0.15, -0.4), 0.03, 0.022], [p.call(0.09, -0.47), 0.035, 0.022], [p.call(0.03, -0.48), 0.004, 0.004]], 7, coat.darkened(0.12), pale)
			for i in 12:
				var side := 1.0 if i % 2 else -1.0
				b.blob(p.call(0.09 - 0.025 * (i % 3), -0.24 + 0.075 * (i / 2)) + Vector3(side * 0.118, 0, 0), Vector3(0.008, 0.016, 0.016), pale.darkened(0.1), 5, 0.0)

static func _beast_head(b: Builder, kind: String, coat: Color, at: Vector3) -> void:
	var p := func(x: float, y: float, z: float) -> Vector3: return at + Vector3(x, y, z)
	var black := Color("#100c0a")
	var horn := Color("#e4dcc0")
	match kind:
		"cow":
			b.tube([[p.call(0, -0.03, -0.08), 0.17, 0.23], [p.call(0, 0.08, 0.08), 0.12, 0.16], [p.call(0, 0.17, 0.17), 0.11, 0.13]], 12, coat)
			b.tube([[p.call(0, 0.21, 0.13), 0.09, 0.09], [p.call(0, 0.215, 0.22), 0.145, 0.125], [p.call(0, 0.16, 0.33), 0.105, 0.095],
				[p.call(0, 0.09, 0.42), 0.085, 0.075]], 12, coat)
			b.tube([[p.call(0, 0.095, 0.41), 0.094, 0.082], [p.call(0, 0.06, 0.48), 0.098, 0.074], [p.call(0, 0.05, 0.505), 0.06, 0.045]], 12, Color("#d89c90"))
			b.tube([[p.call(0, 0.325, 0.24), 0.03, 0.008], [p.call(0, 0.19, 0.39), 0.05, 0.008]], 8, Color("#ece6d6"))  # blaze
			for x in [-1, 1]:
				b.blob(p.call(x * 0.045, 0.075, 0.505), Vector3(0.018, 0.013, 0.012), Color("#4a2420"), 6, 0.0)
				b.blob(p.call(x * 0.125, 0.235, 0.27), Vector3(0.022, 0.025, 0.028), black, 8, 0.0)
				b.blob(p.call(x * 0.14, 0.245, 0.285), Vector3(0.006, 0.006, 0.006), Color.WHITE, 5, 0.0)
				b.tube([[p.call(x * 0.09, 0.31, 0.2), 0.032, 0.032], [p.call(x * 0.19, 0.36, 0.2), 0.022, 0.022], [p.call(x * 0.22, 0.45, 0.23), 0.003, 0.003]], 8, horn)
				b.tube([[p.call(x * 0.12, 0.26, 0.17), 0.025, 0.035], [p.call(x * 0.22, 0.24, 0.16), 0.022, 0.055], [p.call(x * 0.29, 0.22, 0.16), 0.004, 0.008]], 8, coat.darkened(0.12), Color("#d8a89c"))
		"sheep":
			var face := Color("#2e2824")
			b.tube([[p.call(0, -0.02, -0.06), 0.11, 0.14], [p.call(0, 0.08, 0.07), 0.085, 0.095]], 10, coat.darkened(0.05))
			b.tube([[p.call(0, 0.11, 0.05), 0.06, 0.06], [p.call(0, 0.12, 0.13), 0.09, 0.085], [p.call(0, 0.08, 0.22), 0.062, 0.062],
				[p.call(0, 0.04, 0.29), 0.043, 0.04], [p.call(0, 0.032, 0.31), 0.02, 0.02]], 12, face, face.lightened(0.12))
			for i in 7:
				b.blob(p.call((i % 3 - 1) * 0.05, 0.19 + 0.012 * (i % 2), 0.08 + 0.022 * (i / 3)), Vector3.ONE * 0.042, coat, 6, 0.2)
			for x in [-1, 1]:
				b.blob(p.call(x * 0.075, 0.135, 0.18), Vector3(0.013, 0.015, 0.017), Color("#d8a838"), 7, 0.0)
				b.blob(p.call(x * 0.086, 0.135, 0.186), Vector3(0.004, 0.005, 0.012), black, 5, 0.0)
				b.tube([[p.call(x * 0.075, 0.16, 0.09), 0.016, 0.028], [p.call(x * 0.15, 0.12, 0.09), 0.016, 0.036], [p.call(x * 0.19, 0.08, 0.09), 0.003, 0.006]], 8, face, Color("#9a7068"))
				b.blob(p.call(x * 0.018, 0.04, 0.312), Vector3(0.008, 0.005, 0.006), black, 5, 0.0)
		"deer":
			var pale := Color("#e8dcc0")
			b.tube([[p.call(0, -0.03, -0.05), 0.09, 0.13], [p.call(0, 0.17, 0.06), 0.058, 0.078], [p.call(0, 0.34, 0.12), 0.05, 0.062]], 10, coat, pale)
			b.tube([[p.call(0, 0.37, 0.08), 0.05, 0.05], [p.call(0, 0.39, 0.15), 0.078, 0.072], [p.call(0, 0.36, 0.24), 0.048, 0.048],
				[p.call(0, 0.335, 0.33), 0.028, 0.029], [p.call(0, 0.332, 0.35), 0.014, 0.016]], 12, coat.lightened(0.05), pale)
			b.blob(p.call(0, 0.345, 0.352), Vector3(0.018, 0.017, 0.013), black, 7, 0.0)
			for x in [-1, 1]:
				b.blob(p.call(x * 0.064, 0.41, 0.19), Vector3(0.013, 0.017, 0.02), black, 8, 0.0)
				b.tube([[p.call(x * 0.05, 0.43, 0.11), 0.02, 0.026], [p.call(x * 0.13, 0.49, 0.09), 0.018, 0.044], [p.call(x * 0.18, 0.53, 0.08), 0.002, 0.005]], 8, coat.darkened(0.08), pale)
				var beam: Array[Vector3] = [p.call(x * 0.035, 0.45, 0.13), p.call(x * 0.11, 0.6, 0.08), p.call(x * 0.19, 0.72, 0.09), p.call(x * 0.2, 0.83, 0.16)]
				b.tube([[beam[0], 0.019, 0.019], [beam[1], 0.016, 0.016], [beam[2], 0.012, 0.012], [beam[3], 0.002, 0.002]], 7, Color("#c8b48c"))
				for tine in [[0, Vector3(x * 0.01, 0.1, 0.11)], [1, Vector3(-x * 0.02, 0.14, 0.04)], [2, Vector3(x * 0.07, 0.1, -0.06)]]:
					var from: Vector3 = beam[tine[0]].lerp(beam[tine[0] + 1], 0.5)
					b.tube([[from, 0.011, 0.011], [from + tine[1], 0.002, 0.002]], 6, horn)

static func _chicken(feathers: Color) -> Node3D:
	var root := Node3D.new()
	root.set_meta("beast", true)
	root.set_meta("graze", 4.0)  # quick to peck
	var yellow := Color("#e8a428")
	var red := Color("#d0302a")
	var torso := _part(root, Vector3(0, 0.25, 0), "torso", func(b: Builder):
		b.tube([[Vector3(0, 0.07, -0.17), 0.02, 0.025], [Vector3(0, 0.035, -0.11), 0.09, 0.08], [Vector3(0, -0.005, -0.01), 0.13, 0.12],
			[Vector3(0, 0.02, 0.09), 0.095, 0.1], [Vector3(0, 0.07, 0.13), 0.05, 0.055]], 12, feathers, feathers.darkened(0.06))
		for x in [-1, 1]:
			for i in 3:
				b.tube([[Vector3(x * 0.1, 0.05 - i * 0.022, 0.06), 0.02, 0.035], [Vector3(x * 0.125, 0.04 - i * 0.025, -0.04), 0.018, 0.028],
					[Vector3(x * 0.08, 0.035 - i * 0.02, -0.17 - i * 0.015), 0.003, 0.004]], 7, feathers.darkened(0.06 + i * 0.07))
		for i in 7:
			var u := (i - 3) / 3.0
			b.tube([[Vector3(u * 0.025, 0.05, -0.13), 0.014, 0.02], [Vector3(u * 0.075, 0.18 - absf(u) * 0.05, -0.23), 0.012, 0.028],
				[Vector3(u * 0.105, 0.21 - absf(u) * 0.09, -0.32), 0.002, 0.003]], 6, feathers.darkened(0.1 + 0.05 * (i % 2))))
	_part(torso, Vector3(0, 0.06, 0.1), "head", func(b: Builder):
		b.tube([[Vector3(0, -0.02, -0.02), 0.058, 0.065], [Vector3(0, 0.08, 0.05), 0.036, 0.04], [Vector3(0, 0.16, 0.07), 0.033, 0.036]], 9, feathers)
		b.blob(Vector3(0, 0.19, 0.082), Vector3(0.048, 0.048, 0.055), feathers, 10, 0.0)
		b.tube([[Vector3(0, 0.188, 0.125), 0.022, 0.02], [Vector3(0, 0.175, 0.19), 0.002, 0.002]], 8, yellow)
		for i in 4:
			b.blob(Vector3(0, 0.237 + 0.012 * sin(i * 1.2), 0.115 - i * 0.028), Vector3(0.009, 0.022, 0.016), red, 6, 0.1)
		b.blob(Vector3(0, 0.148, 0.132), Vector3(0.01, 0.028, 0.012), red, 7, 0.0)
		for x in [-1, 1]:
			b.blob(Vector3(x * 0.04, 0.2, 0.108), Vector3(0.011, 0.011, 0.011), Color("#e8781c"), 6, 0.0)
			b.blob(Vector3(x * 0.048, 0.2, 0.112), Vector3(0.004, 0.006, 0.006), Color("#100c08"), 5, 0.0))
	for leg in [["leg_l", -0.055], ["leg_r", 0.055]]:
		var upper := _part(root, Vector3(leg[1], 0.17, 0), leg[0], func(b: Builder):
			b.tube([[Vector3(0, 0.04, 0), 0.032, 0.04], [Vector3(0, -0.02, -0.008), 0.024, 0.028], [Vector3(0, -0.07, -0.015), 0.009, 0.009]], 7, feathers.darkened(0.08)))
		_part(upper, Vector3(0, -0.07, -0.015), "knee", func(b: Builder):
			var foot := Vector3(0, -0.093, 0.02)
			b.tube([[Vector3.ZERO, 0.009, 0.009], [foot, 0.008, 0.008]], 6, yellow)
			for toe in [Vector3(-0.038, -0.004, 0.045), Vector3(0, -0.004, 0.06), Vector3(0.038, -0.004, 0.045), Vector3(0, -0.004, -0.032)]:
				b.tube([[foot, 0.007, 0.006], [foot + toe, 0.003, 0.002]], 5, yellow))
	return root

static func _scarab(shell: Color) -> Node3D:
	var root := Node3D.new()
	root.set_meta("beast", true)
	var torso := _part(root, Vector3(0, 0.3, 0), "torso", func(b: Builder):
		b.fixed = "metal"
		# two wing cases meeting down the back, each with its ridges
		for x in [-1, 1]:
			b.tube([[Vector3(x * 0.04, 0.02, -0.55), 0.03, 0.03], [Vector3(x * 0.13, 0.04, -0.42), 0.17, 0.17], [Vector3(x * 0.16, 0.05, -0.18), 0.21, 0.22],
				[Vector3(x * 0.14, 0.04, 0.05), 0.18, 0.18], [Vector3(x * 0.09, 0.02, 0.16), 0.1, 0.1]], 12, shell, shell.darkened(0.5))
			for k in [0.07, 0.17]:
				var far: float = k * 0.4
				b.tube([[Vector3(x * k, 0.172 + far * 0.3, -0.44), 0.005, 0.005], [Vector3(x * k, 0.246 + far * 0.35, -0.18), 0.009, 0.009], [Vector3(x * k, 0.197 + far * 0.3, 0.05), 0.005, 0.005]], 6, shell.lightened(0.2))
		b.tube([[Vector3(0, 0.148, -0.45), 0.008, 0.008], [Vector3(0, 0.19, -0.18), 0.012, 0.012], [Vector3(0, 0.15, 0.06), 0.008, 0.008]], 6, Color("#e0b83a"))
		b.tube([[Vector3(0, -0.01, 0.13), 0.19, 0.13], [Vector3(0, 0.02, 0.26), 0.25, 0.16], [Vector3(0, 0.0, 0.39), 0.17, 0.11]], 12, shell.darkened(0.18), shell.darkened(0.55)))
	_part(torso, Vector3(0, -0.01, 0.4), "head", func(b: Builder):
		b.fixed = "metal"
		b.tube([[Vector3(0, 0, -0.03), 0.11, 0.08], [Vector3(0, 0, 0.07), 0.14, 0.085], [Vector3(0, -0.02, 0.17), 0.085, 0.045]], 10, shell.darkened(0.32))
		b.tube([[Vector3(0, 0.06, 0.11), 0.022, 0.022], [Vector3(0, 0.17, 0.2), 0.012, 0.012], [Vector3(0, 0.24, 0.19), 0.002, 0.002]], 7, Color("#c8b060"))
		for x in [-1, 1]:
			b.blob(Vector3(x * 0.1, 0.03, 0.12), Vector3(0.036, 0.034, 0.036), Color("#ff9a2a"), 9, 0.0)
			b.tube([[Vector3(x * 0.07, -0.04, 0.14), 0.028, 0.022], [Vector3(x * 0.13, -0.08, 0.3), 0.018, 0.014], [Vector3(x * 0.035, -0.1, 0.38), 0.002, 0.002]], 7, Color("#c8b060"))
			b.tube([[Vector3(x * 0.07, 0.04, 0.14), 0.008, 0.008], [Vector3(x * 0.19, 0.16, 0.24), 0.006, 0.006], [Vector3(x * 0.25, 0.2, 0.31), 0.016, 0.01]], 6, shell.darkened(0.5)))
	# six jointed legs; the middle pair stays planted
	for leg in [["leg_l", -1, 0.24], ["leg_r", 1, 0.24], ["arm_l", -1, -0.28], ["arm_r", 1, -0.28], ["mid_l", -1, -0.02], ["mid_r", 1, -0.02]]:
		var x: int = leg[1]
		var lean: float = clampf(leg[2], -0.16, 0.14) * 0.9
		var upper := _part(root, Vector3(x * 0.22, 0.25, leg[2]), leg[0], func(b: Builder):
			b.fixed = "metal"
			b.tube([[Vector3.ZERO, 0.04, 0.04], [Vector3(x * 0.25, 0.09, lean), 0.026, 0.026]], 7, shell.darkened(0.42)))
		_part(upper, Vector3(x * 0.25, 0.09, lean), "knee", func(b: Builder):
			b.fixed = "metal"
			b.blob(Vector3.ZERO, Vector3.ONE * 0.032, shell.darkened(0.3), 7, 0.0)
			b.tube([[Vector3.ZERO, 0.027, 0.027], [Vector3(x * 0.12, -0.22, lean * 0.6), 0.016, 0.016], [Vector3(x * 0.15, -0.335, lean * 0.7), 0.003, 0.003]], 7, shell.darkened(0.5))
			for k in 3:
				var on := Vector3(x * 0.06, -0.11, lean * 0.3).lerp(Vector3(x * 0.13, -0.26, lean * 0.6), k / 2.0)
				b.rod(on, on + Vector3(x * 0.04, -0.012, 0), 0.007, 0.001, 3, shell.darkened(0.55)))
	return root

## A record of someone, still wearing their shape: a hooded shroud with no feet.
static func _wraith(pale: Color, shroud: Color) -> Node3D:
	var root := Node3D.new()
	var torso := _part(root, Vector3(0, 0.95, 0), "torso", func(b: Builder):
		b.tube([[Vector3(0, 0.56, -0.02), 0.06, 0.06], [Vector3(0, 0.48, -0.02), 0.19, 0.17], [Vector3(0, 0.3, -0.01), 0.14, 0.13],
			[Vector3(0, 0.2, 0), 0.26, 0.14], [Vector3(0, -0.1, -0.02), 0.19, 0.13], [Vector3(0, -0.5, -0.08), 0.24, 0.16], [Vector3(0, -0.72, -0.16), 0.13, 0.09]], 12, shroud, null, false)
		# the hem hangs in rags that never touch the ground
		for i in 11:
			var a := TAU * i / 11.0
			var from := Vector3(sin(a) * 0.13, -0.68, cos(a) * 0.09 - 0.15)
			b.tube([[from, 0.05, 0.02], [from + Vector3(sin(a) * 0.03, -0.16 - 0.05 * (i % 3), -0.05), 0.002, 0.002]], 6, shroud.darkened(0.12 * (i % 2)))
		# a face sunk in the hood
		b.blob(Vector3(0, 0.4, 0.09), Vector3(0.085, 0.11, 0.075), pale, 10, 0.03)
		for x in [-0.033, 0.033]:
			b.blob(Vector3(x, 0.42, 0.162), Vector3(0.022, 0.018, 0.008), Color("#1a2030"), 8, 0.0)
			b.blob(Vector3(x, 0.42, 0.169), Vector3(0.007, 0.007, 0.003), Color("#9fe8ff"), 6, 0.0)
		b.blob(Vector3(0, 0.34, 0.152), Vector3(0.02, 0.03, 0.008), Color("#1a2030"), 8, 0.0))
	for side in [-1, 1]:
		var arm := _part(torso, Vector3(side * 0.2, 0.24, 0), "arm_l" if side < 0 else "arm_r", func(b: Builder):
			b.tube([[Vector3.ZERO, 0.07, 0.08], [Vector3(side * 0.07, -0.2, 0.08), 0.055, 0.06], [Vector3(side * 0.08, -0.3, 0.2), 0.085, 0.09]], 8, shroud.darkened(0.08), null, false)
			_hand(b, side, -0.34, 1.0, pale))
		arm.position.y = 0.24
	return root

## Head and shoulders over a man, long in the arm, rimed with frost.
static func _troll(hide: Color, fur: Color) -> Node3D:
	var root := Node3D.new()
	for side in [-1, 1]:
		var leg := _part(root, Vector3(side * 0.17, 0.66, 0), "leg_l" if side < 0 else "leg_r", func(b: Builder):
			b.tube([[Vector3(0, 0.06, 0), 0.13, 0.14], [Vector3(side * 0.02, -0.3, 0.05), 0.09, 0.1]], 10, hide))
		_part(leg, Vector3(side * 0.02, -0.3, 0.05), "knee", func(b: Builder):
			b.tube([[Vector3.ZERO, 0.095, 0.1], [Vector3(0, -0.14, -0.05), 0.085, 0.09], [Vector3(0, -0.3, -0.04), 0.06, 0.065]], 10, hide.darkened(0.08))
			b.tube([[Vector3(0, -0.32, -0.08), 0.08, 0.055], [Vector3(0, -0.33, 0.06), 0.1, 0.05], [Vector3(0, -0.345, 0.14), 0.07, 0.03]], 9, hide.darkened(0.2))
			for t in [-0.055, 0.0, 0.055]:
				b.rod(Vector3(t, -0.35, 0.13), Vector3(t, -0.36, 0.19), 0.022, 0.002, 4, Color("#2a2a30")))
		var arm := _part(root, Vector3(side * 0.43, 1.28, 0.02), "arm_l" if side < 0 else "arm_r", func(b: Builder):
			b.tube([[Vector3(-side * 0.1, 0.08, 0), 0.08, 0.1], [Vector3(0, 0.02, 0), 0.155, 0.15], [Vector3(side * 0.05, -0.2, 0.01), 0.095, 0.1], [Vector3(side * 0.09, -0.4, 0.03), 0.07, 0.075]], 10, hide))
		_part(arm, Vector3(side * 0.09, -0.4, 0.03), "elbow", func(b: Builder):
			b.tube([[Vector3.ZERO, 0.075, 0.08], [Vector3(0, -0.18, 0.04), 0.11, 0.11], [Vector3(0, -0.38, 0.09), 0.065, 0.065]], 10, hide.darkened(0.04))
			b.blob(Vector3(0, -0.47, 0.11), Vector3(0.11, 0.11, 0.1), hide.darkened(0.14), 9, 0.1)
			for t in [-0.06, -0.02, 0.02, 0.06]:
				b.rod(Vector3(t, -0.52, 0.15), Vector3(t, -0.61, 0.17), 0.028, 0.012, 5, hide.darkened(0.2)))
	_part(root, Vector3(0, 0.66, 0), "torso", func(b: Builder):
		b.tube([[Vector3(0, -0.06, -0.02), 0.18, 0.14], [Vector3(0, 0.12, 0.0), 0.2, 0.17], [Vector3(0, 0.4, -0.02), 0.34, 0.24],
			[Vector3(0, 0.62, -0.05), 0.4, 0.23], [Vector3(0, 0.78, -0.02), 0.2, 0.15]], 14, hide, hide.lightened(0.18))
		# a hump of frosted hair, and a skin about the hips
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for i in 22:
			var at := Vector3(rng.randf_range(-0.28, 0.28), rng.randf_range(0.5, 0.8), rng.randf_range(-0.28, -0.16))
			b.tube([[at, 0.045, 0.03], [at + Vector3(at.x * 0.25, -0.16, -0.08), 0.002, 0.002]], 6, Color("#dfe8ee").darkened(rng.randf() * 0.2))
		b.tube([[Vector3(0, 0.12, 0), 0.215, 0.185], [Vector3(0, -0.04, 0), 0.23, 0.2], [Vector3(0, -0.2, 0), 0.25, 0.21]], 14, fur, null, false)
		# head: heavy brow, underslung jaw, tusks
		b.blob(Vector3(0, 0.84, 0.16), Vector3(0.14, 0.13, 0.14), hide, 12, 0.04)
		b.tube([[Vector3(-0.13, 0.89, 0.24), 0.02, 0.02], [Vector3(0, 0.9, 0.3), 0.04, 0.032], [Vector3(0.13, 0.89, 0.24), 0.02, 0.02]], 8, hide.darkened(0.12))
		b.blob(Vector3(0, 0.76, 0.23), Vector3(0.12, 0.06, 0.09), hide.darkened(0.08), 10, 0.04)
		b.blob(Vector3(0, 0.83, 0.3), Vector3(0.045, 0.055, 0.04), hide.darkened(0.16), 8, 0.05)
		for x in [-1, 1]:
			b.blob(Vector3(x * 0.052, 0.862, 0.285), Vector3(0.02, 0.014, 0.012), Color("#ffd86a"), 7, 0.0)
			b.tube([[Vector3(x * 0.06, 0.75, 0.3), 0.02, 0.02], [Vector3(x * 0.085, 0.85, 0.34), 0.002, 0.002]], 7, Color("#e8e4d0"))
			b.tube([[Vector3(x * 0.13, 0.87, 0.14), 0.03, 0.03], [Vector3(x * 0.24, 0.92, 0.1), 0.003, 0.006]], 7, hide.darkened(0.1)))
	return root

## An Architect's engine: jointed plates on a frame of brass, one cold eye.
static func _sentinel(shell: Color, light: Color) -> Node3D:
	var root := Node3D.new()
	var brass := Color("#b89048")
	for side in [-1, 1]:
		var leg := _part(root, Vector3(side * 0.14, 0.82, 0), "leg_l" if side < 0 else "leg_r", func(b: Builder):
			b.fixed = "metal"
			b.blob(Vector3.ZERO, Vector3.ONE * 0.075, brass, 9, 0.0)
			b.tube([[Vector3(0, -0.04, 0), 0.05, 0.055], [Vector3(0, -0.2, 0), 0.085, 0.095], [Vector3(0, -0.38, 0), 0.04, 0.045]], 8, shell))
		_part(leg, Vector3(0, -0.41, 0), "knee", func(b: Builder):
			b.fixed = "metal"
			b.blob(Vector3.ZERO, Vector3.ONE * 0.055, brass, 9, 0.0)
			b.tube([[Vector3(0, -0.04, 0), 0.04, 0.045], [Vector3(0, -0.14, 0.02), 0.075, 0.08], [Vector3(0, -0.36, 0), 0.028, 0.03]], 8, shell.darkened(0.08))
			b.tube([[Vector3(0, -0.385, -0.07), 0.07, 0.03], [Vector3(0, -0.39, 0.04), 0.085, 0.032], [Vector3(0, -0.4, 0.16), 0.03, 0.012]], 8, brass.darkened(0.15)))
		var arm := _part(root, Vector3(side * 0.34, 1.34, 0), "arm_l" if side < 0 else "arm_r", func(b: Builder):
			b.fixed = "metal"
			b.tube([[Vector3(-side * 0.06, 0.07, 0), 0.05, 0.06], [Vector3(side * 0.02, 0.04, 0), 0.12, 0.12], [Vector3(side * 0.05, -0.08, 0), 0.06, 0.065]], 10, shell)
			b.rod(Vector3(side * 0.04, -0.06, 0), Vector3(side * 0.06, -0.34, 0), 0.03, 0.03, 7, brass))
		_part(arm, Vector3(side * 0.06, -0.34, 0), "elbow", func(b: Builder):
			b.fixed = "metal"
			b.blob(Vector3.ZERO, Vector3.ONE * 0.048, brass, 9, 0.0)
			b.tube([[Vector3(0, -0.03, 0), 0.045, 0.045], [Vector3(0, -0.2, 0.02), 0.07, 0.075], [Vector3(0, -0.34, 0.02), 0.035, 0.035]], 8, shell.darkened(0.05))
			for t in [[-0.04, 0.02], [0.04, 0.02], [0.0, -0.035]]:
				b.tube([[Vector3(t[0], -0.35, 0.02 + t[1]), 0.02, 0.02], [Vector3(t[0] * 1.7, -0.45, 0.02 + t[1] * 1.7), 0.016, 0.016], [Vector3(t[0] * 0.6, -0.52, 0.02 + t[1] * 0.6), 0.002, 0.002]], 6, brass))
	_part(root, Vector3(0, 0.82, 0), "torso", func(b: Builder):
		b.fixed = "metal"
		b.tube([[Vector3(0, -0.07, 0), 0.12, 0.09], [Vector3(0, 0.04, 0), 0.15, 0.11]], 10, brass)
		b.rod(Vector3(0, 0.02, 0), Vector3(0, 0.26, 0), 0.06, 0.06, 9, brass.darkened(0.2))
		b.tube([[Vector3(0, 0.17, 0), 0.15, 0.12], [Vector3(0, 0.34, 0.02), 0.27, 0.18], [Vector3(0, 0.52, 0), 0.3, 0.16], [Vector3(0, 0.62, -0.01), 0.14, 0.1]], 12, shell, shell.darkened(0.2))
		b.blob(Vector3(0, 0.4, 0.18), Vector3(0.07, 0.07, 0.035), light.lightened(0.4), 12, 0.0)
		for i in 12:
			var a := TAU * i / 12.0
			b.blob(Vector3(sin(a) * 0.095, 0.4 + cos(a) * 0.095, 0.18), Vector3.ONE * 0.014, brass, 5, 0.0)
		# a long narrow head, and fins behind it
		b.tube([[Vector3(0, 0.62, 0), 0.04, 0.04], [Vector3(0, 0.7, 0.01), 0.04, 0.04]], 8, brass)
		b.tube([[Vector3(0, 0.72, -0.08), 0.05, 0.05], [Vector3(0, 0.8, 0.0), 0.12, 0.11], [Vector3(0, 0.77, 0.11), 0.075, 0.07], [Vector3(0, 0.72, 0.18), 0.02, 0.025]], 10, shell)
		b.blob(Vector3(0, 0.79, 0.11), Vector3(0.05, 0.026, 0.02), Color("#9fe8ff"), 10, 0.0)
		for x in [-1, 1]:
			b.tube([[Vector3(x * 0.08, 0.84, -0.02), 0.012, 0.035], [Vector3(x * 0.2, 1.04, -0.12), 0.002, 0.004]], 6, light)
			b.tube([[Vector3(x * 0.16, 0.5, -0.14), 0.015, 0.06], [Vector3(x * 0.34, 0.78, -0.3), 0.003, 0.006]], 6, shell.darkened(0.15)))
	return root

## A toothed wheel about `axis`, centred on `at`.
static func _gear(b: Builder, at: Vector3, radius: float, thick: float, teeth: int, color: Color, axis: Vector3 = Vector3.BACK, spokes: bool = true) -> void:
	var u := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := axis.cross(u).normalized()
	var half := axis * thick / 2.0
	var point := func(a: float, r: float) -> Vector3: return at + (u * cos(a) + v * sin(a)) * r
	var steps := teeth * 2
	for i in steps:
		var a0 := TAU * i / steps
		var a1 := TAU * (i + 1) / steps
		var r := radius if i % 2 == 0 else radius * 0.86
		var inner := radius * 0.64 if spokes else 0.0
		var o0: Vector3 = point.call(a0, r)
		var o1: Vector3 = point.call(a1, r)
		var i0: Vector3 = point.call(a0, inner)
		var i1: Vector3 = point.call(a1, inner)
		var mid: Vector3 = (o0 + o1 + i0 + i1) / 4.0
		b.quad(i0 + half, o0 + half, o1 + half, i1 + half, color, mid)
		b.quad(i0 - half, o0 - half, o1 - half, i1 - half, color.darkened(0.2), mid)
		b.quad(o0 - half, o1 - half, o1 + half, o0 + half, color.darkened(0.1), mid)
		if spokes:
			b.quad(i0 - half, i1 - half, i1 + half, i0 + half, color.darkened(0.3), at + (mid - at) * 1.6)
	if spokes:
		for i in 5:
			b.rod(at, point.call(TAU * i / 5.0, radius * 0.68), radius * 0.075, radius * 0.06, 5, color.darkened(0.06))
		b.rod(at - half * 1.5, at + half * 1.5, radius * 0.18, radius * 0.18, 10, color.lightened(0.12))

## A hovering ball of brass in two turning rings, with one red eye.
static func _drone(brass: Color, steel: Color) -> Node3D:
	var root := Node3D.new()
	_part(root, Vector3(0, 1.05, 0), "torso", func(b: Builder):
		b.fixed = "metal"
		b.blob(Vector3.ZERO, Vector3(0.21, 0.2, 0.21), brass, 12, 0.0)
		b.blob(Vector3(0, 0, 0.19), Vector3(0.085, 0.085, 0.045), steel.darkened(0.3), 12, 0.0)
		b.blob(Vector3(0, 0, 0.23), Vector3(0.045, 0.045, 0.02), Color("#ff5a3a"), 10, 0.0)
		for ring in [[Vector3.UP, 0.33], [Vector3(1, 0.35, 0).normalized(), 0.29]]:
			var axis: Vector3 = ring[0]
			var u := axis.cross(Vector3.BACK).normalized()
			var v := axis.cross(u).normalized()
			var last: Vector3 = u * ring[1]
			for i in range(1, 19):
				var next: Vector3 = (u * cos(TAU * i / 18.0) + v * sin(TAU * i / 18.0)) * ring[1]
				b.rod(last, next, 0.022, 0.022, 5, steel)
				last = next
		for x in [-1, 1]:
			b.tube([[Vector3(x * 0.16, -0.1, 0.05), 0.03, 0.03], [Vector3(x * 0.24, -0.3, 0.12), 0.014, 0.014], [Vector3(x * 0.17, -0.42, 0.2), 0.002, 0.002]], 7, steel)
		b.rod(Vector3(0, 0.19, 0), Vector3(0, 0.34, 0), 0.02, 0.008, 6, brass)
		b.blob(Vector3(0, 0.36, 0), Vector3.ONE * 0.03, Color("#ff5a3a"), 7, 0.0))
	return root

## Four legs, a chest of wheels, and a jaw like a trap.
static func _gearhound(steel: Color, brass: Color) -> Node3D:
	var root := Node3D.new()
	root.set_meta("beast", true)
	var torso := _part(root, Vector3(0, 0.56, 0), "torso", func(b: Builder):
		b.fixed = "metal"
		b.tube([[Vector3(0, 0.03, -0.42), 0.07, 0.08], [Vector3(0, 0.04, -0.3), 0.16, 0.17], [Vector3(0, 0.0, -0.1), 0.08, 0.09],
			[Vector3(0, 0.02, 0.14), 0.19, 0.22], [Vector3(0, 0.07, 0.34), 0.13, 0.15]], 10, steel, steel.darkened(0.35))
		for x in [-0.2, 0.2]:
			_gear(b, Vector3(x, 0.02, 0.14), 0.14, 0.035, 10, brass, Vector3(signf(x), 0, 0))
		for i in 6:
			b.tube([[Vector3(0, 0.19, -0.3 + i * 0.11), 0.016, 0.03], [Vector3(0, 0.31 - absf(i - 3.0) * 0.015, -0.36 + i * 0.11), 0.002, 0.002]], 6, brass)
		b.tube([[Vector3(0, 0.06, -0.42), 0.03, 0.03], [Vector3(0, 0.2, -0.6), 0.02, 0.02], [Vector3(0, 0.36, -0.64), 0.004, 0.004]], 7, brass))
	_part(torso, Vector3(0, 0.1, 0.36), "head", func(b: Builder):
		b.fixed = "metal"
		b.rod(Vector3(0, -0.03, -0.04), Vector3(0, 0.09, 0.1), 0.08, 0.065, 9, brass.darkened(0.2))
		b.tube([[Vector3(0, 0.12, 0.07), 0.1, 0.085], [Vector3(0, 0.13, 0.22), 0.085, 0.065], [Vector3(0, 0.1, 0.4), 0.04, 0.032]], 9, steel)
		b.tube([[Vector3(0, 0.04, 0.12), 0.075, 0.03], [Vector3(0, -0.01, 0.37), 0.035, 0.018]], 8, steel.darkened(0.2))
		for i in 4:
			for x in [-1, 1]:
				var z := 0.2 + i * 0.055
				b.rod(Vector3(x * (0.065 - i * 0.008), 0.09, z), Vector3(x * (0.062 - i * 0.008), 0.045, z), 0.013, 0.001, 4, Color("#e8e4d4"))
		for x in [-0.06, 0.06]:
			b.blob(Vector3(x, 0.175, 0.2), Vector3(0.022, 0.018, 0.018), Color("#ff5a3a"), 8, 0.0)
			b.tube([[Vector3(x, 0.19, 0.08), 0.014, 0.035], [Vector3(x * 2.0, 0.33, 0.0), 0.002, 0.003]], 6, brass))
	for leg in [["leg_l", -0.17, 0.2, false], ["leg_r", 0.17, 0.2, false], ["arm_l", -0.15, -0.3, true], ["arm_r", 0.15, -0.3, true]]:
		var rear: bool = leg[3]
		var upper := _part(root, Vector3(leg[1], 0.52, leg[2]), leg[0], func(b: Builder):
			b.fixed = "metal"
			b.blob(Vector3.ZERO, Vector3.ONE * 0.065, brass, 9, 0.0)
			b.rod(Vector3.ZERO, Vector3(0, -0.24, -0.09 if rear else 0.02), 0.045, 0.028, 7, steel))
		_part(upper, Vector3(0, -0.24, -0.09 if rear else 0.02), "knee", func(b: Builder):
			b.fixed = "metal"
			b.blob(Vector3.ZERO, Vector3.ONE * 0.042, brass, 8, 0.0)
			var foot := Vector3(0, -0.25, 0.07 if rear else -0.02)
			b.rod(Vector3.ZERO, foot, 0.028, 0.022, 7, steel.darkened(0.15))
			for t in [-0.03, 0.0, 0.03]:
				b.tube([[foot, 0.016, 0.016], [foot + Vector3(t * 1.6, -0.025, 0.09), 0.002, 0.002]], 5, brass))
	return root

## A walking boiler: heavy, riveted, with a wheel turning in its chest.
static func _automaton(iron: Color, brass: Color) -> Node3D:
	var root := Node3D.new()
	for side in [-1, 1]:
		var leg := _part(root, Vector3(side * 0.17, 0.72, 0), "leg_l" if side < 0 else "leg_r", func(b: Builder):
			b.fixed = "metal"
			b.blob(Vector3.ZERO, Vector3.ONE * 0.09, brass, 9, 0.0)
			b.tube([[Vector3(0, -0.03, 0), 0.085, 0.09], [Vector3(0, -0.32, 0), 0.07, 0.075]], 9, iron))
		_part(leg, Vector3(0, -0.35, 0), "knee", func(b: Builder):
			b.fixed = "metal"
			_gear(b, Vector3(side * 0.04, 0, 0), 0.09, 0.05, 9, brass, Vector3(side, 0, 0))
			b.tube([[Vector3(0, -0.04, 0), 0.075, 0.08], [Vector3(0, -0.29, 0), 0.11, 0.115]], 9, iron.darkened(0.08))
			b.tube([[Vector3(0, -0.31, 0.02), 0.13, 0.16], [Vector3(0, -0.37, 0.03), 0.14, 0.18]], 9, brass.darkened(0.2)))
		var arm := _part(root, Vector3(side * 0.45, 1.34, 0), "arm_l" if side < 0 else "arm_r", func(b: Builder):
			b.fixed = "metal"
			b.blob(Vector3(0, 0.02, 0), Vector3(0.15, 0.14, 0.15), brass, 11, 0.0)
			b.rod(Vector3(0, -0.02, 0), Vector3(side * 0.05, -0.34, 0), 0.06, 0.055, 8, iron))
		_part(arm, Vector3(side * 0.05, -0.34, 0), "elbow", func(b: Builder):
			b.fixed = "metal"
			b.blob(Vector3.ZERO, Vector3.ONE * 0.07, brass, 9, 0.0)
			b.tube([[Vector3(0, -0.03, 0), 0.07, 0.075], [Vector3(0, -0.3, 0.02), 0.11, 0.115]], 9, iron)
			b.tube([[Vector3(0, -0.3, 0.02), 0.12, 0.125], [Vector3(0, -0.34, 0.02), 0.12, 0.125]], 9, brass)
			for t in [[-0.06, 0.04], [0.06, 0.04], [0.0, -0.06]]:
				b.tube([[Vector3(t[0], -0.35, 0.02 + t[1]), 0.035, 0.035], [Vector3(t[0] * 0.8, -0.49, 0.02 + t[1] * 0.8), 0.02, 0.02]], 6, iron.darkened(0.2)))
	_part(root, Vector3(0, 0.72, 0), "torso", func(b: Builder):
		b.fixed = "metal"
		b.tube([[Vector3(0, -0.04, 0), 0.2, 0.15], [Vector3(0, 0.1, 0), 0.19, 0.15]], 12, brass.darkened(0.25))
		b.tube([[Vector3(0, 0.1, 0), 0.24, 0.2], [Vector3(0, 0.34, 0.02), 0.36, 0.27], [Vector3(0, 0.58, 0), 0.36, 0.25], [Vector3(0, 0.72, -0.02), 0.2, 0.15]], 14, iron, iron.darkened(0.2))
		for y in [0.18, 0.62]:
			for i in 16:
				var a := TAU * i / 16.0
				var r := 0.29 if y < 0.4 else 0.33
				b.blob(Vector3(sin(a) * r, y, cos(a) * r * 0.76), Vector3.ONE * 0.022, brass, 5, 0.0)
		# the chest is open on the works
		b.blob(Vector3(0, 0.39, 0.23), Vector3(0.17, 0.17, 0.05), Color("#1a1410"), 14, 0.0)
		_gear(b, Vector3(-0.03, 0.4, 0.29), 0.12, 0.025, 12, brass)
		_gear(b, Vector3(0.09, 0.31, 0.29), 0.065, 0.02, 9, brass.lightened(0.15))
		for x in [-0.17, 0.17]:
			b.rod(Vector3(x, 0.55, -0.22), Vector3(x * 1.2, 0.98, -0.3), 0.055, 0.045, 9, iron.darkened(0.15))
			b.tube([[Vector3(x * 1.2, 0.97, -0.3), 0.065, 0.065], [Vector3(x * 1.2, 1.02, -0.305), 0.065, 0.065]], 9, brass)
		b.tube([[Vector3(0, 0.7, 0), 0.1, 0.09], [Vector3(0, 0.84, 0.02), 0.14, 0.13], [Vector3(0, 0.95, 0.0), 0.08, 0.08]], 12, brass)
		b.box(Vector3(0, 0.83, 0.145), Vector3(0.17, 0.035, 0.02), Color("#ff7a3a"))
		_gear(b, Vector3(0, 0.99, 0), 0.11, 0.03, 10, iron.lightened(0.15), Vector3.UP, false))
	return root

## What is left of a keeper: the shape of the coat, with the night in it.
static func _husk(light: Color, dark: Color) -> Node3D:
	var root := _wraith(light, dark)
	_part(root.get_node("torso"), Vector3.ZERO, "specks", func(b: Builder):
		var rng := RandomNumberGenerator.new()
		rng.seed = 17
		for i in 26:
			var y := rng.randf_range(-0.55, 0.3)
			var a := rng.randf() * TAU
			var r := 0.2 if y > -0.3 else 0.23
			b.blob(Vector3(sin(a) * r, y, cos(a) * r * 0.68 - 0.03), Vector3.ONE * rng.randf_range(0.008, 0.018), light, 4, 0.0))
	return root

## A hovering engine of six vanes about one bright core.
static func _seraph(white: Color, gold: Color) -> Node3D:
	var root := Node3D.new()
	var torso := _part(root, Vector3(0, 1.25, 0), "torso", func(b: Builder):
		b.fixed = "metal"
		b.tube([[Vector3(0, 0.36, 0), 0.03, 0.03], [Vector3(0, 0.24, 0), 0.12, 0.11], [Vector3(0, 0.0, 0), 0.19, 0.15],
			[Vector3(0, -0.28, 0), 0.09, 0.08], [Vector3(0, -0.62, 0), 0.004, 0.004]], 10, white)
		b.blob(Vector3(0, 0.04, 0.15), Vector3(0.085, 0.085, 0.04), Color("#9fe8ff"), 12, 0.0)
		for i in 12:
			var a := TAU * i / 12.0
			b.blob(Vector3(sin(a) * 0.11, 0.04 + cos(a) * 0.11, 0.155), Vector3.ONE * 0.016, gold, 5, 0.0)
		b.blob(Vector3(0, 0.47, 0), Vector3(0.09, 0.1, 0.09), white, 11, 0.0)
		b.box(Vector3(0, 0.47, 0.085), Vector3(0.1, 0.022, 0.012), Color("#ffd86a"))
		_gear(b, Vector3(0, 0.66, -0.02), 0.19, 0.025, 14, gold, Vector3(0, 0.3, 1).normalized(), false))
	for side in [-1, 1]:
		var wing := _part(torso, Vector3(side * 0.16, 0.12, -0.08), "arm_l" if side < 0 else "arm_r", func(b: Builder):
			b.fixed = "metal"
			for i in 3:
				var rise := 0.55 - i * 0.42
				var reach := 0.95 - i * 0.14
				var root_at := Vector3(0, 0.05 - i * 0.09, 0)
				var tip := Vector3(side * reach, rise, -0.22)
				b.rod(root_at, tip, 0.028, 0.008, 6, gold)
				for k in 6:
					var t := (k + 1) / 7.0
					var at := root_at.lerp(tip, t)
					b.tube([[at, 0.05, 0.008], [at + Vector3(side * 0.07, -0.34 + t * 0.14, -0.04), 0.004, 0.002]], 5, white.darkened(0.06 * (k % 2))))
		wing.position = Vector3(side * 0.16, 0.12, -0.08)
	return root

## Tall, robed, four-handed, with the old rings still turning about the head.
static func _administrator(skin: Color, robe: Color) -> Node3D:
	var root := Node3D.new()
	var gold := Color("#d8b13c")
	var torso := _part(root, Vector3(0, 1.0, 0), "torso", func(b: Builder):
		b.tube([[Vector3(0, -0.98, -0.02), 0.34, 0.27], [Vector3(0, -0.5, 0), 0.22, 0.18], [Vector3(0, 0.02, 0), 0.15, 0.12],
			[Vector3(0, 0.38, 0.01), 0.24, 0.16], [Vector3(0, 0.56, 0), 0.27, 0.13], [Vector3(0, 0.64, 0), 0.09, 0.08]], 14, robe)
		b.tube([[Vector3(0, -0.93, 0.262), 0.03, 0.006], [Vector3(0, 0.0, 0.128), 0.035, 0.006], [Vector3(0, 0.55, 0.135), 0.06, 0.006]], 6, gold)
		b.loft([[Vector3(0, -0.98, -0.02), 0.345, 0.275], [Vector3(0, -0.9, -0.02), 0.335, 0.265]], 14, gold, 2.0, false)
		for y in [0.05, 0.3]:
			b.blob(Vector3(0, y, 0.155), Vector3(0.035, 0.035, 0.015), Color("#9fe8ff"), 8, 0.0)
		# the long mantid head
		b.rod(Vector3(0, 0.62, 0), Vector3(0, 0.82, 0.02), 0.05, 0.04, 8, skin)
		b.tube([[Vector3(0, 0.8, 0.04), 0.04, 0.04], [Vector3(0, 0.88, 0.07), 0.07, 0.065], [Vector3(0, 1.0, 0.04), 0.17, 0.09],
			[Vector3(0, 1.07, 0.02), 0.19, 0.08], [Vector3(0, 1.12, 0.0), 0.07, 0.05]], 12, skin)
		for x in [-1, 1]:
			b.blob(Vector3(x * 0.125, 1.035, 0.085), Vector3(0.062, 0.044, 0.045), Color("#0c0c18"), 10, 0.0)
			b.blob(Vector3(x * 0.11, 1.052, 0.128), Vector3(0.014, 0.011, 0.008), Color("#ff6a4a"), 6, 0.0)
			b.rod(Vector3(x * 0.05, 1.11, 0.03), Vector3(x * 0.22, 1.38, 0.1), 0.012, 0.003, 4, skin.darkened(0.3))
		b.fixed = "metal"
		for ring in [[0.42, Vector3.BACK], [0.52, Vector3(0.3, 0.2, 1).normalized()]]:
			var axis: Vector3 = ring[1]
			var u := axis.cross(Vector3.UP).normalized()
			var v := axis.cross(u).normalized()
			var mid := Vector3(0, 0.98, -0.12)
			var last: Vector3 = mid + u * ring[0]
			for i in range(1, 25):
				var next: Vector3 = mid + (u * cos(TAU * i / 24.0) + v * sin(TAU * i / 24.0)) * ring[0]
				b.rod(last, next, 0.016, 0.016, 5, gold)
				if i % 3 == 0:
					b.blob(next, Vector3.ONE * 0.032, Color("#9fe8ff"), 6, 0.0)
				last = next)
	# four long hands: two that write and two that hold the book
	for side in [-1, 1]:
		var arm := _part(torso, Vector3(side * 0.27, 0.5, 0), "arm_l" if side < 0 else "arm_r", func(b: Builder):
			b.tube([[Vector3.ZERO, 0.07, 0.07], [Vector3(side * 0.13, -0.3, 0.02), 0.05, 0.05], [Vector3(side * 0.12, -0.48, 0.2), 0.075, 0.075]], 9, robe, null, false)
			b.rod(Vector3(side * 0.12, -0.46, 0.18), Vector3(side * 0.11, -0.54, 0.28), 0.026, 0.02, 7, skin)
			for t in [-0.03, 0.0, 0.03]:
				b.rod(Vector3(side * 0.11 + t, -0.54, 0.28), Vector3(side * 0.1 + t * 1.8, -0.66, 0.33), 0.012, 0.003, 4, skin))
		arm.position = Vector3(side * 0.27, 0.5, 0)
		_part(torso, Vector3(side * 0.2, 0.3, 0.04), "lower_%d" % side, func(b: Builder):
			b.tube([[Vector3.ZERO, 0.055, 0.055], [Vector3(side * 0.1, -0.22, 0.08), 0.04, 0.04], [Vector3(-side * 0.04, -0.24, 0.28), 0.05, 0.05]], 8, robe, null, false)
			b.blob(Vector3(-side * 0.07, -0.245, 0.31), Vector3.ONE * 0.032, skin, 7, 0.0))
	_part(torso, Vector3(0, 0.06, 0.36), "ledger", func(b: Builder):
		b.fixed = "grain"
		for x in [-1, 1]:
			b.box(Vector3(x * 0.1, 0, 0), Vector3(0.19, 0.025, 0.25), Color("#e8e0c8"))
		b.box(Vector3(0, -0.02, 0), Vector3(0.42, 0.02, 0.28), Color("#5a1a22")))
	return root

## Rock hanging under the edge of an island.
static func underside(b: Builder, at: Vector3, stone: Color, tile: Vector2i) -> void:
	var n := absi(hash(tile))
	var deep := 0.7 + (n % 7) * 0.28
	b.frustum(at + Vector3(0, -0.4, 0), 0.62, 0.74, 0.34, 5, stone.lightened(0.12), n % 6)
	b.frustum(at + Vector3(0, -0.4 - deep, 0), 0.04, 0.6, deep, 5, stone.darkened(0.1 + 0.05 * (n % 3)), n % 6)

## Points of light all about, drawn without fog so they stay sharp.
static func starfield() -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for i in 900:
		var at := Vector3(rng.randf_range(-55, 55), rng.randf_range(-40, -3), rng.randf_range(-55, 40))
		var r := rng.randf_range(0.03, 0.09) * (2.6 if rng.randf() < 0.03 else 1.0)
		var tint: Color = [Color("#ffffff"), Color("#cfe0ff"), Color("#fff0c8"), Color("#ffd8d8")][rng.randi() % 4]
		st.set_color(tint)
		for v in [Vector3(-r, 0, 0), Vector3(0, 0, -r), Vector3(r, 0, 0), Vector3(-r, 0, 0), Vector3(r, 0, 0), Vector3(0, 0, r)]:
			st.add_vertex(at + v)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow.disable_fog = true
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = glow
	return node

## Coils on the ground, a reared neck, and seven eyes.
static func _serpent(scales: Color, belly: Color) -> Node3D:
	var root := Node3D.new()
	root.set_meta("beast", true)
	var torso := _part(root, Vector3(0, 0.16, 0), "torso", func(b: Builder):
		var coil: Array = []
		for i in 40:
			var t := i / 39.0
			var a := t * TAU * 2.1 + 1.2
			var r := 0.78 - t * 0.42
			var thick := 0.035 + 0.15 * minf(t * 2.2, 1.0)
			coil.append([Vector3(cos(a) * r, t * 0.2 - 0.02 + (thick - 0.15) * 0.5, sin(a) * r), thick, thick])
		b.tube(coil, 10, scales, belly, true, scales.darkened(0.35))
		# the rearing neck
		b.tube([[coil[-1][0], 0.18, 0.18], [Vector3(0, 0.45, -0.05), 0.17, 0.16], [Vector3(0, 0.75, -0.02), 0.14, 0.13], [Vector3(0, 0.98, 0.14), 0.11, 0.1]], 12, scales, belly, true, scales.darkened(0.3))
		for i in 7:
			var y := 0.4 + i * 0.09
			b.tube([[Vector3(0, y, -0.2 + i * i * 0.004), 0.012, 0.04], [Vector3(0, y + 0.09, -0.32 + i * i * 0.005), 0.002, 0.002]], 5, belly.darkened(0.2)))
	_part(torso, Vector3(0, 0.98, 0.14), "head", func(b: Builder):
		b.tube([[Vector3(0, 0, -0.04), 0.1, 0.09], [Vector3(0, 0.03, 0.12), 0.17, 0.09], [Vector3(0, 0.02, 0.26), 0.12, 0.065], [Vector3(0, 0.0, 0.4), 0.05, 0.035]], 12, scales, belly)
		b.tube([[Vector3(0, -0.06, 0.06), 0.09, 0.03], [Vector3(0, -0.11, 0.34), 0.035, 0.015]], 8, belly)
		for eye in [[0.0, 0.115, 0.16], [-0.07, 0.1, 0.19], [0.07, 0.1, 0.19], [-0.125, 0.065, 0.13], [0.125, 0.065, 0.13], [-0.085, 0.07, 0.29], [0.085, 0.07, 0.29]]:
			var at := Vector3(eye[0], eye[1], eye[2])
			b.blob(at, Vector3(0.027, 0.022, 0.024), Color("#ffd23a"), 8, 0.0)
			b.blob(at + Vector3(0, 0.004, 0.022), Vector3(0.006, 0.016, 0.004), Color("#140a04"), 5, 0.0)
		for x in [-0.045, 0.045]:
			b.rod(Vector3(x, -0.02, 0.33), Vector3(x, -0.13, 0.34), 0.015, 0.002, 5, Color("#f0ead0"))
		b.rod(Vector3(0, -0.06, 0.36), Vector3(0, -0.08, 0.52), 0.008, 0.006, 4, Color("#c8283a"))
		for x in [-1, 1]:
			b.rod(Vector3(0, -0.08, 0.52), Vector3(x * 0.04, -0.09, 0.58), 0.006, 0.001, 3, Color("#c8283a")))
	return root

## A king of brass in a striped headcloth, with crook and flail.
static func _pharaoh(brass: Color, lapis: Color) -> Node3D:
	var root := _automaton(brass, lapis)
	var torso: Node3D = root.get_node("torso")
	_part(torso, Vector3.ZERO, "regalia", func(b: Builder):
		b.fixed = "metal"
		# the headcloth, in bands, falling to the shoulders
		for i in 9:
			var y := 1.04 - i * 0.055
			var w := 0.14 + i * 0.017
			b.loft([[Vector3(0, y - 0.055, -0.03 - i * 0.008), w + 0.016, 0.12], [Vector3(0, y, -0.03 - i * 0.008), w, 0.115]], 12, lapis if i % 2 else brass, 0.35, false)
		b.loft([[Vector3(0, 1.04, 0), 0.145, 0.135], [Vector3(0, 1.12, -0.01), 0.05, 0.05]], 12, brass)
		b.tube([[Vector3(0, 0.99, 0.14), 0.016, 0.016], [Vector3(0, 1.1, 0.17), 0.028, 0.012], [Vector3(0, 1.15, 0.2), 0.008, 0.008]], 8, Color("#d8382a"))
		b.tube([[Vector3(0, 0.7, 0.13), 0.035, 0.035], [Vector3(0, 0.5, 0.2), 0.022, 0.022]], 8, lapis)
		b.loft([[Vector3(0, 0.66, 0.02), 0.3, 0.2], [Vector3(0, 0.72, 0.01), 0.18, 0.14]], 16, brass, 2.0, false))
	return root

## Four legs, a long neck and tail, and two great wings.
static func _dragon(scales: Color, frost: Color) -> Node3D:
	var root := Node3D.new()
	root.set_meta("beast", true)
	var torso := _part(root, Vector3(0, 0.95, 0), "torso", func(b: Builder):
		b.tube([[Vector3(0, 0.0, -0.72), 0.17, 0.19], [Vector3(0, 0.0, -0.45), 0.36, 0.37], [Vector3(0, -0.03, -0.1), 0.34, 0.34],
			[Vector3(0, 0.04, 0.3), 0.42, 0.45], [Vector3(0, 0.14, 0.58), 0.26, 0.3]], 14, scales, frost, true, scales.darkened(0.3))
		b.tube([[Vector3(0, 0.0, -0.68), 0.18, 0.19], [Vector3(0, -0.12, -1.15), 0.12, 0.12], [Vector3(0.12, -0.42, -1.55), 0.075, 0.075],
			[Vector3(0.4, -0.66, -1.75), 0.04, 0.04], [Vector3(0.72, -0.72, -1.72), 0.004, 0.004]], 10, scales, frost, true, scales.darkened(0.3))
		for i in 13:
			var z := -1.0 + i * 0.13
			var h := 0.37 + 0.08 * sin(i * 0.5) if z > -0.6 else 0.16
			b.tube([[Vector3(0, h - 0.06 if z > -0.6 else -0.02 + i * 0.03, z), 0.02, 0.07], [Vector3(0, (h if z > -0.6 else 0.06 + i * 0.03) + 0.18, z - 0.09), 0.002, 0.002]], 5, frost))
	var head := _part(torso, Vector3(0, 0.2, 0.58), "head", func(b: Builder):
		b.tube([[Vector3(0, -0.05, -0.08), 0.2, 0.22], [Vector3(0, 0.32, 0.2), 0.13, 0.15], [Vector3(0, 0.66, 0.34), 0.11, 0.12]], 12, scales, frost, true, scales.darkened(0.3))
		b.tube([[Vector3(0, 0.66, 0.26), 0.12, 0.13], [Vector3(0, 0.72, 0.46), 0.17, 0.14], [Vector3(0, 0.66, 0.68), 0.1, 0.08], [Vector3(0, 0.63, 0.88), 0.07, 0.05]], 12, scales, frost)
		b.tube([[Vector3(0, 0.56, 0.46), 0.11, 0.05], [Vector3(0, 0.49, 0.82), 0.05, 0.025]], 10, scales.darkened(0.15), frost)
		for i in 5:
			for x in [-1, 1]:
				var z := 0.56 + i * 0.065
				b.rod(Vector3(x * (0.095 - i * 0.012), 0.615, z), Vector3(x * (0.092 - i * 0.012), 0.55, z), 0.018, 0.001, 4, Color("#f4f0e4"))
		for x in [-1, 1]:
			b.blob(Vector3(x * 0.13, 0.76, 0.52), Vector3(0.033, 0.03, 0.035), Color("#9ff0ff"), 8, 0.0)
			b.blob(Vector3(x * 0.155, 0.762, 0.535), Vector3(0.006, 0.02, 0.008), Color("#08141c"), 5, 0.0)
			b.tube([[Vector3(x * 0.1, 0.82, 0.38), 0.05, 0.05], [Vector3(x * 0.22, 1.02, 0.16), 0.03, 0.03], [Vector3(x * 0.28, 1.1, -0.08), 0.003, 0.003]], 8, frost.darkened(0.15))
			b.rod(Vector3(x * 0.04, 0.66, 0.89), Vector3(x * 0.05, 0.7, 0.9), 0.02, 0.012, 6, scales.darkened(0.4)))
	head.name = "head"
	for side in [-1, 1]:
		_part(torso, Vector3(side * 0.3, 0.32, 0.18), "wing_%d" % side, func(b: Builder):
			var elbow := Vector3(side * 0.7, 0.55, -0.15)
			var wrist := Vector3(side * 1.35, 0.75, -0.35)
			b.rod(Vector3.ZERO, elbow, 0.08, 0.055, 7, scales.darkened(0.2))
			b.rod(elbow, wrist, 0.055, 0.035, 7, scales.darkened(0.2))
			var tips: Array[Vector3] = [wrist + Vector3(side * 0.5, -0.05, -0.25), wrist + Vector3(side * 0.2, -0.55, -0.65),
				elbow + Vector3(side * 0.15, -0.55, -0.7), Vector3(side * 0.1, -0.15, -0.65)]
			for tip in tips.slice(0, 3):
				b.rod(wrist if tip != tips[2] else elbow, tip, 0.025, 0.004, 5, scales.darkened(0.25))
			var membrane := scales.lerp(frost, 0.45)
			for tri in [[wrist, tips[0], tips[1]], [wrist, tips[1], elbow], [elbow, tips[1], tips[2]], [elbow, tips[2], tips[3]], [Vector3.ZERO, elbow, tips[3]]]:
				b.tri(tri[0], tri[1], tri[2], membrane, tri[0] + Vector3(0, -1, 0))
				b.tri(tri[0] + Vector3(0, -0.008, 0), tri[1] + Vector3(0, -0.008, 0), tri[2] + Vector3(0, -0.008, 0), membrane.darkened(0.25), tri[0] + Vector3(0, 1, 0)))
	for leg in [["leg_l", -0.34, 0.34, false], ["leg_r", 0.34, 0.34, false], ["arm_l", -0.34, -0.45, true], ["arm_r", 0.34, -0.45, true]]:
		var rear: bool = leg[3]
		var upper := _part(root, Vector3(leg[1], 0.86, leg[2]), leg[0], func(b: Builder):
			b.tube([[Vector3(0, 0.1, 0), 0.11, 0.18 if rear else 0.14], [Vector3(0, -0.2, 0.03 if rear else 0.0), 0.11, 0.15], [Vector3(0, -0.42, -0.14 if rear else 0.04), 0.07, 0.08]], 10, scales))
		_part(upper, Vector3(0, -0.42, -0.14 if rear else 0.04), "knee", func(b: Builder):
			var foot := Vector3(0, -0.36, 0.16 if rear else 0.02)
			b.tube([[Vector3.ZERO, 0.075, 0.085], [foot, 0.055, 0.06]], 9, scales.darkened(0.1))
			for t in [-0.07, 0.0, 0.07]:
				b.tube([[foot, 0.04, 0.035], [foot + Vector3(t, -0.05, 0.13), 0.025, 0.02]], 6, scales.darkened(0.2))
				b.rod(foot + Vector3(t, -0.05, 0.13), foot + Vector3(t * 1.2, -0.075, 0.2), 0.016, 0.001, 4, Color("#e8e4d8")))
	return root

## A Face's champion: armoured, crowned with a broken wheel of red, and with no
## face of its own.
static func _guardian(colors: Dictionary) -> Node3D:
	var skin := Color(colors.get("skin", "#8a7ac8"))
	var red := Color(colors.get("cloth", "#d8283a"))
	var root := character("knight", {"skin": skin.to_html(), "cloth": skin.darkened(0.5).to_html(), "hair": "#101014", "eyes": "#ff3040"},
		{"body": "steel_body", "legs": "steel_legs", "hands": "steel_hands", "feet": "steel_feet", "weapon": "steel_longsword"}, {})
	_part(root, Vector3(0, 1.95, -0.14), "crown", func(b: Builder):
		b.fixed = "metal"
		for i in 12:
			if i == 7:
				continue  # the wheel is broken
			var a := TAU * i / 12.0
			var out := Vector3(sin(a), cos(a), 0)
			b.rod(out * 0.26, out * 0.3 + Vector3(cos(a), -sin(a), 0) * 0.14, 0.025, 0.025, 4, skin)
			b.rod(out * 0.3, out * 0.48, 0.035, 0.002, 4, red))
	_part(root, Vector3(0, 1.6, 0.16), "mask", func(b: Builder):
		b.blob(Vector3.ZERO, Vector3(0.11, 0.14, 0.05), skin.lightened(0.35), 8, 0.0)
		b.box(Vector3(0, 0.02, 0.05), Vector3(0.13, 0.025, 0.01), red))
	return root

## High humped shoulders, a round head with round ears, and barely a tail.
static func _bear(fur: Color) -> Node3D:
	var root := Node3D.new()
	root.set_meta("beast", true)
	var torso := _part(root, Vector3(0, 0.72, 0), "torso", func(b: Builder):
		b.tube([[Vector3(0, -0.02, -0.62), 0.2, 0.2], [Vector3(0, 0.0, -0.35), 0.37, 0.34], [Vector3(0, 0.02, 0.05), 0.35, 0.34],
			[Vector3(0, 0.12, 0.34), 0.39, 0.42], [Vector3(0, 0.05, 0.6), 0.22, 0.24]], 10, fur, fur.darkened(0.12))
		b.blob(Vector3(0, 0.0, -0.66), Vector3(0.07, 0.07, 0.07), fur.darkened(0.15), 6, 0.0))
	_part(torso, Vector3(0, 0.1, 0.62), "head", func(b: Builder):
		b.blob(Vector3(0, 0.02, 0.08), Vector3(0.23, 0.21, 0.2), fur.lightened(0.04), 9, 0.04)
		b.tube([[Vector3(0, -0.04, 0.2), 0.12, 0.1], [Vector3(0, -0.07, 0.38), 0.075, 0.065]], 8, fur.lightened(0.25))
		b.blob(Vector3(0, -0.05, 0.4), Vector3(0.045, 0.035, 0.03), Color("#140e0c"), 6, 0.0)
		for x in [-0.16, 0.16]:
			b.blob(Vector3(x, 0.21, 0.04), Vector3(0.075, 0.08, 0.04), fur.darkened(0.1), 7, 0.0)
			b.blob(Vector3(x * 0.55, 0.08, 0.26), Vector3(0.025, 0.025, 0.02), Color("#140e0c"), 5, 0.0))
	for leg in [["leg_l", -0.23, 0.34], ["leg_r", 0.23, 0.34], ["arm_l", -0.23, -0.36], ["arm_r", 0.23, -0.36]]:
		_part(root, Vector3(leg[1], 0.62, leg[2]), leg[0], func(b: Builder):
			b.tube([[Vector3(0, 0.05, 0), 0.17, 0.17], [Vector3(0, -0.3, 0.01), 0.12, 0.12], [Vector3(0, -0.56, 0.02), 0.1, 0.1]], 8, fur.darkened(0.08))
			b.blob(Vector3(0, -0.57, 0.07), Vector3(0.12, 0.06, 0.15), fur.darkened(0.18), 7, 0.0)
			for t in [-0.06, 0.0, 0.06]:
				b.rod(Vector3(t, -0.59, 0.19), Vector3(t, -0.62, 0.27), 0.017, 0.002, 3, Color("#e8e0c8")))
	return root

## A long low body, a pointed nose and a bare tail.
static func _rat(fur: Color) -> Node3D:
	var root := Node3D.new()
	root.set_meta("beast", true)
	var torso := _part(root, Vector3(0, 0.22, 0), "torso", func(b: Builder):
		b.tube([[Vector3(0, 0.0, -0.3), 0.07, 0.07], [Vector3(0, 0.05, -0.08), 0.17, 0.16], [Vector3(0, 0.03, 0.18), 0.12, 0.11]], 8, fur, fur.lightened(0.2))
		b.tube([[Vector3(0, 0.0, -0.3), 0.035, 0.035], [Vector3(0.08, -0.12, -0.55), 0.02, 0.02], [Vector3(-0.04, -0.17, -0.8), 0.006, 0.006]], 6, Color("#c89890")))
	_part(torso, Vector3(0, 0.04, 0.2), "head", func(b: Builder):
		b.tube([[Vector3(0, 0, -0.04), 0.1, 0.09], [Vector3(0, -0.01, 0.13), 0.055, 0.05], [Vector3(0, -0.02, 0.27), 0.012, 0.012]], 8, fur)
		for x in [-0.07, 0.07]:
			b.blob(Vector3(x, 0.11, 0.0), Vector3(0.05, 0.06, 0.015), Color("#c89890"), 6, 0.0)
			b.blob(Vector3(x * 0.6, 0.04, 0.12), Vector3(0.018, 0.018, 0.018), Color("#d82020"), 5, 0.0))
	for leg in [["leg_l", -0.11, 0.1], ["leg_r", 0.11, 0.1], ["arm_l", -0.12, -0.14], ["arm_r", 0.12, -0.14]]:
		_part(root, Vector3(leg[1], 0.17, leg[2]), leg[0], func(b: Builder):
			b.rod(Vector3.ZERO, Vector3(signf(leg[1]) * 0.05, -0.17, 0.03), 0.035, 0.018, 5, fur.darkened(0.2)))
	return root

## Hung in the air, all wing.
static func _bat(hide: Color) -> Node3D:
	var root := Node3D.new()
	root.set_meta("beast", true)
	var torso := _part(root, Vector3(0, 1.0, 0), "torso", func(b: Builder):
		b.blob(Vector3.ZERO, Vector3(0.11, 0.16, 0.1), hide, 6, 0.0)
		b.blob(Vector3(0, 0.19, 0.04), Vector3(0.085, 0.08, 0.08), hide.lightened(0.1), 6, 0.0)
		for x in [-0.05, 0.05]:
			b.rod(Vector3(x, 0.24, 0.03), Vector3(x * 2.0, 0.38, 0.0), 0.03, 0.002, 3, hide)
			b.blob(Vector3(x * 0.8, 0.21, 0.11), Vector3(0.017, 0.017, 0.012), Color("#ff5030"), 5, 0.0))
	for side in [-1, 1]:
		_part(torso, Vector3(side * 0.09, 0.05, 0), "arm_l" if side < 0 else "arm_r", func(b: Builder):
			var tips := [Vector3(0, 0, 0), Vector3(side * 0.34, 0.2, -0.02), Vector3(side * 0.66, 0.08, -0.06), Vector3(side * 0.5, -0.08, -0.04), Vector3(side * 0.34, -0.02, -0.02), Vector3(side * 0.18, -0.15, 0)]
			for i in range(1, tips.size() - 1):
				for face in [-0.008, 0.008]:
					b.tri(tips[0] + Vector3(0, 0, face), tips[i] + Vector3(0, 0, face), tips[i + 1] + Vector3(0, 0, face), hide.darkened(0.15), tips[i] + Vector3(0, 0, -face * 40.0))
			b.rod(tips[0], tips[1], 0.025, 0.018, 4, hide)
			b.rod(tips[1], tips[2], 0.018, 0.004, 4, hide))
	return root

## Eight jointed legs about two round bodies.
static func _spider(shell: Color) -> Node3D:
	var root := Node3D.new()
	root.set_meta("beast", true)
	var torso := _part(root, Vector3(0, 0.34, 0), "torso", func(b: Builder):
		b.blob(Vector3(0, 0.06, -0.3), Vector3(0.28, 0.24, 0.32), shell, 8, 0.06)
		b.blob(Vector3(0, 0.0, 0.1), Vector3(0.18, 0.13, 0.19), shell.lightened(0.08), 7, 0.0)
		b.blob(Vector3(0, 0.22, -0.3), Vector3(0.09, 0.07, 0.14), Color("#c82828"), 6, 0.0)
		for x in [-0.08, -0.028, 0.028, 0.08]:
			b.blob(Vector3(x, 0.07, 0.27), Vector3(0.022, 0.022, 0.016), Color("#ff4040"), 5, 0.0)
		for x in [-0.05, 0.05]:
			b.rod(Vector3(x, -0.03, 0.26), Vector3(x * 0.5, -0.16, 0.34), 0.03, 0.003, 4, Color("#e8e0c8")))
	for leg in [["leg_l", -1], ["leg_r", 1]]:
		var side: int = leg[1]
		_part(torso, Vector3(side * 0.14, 0.0, 0.05), leg[0], func(b: Builder):
			for i in 4:
				var z := 0.24 - i * 0.17
				var knee := Vector3(side * 0.32, 0.22, z * 1.1)
				b.rod(Vector3(0, 0, z * 0.4), knee, 0.04, 0.03, 5, shell.darkened(0.1))
				b.rod(knee, Vector3(side * 0.54, -0.34, z * 1.6), 0.03, 0.004, 5, shell))
	return root

## Humped shoulders, a long snout and tusks.
static func _boar(hide: Color) -> Node3D:
	var root := Node3D.new()
	root.set_meta("beast", true)
	var torso := _part(root, Vector3(0, 0.46, 0), "torso", func(b: Builder):
		b.tube([[Vector3(0, 0.0, -0.45), 0.14, 0.15], [Vector3(0, 0.02, -0.1), 0.22, 0.22], [Vector3(0, 0.08, 0.2), 0.25, 0.28], [Vector3(0, 0.03, 0.4), 0.16, 0.18]], 8, hide, hide.lightened(0.1))
		for i in 7:
			var z := -0.3 + i * 0.1
			b.rod(Vector3(0, 0.2 + 0.014 * i, z), Vector3(0, 0.36 + 0.014 * i, z - 0.05), 0.035, 0.002, 3, hide.darkened(0.35)))
	_part(torso, Vector3(0, 0.0, 0.42), "head", func(b: Builder):
		b.tube([[Vector3(0, 0, -0.05), 0.16, 0.16], [Vector3(0, -0.05, 0.16), 0.1, 0.1], [Vector3(0, -0.08, 0.32), 0.07, 0.065]], 8, hide)
		b.blob(Vector3(0, -0.08, 0.33), Vector3(0.075, 0.06, 0.025), Color("#b87868"), 7, 0.0)
		for x in [-0.09, 0.09]:
			b.rod(Vector3(x * 0.7, -0.12, 0.22), Vector3(x * 1.3, -0.02, 0.33), 0.025, 0.002, 4, Color("#f0e8d0"))
			b.rod(Vector3(x, 0.1, -0.02), Vector3(x * 1.5, 0.23, -0.06), 0.05, 0.002, 3, hide.darkened(0.15))
			b.blob(Vector3(x * 0.8, 0.04, 0.11), Vector3(0.02, 0.02, 0.015), Color("#101010"), 5, 0.0))
	for leg in [["leg_l", -0.14, 0.24], ["leg_r", 0.14, 0.24], ["arm_l", -0.13, -0.3], ["arm_r", 0.13, -0.3]]:
		_part(root, Vector3(leg[1], 0.38, leg[2]), leg[0], func(b: Builder):
			b.rod(Vector3.ZERO, Vector3(0, -0.36, 0.02), 0.075, 0.04, 6, hide.darkened(0.15)))
	return root

## Broad, flat and sideways, with one claw bigger than the other.
static func _crab(shell: Color) -> Node3D:
	var root := Node3D.new()
	root.set_meta("beast", true)
	var torso := _part(root, Vector3(0, 0.28, 0), "torso", func(b: Builder):
		b.blob(Vector3.ZERO, Vector3(0.42, 0.17, 0.3), shell, 9, 0.08)
		for x in [-0.12, 0.12]:
			b.rod(Vector3(x, 0.1, 0.22), Vector3(x * 1.3, 0.26, 0.3), 0.025, 0.018, 5, shell.darkened(0.2))
			b.blob(Vector3(x * 1.3, 0.28, 0.3), Vector3(0.04, 0.04, 0.04), Color("#141010"), 6, 0.0))
	for claw in [[-1, 0.15], [1, 0.22]]:
		var side: int = claw[0]
		var big: float = claw[1]
		_part(torso, Vector3(side * 0.34, 0.0, 0.18), "arm_l" if side < 0 else "arm_r", func(b: Builder):
			b.rod(Vector3.ZERO, Vector3(side * 0.16, 0.02, 0.18), 0.05, 0.06, 6, shell.darkened(0.1))
			b.blob(Vector3(side * 0.18, 0.04, 0.3), Vector3(big * 0.7, big * 0.55, big), shell.lightened(0.1), 7, 0.0)
			b.rod(Vector3(side * 0.18, 0.08, 0.34), Vector3(side * 0.1, 0.04, 0.34 + big * 1.3), 0.035, 0.002, 4, shell.lightened(0.3)))
	for leg in [["leg_l", -1], ["leg_r", 1]]:
		var side: int = leg[1]
		_part(root, Vector3(side * 0.3, 0.26, -0.02), leg[0], func(b: Builder):
			for i in 3:
				var z := -0.18 + i * 0.13
				b.rod(Vector3(0, 0, z), Vector3(side * 0.24, 0.07, z), 0.035, 0.028, 5, shell.darkened(0.15))
				b.rod(Vector3(side * 0.24, 0.07, z), Vector3(side * 0.34, -0.25, z * 1.3), 0.028, 0.004, 5, shell.darkened(0.3)))
	return root

## A small open boat with one sail, to be set under whoever is aboard.
static func skiff() -> MeshInstance3D:
	var b := Builder.new()
	var wood := Color("#8a5a34")
	b.tex = "plank"
	b.tube([[Vector3(0, 0.02, -0.95), 0.1, 0.04], [Vector3(0, 0.0, -0.55), 0.42, 0.14], [Vector3(0, 0.0, 0.35), 0.45, 0.14],
		[Vector3(0, 0.05, 0.8), 0.24, 0.1], [Vector3(0, 0.12, 1.15), 0.01, 0.02]], 10, wood, wood.darkened(0.35), true, wood.lightened(0.18))
	for side in [-1.0, 1.0]:
		b.rod(Vector3(side * 0.4, 0.12, -0.6), Vector3(side * 0.43, 0.12, 0.35), 0.04, 0.04, 4, wood.darkened(0.2))
		b.rod(Vector3(side * 0.43, 0.12, 0.35), Vector3(0, 0.18, 1.12), 0.04, 0.025, 4, wood.darkened(0.2))
	b.tex = "cloth"
	b.rod(Vector3(0, 0.1, 0.45), Vector3(0, 1.85, 0.45), 0.035, 0.025, 6, wood.darkened(0.25))
	var sail := Color("#f0e8d0")
	for side in [-1.0, 1.0]:  # seen from either hand
		var lift := Vector3(side * 0.005, 0, 0)
		b.tri(Vector3(0, 1.8, 0.45) + lift, Vector3(0, 0.7, 0.45) + lift, Vector3(0, 0.75, -0.45) + lift, sail, Vector3(-side, 1.0, 0.2))
	b.box(Vector3(0, 1.88, 0.55), Vector3(0.02, 0.1, 0.22), Color("#1f9a62"))
	return b.node()

## A standing figure grown out of clear stone.
static func _crystal(body: Color, heart: Color) -> Node3D:
	var root := Node3D.new()
	var shard := func(b: Builder, from: Vector3, to: Vector3, wide: float, color: Color):
		var mid := from.lerp(to, 0.7)
		b.rod(from, mid, wide * 0.7, wide, 5, color)
		b.rod(mid, to, wide, 0.004, 5, color.lightened(0.2))
	var torso := _part(root, Vector3(0, 0.85, 0), "torso", func(b: Builder):
		b.fixed = "metal"
		shard.call(b, Vector3(0, -0.1, 0), Vector3(0, 0.62, 0), 0.23, body)
		for x in [-1, 1]:
			shard.call(b, Vector3(x * 0.1, 0.18, -0.02), Vector3(x * 0.4, 0.6, -0.08), 0.09, body.darkened(0.15))
			shard.call(b, Vector3(x * 0.05, 0.0, -0.1), Vector3(x * 0.18, 0.5, -0.34), 0.07, body.darkened(0.25))
		b.blob(Vector3(0, 0.2, 0.2), Vector3(0.08, 0.11, 0.05), heart, 6, 0.0))
	_part(torso, Vector3(0, 0.66, 0.02), "head", func(b: Builder):
		b.fixed = "metal"
		shard.call(b, Vector3(0, -0.06, 0), Vector3(0, 0.3, 0), 0.12, body.lightened(0.1))
		for x in [-0.05, 0.05]:
			b.blob(Vector3(x, 0.08, 0.11), Vector3(0.022, 0.014, 0.012), Color("#203048"), 5, 0.0))
	for side in [["arm_l", -1], ["arm_r", 1]]:
		_part(root, Vector3(side[1] * 0.33, 1.28, 0), side[0], func(b: Builder):
			b.fixed = "metal"
			shard.call(b, Vector3.ZERO, Vector3(side[1] * 0.14, -0.4, 0.02), 0.1, body)
			shard.call(b, Vector3(side[1] * 0.12, -0.34, 0.02), Vector3(side[1] * 0.1, -0.82, 0.12), 0.08, body.lightened(0.1)))
	for side in [["leg_l", -0.15], ["leg_r", 0.15]]:
		_part(root, Vector3(side[1], 0.8, 0), side[0], func(b: Builder):
			b.fixed = "metal"
			b.rod(Vector3.ZERO, Vector3(side[1] * 0.3, -0.45, 0.02), 0.11, 0.09, 5, body.darkened(0.15))
			b.rod(Vector3(side[1] * 0.3, -0.45, 0.02), Vector3(side[1] * 0.4, -0.8, 0.04), 0.09, 0.13, 5, body.darkened(0.3)))
	return root

## Long, low and armoured, with a great deal of jaw.
static func _crocodile(hide: Color, belly: Color) -> Node3D:
	var root := Node3D.new()
	root.set_meta("beast", true)
	var torso := _part(root, Vector3(0, 0.25, 0), "torso", func(b: Builder):
		b.tube([[Vector3(0, 0.0, -0.42), 0.12, 0.11], [Vector3(0, 0.02, -0.15), 0.23, 0.15], [Vector3(0, 0.02, 0.18), 0.22, 0.15],
			[Vector3(0, 0.0, 0.42), 0.14, 0.11]], 12, hide, belly, true, hide.darkened(0.3))
		b.tube([[Vector3(0, 0.0, -0.4), 0.12, 0.11], [Vector3(0.06, -0.06, -0.8), 0.07, 0.08], [Vector3(-0.08, -0.12, -1.15), 0.035, 0.05],
			[Vector3(-0.02, -0.15, -1.38), 0.004, 0.004]], 10, hide, belly, true, hide.darkened(0.3))
		for i in 11:
			for x in [-0.07, 0.07]:
				var z := -0.34 + i * 0.07
				b.rod(Vector3(x, 0.13, z), Vector3(x * 1.1, 0.2, z - 0.02), 0.028, 0.002, 4, hide.darkened(0.25)))
	_part(torso, Vector3(0, 0.02, 0.42), "head", func(b: Builder):
		b.tube([[Vector3(0, 0.0, -0.04), 0.14, 0.11], [Vector3(0, 0.03, 0.1), 0.13, 0.085], [Vector3(0, 0.02, 0.28), 0.07, 0.045], [Vector3(0, 0.02, 0.52), 0.055, 0.035]], 10, hide, belly)
		b.tube([[Vector3(0, -0.05, 0.05), 0.11, 0.04], [Vector3(0, -0.05, 0.5), 0.045, 0.02]], 8, belly)
		for i in 7:
			for x in [-1, 1]:
				b.rod(Vector3(x * (0.085 - i * 0.008), 0.0, 0.18 + i * 0.05), Vector3(x * (0.085 - i * 0.008), -0.045, 0.18 + i * 0.05), 0.011, 0.001, 3, Color("#f4f0e0"))
		for x in [-0.065, 0.065]:
			b.blob(Vector3(x, 0.11, 0.08), Vector3(0.034, 0.03, 0.035), hide.darkened(0.1), 8, 0.0)
			b.blob(Vector3(x, 0.125, 0.105), Vector3(0.015, 0.012, 0.01), Color("#e8c830"), 6, 0.0)
		b.blob(Vector3(0, 0.055, 0.52), Vector3(0.045, 0.025, 0.035), hide.darkened(0.2), 7, 0.0))
	for leg in [["leg_l", -0.2, 0.22], ["leg_r", 0.2, 0.22], ["arm_l", -0.2, -0.24], ["arm_r", 0.2, -0.24]]:
		var out := signf(leg[1])
		_part(root, Vector3(leg[1], 0.23, leg[2]), leg[0], func(b: Builder):
			b.tube([[Vector3.ZERO, 0.075, 0.07], [Vector3(out * 0.11, -0.08, 0.02), 0.05, 0.05], [Vector3(out * 0.13, -0.2, 0.05), 0.035, 0.035]], 8, hide.darkened(0.08))
			for t in [-0.04, 0.0, 0.04]:
				b.rod(Vector3(out * 0.13 + t, -0.21, 0.06), Vector3(out * 0.13 + t * 1.6, -0.225, 0.14), 0.016, 0.002, 4, hide.darkened(0.2)))
	return root

## The Lady: green, gold-eyed, in white linen, with exactly seven arms.
static func minhapi() -> Node3D:
	var root := Node3D.new()
	var skin := Color("#12945e")
	var linen := Color("#f6f3e8")
	var gold := Color("#f2c84a")
	var lapis := Color("#2a4fb8")
	var turquoise := Color("#2fc4b8")
	var black := Color("#0e0c14")
	_part(root, Vector3.ZERO, "torso", func(b: Builder):
		# a long modest sheath of white linen, pleated
		b.loft([[Vector3(0, 0.1, 0), 0.215, 0.175], [Vector3(0, 0.45, 0), 0.158, 0.128], [Vector3(0, 0.78, 0), 0.158, 0.118],
			[Vector3(0, 0.95, 0), 0.172, 0.12], [Vector3(0, 1.1, 0), 0.112, 0.085], [Vector3(0, 1.23, 0.006), 0.132, 0.102],
			[Vector3(0, 1.33, 0.012), 0.158, 0.122], [Vector3(0, 1.42, 0.004), 0.165, 0.104], [Vector3(0, 1.47, -0.004), 0.142, 0.085]], 16, linen)
		for i in 16:
			var a := TAU * (i + 0.5) / 16.0
			b.rod(Vector3(sin(a) * 0.214, 0.11, cos(a) * 0.174), Vector3(sin(a) * 0.156, 0.62, cos(a) * 0.121), 0.006, 0.004, 3, linen.darkened(0.13))
		# shoulders and neck
		b.loft([[Vector3(0, 1.455, -0.006), 0.165, 0.09], [Vector3(0, 1.51, -0.01), 0.12, 0.074], [Vector3(0, 1.55, -0.008), 0.046, 0.046],
			[Vector3(0, 1.63, 0.0), 0.04, 0.042]], 14, skin)
		for x in [-0.075, 0.075]:
			b.loft([[Vector3(x, 0.0, 0.045), 0.042, 0.1], [Vector3(x, 0.035, 0.04), 0.04, 0.09], [Vector3(x, 0.075, 0.005), 0.032, 0.042],
				[Vector3(x, 0.14, 0.0), 0.034, 0.037]], 10, skin))
	_part(root, Vector3.ZERO, "regalia", func(b: Builder):
		b.fixed = "metal"
		# the broad Wesekh collar, band on band
		var bands := [[1.555, 0.056, 0.056, gold], [1.535, 0.092, 0.075, lapis], [1.515, 0.128, 0.095, turquoise], [1.49, 0.163, 0.11, gold], [1.462, 0.184, 0.124, lapis], [1.45, 0.19, 0.13, gold]]
		for i in bands.size() - 1:
			b.loft([[Vector3(0, bands[i + 1][0], 0.004), bands[i + 1][1], bands[i + 1][2]], [Vector3(0, bands[i][0], 0.004), bands[i][1], bands[i][2]]], 18, bands[i][3], 2.0, false)
		for i in 15:
			var a := -PI * 0.55 + PI * 1.1 * i / 14.0
			b.blob(Vector3(sin(a) * 0.188, 1.442, 0.004 + cos(a) * 0.13), Vector3(0.011, 0.016, 0.011), turquoise if i % 2 else gold, 6, 0.0)
		# girdle and ceremonial panel
		b.loft([[Vector3(0, 1.065, 0), 0.128, 0.096], [Vector3(0, 1.135, 0), 0.118, 0.092]], 16, gold, 2.0, false)
		b.blob(Vector3(0, 1.1, 0.096), Vector3(0.032, 0.032, 0.014), turquoise, 10, 0.0)
		for i in 8:
			b.box(Vector3(0, 1.01 - i * 0.105, 0.108 + i * 0.0085), Vector3(0.085 + i * 0.004, 0.088, 0.012), [gold, lapis, gold, turquoise][i % 4])
		for x in [-0.075, 0.075]:
			b.loft([[Vector3(x, 0.105, 0), 0.043, 0.046], [Vector3(x, 0.14, 0), 0.043, 0.046]], 10, gold, 2.0, false)
		b.loft([[Vector3(0, 0.095, 0), 0.219, 0.179], [Vector3(0, 0.135, 0), 0.214, 0.174]], 16, gold, 2.0, false))
	var head := _part(root, Vector3(0, 1.605, 0), "head", func(b: Builder):
		_head(b, "human", 0.0, skin, black, Color("#ffd23a"), {}, {"bare": true})
		# eyes lined in black, drawn out to the temples
		for x in [-1, 1]:
			b.rod(Vector3(x * 0.02, 0.154, 0.138), Vector3(x * 0.072, 0.152, 0.127), 0.0045, 0.0045, 4, black)
			b.rod(Vector3(x * 0.072, 0.152, 0.127), Vector3(x * 0.112, 0.158, 0.09), 0.0045, 0.0015, 4, black)
			b.rod(Vector3(x * 0.026, 0.126, 0.133), Vector3(x * 0.072, 0.13, 0.124), 0.003, 0.003, 4, black)
		# long straight black hair
		b.loft([[Vector3(0, 0.215, -0.012), 0.14, 0.145], [Vector3(0, 0.262, -0.018), 0.114, 0.122], [Vector3(0, 0.3, -0.022), 0.045, 0.052]], 16, black)
		b.loft([[Vector3(0, -0.48, -0.1), 0.17, 0.06], [Vector3(0, -0.22, -0.105), 0.175, 0.072], [Vector3(0, -0.02, -0.06), 0.17, 0.112],
			[Vector3(0, 0.12, -0.014), 0.147, 0.148], [Vector3(0, 0.218, -0.012), 0.14, 0.145]], 16, black.lightened(0.04), 0.3, false)
		for x in [-1, 1]:
			b.tube([[Vector3(x * 0.116, 0.21, 0.05), 0.028, 0.03], [Vector3(x * 0.147, 0.04, 0.04), 0.032, 0.03], [Vector3(x * 0.152, -0.14, 0.085), 0.034, 0.022],
				[Vector3(x * 0.14, -0.3, 0.125), 0.026, 0.012]], 8, black))
	head.scale = Vector3.ONE * 0.82
	_part(head, Vector3.ZERO, "crown", func(b: Builder):
		b.fixed = "metal"
		# the Atef: white crown between two plumes, on a band of gold
		b.loft([[Vector3(0, 0.235, -0.012), 0.142, 0.148], [Vector3(0, 0.29, -0.015), 0.128, 0.134]], 18, gold, 2.0, false)
		b.loft([[Vector3(0, 0.28, -0.016), 0.1, 0.1], [Vector3(0, 0.39, -0.02), 0.103, 0.092], [Vector3(0, 0.52, -0.022), 0.07, 0.062],
			[Vector3(0, 0.6, -0.022), 0.032, 0.03], [Vector3(0, 0.63, -0.022), 0.045, 0.042], [Vector3(0, 0.665, -0.022), 0.02, 0.02]], 16, linen)
		for x in [-1, 1]:
			var quill := [Vector3(x * 0.115, 0.27, -0.03), Vector3(x * 0.145, 0.42, -0.035), Vector3(x * 0.15, 0.58, -0.035),
				Vector3(x * 0.152, 0.7, -0.035), Vector3(x * 0.19, 0.76, -0.035)]
			var wide := [0.022, 0.048, 0.05, 0.036, 0.008]
			for i in 4:
				b.tube([[quill[i], wide[i], 0.012], [quill[i + 1], wide[i + 1], 0.012]], 10, [gold, turquoise, gold, lapis][i], null, false)
			b.tube([[quill[0], 0.006, 0.016], [quill[2], 0.006, 0.016], [quill[4], 0.002, 0.004]], 6, gold.lightened(0.2))
		# the disc and the rearing serpent over her brow
		b.blob(Vector3(0, 0.33, 0.085), Vector3(0.05, 0.05, 0.016), gold, 14, 0.0)
		b.tube([[Vector3(0, 0.25, 0.14), 0.012, 0.012], [Vector3(0, 0.3, 0.155), 0.022, 0.009], [Vector3(0, 0.33, 0.15), 0.01, 0.01], [Vector3(0, 0.335, 0.175), 0.004, 0.004]], 8, gold)
		b.blob(Vector3(0, 0.262, 0.132), Vector3(0.016, 0.018, 0.008), lapis, 8, 0.0))
	# Three pairs, high, middle and low, raised in blessing; the seventh holds her staff.
	var pairs := [[1.46, -0.03, 1.95, 0.85], [1.4, -0.055, 1.35, 0.75], [1.33, -0.08, 0.7, 0.45]]
	for i in 6:
		var side := -1.0 if i % 2 == 0 else 1.0
		var pose: Array = pairs[i / 2]
		var arm := _part(root, Vector3(side * 0.155, pose[0], pose[1]), "arm_%d" % i, func(b: Builder): _lady_upper(b, side, skin, gold, turquoise))
		arm.rotation.z = side * float(pose[2])
		var elbow := _part(arm, Vector3(0, -0.31, 0), "elbow", func(b: Builder): _lady_fore(b, skin, gold, lapis))
		elbow.rotation.z = side * float(pose[3])
		var hand := _part(elbow, Vector3(0, -0.28, 0), "hand", func(b: Builder): _hand(b, side, 0.0, 0.92, skin))
		hand.rotation.y = -side * PI / 2.0  # palms toward whoever stands before her
	var central := _part(root, Vector3(0, 1.3, 0.09), "arm_6", func(b: Builder): _lady_upper(b, 0.0, skin, gold, turquoise))
	central.rotation = Vector3(-0.7, 0, 0.55)
	var reach := _part(central, Vector3(0, -0.31, 0), "elbow", func(b: Builder): _lady_fore(b, skin, gold, lapis))
	reach.rotation.x = -0.9
	_part(reach, Vector3(0, -0.28, 0), "hand", func(b: Builder): _hand(b, 1.0, 0.0, 0.92, skin))
	_part(root, Vector3.ZERO, "staff", func(b: Builder):
		b.fixed = "metal"
		var z := 0.57
		var x := 0.29
		b.tube([[Vector3(x, 0.03, z), 0.014, 0.014], [Vector3(x, 1.5, z), 0.017, 0.017]], 8, gold)
		for y in [0.5, 0.96, 1.2]:
			b.loft([[Vector3(x, y, z), 0.024, 0.024], [Vector3(x, y + 0.03, z), 0.024, 0.024]], 10, lapis)
		b.emblem(Vector3(x, 1.6, z), 0.13, gold)
		b.loft([[Vector3(x, 0.0, z), 0.07, 0.05], [Vector3(x, 0.05, z), 0.03, 0.025]], 10, turquoise))
	return root

static func _lady_upper(b: Builder, side: float, skin: Color, gold: Color, band: Color) -> void:
	b.tube([[Vector3(0, 0.035, 0), 0.028, 0.028], [Vector3(0, -0.02, 0), 0.052, 0.05], [Vector3(0, -0.14, 0), 0.038, 0.039], [Vector3(0, -0.31, 0), 0.028, 0.029]], 10, skin)
	b.tube([[Vector3(0, -0.1, 0), 0.044, 0.045], [Vector3(0, -0.14, 0), 0.043, 0.044]], 10, gold, null, false)
	b.tube([[Vector3(0, -0.116, 0), 0.046, 0.047], [Vector3(0, -0.128, 0), 0.046, 0.047]], 10, band, null, false)

static func _lady_fore(b: Builder, skin: Color, gold: Color, band: Color) -> void:
	b.tube([[Vector3(0, 0.0, 0), 0.029, 0.03], [Vector3(0, -0.08, 0), 0.034, 0.033], [Vector3(0, -0.28, 0), 0.019, 0.021]], 10, skin)
	b.tube([[Vector3(0, -0.2, 0), 0.029, 0.03], [Vector3(0, -0.255, 0), 0.026, 0.027]], 10, gold, null, false)
	b.tube([[Vector3(0, -0.222, 0), 0.03, 0.031], [Vector3(0, -0.234, 0), 0.03, 0.031]], 10, band, null, false)

## A hand below a wrist at height `wrist`: palm, four fingers and a thumb.
static func _hand(b: Builder, side: float, wrist: float, fat: float, color: Color) -> void:
	# a single blade of a hand, and the thumb
	b.loft([[Vector3(0, wrist + 0.012, 0), 0.026 * fat, 0.034 * fat], [Vector3(0, wrist - 0.055, 0), 0.032 * fat, 0.058 * fat],
		[Vector3(-side * 0.012, wrist - 0.125, 0), 0.01 * fat, 0.022 * fat]], 4, color)
	b.rod(Vector3(-side * 0.012, wrist - 0.015, 0.03 * fat), Vector3(-side * 0.03, wrist - 0.075, 0.065 * fat), 0.02 * fat, 0.008 * fat, 3, color)

# ----------------------------------------------------------------- objects

static func object(model: String, color: Color, spent: bool = false) -> MeshInstance3D:
	var b := Builder.new()
	var stone := Color("#8a8478")
	var wood := Color("#7a5636")
	var iron := Color("#4a4e58")
	b.tex = {"rock": "rock", "oak": "plank", "yew": "plank", "bench": "plank", "vault": "plank", "chest": "plank", "waypost": "plank",
		"loom": "plank", "beam": "plank", "furnace": "brick", "range": "brick", "altar": "brick", "prayer": "brick", "anvil": "metal",
		"cauldron": "metal", "cage": "metal", "trimming": "plank", "goods_stall": "plank", "face": "rock", "obelisk": "rock", "ruin": "brick", "site": "rock"}.get(model, "grain")
	match model:
		"goods_stall":
			# a counter under a striped awning, heaped with what is for sale
			b.box(Vector3(0, 0.3, 0.05), Vector3(0.9, 0.5, 0.5), wood)
			b.box(Vector3(0, 0.57, 0.05), Vector3(0.98, 0.05, 0.6), wood.lightened(0.15))
			for x in [-0.45, 0.45]:
				b.box(Vector3(x, 0.72, -0.24), Vector3(0.06, 1.44, 0.06), wood.darkened(0.2))
			b.tex = "cloth"
			for i in 6:
				var stripe := color if i % 2 == 0 else Color("#e8e0cc")
				var x := -0.475 + i * 0.19
				var back_l := Vector3(x - 0.095, 1.5, -0.3)
				var back_r := Vector3(x + 0.095, 1.5, -0.3)
				var front_l := Vector3(x - 0.095, 1.22, 0.3)
				var front_r := Vector3(x + 0.095, 1.22, 0.3)
				for face in [Vector3(x, 0, 0), Vector3(x, 3, 0)]:
					b.tri(back_l, back_r, front_r, stripe, face)
					b.tri(back_l, front_r, front_l, stripe, face)
			if not spent:
				b.tex = "grain"
				for p in [Vector3(-0.28, 0.66, 0.02), Vector3(-0.1, 0.66, 0.16), Vector3(0.08, 0.66, 0.0), Vector3(0.27, 0.66, 0.13),
						Vector3(-0.19, 0.74, 0.08), Vector3(0.17, 0.74, 0.07)]:
					b.blob(p, Vector3(0.09, 0.07, 0.09), color.lightened(0.08), 6, 0.2)
		"crystal":
			b.frustum(Vector3.ZERO, 0.4, 0.3, 0.12, 6, stone)
			if not spent:
				for p in [[0.0, 0.0, 1.0], [-0.22, 0.12, 0.6], [0.22, -0.08, 0.72]]:
					b.frustum(Vector3(p[0], 0.1, p[1]), 0.12 * p[2], 0.14 * p[2], 0.55 * p[2], 5, color)
					b.frustum(Vector3(p[0], 0.1 + 0.55 * p[2], p[1]), 0.14 * p[2], 0.0, 0.25 * p[2], 5, color.lightened(0.3))
		"spring":
			# water welling from a cleft in a standing rock, and running down its face
			b.tex = "rock"
			b.frustum(Vector3(0, 0, -0.08), 0.34, 0.14, 0.82, 6, stone)
			b.blob(Vector3(-0.3, 0.1, 0.04), Vector3(0.18, 0.14, 0.16), stone.darkened(0.12), 6, 0.3)
			b.blob(Vector3(0.28, 0.08, 0.02), Vector3(0.15, 0.11, 0.14), stone.lightened(0.08), 6, 0.3)
			b.rod(Vector3(0, 0.62, 0.11), Vector3(0.02, 0.36, 0.19), 0.035, 0.045, 4, color)
			b.rod(Vector3(0.02, 0.36, 0.19), Vector3(-0.01, 0.02, 0.29), 0.045, 0.06, 4, color)
			for p in [Vector3(-0.12, 0.05, 0.3), Vector3(0.1, 0.04, 0.36), Vector3(0.02, 0.08, 0.34)]:
				b.blob(p, Vector3(0.035, 0.035, 0.035), color.lightened(0.35), 5, 0.0)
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
				b.smooth = true
				var body := Vector3(0, 0.62, 0)
				_beast_body(b, "deer", color, body)
				_beast_head(b, "deer", color, body + _neck_at("deer"))
				for x in [-0.11, 0.11]:
					b.tube([[Vector3(x, 0.66, 0.22), 0.045, 0.07], [Vector3(x, 0.34, 0.24), 0.028, 0.032], [Vector3(x, 0.03, 0.23), 0.022, 0.024]], 8, color.darkened(0.08))
					b.tube([[Vector3(x, 0.68, -0.27), 0.05, 0.095], [Vector3(x, 0.38, -0.34), 0.027, 0.033], [Vector3(x, 0.03, -0.27), 0.022, 0.024]], 8, color.darkened(0.12))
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
		"cave_mouth", "cave_exit":
			# a heap of rock about a black way in
			var rock := Color("#8a8278")
			for spot in [[-0.62, 0.35, 0.42], [-0.45, 0.95, 0.34], [0.0, 1.22, 0.4], [0.45, 0.98, 0.34], [0.62, 0.35, 0.42]]:
				b.blob(Vector3(spot[0], spot[1], -0.05), Vector3(spot[2], spot[2], spot[2]), rock, 7, 0.2)
			b.box(Vector3(0, 0.5, -0.12), Vector3(0.82, 1.0, 0.12), Color("#08060a"))
			b.emblem(Vector3(0, 1.22, 0.42), 0.12, color)
		"doorway":
			# a dressed stone arch with a plank door
			for x in [-0.52, 0.52]:
				b.box(Vector3(x, 0.68, 0), Vector3(0.24, 1.36, 0.32), stone)
			b.box(Vector3(0, 1.47, 0), Vector3(1.36, 0.26, 0.36), stone.lightened(0.08))
			b.box(Vector3(0, 0.65, 0), Vector3(0.8, 1.3, 0.1), wood.darkened(0.15))
			for y in [0.3, 1.0]:
				b.box(Vector3(0, y, 0.06), Vector3(0.8, 0.07, 0.04), Color("#3a3a42"))
			b.blob(Vector3(0.24, 0.65, 0.09), Vector3(0.05, 0.05, 0.03), Color("#d8b13c"), 6, 0.0)
			b.emblem(Vector3(0, 1.47, 0.2), 0.11, color)
		"pool", "spot":
			# only what fish make of the water: broken rings, bubbles, a back showing
			if not spent:
				for ring in [[0.0, 0.0, 0.34], [0.14, -0.1, 0.2]]:
					for i in 8:
						var a := TAU * i / 8.0
						b.box(Vector3(ring[0] + cos(a) * ring[2], 0.02, ring[1] + sin(a) * ring[2]), Vector3(0.09, 0.02, 0.09), color)
				for p in [Vector3(-0.1, 0.09, 0.08), Vector3(0.14, 0.14, -0.06), Vector3(0.02, 0.06, -0.14)]:
					b.blob(p, Vector3(0.05, 0.05, 0.05), Color.WHITE, 5, 0.0)
		"willow":
			b.tex = "plank"
			b.frustum(Vector3.ZERO, 0.2, 0.11, 1.15, 8, wood)
			if spent:
				b.frustum(Vector3(0, 0.3, 0), 0.2, 0.2, 0.02, 8, Color("#c8a468"))
			else:
				# boughs that arch out, each letting fall a curtain of thin withies
				for i in 7:
					var a := TAU * i / 7.0 + 0.3
					b.rod(Vector3(0, 1.05, 0), Vector3(cos(a) * 0.55, 1.72, sin(a) * 0.55), 0.06, 0.025, 4, wood)
				b.tex = "leaf"
				b.blob(Vector3(0, 1.82, 0), Vector3(0.6, 0.3, 0.6), color, 8, 0.25)
				var heart := Vector3(0, 1.2, 0)
				for i in 40:
					var a := TAU * i / 40.0
					var reach := 0.5 + 0.34 * ((i * 7) % 5) / 4.0
					var shade := color.darkened(0.07 * (i % 3)).lightened(0.06 * (i % 2))
					var out := Vector3(cos(a), 0, sin(a))
					var wide := Vector3(-sin(a), 0, cos(a))  # across the strand
					var root := out * 0.3 + Vector3(0, 1.9, 0)
					var crest := out * reach + Vector3(0, 1.72, 0)
					var end := out * (reach + 0.1) + Vector3(0, 0.45 + 0.17 * ((i * 3) % 5), 0)
					var leaf := crest.lerp(end, 0.45)
					# flat ribbons with a swelling of leaves, seen from either side
					for face in [heart, out * 4.0 + heart]:
						b.tri(root - wide * 0.04, root + wide * 0.04, crest, shade, face)
						b.tri(crest - wide * 0.04, crest + wide * 0.04, end, shade, face)
						b.tri(crest.lerp(end, 0.2), leaf - wide * 0.085, leaf + wide * 0.085, shade.lightened(0.08), face)
						b.tri(leaf - wide * 0.085, leaf + wide * 0.085, crest.lerp(end, 0.75), shade.lightened(0.08), face)

		"maple":
			b.tex = "plank"
			b.frustum(Vector3.ZERO, 0.2, 0.13, 1.3, 8, wood.darkened(0.1))
			if spent:
				b.frustum(Vector3(0, 0.3, 0), 0.18, 0.18, 0.02, 8, Color("#c8a468"))
			else:
				b.tex = "leaf"
				for leaf in [[0.0, 1.95, 0.0, 0.7], [0.45, 1.6, 0.2, 0.48], [-0.4, 1.65, -0.25, 0.5], [0.0, 2.45, 0.1, 0.45]]:
					b.blob(Vector3(leaf[0], leaf[1], leaf[2]), Vector3(leaf[3], leaf[3] * 0.75, leaf[3]), color, 8, 0.28)
		"shoal":
			# rings on the water and the backs of fish breaking it
			for i in 3:
				var a := TAU * i / 3.0 + 0.4
				var at := Vector3(sin(a) * 0.3, 0.02, cos(a) * 0.3)
				b.blob(at, Vector3(0.07, 0.05, 0.2), color, 6, 0.0)
				b.tri(at + Vector3(0, 0.03, -0.08), at + Vector3(0, 0.03, 0.06), at + Vector3(0, 0.2, -0.02), color.lightened(0.2), at + Vector3(0.1, 0, 0))
				b.tri(at + Vector3(0, 0.03, -0.08), at + Vector3(0, 0.03, 0.06), at + Vector3(0, 0.2, -0.02), color.lightened(0.2), at - Vector3(0.1, 0, 0))
			for i in 10:
				var a := TAU * i / 10.0
				b.blob(Vector3(sin(a) * 0.52, 0.01, cos(a) * 0.52), Vector3(0.05, 0.012, 0.05), Color("#d8f4ff"), 5, 0.0)
		"wreck":
			# a broken hull lying over, its mast still standing
			b.tube([[Vector3(-0.55, -0.05, 0.0), 0.12, 0.08], [Vector3(-0.1, 0.0, 0.05), 0.34, 0.2], [Vector3(0.5, -0.1, 0.1), 0.16, 0.1]], 7, wood.darkened(0.2))
			for i in 4:
				var x := -0.34 + i * 0.22
				b.rod(Vector3(x, 0.05, -0.22), Vector3(x - 0.05, 0.42 - i * 0.05, -0.34), 0.035, 0.02, 4, wood.darkened(0.35))
			b.rod(Vector3(-0.05, 0.1, 0.05), Vector3(0.22, 1.35, -0.05), 0.05, 0.03, 5, wood)
			b.rod(Vector3(0.0, 0.95, -0.02), Vector3(0.42, 0.88, -0.03), 0.02, 0.02, 4, wood)
			b.tri(Vector3(0.04, 0.93, -0.02), Vector3(0.4, 0.87, -0.03), Vector3(0.12, 0.5, -0.01), Color("#c8c0a8"), Vector3(0.2, 0.8, 1.0))
			b.tri(Vector3(0.04, 0.93, -0.02), Vector3(0.4, 0.87, -0.03), Vector3(0.12, 0.5, -0.01), Color("#c8c0a8"), Vector3(0.2, 0.8, -1.0))
		"mooring":
			# two posts, a coil of rope and a lantern
			for x in [-0.32, 0.32]:
				b.frustum(Vector3(x, -0.4, 0), 0.11, 0.09, 1.1, 8, wood.darkened(0.2))
				b.frustum(Vector3(x, 0.45, 0), 0.12, 0.12, 0.08, 8, Color("#c8b070"))
			b.rod(Vector3(-0.32, 0.55, 0), Vector3(0.32, 0.55, 0), 0.025, 0.025, 5, Color("#c8b070"))
			b.rod(Vector3(0.32, 0.7, 0), Vector3(0.32, 1.25, 0), 0.025, 0.02, 4, wood.darkened(0.3))
			b.blob(Vector3(0.32, 1.33, 0), Vector3(0.09, 0.12, 0.09), Color("#ffd23a"), 6, 0.0)
		"faith_shrine":
			# a ring of low stones about a tall one, in the faith's colour
			for i in 7:
				var a := TAU * i / 7.0
				b.frustum(Vector3(sin(a) * 0.48, 0, cos(a) * 0.48), 0.09, 0.06, 0.28, 5, stone)
			b.frustum(Vector3.ZERO, 0.22, 0.14, 0.9, 6, stone.darkened(0.1))
			b.blob(Vector3(0, 1.18, 0), Vector3(0.2, 0.28, 0.2), color, 6, 0.0)
			b.emblem(Vector3(0, 0.55, 0.19), 0.13, color.lightened(0.35))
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
			b.frustum(Vector3.ZERO, 0.28, 0.24, 0.3, 8, wood)
			b.tex = "metal"
			# broad foot, narrow waist, long face, with the horn to one side
			b.box(Vector3(0, 0.34, 0), Vector3(0.4, 0.08, 0.3), color.darkened(0.25))
			b.box(Vector3(0, 0.44, 0), Vector3(0.18, 0.14, 0.18), color.darkened(0.15))
			b.box(Vector3(-0.07, 0.57, 0), Vector3(0.54, 0.14, 0.26), color)
			b.box(Vector3(-0.07, 0.645, 0), Vector3(0.52, 0.012, 0.24), color.lightened(0.35))
			b.rod(Vector3(0.19, 0.58, 0), Vector3(0.54, 0.6, 0), 0.085, 0.008, 6, color)
			# a hammer left leaning
			b.rod(Vector3(0.3, 0.02, 0.3), Vector3(0.22, 0.4, 0.2), 0.022, 0.022, 4, wood)
			b.box(Vector3(0.22, 0.42, 0.2), Vector3(0.17, 0.09, 0.09), iron.lightened(0.15))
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
		"trimming":
			# a bench with bright edging on spools, and a helm on a stand
			b.box(Vector3(0, 0.5, 0), Vector3(0.96, 0.09, 0.58), wood)
			for x in [-0.4, 0.4]:
				b.box(Vector3(x, 0.23, 0), Vector3(0.08, 0.46, 0.48), wood.darkened(0.25))
			b.box(Vector3(0, 0.555, 0), Vector3(0.6, 0.02, 0.4), color)
			var spools := [Color("#c02820"), Color("#e8b830"), Color("#2450c8")]
			for i in 3:
				b.frustum(Vector3(-0.36 + i * 0.16, 0.56, -0.16), 0.06, 0.06, 0.14, 8, spools[i])
				b.frustum(Vector3(-0.36 + i * 0.16, 0.7, -0.16), 0.025, 0.025, 0.04, 6, wood.lightened(0.3))
			b.blob(Vector3(0.26, 0.7, 0.02), Vector3(0.12, 0.14, 0.13), Color("#b8c0c8"), 8, 0.0)
			b.box(Vector3(0.26, 0.66, 0.02), Vector3(0.26, 0.035, 0.28), Color("#c02820"))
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
			# thin bars with room between, so that what is inside can be seen
			for at in [-0.39, -0.2, 0.0, 0.2, 0.39]:
				for edge in [-0.39, 0.39]:
					b.rod(Vector3(at, 0.08, edge), Vector3(at, 1.14, edge), 0.018, 0.018, 4, color)
					b.rod(Vector3(edge, 0.08, at), Vector3(edge, 1.14, at), 0.018, 0.018, 4, color)
				b.rod(Vector3(at, 1.15, -0.39), Vector3(at, 1.15, 0.39), 0.018, 0.018, 4, color)
			for edge in [-0.39, 0.39]:
				for h in [0.1, 1.15]:
					b.box(Vector3(0, h, edge), Vector3(0.84, 0.05, 0.05), color.darkened(0.2))
					b.box(Vector3(edge, h, 0), Vector3(0.05, 0.05, 0.84), color.darkened(0.2))
			b.box(Vector3(0, 0.6, 0.42), Vector3(0.12, 0.14, 0.05), Color("#d8a83a"))
		"face":
			b.box(Vector3(0, 0.1, 0), Vector3(0.8, 0.2, 0.8), Color("#3a3038"))
			b.frustum(Vector3(0, 0.2, 0), 0.34, 0.26, 1.5, 4, Color("#17121c"), PI / 4.0)
			b.box(Vector3(0, 1.3, 0.22), Vector3(0.24, 0.06, 0.04), color)
			for x in [-0.09, 0.09]:
				b.box(Vector3(x, 1.12, 0.23), Vector3(0.07, 0.07, 0.04), color)
			b.box(Vector3(0, 0.86, 0.245), Vector3(0.06, 0.22, 0.03), color)
			b.frustum(Vector3(0, 1.7, 0), 0.26, 0.0, 0.34, 4, Color("#2a1c30"), PI / 4.0)
		"portal":
			# two piers, a lintel and a sheet of coloured light between
			b.tex = "brick"
			for x in [-0.55, 0.55]:
				b.box(Vector3(x, 0.8, 0), Vector3(0.26, 1.6, 0.34), stone.darkened(0.15))
			b.box(Vector3(0, 1.72, 0), Vector3(1.5, 0.28, 0.4), stone)
			b.tex = "grain"
			for i in 3:
				b.box(Vector3(0, 0.8, 0), Vector3(0.82 - i * 0.24, 1.5 - i * 0.4, 0.05 + i * 0.012), color.lightened(i * 0.25))
			b.blob(Vector3(0, 2.05, 0), Vector3(0.14, 0.14, 0.14), color, 7, 0.0)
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
			# a line of paw prints, left and right, and what was left behind
			var print_colour := color.darkened(0.5)
			for i in 4:
				var at := Vector3(-0.38 + i * 0.2 + (0.07 if i % 2 else -0.07), 0.012, 0.36 - i * 0.2)
				b.blob(at, Vector3(0.075, 0.016, 0.065), print_colour, 7, 0.0)
				for toe in [-1.0, 0.0, 1.0]:
					b.blob(at + Vector3(0.02 + toe * 0.055, 0, -0.095 + absf(toe) * 0.02), Vector3(0.028, 0.012, 0.03), print_colour, 5, 0.0)
			b.rod(Vector3(0.18, 0.04, 0.22), Vector3(0.44, 0.05, 0.12), 0.026, 0.026, 5, Color("#e0d8c0"))
			for end in [Vector3(0.18, 0.04, 0.22), Vector3(0.44, 0.05, 0.12)]:
				b.blob(end, Vector3(0.05, 0.04, 0.05), Color("#e0d8c0"), 5, 0.0)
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
## A wall of dressed stones, each its own block, so edges and joints catch light.
static func _masonry(b: Builder, centre: Vector3, size: Vector3, color: Color, course: float = 0.22, grain: String = "rock") -> void:
	var was := b.tex
	b.tex = grain
	var rows := maxi(int(round(size.y / course)), 1)
	var h := size.y / rows
	var along_x := size.x >= size.z
	var length := size.x if along_x else size.z
	for row in rows:
		var y := centre.y - size.y / 2.0 + h * (row + 0.5)
		var cuts: Array[float] = [-length / 2.0]
		var x := -length / 2.0 + (0.2 if row % 2 else 0.42)
		while x < length / 2.0 - 0.14:
			cuts.append(x)
			x += 0.36 + 0.06 * (absi(hash(Vector2i(row, int(x * 20.0)))) % 3)
		cuts.append(length / 2.0)
		for i in cuts.size() - 1:
			var span := cuts[i + 1] - cuts[i]
			var mid := (cuts[i] + cuts[i + 1]) / 2.0
			var n := absi(hash(Vector3i(row, i, int(centre.x * 7.0 + centre.z * 13.0))))
			var deep := (size.z if along_x else size.x) + 0.016 * (n % 3)
			var at := Vector3(centre.x + (mid if along_x else 0.0), y, centre.z + (0.0 if along_x else mid))
			b.box(at, Vector3(span - 0.022, h - 0.02, deep) if along_x else Vector3(deep, h - 0.02, span - 0.022), color.darkened(0.04 * (n % 4)))
	# the mortar behind the joints
	b.box(centre, size - Vector3(0.03, 0.01, 0.03), color.darkened(0.35))
	b.tex = was

## A half-timbered or stone cottage on a 3x3 plot.
static func _house(b: Builder, at: Vector3, roof: Builder) -> void:
	var pick := absi(hash(Vector2i(int(at.x), int(at.z))))
	var plaster: Color = [Color("#e0d4b4"), Color("#d8c4a0"), Color("#c8b89c"), Color("#e4dcc8")][pick % 4]
	var tiles: Color = [Color("#8a4a34"), Color("#7a3c30"), Color("#4a5a6a"), Color("#b89a4a")][(pick / 4) % 4]
	var shutter := Color("#3f6a4a") if pick % 2 else Color("#7a4a30")
	var timber := Color("#5a3e28")
	var stone := Color("#8a877e")
	var stone_walls := (pick / 16) % 3 == 0
	_masonry(b, at + Vector3(0, 0.17, 0), Vector3(2.84, 0.34, 2.84), stone.darkened(0.1), 0.17)
	if stone_walls:
		_masonry(b, at + Vector3(0, 0.99, 0), Vector3(2.62, 1.34, 2.62), Color("#a49c8c"))
	else:
		b.tex = "grain"
		b.box(at + Vector3(0, 0.99, 0), Vector3(2.62, 1.34, 2.62), plaster)
	b.tex = "plank"
	# the frame: corner posts, sill and wall plate, and studs between
	for x in [-1.31, 1.31]:
		for z in [-1.31, 1.31]:
			b.box(at + Vector3(x, 0.99, z), Vector3(0.15, 1.4, 0.15), timber)
	for y in [0.37, 1.63]:
		for z in [-1.32, 1.32]:
			b.box(at + Vector3(0, y, z), Vector3(2.76, 0.12, 0.09), timber)
		for x in [-1.32, 1.32]:
			b.box(at + Vector3(x, y, 0), Vector3(0.09, 0.12, 2.76), timber)
	if not stone_walls:
		for x in [-0.45, 0.45]:
			b.box(at + Vector3(x, 1.0, 1.325), Vector3(0.09, 1.25, 0.05), timber)
		for side in [-1, 1]:
			b.rod(at + Vector3(side * 1.26, 0.42, 1.33), at + Vector3(side * 0.5, 1.58, 1.33), 0.045, 0.045, 4, timber)
			b.rod(at + Vector3(1.33 * side, 0.42, -1.22), at + Vector3(1.33 * side, 1.58, -0.55), 0.045, 0.045, 4, timber)
			b.rod(at + Vector3(side * 1.22, 0.42, -1.33), at + Vector3(side * 0.45, 1.58, -1.33), 0.045, 0.045, 4, timber)
		b.box(at + Vector3(0, 1.0, -1.325), Vector3(0.09, 1.25, 0.05), timber)
	# beam ends poking out under the eaves
	for i in 7:
		var x := -1.2 + i * 0.4
		for z in [-1.38, 1.38]:
			b.box(at + Vector3(x, 1.72, z), Vector3(0.09, 0.09, 0.1), timber.darkened(0.15))
	# the door: planks, iron straps, a ring, a stone step and a little hood
	b.box(at + Vector3(0, 0.83, 1.335), Vector3(0.7, 1.1, 0.06), timber.darkened(0.3))
	for i in 5:
		b.box(at + Vector3(-0.224 + i * 0.112, 0.81, 1.365), Vector3(0.102, 1.0, 0.04), Color("#6a4426").darkened(0.05 * (i % 2)))
	b.tex = "metal"
	for y in [0.55, 1.08]:
		b.box(at + Vector3(-0.08, y, 1.39), Vector3(0.38, 0.045, 0.014), Color("#35363c"))
	b.blob(at + Vector3(0.17, 0.8, 1.4), Vector3(0.035, 0.035, 0.02), Color("#c8a040"), 7, 0.0)
	_masonry(b, at + Vector3(0, 0.15, 1.47), Vector3(0.84, 0.18, 0.2), stone, 0.18)
	b.tex = "roof"
	b.quad(at + Vector3(-0.5, 1.45, 1.55), at + Vector3(0.5, 1.45, 1.55), at + Vector3(0.45, 1.66, 1.33), at + Vector3(-0.45, 1.66, 1.33), tiles, at + Vector3(0, 1.2, 1.3))
	b.tex = "plank"
	for x in [-0.42, 0.42]:
		b.rod(at + Vector3(x, 1.25, 1.34), at + Vector3(x, 1.44, 1.52), 0.025, 0.025, 4, timber)
	# windows: frame, leaded panes, shutters, sill, and flowers at the front
	for face in [[Vector3(-0.88, 1.08, 1.34), true], [Vector3(0.88, 1.08, 1.34), true], [Vector3(-1.34, 1.08, 0.3), false], [Vector3(1.34, 1.08, 0.3), false]]:
		var c: Vector3 = at + face[0]
		var front: bool = face[1]
		var wide := Vector3(1, 0, 0) if front else Vector3(0, 0, 1)
		var out := Vector3(0, 0, 1) if front else Vector3(signf(face[0].x), 0, 0)
		var thin := out.abs()
		b.tex = "plank"
		b.box(c, wide * 0.5 + thin * 0.05 + Vector3(0, 0.52, 0), timber.darkened(0.2))
		b.tex = "grain"
		b.box(c + out * 0.012, wide * 0.4 + thin * 0.05 + Vector3(0, 0.42, 0), Color("#f0c870"))
		b.tex = "plank"
		for k in [-0.07, 0.07]:
			b.box(c + wide * k + out * 0.04, wide * 0.022 + thin * 0.02 + Vector3(0, 0.42, 0), timber)
		b.box(c + out * 0.04, wide * 0.4 + thin * 0.02 + Vector3(0, 0.026, 0), timber)
		for k in [-0.34, 0.34]:
			b.box(c + wide * k + out * 0.02, wide * 0.15 + thin * 0.04 + Vector3(0, 0.5, 0), shutter)
			for y in [-0.15, 0.15]:
				b.box(c + wide * k + out * 0.045 + Vector3(0, y, 0), wide * 0.16 + thin * 0.02 + Vector3(0, 0.04, 0), shutter.darkened(0.3))
		b.box(c + out * 0.05 + Vector3(0, -0.29, 0), wide * 0.58 + thin * 0.13 + Vector3(0, 0.06, 0), timber)
		if front:
			b.box(c + out * 0.11 + Vector3(0, -0.38, 0), Vector3(0.48, 0.11, 0.11), timber.darkened(0.2))
			b.tex = "leaf"
			for i in 5:
				var x := -0.18 + i * 0.09
				b.blob(c + out * 0.12 + Vector3(x, -0.3, 0), Vector3(0.05, 0.045, 0.045), Color("#3f8a3a"), 6, 0.3)
				b.blob(c + out * 0.14 + Vector3(x + 0.02, -0.265, 0), Vector3(0.022, 0.022, 0.022), [Color("#d8444a"), Color("#e8d23a"), Color("#f0f0e8")][(pick + i) % 3], 5, 0.0)
	# a lantern by the door and a water butt at the corner
	b.tex = "metal"
	b.box(at + Vector3(0.45, 1.3, 1.42), Vector3(0.02, 0.02, 0.14), Color("#35363c"))
	b.box(at + Vector3(0.45, 1.19, 1.46), Vector3(0.09, 0.13, 0.09), Color("#ffd070"))
	b.box(at + Vector3(0.45, 1.27, 1.46), Vector3(0.12, 0.035, 0.12), Color("#35363c"))
	_barrel(b, at + Vector3(-1.34, 0, 1.36))
	if pick % 3 == 0:
		for i in 6:
			var row := 0 if i < 3 else (1 if i < 5 else 2)
			var x: float = 1.0 + [0.0, 0.15, 0.3, 0.075, 0.225, 0.15][i]
			b.tex = "plank"
			b.rod(at + Vector3(x, 0.07 + row * 0.12, 1.36), at + Vector3(x, 0.07 + row * 0.12, 1.56), 0.07, 0.07, 7, Color("#7a5636"))
			b.blob(at + Vector3(x, 0.07 + row * 0.12, 1.562), Vector3(0.048, 0.048, 0.006), Color("#c8a468"), 7, 0.0)
	# roof, ridge and chimney
	var top: Builder = roof if roof else b
	top.gable(at + Vector3(0, 1.72, 0), 2.7, 2.7, 1.25, tiles, plaster)
	_masonry(top, at + Vector3(0.75, 2.62, -0.55), Vector3(0.32, 0.95, 0.32), Color("#8a857a"), 0.16)
	top.tex = "brick"
	top.box(at + Vector3(0.75, 3.12, -0.55), Vector3(0.42, 0.08, 0.42), Color("#5a574f"))
	for x in [-0.07, 0.07]:
		top.frustum(at + Vector3(0.75 + x, 3.15, -0.55), 0.055, 0.045, 0.16, 7, Color("#a8603c"))

static func _barrel(b: Builder, at: Vector3) -> void:
	var was := b.tex
	b.tex = "plank"
	var wood := Color("#8a6038")
	b.frustum(at, 0.13, 0.17, 0.2, 10, wood)
	b.frustum(at + Vector3(0, 0.2, 0), 0.17, 0.13, 0.2, 10, wood)
	b.tex = "metal"
	for y in [0.05, 0.19, 0.33]:
		var r := 0.142 if y != 0.19 else 0.175
		b.frustum(at + Vector3(0, y, 0), r, r, 0.022, 10, Color("#3a3c44"))
	b.tex = was

## A banner that hangs in folds and ends in two tails.
static func _banner(b: Builder, at: Vector3, cloth: Color, edge: Color) -> void:
	var timber := Color("#5a3e28")
	b.tex = "plank"
	b.rod(at, at + Vector3(0, 2.3, 0), 0.05, 0.038, 7, timber)
	b.tex = "metal"
	b.blob(at + Vector3(0, 2.36, 0), Vector3(0.06, 0.08, 0.06), edge, 8, 0.0)
	b.rod(at + Vector3(-0.38, 2.14, 0.04), at + Vector3(0.38, 2.14, 0.04), 0.03, 0.03, 7, edge)
	b.tex = "cloth"
	for i in 6:
		var x0 := -0.31 + i * 0.1033
		var x1 := x0 + 0.1033
		var z0 := 0.06 + (0.028 if i % 2 == 0 else 0.0)
		var z1 := 0.06 + (0.028 if i % 2 else 0.0)
		var low0 := 1.0 + absf(x0) * 0.0 + (0.16 - absf(absf(x0) - 0.17) * 0.9)
		var low1 := 1.0 + (0.16 - absf(absf(x1) - 0.17) * 0.9)
		var tone := cloth.darkened(0.09 * (i % 2))
		var a := at + Vector3(x0, 2.12, z0)
		var c := at + Vector3(x1, 2.12, z1)
		b.quad(a, c, at + Vector3(x1, 1.16 - low1 + 1.0, z1), at + Vector3(x0, 1.16 - low0 + 1.0, z0), tone, at + Vector3(x0, 1.6, -1))
		b.quad(a + Vector3(0, 0, -0.008), c + Vector3(0, 0, -0.008), at + Vector3(x1, 2.16 - low1, z1 - 0.008), at + Vector3(x0, 2.16 - low0, z0 - 0.008), tone.darkened(0.25), at + Vector3(x0, 1.6, 2))
	b.tex = "cloth"
	b.box(at + Vector3(0, 2.03, 0.092), Vector3(0.62, 0.05, 0.008), edge)

## One tile of castle wall: a battered foot, a core of coursed stones, a
## coping, and a merlon on every other tile.
## Unhewn rock: the walls of a cave.
static func rock_wall(b: Builder, at: Vector3, stone: Color, tile: Vector2i) -> void:
	var was := b.tex
	b.tex = "rock"
	var n := absi(hash(tile))
	var high := 0.55 + (n % 5) * 0.14
	b.blob(at + Vector3(0, 0.25, 0), Vector3(0.72, 0.5, 0.72), stone.darkened(0.2), 6, 0.2)
	b.blob(at + Vector3(((n >> 3) % 5 - 2) * 0.07, high, ((n >> 6) % 5 - 2) * 0.07), Vector3(0.56, high * 0.75, 0.56), stone.lightened((n % 3) * 0.04), 6, 0.24)
	b.tex = was

static func wall(b: Builder, at: Vector3, stone: Color, tile: Vector2i) -> void:
	var was := b.tex
	b.tex = "brick"
	b.box(at + Vector3(0, 0.55, 0), Vector3(0.98, 1.3, 0.98), stone.darkened(0.08))
	b.tex = "rock"
	b.box(at + Vector3(0, 0.02, 0), Vector3(1.08, 0.3, 1.08), stone.darkened(0.25))
	# a few stones stand proud of each face
	var n := absi(hash(tile))
	for k in 4:
		var out := Vector3(1 if k == 0 else (-1 if k == 1 else 0), 0, 1 if k == 2 else (-1 if k == 3 else 0))
		var wide := Vector3(absf(out.z), 0, absf(out.x))
		var shift := ((n >> (k * 3)) % 5 - 2) * 0.12
		var high := 0.34 + ((n >> (k * 2)) % 4) * 0.2
		b.box(at + out * 0.495 + wide * shift + Vector3(0, high, 0), wide * 0.4 + out.abs() * 0.04 + Vector3(0, 0.18, 0), stone.lightened(0.04 * (n % 3) - 0.02))
	b.box(at + Vector3(0, 1.22, 0), Vector3(1.1, 0.09, 1.1), stone.lightened(0.1))
	if (tile.x + tile.y) % 2 == 0:
		b.tex = "brick"
		b.box(at + Vector3(0, 1.4, 0), Vector3(0.6, 0.28, 0.6), stone)
		b.tex = "rock"
		b.box(at + Vector3(0, 1.57, 0), Vector3(0.68, 0.07, 0.68), stone.lightened(0.14))
	b.tex = was

## A crag over seven tiles by six: three peaks with snow on the tall ones.
static func mountain(b: Builder, at: Vector3, ground: Color) -> void:
	_mountain(b, at, ground)

## Grey crag, taking a little of the land's colour, and paler where the land is
## dark, so that it never sinks from sight into its own ground.
static func _mountain(b: Builder, at: Vector3, ground: Color = Color("#7a7a6a")) -> void:
	var c := at + Vector3(0.0, -0.4, 0.5)
	var n := absi(hash(Vector2i(int(at.x), int(at.z))))
	var rock := Color("#7d766e").lerp(ground, 0.22).darkened((n % 5) * 0.035)
	var dark := clampf((0.5 - ground.v) * 2.0, 0.0, 1.0)
	rock = rock.lerp(Color("#b4aca4"), dark * 0.65)
	b.tex = "rock"
	var peaks := [[Vector3(0, 0, 0), 3.4, 5.6 + (n % 7) * 0.45], [Vector3(-1.9, 0, 0.7), 2.0, 3.2 + (n % 3) * 0.5], [Vector3(1.8, 0, -0.5), 2.2, 3.7 + (n % 4) * 0.4]]
	for i in peaks.size():
		var base: Vector3 = c + peaks[i][0]
		var wide: float = peaks[i][1]
		var tall: float = peaks[i][2]
		var turn := (n >> (i * 3)) % 10 * 0.3
		var shoulder := tall * 0.45
		b.frustum(base, wide, wide * 0.62, shoulder, 7, rock.darkened(0.08), turn)
		b.frustum(base + Vector3(0.12, shoulder, -0.08), wide * 0.62, wide * 0.26, tall * 0.33, 6, rock, turn + 0.5)
		var crown := rock.lightened(0.14)
		if tall > 4.4:
			crown = Color("#eef2fa")
		b.frustum(base + Vector3(0.18, shoulder + tall * 0.33, -0.12), wide * 0.26, 0.0, tall * 0.24, 6, crown, turn + 1.0)

## A rounded rise over five tiles by four, turfed, with a stone or two.
static func hill(b: Builder, at: Vector3, ground: Color) -> void:
	_hill(b, at, ground)

## Turfed, sanded or snowed over as the land about it is. Its foot is ragged
## and the colour of the ground, so that it rises out of the land rather than
## sitting on it.
static func _hill(b: Builder, at: Vector3, ground: Color) -> void:
	var c := at + Vector3(0.0, -0.12, 0.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(int(at.x), int(at.z)))
	# greens take a turf; bare or frozen ground a finer grain
	b.tex = "grass" if ground.h > 0.18 and ground.h < 0.45 and ground.s > 0.2 else "rock"
	var tall := rng.randf_range(1.0, 1.7)
	var sides := 13
	var lean := Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.4, 0.4))
	# rings from the foot up: how wide, how high, how much the colour shifts
	var shape := [[1.08, 0.0, 0.0], [0.82, 0.24, 0.03], [0.56, 0.62, 0.07], [0.28, 0.9, 0.11]]
	var rings: Array = []
	for row in shape.size():
		var ring: Array[Vector3] = []
		for i in sides:
			var a := TAU * (i + 0.5 * (row % 2)) / sides
			var reach: float = shape[row][0] * rng.randf_range(0.82, 1.16)
			var up: float = 0.0 if row == 0 else tall * float(shape[row][1]) * rng.randf_range(0.8, 1.2)
			ring.append(c + lean * float(shape[row][1]) + Vector3(cos(a) * 2.55 * reach, up, sin(a) * 2.1 * reach))
		rings.append(ring)
	var crown := c + lean + Vector3(0, tall, 0)
	var heart := c + Vector3(0, -1.0, 0)
	for row in shape.size():
		var shade: float = shape[row][2]
		for i in sides:
			var j := (i + 1) % sides
			var tint := ground.darkened(shade * rng.randf_range(0.5, 1.5))
			if row == shape.size() - 1:
				b.tri(rings[row][i], rings[row][j], crown, tint, heart)
			else:
				var next := (i + (1 if row % 2 else 0)) % sides
				var prev := (next + sides - 1) % sides
				b.tri(rings[row][i], rings[row][j], rings[row + 1][next], tint, heart)
				b.tri(rings[row][i], rings[row + 1][next], rings[row + 1][prev], tint.darkened(0.03), heart)
	# stones breaking through, and tufts where anything grows
	b.tex = "rock"
	var stone := Color("#8a847a").lerp(ground, 0.35)
	for i in rng.randi_range(2, 4):
		var a := rng.randf() * TAU
		var up := rng.randf_range(0.2, 0.6)
		var spot := c + lean * up + Vector3(cos(a) * 2.2 * (1.0 - up), tall * up * 0.9, sin(a) * 1.8 * (1.0 - up))
		b.blob(spot, Vector3(0.24, 0.2, 0.22) * rng.randf_range(0.7, 1.4), stone, 6, 0.35)
	if ground.s > 0.2 and ground.h > 0.14 and ground.h < 0.45:
		b.tex = "leaf"
		for i in 9:
			var a := rng.randf() * TAU
			var up := rng.randf_range(0.05, 0.75)
			var spot := c + lean * up + Vector3(cos(a) * 2.3 * (1.0 - up), tall * up * 0.92, sin(a) * 1.9 * (1.0 - up))
			for blade in 3:
				b.rod(spot, spot + Vector3((blade - 1) * 0.08, 0.2, 0.03), 0.03, 0.004, 3, ground.darkened(0.22))

## A cone with a burning throat.
static func _volcano(b: Builder, at: Vector3) -> void:
	var c := at + Vector3(0.0, -0.5, 0.5)
	var rock := Color("#4a3a38")
	b.tex = "rock"
	b.frustum(c, 4.8, 3.0, 2.6, 11, rock)
	b.frustum(c + Vector3(0, 2.6, 0), 3.0, 1.7, 2.6, 11, rock.darkened(0.12))
	b.frustum(c + Vector3(0, 5.2, 0), 1.7, 1.35, 0.9, 11, rock.darkened(0.3))
	b.frustum(c + Vector3(0, 6.0, 0), 1.15, 1.15, 0.12, 11, Color("#ff6a1a"))
	for i in 4:
		var a := i * 1.7 + 0.4
		b.rod(c + Vector3(cos(a) * 1.35, 6.0, sin(a) * 1.35), c + Vector3(cos(a) * 3.4, 2.2, sin(a) * 3.4), 0.2, 0.08, 4, Color("#e8501a"))
	for i in 3:
		b.blob(c + Vector3(i * 0.35, 6.9 + i * 0.75, -i * 0.25), Vector3(0.7 + i * 0.25, 0.45, 0.7 + i * 0.25), Color("#6a6468").lightened(i * 0.08), 7, 0.3)

## One very old tree, far taller than the wood about it.
static func _great_tree(b: Builder, at: Vector3) -> void:
	var c := at
	b.tex = "plank"
	var bark := Color("#6a4a2e")
	b.frustum(c, 1.0, 0.55, 2.2, 9, bark)
	b.frustum(c + Vector3(0, 2.2, 0), 0.55, 0.38, 2.0, 8, bark)
	for i in 5:
		var a := TAU * i / 5.0
		b.rod(c + Vector3(0, 0.25, 0), c + Vector3(cos(a) * 1.5, -0.1, sin(a) * 1.5), 0.3, 0.08, 5, bark.darkened(0.15))
		b.rod(c + Vector3(0, 3.3, 0), c + Vector3(cos(a) * 2.0, 4.6, sin(a) * 2.0), 0.22, 0.1, 5, bark)
	b.tex = "grass"
	var leaf := Color("#4f8a3c")
	b.blob(c + Vector3(0, 5.6, 0), Vector3(2.6, 1.5, 2.6), leaf, 10, 0.2)
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		b.blob(c + Vector3(cos(a) * 2.0, 4.7, sin(a) * 2.0), Vector3(1.4, 0.9, 1.4), leaf.lightened(0.06 * (i % 3)), 8, 0.25)

## Spires of living glass.
static func _spire(b: Builder, at: Vector3) -> void:
	var c := at + Vector3(0.5, -0.2, 0.5)
	b.tex = "grain"
	var glass := Color("#a8e8f0")
	for shard in [[Vector3.ZERO, 0.62, 4.6], [Vector3(0.7, 0, 0.3), 0.34, 2.6], [Vector3(-0.55, 0, 0.5), 0.3, 2.0], [Vector3(-0.2, 0, -0.7), 0.36, 3.0]]:
		var base: Vector3 = c + shard[0]
		b.frustum(base, shard[1], shard[1] * 0.8, shard[2] * 0.75, 6, glass.darkened(0.1))
		b.frustum(base + Vector3(0, shard[2] * 0.75, 0), shard[1] * 0.8, 0.0, shard[2] * 0.25, 6, glass.lightened(0.35))

## A ring of standing stones, older than anyone's account of them.
static func _stone_ring(b: Builder, at: Vector3) -> void:
	var c := at + Vector3(0, -0.1, 0)
	b.tex = "rock"
	var stone := Color("#9a968c")
	for i in 9:
		var a := TAU * i / 9.0
		var p := c + Vector3(cos(a) * 2.2, 0, sin(a) * 2.2)
		var tall := 1.5 + (i * 7 % 4) * 0.3
		b.frustum(p, 0.34, 0.26, tall, 5, stone.darkened((i % 3) * 0.07), a)
	b.box(c + Vector3(0, 0.18, 0), Vector3(1.3, 0.36, 0.8), stone.lightened(0.1))

static func structure(b: Builder, kind: String, at: Vector3, roof: Builder = null) -> void:
	var stone := Color("#a8a69c")
	var timber := Color("#5a3e28")
	var was := b.tex
	match kind:
		"mountain":
			_mountain(b, at)
		"volcano":
			_volcano(b, at)
		"fountain":
			var fc := at
			b.tex = "brick"
			b.frustum(fc, 1.45, 1.4, 0.45, 14, stone.lightened(0.1))
			b.frustum(fc + Vector3(0, 0.45, 0), 1.2, 1.2, 0.02, 14, Color("#50a8d8"))
			b.frustum(fc + Vector3(0, 0.3, 0), 0.28, 0.2, 1.2, 8, stone)
			b.frustum(fc + Vector3(0, 1.5, 0), 0.3, 0.62, 0.22, 10, stone.lightened(0.15))
			b.frustum(fc + Vector3(0, 1.72, 0), 0.52, 0.52, 0.02, 10, Color("#8ad0f0"))
			b.blob(fc + Vector3(0, 2.05, 0), Vector3(0.14, 0.34, 0.14), Color("#c8ecff"), 6, 0.2)
		"stall":
			var sc := at + Vector3(0, 0, 0.5)
			var cloth: Color = [Color("#b83030"), Color("#2f6ab0"), Color("#3a8a3a"), Color("#c89020")][absi(hash(Vector2i(int(at.x), int(at.z)))) % 4]
			b.tex = "plank"
			b.box(sc + Vector3(0, 0.45, 0.2), Vector3(2.5, 0.12, 0.7), timber.lightened(0.15))
			b.box(sc + Vector3(0, 0.22, 0.45), Vector3(2.4, 0.44, 0.08), timber)
			for x in [-1.25, 1.25]:
				for z in [-0.55, 0.55]:
					b.box(sc + Vector3(x, 0.9, z), Vector3(0.1, 1.8, 0.1), timber)
			b.tex = "cloth"
			for i in 6:
				var tone := cloth if i % 2 == 0 else Color("#f0e8d0")
				b.box(sc + Vector3(-1.1 + i * 0.44, 1.86, 0), Vector3(0.44, 0.09, 1.4), tone)
				b.box(sc + Vector3(-1.1 + i * 0.44, 1.72, 0.72), Vector3(0.44, 0.22, 0.05), tone)
			for i in 5:
				b.blob(sc + Vector3(-0.9 + i * 0.45, 0.6, 0.2), Vector3(0.14, 0.11, 0.14), [Color("#d8a040"), Color("#a84830"), Color("#8a9a50")][i % 3], 6, 0.15)
		"lamp":
			var lc := at
			b.tex = "metal"
			b.frustum(lc, 0.16, 0.09, 0.18, 8, Color("#3a3c44"))
			b.box(lc + Vector3(0, 1.0, 0), Vector3(0.08, 1.9, 0.08), Color("#3a3c44"))
			b.box(lc + Vector3(0, 2.1, 0), Vector3(0.26, 0.3, 0.26), Color("#ffd870"))
			b.frustum(lc + Vector3(0, 2.26, 0), 0.22, 0.0, 0.18, 4, Color("#3a3c44"))
		"great_tree":
			_great_tree(b, at)
		"crystal_spire":
			_spire(b, at)
		"stone_ring":
			_stone_ring(b, at)
		"hill":
			_hill(b, at, Color("#7a9a50"))
		"ashhill":
			_hill(b, at, Color("#4e4448"))
		"house":
			_house(b, at, roof)
		"tower":
			var c := at + Vector3(0.5, 0, 0.5)
			b.tex = "brick"
			b.frustum(c, 1.14, 1.04, 0.3, 14, stone.darkened(0.2))
			b.frustum(c + Vector3(0, 0.3, 0), 1.01, 0.9, 2.7, 14, stone)
			for y in [1.75, 2.98]:
				b.frustum(c + Vector3(0, y, 0), 0.99 if y < 2.0 else 0.95, 1.02 if y < 2.0 else 1.1, 0.08, 14, stone.darkened(0.18))
			# corbels carry the fighting deck
			for i in 14:
				var a := TAU * (i + 0.5) / 14.0
				b.box(c + Vector3(sin(a) * 0.98, 3.0, cos(a) * 0.98), Vector3(0.14, 0.18, 0.14), stone.darkened(0.25))
			b.frustum(c + Vector3(0, 3.08, 0), 1.14, 1.14, 0.16, 14, stone.darkened(0.08))
			b.tex = "rock"
			for i in 10:
				var a := TAU * i / 10.0
				var out := Vector3(sin(a), 0, cos(a))
				b.frustum(c + out * 1.0 + Vector3(0, 3.24, 0), 0.17, 0.15, 0.28, 4, stone, a + PI / 4.0)
				b.frustum(c + out * 1.0 + Vector3(0, 3.52, 0), 0.19, 0.19, 0.05, 4, stone.lightened(0.12), a + PI / 4.0)
			# stones standing proud of the wall
			for i in 34:
				var a := i * 2.39996
				var y := 0.42 + (i * 0.077)
				var r := lerpf(1.01, 0.9, (y - 0.3) / 2.7)
				b.frustum(c + Vector3(sin(a) * (r - 0.05), y, cos(a) * (r - 0.05)), 0.12, 0.12, 0.13, 4, stone.darkened(0.04 + 0.05 * (i % 3)), a + PI / 4.0)
			b.tex = "roof"
			b.smooth = true
			b.frustum(c + Vector3(0, 3.22, 0), 0.86, 0.8, 0.09, 16, Color("#1f4f44"))
			b.frustum(c + Vector3(0, 3.31, 0), 0.82, 0.45, 0.6, 16, Color("#2a6a5a"))
			b.frustum(c + Vector3(0, 3.91, 0), 0.45, 0.0, 0.72, 16, Color("#2f7462"))
			b.smooth = false
			b.tex = "brick"
			for y in [1.15, 2.25]:
				for k in [0.0, PI / 2.0, PI, PI * 1.5]:
					var out := Vector3(sin(k), 0, cos(k))
					var r := 0.955 if y < 2.0 else 0.92
					var face := Vector3(absf(out.z), 0, absf(out.x))
					b.box(c + out * r + Vector3(0, y, 0), face * 0.24 + out.abs() * 0.08 + Vector3(0, 0.54, 0), stone.lightened(0.1))
					b.box(c + out * (r + 0.015) + Vector3(0, y, 0), face * 0.1 + out.abs() * 0.08 + Vector3(0, 0.42, 0), Color("#14141a"))
			# an arched door of planks
			b.tex = "plank"
			b.box(c + Vector3(0, 0.62, 1.0), Vector3(0.56, 0.84, 0.1), Color("#4a2e1a"))
			b.frustum(c + Vector3(0, 1.04, 1.0), 0.28, 0.06, 0.16, 8, Color("#4a2e1a"), 0.0, 0.18)
			b.tex = "rock"
			for i in 9:
				var a := PI * i / 8.0
				b.box(c + Vector3(cos(a) * 0.36, 1.0 + sin(a) * 0.3, 1.02), Vector3(0.13, 0.13, 0.11), stone.lightened(0.12))
			for y in [0.33, 0.56, 0.79]:
				for x in [-0.36, 0.36]:
					b.box(c + Vector3(x, y, 1.02), Vector3(0.14, 0.2, 0.11), stone.lightened(0.12))
			_masonry(b, c + Vector3(0, 0.1, 1.14), Vector3(0.9, 0.2, 0.26), stone, 0.2)
			b.tex = "plank"
			b.rod(c + Vector3(0, 4.55, 0), c + Vector3(0, 5.25, 0), 0.03, 0.022, 6, timber)
			b.tex = "cloth"
			var flag: Array[Vector3] = [Vector3(0, 5.2, 0), Vector3(0.24, 5.17, 0.04), Vector3(0.46, 5.11, -0.04), Vector3(0.68, 5.06, 0.02)]
			for i in 3:
				var lo0 := c + flag[i] - Vector3(0, 0.32 - i * 0.09, 0)
				var lo1 := c + flag[i + 1] - Vector3(0, 0.23 - i * 0.09, 0)
				for side in [-1.0, 1.0]:
					b.quad(c + flag[i], c + flag[i + 1], lo1, lo0, Color("#1f8a5e").darkened(0.1 * (i % 2)), c + flag[i] + Vector3(0, -0.1, side))
		"well":
			b.tex = "rock"
			for row in 3:
				for i in 10:
					var a := TAU * (i + row * 0.5) / 10.0
					b.frustum(at + Vector3(sin(a) * 0.39, row * 0.15, cos(a) * 0.39), 0.145, 0.135, 0.14, 4, stone.darkened(0.05 * ((i + row) % 3)), a + PI / 4.0)
			b.frustum(at + Vector3(0, 0.02, 0), 0.34, 0.34, 0.3, 12, Color("#2a5a7a"))
			b.tex = "plank"
			for x in [-0.41, 0.41]:
				b.box(at + Vector3(x, 0.85, 0), Vector3(0.09, 0.95, 0.11), timber)
				b.rod(at + Vector3(x, 1.05, 0), at + Vector3(x * 0.55, 1.32, 0), 0.025, 0.025, 4, timber)
			b.rod(at + Vector3(-0.5, 1.06, 0), at + Vector3(0.52, 1.06, 0), 0.035, 0.035, 8, timber.lightened(0.1))
			b.tex = "metal"
			b.rod(at + Vector3(0.52, 1.06, 0), at + Vector3(0.52, 0.92, 0.08), 0.015, 0.015, 4, Color("#35363c"))
			b.tex = "cloth"
			b.rod(at + Vector3(0.06, 1.04, 0), at + Vector3(0.06, 0.66, 0), 0.01, 0.01, 4, Color("#c8b080"))
			b.tex = "plank"
			b.frustum(at + Vector3(0.06, 0.5, 0), 0.08, 0.1, 0.15, 10, Color("#7a5636"))
			b.gable(at + Vector3(0, 1.33, 0), 0.86, 0.72, 0.36, Color("#8a4a34"), timber, 0.12)
		"fence":
			b.tex = "plank"
			var n := absi(hash(Vector2i(int(at.x), int(at.z))))
			for x in [-0.46, 0.0, 0.46]:
				var lean := Vector3(((n >> 2) % 3 - 1) * 0.02, 0, (n % 3 - 1) * 0.025)
				var high := 0.62 + 0.04 * ((n + int(x * 3.0)) % 2)
				b.rod(at + Vector3(x, 0, 0), at + Vector3(x, high, 0) + lean, 0.055, 0.042, 7, timber.lightened(0.04 * (n % 3)))
				b.frustum(at + Vector3(x, high, 0) + lean, 0.045, 0.01, 0.05, 7, timber.lightened(0.25))
			for y in [0.24, 0.46]:
				b.rod(at + Vector3(-0.52, y + 0.012 * (n % 3 - 1), 0.045), at + Vector3(0.52, y - 0.012 * (n % 3 - 1), 0.045), 0.03, 0.028, 6, timber.lightened(0.14))
		"column":
			b.tex = "grain"
			var marble := Color("#e4dcc4")
			b.box(at + Vector3(0, 0.08, 0), Vector3(0.74, 0.16, 0.74), marble.darkened(0.18))
			b.frustum(at + Vector3(0, 0.16, 0), 0.31, 0.3, 0.08, 14, marble.darkened(0.06))
			b.frustum(at + Vector3(0, 0.24, 0), 0.3, 0.25, 0.07, 14, marble)
			# a fluted shaft: ribs stand proud of it
			b.frustum(at + Vector3(0, 0.31, 0), 0.225, 0.18, 1.96, 14, marble.darkened(0.1))
			for i in 14:
				var a := TAU * i / 14.0
				var out := Vector3(sin(a), 0, cos(a))
				b.rod(at + out * 0.228 + Vector3(0, 0.31, 0), at + out * 0.183 + Vector3(0, 2.27, 0), 0.028, 0.022, 4, marble)
			b.frustum(at + Vector3(0, 2.27, 0), 0.23, 0.23, 0.06, 14, Color("#f2c84a"))
			for i in 8:
				var a := TAU * i / 8.0
				var out := Vector3(sin(a), 0, cos(a))
				b.rod(at + out * 0.18 + Vector3(0, 2.32, 0), at + out * 0.38 + Vector3(0, 2.56, 0), 0.06, 0.015, 5, Color("#2f9a6a").lightened(0.1 * (i % 2)))
			b.frustum(at + Vector3(0, 2.33, 0), 0.2, 0.3, 0.21, 14, Color("#2f9a6a"))
			b.box(at + Vector3(0, 2.62, 0), Vector3(0.72, 0.14, 0.72), marble)
		"banner_emerald", "banner_sapphire":
			var cloth := Color("#1f8a5e") if kind == "banner_emerald" else Color("#2257b8")
			_banner(b, at, cloth, Color("#f2c84a"))
			b.tex = "metal"
			if kind == "banner_emerald":
				b.emblem(at + Vector3(0, 1.62, 0.12), 0.21, Color("#f2c84a"))
			else:
				for i in 3:
					for k in 6:
						var x := -0.2 + k * 0.067
						b.rod(at + Vector3(x, 1.42 + i * 0.2 + 0.04 * sin(k * 1.6), 0.115), at + Vector3(x + 0.067, 1.42 + i * 0.2 + 0.04 * sin((k + 1) * 1.6), 0.115), 0.022, 0.022, 4, Color("#f2c84a"))
		"banner_black":
			_banner(b, at, Color("#1c1622"), Color("#8a2030"))
			b.tex = "cloth"
			b.blob(at + Vector3(0, 1.62, 0.11), Vector3(0.15, 0.17, 0.012), Color("#c8283a"), 8, 0.0)
			b.box(at + Vector3(0, 1.62, 0.125), Vector3(0.12, 0.12, 0.006), Color("#0e0a12"))
		"tent":
			at += Vector3(0, 0, 0.5)  # its ground is two tiles deep
			var hide := Color("#5a423a") if absi(int(at.x)) % 2 == 0 else Color("#4a3430")
			var ridge := 1.55
			b.tex = "cloth"
			for side in [-1.0, 1.0]:
				# two slopes of stitched hide, sagging a little between the poles
				for i in 6:
					var z0 := -0.72 + i * 0.24
					var z1 := z0 + 0.24
					var sag := func(z: float) -> float: return 0.07 * (1.0 - pow(z / 0.72, 2.0))
					b.quad(at + Vector3(side * 1.28, 0.03, z0 * 1.12), at + Vector3(side * 1.28, 0.03, z1 * 1.12),
						at + Vector3(0, ridge - sag.call(z1), z1), at + Vector3(0, ridge - sag.call(z0), z0), hide.darkened(0.08 * (i % 2)), at + Vector3(0, 0.4, 0))
			b.tri(at + Vector3(-1.28, 0.03, -0.8), at + Vector3(1.28, 0.03, -0.8), at + Vector3(0, ridge, -0.72), hide.darkened(0.25), at)
			b.tri(at + Vector3(-0.5, 0.03, 0.66), at + Vector3(0.5, 0.03, 0.66), at + Vector3(0, ridge - 0.45, 0.66), Color("#140c10"), at)
			for side in [-1.0, 1.0]:
				b.tri(at + Vector3(side * 1.28, 0.03, 0.8), at + Vector3(side * 0.22, 0.03, 0.9), at + Vector3(0, ridge - 0.02, 0.73), hide.darkened(0.14), at)
			b.tex = "plank"
			for z in [-0.76, 0.76]:
				b.rod(at + Vector3(0, 0, z), at + Vector3(0, ridge + 0.22, z), 0.04, 0.032, 6, timber)
			b.rod(at + Vector3(0, ridge - 0.02, -0.78), at + Vector3(0, ridge - 0.02, 0.78), 0.028, 0.028, 6, timber)
			for side in [-1.0, 1.0]:
				for z in [-0.8, 0.8]:
					b.rod(at + Vector3(0, ridge, z), at + Vector3(side * 1.45, 0.04, z * 1.15), 0.008, 0.008, 3, Color("#c8b080"))
					b.rod(at + Vector3(side * 1.45, 0, z * 1.15), at + Vector3(side * 1.49, 0.16, z * 1.16), 0.025, 0.015, 5, timber.darkened(0.2))
		"ruin_house":
			var old := Color("#7a6e66")
			_masonry(b, at + Vector3(0, 0.08, 0), Vector3(2.86, 0.16, 2.86), old.darkened(0.3), 0.16)
			# walls broken away in steps
			for wall in [[Vector3(-1.3, 0, 0), false, [6, 6, 5, 7, 4, 3, 2]], [Vector3(0, 0, -1.3), true, [6, 5, 3, 3, 2, 1, 1]], [Vector3(1.3, 0, 0), false, [1, 1, 2, 3, 2, 0, 0]], [Vector3(0, 0, 1.3), true, [2, 1, 0, 0, 0, 1, 2]]]:
				var heights: Array = wall[2]
				for i in heights.size():
					var along := -1.11 + i * 0.37
					for row in int(heights[i]):
						var n := absi(hash(Vector3i(i, row, int(at.x) + int(at.z))))
						var spot: Vector3 = wall[0] + (Vector3(along, 0, 0) if wall[1] else Vector3(0, 0, along))
						b.tex = "rock"
						b.box(at + spot + Vector3(0, 0.27 + row * 0.22, 0), Vector3(0.35, 0.2, 0.24 + 0.02 * (n % 2)) if wall[1] else Vector3(0.24 + 0.02 * (n % 2), 0.2, 0.35), old.darkened(0.05 * (n % 4)))
			b.tex = "rock"
			for i in 16:
				var a := i * 2.39996
				var r := 0.25 + (i % 5) * 0.22
				b.blob(at + Vector3(cos(a) * r, 0.2, sin(a) * r), Vector3(0.14, 0.09, 0.12) * (0.6 + (i % 3) * 0.3), old.darkened(0.08 * (i % 3)), 6, 0.35)
			b.tex = "plank"
			b.rod(at + Vector3(-1.2, 1.3, -0.3), at + Vector3(0.7, 0.2, 0.5), 0.08, 0.07, 6, timber.darkened(0.35))
			b.rod(at + Vector3(-0.3, 0.2, -0.7), at + Vector3(0.8, 0.3, -0.2), 0.065, 0.06, 6, timber.darkened(0.45))
			b.tex = "leaf"
			for i in 14:
				b.blob(at + Vector3(-1.16, 0.25 + (i % 6) * 0.2, -0.9 + i * 0.09 + 0.1 * sin(i * 3.0)), Vector3(0.05, 0.09, 0.1), Color("#3a6a32").lightened(0.06 * (i % 3)), 6, 0.4)
		"palisade":
			for i in 4:
				var x := -0.375 + i * 0.25
				var n := absi(hash(Vector2i(int(at.x * 4.0) + i, int(at.z))))
				var high := 1.28 + 0.07 * (n % 4)
				var bark := timber.darkened(0.04 * (n % 3))
				b.tex = "plank"
				b.rod(at + Vector3(x, 0, 0), at + Vector3(x, high, 0), 0.13, 0.115, 9, bark)
				b.rod(at + Vector3(x, high, 0), at + Vector3(x, high + 0.27, 0), 0.115, 0.006, 9, timber.lightened(0.32))
			b.tex = "plank"
			for y in [0.42, 1.02]:
				b.rod(at + Vector3(-0.52, y, 0.13), at + Vector3(0.52, y, 0.13), 0.045, 0.045, 7, timber.darkened(0.2))
				b.tex = "cloth"
				for x in [-0.25, 0.25]:
					b.rod(at + Vector3(x - 0.05, y - 0.07, 0.16), at + Vector3(x + 0.05, y + 0.07, 0.16), 0.018, 0.018, 4, Color("#b89a68"))
				b.tex = "plank"
		"star_arch":
			# two slim horns of stone that almost meet
			var pale := Color("#d8d4ec")
			b.tex = "marble"
			for side in [-1.0, 1.0]:
				var last := at + Vector3(side * 1.9, 0, 0)
				_masonry(b, last + Vector3(0, 0.12, 0), Vector3(0.6, 0.24, 0.6), pale.darkened(0.2), 0.24, "marble")
				b.tex = "marble"
				for i in range(1, 11):
					var t := i / 10.0
					var next := at + Vector3(side * (1.9 - 1.75 * t * t), 4.0 * sin(t * PI * 0.55), 0)
					b.rod(last, next, 0.22 - 0.017 * (i - 1), 0.22 - 0.017 * i, 8, pale.darkened(0.03 * (i % 2)))
					last = next
			b.tex = "metal"
			b.emblem(at + Vector3(0, 4.3, 0), 0.32, Color("#f2e4a8"))
		"impossible_tower":
			# floors that do not sit on one another, and a light inside
			var pale := Color("#c8c4dc")
			var lift := 0.0
			for i in 6:
				var r := 1.35 - i * 0.14
				var off := Vector3(sin(i * 2.1) * 0.22, lift, cos(i * 1.7) * 0.18)
				b.tex = "brick"
				b.frustum(at + off, r * 0.92, r, 0.66, 8, pale.darkened(0.06 * (i % 3)), i * 0.4)
				b.tex = "metal"
				b.frustum(at + off + Vector3(0, 0.66, 0), r + 0.06, r + 0.06, 0.06, 8, Color("#8a7ad8"), i * 0.4)
				for k in 4:
					var a := TAU * k / 4.0 + i * 0.6
					b.box(at + off + Vector3(sin(a) * r * 0.94, 0.33, cos(a) * r * 0.94), Vector3(0.12, 0.26, 0.12), Color("#d8c8ff"))
				lift += 0.92 + i * 0.05
			b.blob(at + Vector3(0, lift + 0.5, 0), Vector3(0.3, 0.45, 0.3), Color("#e8dcff"), 10, 0.0)
			b.tex = "plank"
			b.box(at + Vector3(0, 0.45, 1.3), Vector3(0.6, 0.9, 0.12), Color("#3a2a4a"))
		"tomb":
			# a low flat-topped house for the dead, its door sealed
			var sand := Color("#d8c090")
			var c := at + Vector3(0.5, 0, 0.5)
			b.tex = "brick"
			b.frustum(c, 1.3, 1.02, 0.8, 4, sand, PI / 4.0)
			b.frustum(c + Vector3(0, 0.8, 0), 1.1, 1.1, 0.12, 4, sand.darkened(0.15), PI / 4.0)
			b.tex = "grain"
			b.box(c + Vector3(0, 0.3, 0.82), Vector3(0.46, 0.6, 0.1), Color("#4a3a28"))
			b.box(c + Vector3(0, 0.64, 0.82), Vector3(0.64, 0.1, 0.14), Color("#2257b8"))
			b.tex = "metal"
			b.blob(c + Vector3(0, 0.35, 0.88), Vector3(0.08, 0.08, 0.02), Color("#f2c84a"), 10, 0.0)
		"great_gear":
			at += Vector3(0, 0, 0.5)  # its ground is two tiles deep
			# a wheel as tall as a house, half sunk in its pit, meshed with a smaller
			_masonry(b, at + Vector3(0, 0.12, 0), Vector3(3.0, 0.24, 1.6), Color("#5a5048"), 0.24)
			b.tex = "metal"
			_gear(b, at + Vector3(-0.3, 1.35, 0), 1.35, 0.3, 18, Color("#a8803c"))
			_gear(b, at + Vector3(0.95, 0.62, 0.3), 0.6, 0.2, 10, Color("#6a7080"))
			for x in [-1.35, 0.75]:
				b.rod(at + Vector3(x, 0.2, -0.4), at + Vector3(-0.3, 1.35, -0.25), 0.09, 0.07, 7, Color("#4a4e58"))
		"pipe_stack":
			b.tex = "metal"
			var iron := Color("#5a5e68")
			for p in [[0.0, 0.0, 2.7, 0.17], [-0.28, 0.14, 1.9, 0.1], [0.25, 0.2, 1.3, 0.09]]:
				var base := at + Vector3(p[0], 0, p[1])
				b.rod(base, base + Vector3(0, p[2], 0), p[3], p[3], 10, iron)
				for y in [0.3, p[2] * 0.65, p[2] - 0.08]:
					b.rod(base + Vector3(0, y, 0), base + Vector3(0, y + 0.09, 0), p[3] + 0.035, p[3] + 0.035, 10, Color("#b8924a"))
			b.rod(at + Vector3(-0.28, 1.9, 0.14), at + Vector3(0.0, 2.1, 0.0), 0.08, 0.08, 8, iron.darkened(0.15))
			_gear(b, at + Vector3(0.0, 1.0, 0.22), 0.16, 0.04, 8, Color("#a8382a"))
		"clockface":
			# the great face the deep hall is built about
			_masonry(b, at + Vector3(0, 0.25, 0), Vector3(5.0, 0.5, 0.7), Color("#4a423a"), 0.25)
			b.tex = "metal"
			var brass := Color("#b8924a")
			var mid := at + Vector3(0, 2.75, 0)
			b.rod(mid + Vector3(0, 0, -0.14), mid + Vector3(0, 0, 0.02), 2.2, 2.2, 36, Color("#2a2420"))
			var last := mid + Vector3(2.25, 0, 0.06)
			for i in range(1, 37):
				var a := TAU * i / 36.0
				var next := mid + Vector3(cos(a) * 2.25, sin(a) * 2.25, 0.06)
				b.rod(last, next, 0.13, 0.13, 6, brass)
				last = next
			for i in 12:
				var a := TAU * i / 12.0
				var out := Vector3(cos(a), sin(a), 0)
				b.rod(mid + out * 1.65 + Vector3(0, 0, 0.07), mid + out * (2.05 if i % 3 == 0 else 1.92) + Vector3(0, 0, 0.07), 0.06 if i % 3 == 0 else 0.035, 0.035, 4, Color("#e8d8a8"))
			b.rod(mid + Vector3(0, 0, 0.1), mid + Vector3(1.1, 0.75, 0.1), 0.08, 0.02, 4, Color("#d8382a"))
			b.rod(mid + Vector3(0, 0, 0.13), mid + Vector3(-0.3, 1.75, 0.13), 0.055, 0.012, 4, Color("#e8d8a8"))
			_gear(b, mid + Vector3(0, 0, 0.14), 0.3, 0.08, 10, brass)
			for x in [-2.35, 2.35]:
				b.rod(at + Vector3(x, 0.4, 0), at + Vector3(x, 3.4, 0), 0.14, 0.11, 8, Color("#4a4e58"))
		"last_gate":
			# two piers, an arch of pale stone, and a field that is still lit
			var pale := Color("#d4dae2")
			for x in [-2.0, 2.0]:
				_masonry(b, at + Vector3(x, 0.15, 0), Vector3(1.1, 0.3, 1.1), pale.darkened(0.25), 0.3)
				_masonry(b, at + Vector3(x, 1.8, 0), Vector3(0.8, 3.0, 0.8), pale, 0.3)
				b.tex = "metal"
				for y in [0.9, 1.7, 2.5]:
					b.box(at + Vector3(x, y, 0.42), Vector3(0.3, 0.06, 0.012), Color("#7fe8ff"))
					b.box(at + Vector3(x, y + 0.2, 0.42), Vector3(0.08, 0.2, 0.012), Color("#7fe8ff"))
			b.tex = "rock"
			var last := Vector3(-2.0, 3.3, 0)
			for i in range(1, 17):
				var a := PI - PI * i / 16.0
				var next := Vector3(cos(a) * 2.0, 3.3 + sin(a) * 1.3, 0)
				b.rod(at + last, at + next, 0.3, 0.3, 6, pale.darkened(0.04 * (i % 2)))
				last = next
			b.tex = "metal"
			b.emblem(at + Vector3(0, 4.6, 0.32), 0.34, Color("#cfd8b0"))
			for i in 9:
				var x := -1.44 + i * 0.36
				b.rod(at + Vector3(x, 0.05, 0), at + Vector3(x, 3.3 + sqrt(maxf(1.0 - pow(x / 2.0, 2.0), 0.0)) * 1.05, 0), 0.014, 0.014, 4, Color("#7fd8ee"))
		"black_cube":
			_masonry(b, at + Vector3(0, 0.1, 0), Vector3(3.0, 0.2, 3.0), Color("#342a38"), 0.2)
			_masonry(b, at + Vector3(0, 0.3, 0), Vector3(2.5, 0.2, 2.5), Color("#2a222e"), 0.2)
			# It hangs above its plinth, and nothing holds it.
			b.tex = "metal"
			b.box(at + Vector3(0, 2.3, 0), Vector3(2.16, 2.16, 2.16), Color("#0e0a12"))
			for x in [-1.08, 1.08]:
				for y in [1.22, 3.38]:
					b.box(at + Vector3(x, y, 0), Vector3(0.07, 0.07, 2.23), Color("#3a2a44"))
					b.box(at + Vector3(0, y, x), Vector3(2.23, 0.07, 0.07), Color("#3a2a44"))
				for z in [-1.08, 1.08]:
					b.box(at + Vector3(x, 2.3, z), Vector3(0.07, 2.23, 0.07), Color("#3a2a44"))
			for ring in 3:
				var half := 0.66 - ring * 0.2
				for side in 4:
					# one side of each square is left open, turning inward
					if side == ring:
						continue
					var flat := side % 2 == 0
					var off := Vector3(0, half if side == 0 else -half, 0) if flat else Vector3(half if side == 1 else -half, 0, 0)
					b.box(at + Vector3(0, 2.3, 1.085) + off, Vector3(half * 2.0 + 0.05 if flat else 0.05, 0.05 if flat else half * 2.0 + 0.05, 0.012), Color("#d8283a"))
			b.blob(at + Vector3(0, 2.3, 1.09), Vector3(0.07, 0.07, 0.012), Color("#ff4a52"), 4, 0.0)
			for i in 9:
				var a := i * 2.39996
				b.frustum(at + Vector3(cos(a) * (0.3 + i * 0.09), 0.55 + (i % 4) * 0.2, sin(a) * (0.3 + i * 0.09)), 0.0, 0.07, 0.08, 4, Color("#4a2a4a"), a)
		"temple":
			# A back wall, a colonnade and a lintel: open in front, so it can be seen into.
			var sand := Color("#e4d4a8")
			_masonry(b, at + Vector3(0, 0.06, 0.55), Vector3(7.0, 0.12, 2.1), sand.darkened(0.22), 0.12)
			_masonry(b, at + Vector3(0, 0.18, 0.45), Vector3(6.8, 0.12, 1.8), sand.darkened(0.14), 0.12)
			_masonry(b, at + Vector3(0, 1.5, 0), Vector3(6.6, 2.55, 0.46), sand, 0.32, "grain")
			b.tex = "grain"
			for i in 6:
				var x := -3.0 + i * 1.2
				var base := at + Vector3(x, 0.24, 0.9)
				b.frustum(base, 0.27, 0.27, 0.1, 12, sand.darkened(0.1))
				b.frustum(base + Vector3(0, 0.1, 0), 0.2, 0.235, 0.5, 12, sand.lightened(0.1))
				b.frustum(base + Vector3(0, 0.6, 0), 0.235, 0.17, 1.62, 12, sand.lightened(0.1))
				for y in [0.62, 0.72, 2.12]:
					b.frustum(base + Vector3(0, y, 0), 0.245 if y < 2.0 else 0.19, 0.245 if y < 2.0 else 0.19, 0.05, 12, Color("#2257b8") if y != 0.72 else Color("#b8442a"))
				b.frustum(base + Vector3(0, 2.22, 0), 0.18, 0.34, 0.32, 12, Color("#2f9a6a"))
				b.box(base + Vector3(0, 2.58, 0), Vector3(0.62, 0.09, 0.62), sand)
			_masonry(b, at + Vector3(0, 2.99, 0.6), Vector3(7.0, 0.3, 1.1), sand, 0.3, "grain")
			b.tex = "grain"
			b.box(at + Vector3(0, 2.99, 1.17), Vector3(7.0, 0.09, 0.02), Color("#2257b8"))
			for i in 28:
				b.box(at + Vector3(-3.38 + i * 0.25, 2.99, 1.185), Vector3(0.05, 0.15, 0.012), [Color("#f2c84a"), Color("#b8442a"), Color("#2f9a6a")][i % 3])
			b.frustum(at + Vector3(0, 3.14, 0.6), 4.7, 4.95, 0.18, 4, sand.lightened(0.08), PI / 4.0, 0.17)
			b.tex = "metal"
			b.emblem(at + Vector3(0, 3.65, 1.0), 0.42, Color("#f2c84a"))
			b.blob(at + Vector3(0, 3.65, 1.02), Vector3(0.14, 0.14, 0.05), Color("#d84a2a"), 12, 0.0)
		"monastery":
			var plaster := Color("#d8d0bc")
			var teal := Color("#2a6a5a")
			_masonry(b, at + Vector3(0, 0.2, 0), Vector3(4.9, 0.4, 2.8), Color("#8a857a"), 0.2)
			b.tex = "grain"
			b.box(at + Vector3(0, 1.15, 0), Vector3(4.7, 1.5, 2.6), plaster)
			b.box(at + Vector3(0, 1.93, 0), Vector3(4.86, 0.1, 2.76), plaster.darkened(0.2))
			b.gable(at + Vector3(0, 1.98, 0), 4.7, 2.7, 1.05, teal, plaster)
			# buttresses between tall arched doors and windows
			for x in [-2.3, -0.8, 0.8, 2.3]:
				_masonry(b, at + Vector3(x, 0.8, 1.38), Vector3(0.24, 1.6, 0.2), Color("#a8a294"), 0.23)
				b.tex = "brick"
				b.frustum(at + Vector3(x, 1.6, 1.38), 0.17, 0.02, 0.2, 4, Color("#8a857a"), PI / 4.0)
			for x in [-1.55, 0.0, 1.55]:
				var door: bool = x == 0.0
				var sill: float = 0.4 if door else 0.75
				var high: float = 0.9 if door else 0.62
				b.tex = "plank" if door else "grain"
				b.box(at + Vector3(x, sill + high / 2.0, 1.31), Vector3(0.5, high, 0.04), Color("#4a2e1a") if door else Color("#2a3448"))
				b.frustum(at + Vector3(x, sill + high, 1.31), 0.25, 0.03, 0.24, 8, Color("#4a2e1a") if door else Color("#2a3448"), 0.0, 0.08)
				b.tex = "rock"
				for i in 9:
					var a := PI * i / 8.0
					b.box(at + Vector3(x + cos(a) * 0.31, sill + high + sin(a) * 0.29, 1.33), Vector3(0.11, 0.11, 0.08), Color("#8a857a"))
				for k in [-0.31, 0.31]:
					b.box(at + Vector3(x + k, sill + high / 2.0, 1.33), Vector3(0.09, high, 0.08), Color("#8a857a"))
				if not door:
					b.box(at + Vector3(x, sill + high / 2.0 + 0.08, 1.34), Vector3(0.03, high + 0.16, 0.02), Color("#c8c0a8"))
					b.box(at + Vector3(x, sill + high / 2.0, 1.34), Vector3(0.5, 0.03, 0.02), Color("#c8c0a8"))
			# the bell tower
			_masonry(b, at + Vector3(2.0, 2.55, 0), Vector3(0.84, 1.4, 0.84), Color("#c8c0ac"), 0.23)
			b.tex = "grain"
			for k in [[0.0, 0.425], [0.425, 0.0], [-0.425, 0.0], [0.0, -0.425]]:
				b.box(at + Vector3(2.0 + k[0], 2.95, k[1]), Vector3(0.26 if k[0] == 0.0 else 0.02, 0.4, 0.26 if k[1] == 0.0 else 0.02), Color("#2a2420"))
			b.tex = "metal"
			b.frustum(at + Vector3(2.0, 2.78, 0.44), 0.11, 0.05, 0.18, 8, Color("#d8a83a"))
			b.tex = "roof"
			b.frustum(at + Vector3(2.0, 3.25, 0), 0.72, 0.6, 0.1, 4, teal.darkened(0.2), PI / 4.0)
			b.frustum(at + Vector3(2.0, 3.35, 0), 0.62, 0.0, 0.9, 8, teal)
			b.tex = "metal"
			b.emblem(at + Vector3(2.0, 4.4, 0), 0.17, Color("#f2c84a"))
			b.emblem(at + Vector3(2.0, 2.3, 0.45), 0.2, Color("#f2c84a"))
		"throne":
			b.tex = "metal"
			var gold := Color("#d8a83a")
			_masonry(b, at + Vector3(0, 0.07, 0), Vector3(1.6, 0.14, 1.4), stone, 0.14)
			_masonry(b, at + Vector3(0, 0.2, -0.05), Vector3(1.25, 0.12, 1.05), stone.lightened(0.1), 0.12)
			b.tex = "metal"
			b.box(at + Vector3(0, 0.56, -0.05), Vector3(0.66, 0.1, 0.6), gold)
			b.tex = "cloth"
			b.box(at + Vector3(0, 0.64, -0.03), Vector3(0.56, 0.07, 0.5), Color("#7a1f2a"))
			b.box(at + Vector3(0, 1.12, -0.3), Vector3(0.5, 0.86, 0.05), Color("#7a1f2a"))
			b.tex = "metal"
			b.box(at + Vector3(0, 1.2, -0.37), Vector3(0.68, 1.28, 0.08), gold.darkened(0.15))
			for x in [-0.34, 0.34]:
				for z in [-0.32, 0.22]:
					b.rod(at + Vector3(x, 0.26, z), at + Vector3(x, 0.56, z), 0.05, 0.04, 8, gold.darkened(0.2))
				b.rod(at + Vector3(x, 0.56, -0.34), at + Vector3(x, 1.9, -0.37), 0.05, 0.04, 8, gold)
				b.blob(at + Vector3(x, 1.97, -0.37), Vector3(0.07, 0.09, 0.07), gold.lightened(0.15), 8, 0.0)
				b.rod(at + Vector3(x, 0.83, -0.32), at + Vector3(x, 0.83, 0.26), 0.045, 0.045, 8, gold)
				b.rod(at + Vector3(x, 0.6, 0.2), at + Vector3(x, 0.83, 0.22), 0.028, 0.028, 6, gold)
				b.blob(at + Vector3(x, 0.83, 0.28), Vector3(0.06, 0.06, 0.06), gold.lightened(0.15), 8, 0.0)
			b.emblem(at + Vector3(0, 1.9, -0.33), 0.2, gold.lightened(0.15))
		"pylon":
			var sand := Color("#d8c090")
			var c := at + Vector3(0.5, 0, 0)
			b.tex = "brick"
			b.frustum(c, 1.3, 1.24, 0.16, 4, sand.darkened(0.18), PI / 4.0, 0.55)
			b.frustum(c + Vector3(0, 0.16, 0), 1.23, 0.88, 2.84, 4, sand, PI / 4.0, 0.55)
			b.frustum(c + Vector3(0, 3.0, 0), 0.94, 0.94, 0.07, 4, sand.darkened(0.2), PI / 4.0, 0.55)
			b.frustum(c + Vector3(0, 3.07, 0), 0.9, 1.08, 0.2, 4, sand.lightened(0.1), PI / 4.0, 0.55)
			b.tex = "grain"
			# the face leans back as it rises, and its reliefs with it
			var face := func(y: float) -> float: return lerpf(0.482, 0.345, (y - 0.16) / 2.84) + 0.008
			for i in 12:
				var y := 0.5 + i * 0.19
				b.box(c + Vector3(-0.4, y, face.call(y)), Vector3(0.09 + 0.05 * (i % 3), 0.11, 0.012), sand.darkened(0.4))
				b.box(c + Vector3(0.4, y, face.call(y)), Vector3(0.09 + 0.05 * ((i + 1) % 3), 0.11, 0.012), sand.darkened(0.4))
			for i in 9:
				var y := 0.75 + i * 0.18
				b.box(c + Vector3(0, y, face.call(y)), Vector3(0.17, 0.17, 0.014), [Color("#f2c84a"), Color("#f2c84a"), Color("#2257b8")][i % 3])
		"obelisk_tall":
			var sand := Color("#d8c090")
			_masonry(b, at + Vector3(0, 0.08, 0), Vector3(0.96, 0.16, 0.96), stone, 0.16)
			b.tex = "brick"
			b.box(at + Vector3(0, 0.25, 0), Vector3(0.7, 0.18, 0.7), stone.lightened(0.15))
			b.frustum(at + Vector3(0, 0.34, 0), 0.34, 0.2, 3.16, 4, sand, PI / 4.0)
			b.tex = "metal"
			b.frustum(at + Vector3(0, 3.5, 0), 0.2, 0.0, 0.35, 4, Color("#f2c84a"), PI / 4.0)
			b.tex = "grain"
			for i in 13:
				var y := 0.62 + i * 0.21
				var half := lerpf(0.34, 0.2, (y - 0.34) / 3.16) * 0.7071 + 0.004
				for k in [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, -1)]:
					var wide := Vector3(absf(k.z), 0, absf(k.x))
					b.box(at + k * half + Vector3(0, y, 0), wide * (0.07 + 0.035 * ((i + int(k.x)) % 3)) + k.abs() * 0.01 + Vector3(0, 0.1, 0), sand.darkened(0.45))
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

## Loose leaves standing out around a clump, so its outline is ragged.
static func _leaves(b: Builder, centre: Vector3, radius: Vector3, color: Color, count: int, size: float, turn: float) -> void:
	for i in count:
		var y := 1.0 - 1.8 * (i + 0.5) / count
		var r := sqrt(maxf(1.0 - y * y, 0.0))
		var a := turn + i * 2.39996
		var out := Vector3(cos(a) * r, y, sin(a) * r)
		var at := centre + out * radius
		var side := out.cross(Vector3.UP).normalized() * size * 0.55
		var tip := at + out * size + Vector3(0, -size * 0.45, 0)
		var tone := color.lightened(0.1 * (i % 3) - 0.04)
		b.tri(at - side, at + side, tip, tone, centre)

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
		b.blob(end + Vector3(0, 0.08 * s, 0), Vector3(0.36, 0.27, 0.36) * s, leaf.lightened(0.07 * i - 0.07), 7, 0.24)
		_leaves(b, end + Vector3(0, 0.08 * s, 0), Vector3(0.36, 0.27, 0.36) * s, leaf.lightened(0.07 * i - 0.05), 16, 0.15 * s, turn + i)
	b.tex = "leaf"
	b.blob(fork + Vector3(0, 0.56 * s * high, 0), Vector3(0.48, 0.39 * high, 0.48) * s, leaf.lightened(0.05), 8, 0.22)
	_leaves(b, fork + Vector3(0, 0.56 * s * high, 0), Vector3(0.48, 0.39 * high, 0.48) * s, leaf.lightened(0.08), 24, 0.17 * s, turn)
	# bark ridges up the trunk
	b.tex = "plank"
	for i in 4:
		var a := turn + TAU * i / 4.0 + 0.9
		var out := Vector3(cos(a), 0, sin(a))
		b.rod(at + out * 0.165 * s, knee + out * 0.115 * s, 0.025 * s, 0.015 * s, 3, trunk.darkened(0.2))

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
		"star_crystal":
			b.smooth = false
			b.tex = "metal"
			b.frustum(at, 0.26 * s, 0.12 * s, 0.18 * s, 7, Color("#8a84b0"))
			for i in 4:
				var off := Vector3(cos(turn + i * 1.7), 0, sin(turn + i * 1.7)) * (0.0 if i == 0 else 0.2 * s)
				var high := (1.2 if i == 0 else 0.55) * s
				b.rod(at + off, at + off * 1.7 + Vector3(0, high, 0), 0.1 * s if i == 0 else 0.06 * s, 0.075 * s if i == 0 else 0.045 * s, 6, color.lightened(0.07 * i))
				b.rod(at + off * 1.7 + Vector3(0, high, 0), at + off * 1.9 + Vector3(0, high + 0.22 * s, 0), 0.075 * s if i == 0 else 0.045 * s, 0.002, 6, Color("#e8f0ff"))
		"cog_pillar":
			b.smooth = false
			b.tex = "metal"
			b.frustum(at, 0.22 * s, 0.18 * s, 0.14, 10, color.darkened(0.3))
			b.frustum(at + Vector3(0, 0.14, 0), 0.12 * s, 0.12 * s, 1.25 * s, 10, color.darkened(0.15))
			for i in 3:
				_gear(b, at + Vector3(0, (0.4 + i * 0.36) * s, 0), (0.42 - i * 0.07) * s, 0.07, 12, color.lightened(0.08 * i), Vector3.UP, false)
			b.frustum(at + Vector3(0, 1.39 * s, 0), 0.16 * s, 0.05 * s, 0.14 * s, 10, Color("#d8a83a"))
		"snow_pine":
			_fir(b, at, s, turn, color, trunk)
			b.tex = "snow"
			for tier in 4:
				var r := (0.74 - tier * 0.14) * s
				var y := (0.44 + tier * 0.37) * s
				var top := at + Vector3(0, y + 0.565 * s, 0)
				for i in 6:
					var a := turn + TAU * i / 6.0 + tier * 0.26
					var b1 := a + TAU / 9.0
					b.tri(top, at + Vector3(cos(a) * r * 0.66, y + 0.2 * s, sin(a) * r * 0.66), at + Vector3(cos(b1) * r * 0.56, y + 0.25 * s, sin(b1) * r * 0.56), Color("#e8eef4"), at + Vector3(0, y, 0))
		"palm":
			b.tex = "plank"
			var out_lean := Vector3(cos(turn), 0, sin(turn))
			var trunk_at := func(t: float) -> Vector3: return at + out_lean * t * t * 0.42 * s + Vector3(0, t * 1.75 * s, 0)
			# ringed segments, each flaring at its lip
			for i in 9:
				var r := (0.135 - i * 0.008) * s
				b.rod(trunk_at.call(i / 9.0), trunk_at.call((i + 1.05) / 9.0), r * 0.86, r * 1.06, 8, Color("#8a6a40").darkened(0.08 * (i % 2)))
			var top: Vector3 = trunk_at.call(1.0)
			b.tex = "leaf"
			for i in 9:
				var a := turn + TAU * i / 9.0
				var out := Vector3(cos(a), 0, sin(a))
				var side := Vector3(-sin(a), 0, cos(a))
				var rise := 0.42 if i % 2 else 0.2
				var spine: Array[Vector3] = []
				for k in 6:
					var t := k / 5.0
					spine.append(top + out * t * 1.1 * s + Vector3(0, (rise * sin(t * PI) - 0.34 * t * t) * s, 0))
				for k in 5:
					var tone := color.lightened(0.06 * (i % 3) - 0.04 * (k % 2))
					b.rod(spine[k], spine[k + 1], 0.014 * s, 0.009 * s, 3, color.darkened(0.25))
					var wide := 0.25 * s * (1.0 - k / 6.0)
					for flank in [-1.0, 1.0]:
						var tip: Vector3 = spine[k] + (spine[k + 1] - spine[k]) * 1.25 + side * flank * wide - Vector3(0, 0.07 * s, 0)
						b.tri(spine[k], spine[k + 1], tip, tone, spine[k] + Vector3(0, -1, 0))
			for i in 4:
				var a := turn + TAU * i / 4.0
				b.blob(top + Vector3(cos(a) * 0.09, -0.08, sin(a) * 0.09) * s, Vector3(0.065, 0.075, 0.065) * s, Color("#8a5a20"), 7, 0.05)
		"dead_tree":
			b.tex = "plank"
			var knee := at + Vector3(cos(turn) * 0.1, 0.62, sin(turn) * 0.1) * s
			var crown := at + Vector3(-cos(turn) * 0.04, 1.2, -sin(turn) * 0.04) * s
			b.rod(at, knee, 0.17 * s, 0.11 * s, 7, color)
			b.rod(knee, crown, 0.11 * s, 0.06 * s, 6, color.lightened(0.04))
			for i in 3:
				var a := turn + TAU * i / 3.0
				var out := Vector3(cos(a), 0, sin(a))
				b.rod(at + Vector3(0, 0.18 * s, 0), at + out * 0.38 * s, 0.075 * s, 0.01, 4, color.darkened(0.15))
				# crooked boughs that split and split again
				var from := knee.lerp(crown, i * 0.45)
				var elbow := from + (out * 0.3 + Vector3(0, 0.18, 0)) * s
				var end := elbow + (out * 0.18 + Vector3(-out.z * 0.12, 0.3, out.x * 0.12)) * s
				b.rod(from, elbow, 0.052 * s, 0.032 * s, 5, color)
				b.rod(elbow, end, 0.032 * s, 0.004, 4, color.darkened(0.08))
				b.rod(elbow, elbow + (out * 0.28 - Vector3(out.z * 0.16, -0.06, -out.x * 0.16)) * s, 0.024 * s, 0.003, 4, color.darkened(0.12))
				b.rod(end.lerp(elbow, 0.5), end.lerp(elbow, 0.5) + (Vector3(out.z, 0.9, -out.x) * 0.16) * s, 0.014 * s, 0.002, 3, color)
		"black_spire":
			b.smooth = false
			b.tex = "rock"
			for shard in [[Vector3.ZERO, 0.3, 1.5], [Vector3(0.24, 0, 0.1), 0.17, 0.85], [Vector3(-0.2, 0, 0.17), 0.14, 0.6], [Vector3(-0.08, 0, -0.24), 0.12, 0.45]]:
				var base: Vector3 = at + (shard[0] as Vector3).rotated(Vector3.UP, turn) * s
				var r: float = shard[1] * s
				var h: float = shard[2] * s
				b.frustum(base, r, r * 0.62, h * 0.5, 5, color, turn + r * 9.0)
				b.frustum(base + Vector3(0, h * 0.5, 0), r * 0.62, r * 0.34, h * 0.32, 5, color.lightened(0.06), turn + r * 9.0 + 0.5)
				b.frustum(base + Vector3(0, h * 0.82, 0), r * 0.34, 0.0, h * 0.34, 5, Color("#6a1c30"), turn + r * 9.0 + 1.0)
			for i in 5:
				b.blob(at + Vector3(cos(turn + i * 1.3) * 0.4, 0.04, sin(turn + i * 1.3) * 0.4) * s, Vector3(0.09, 0.05, 0.08) * s, color.lightened(0.08), 5, 0.4)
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
			for i in (9 if kind == "reeds" else 8):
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
				var heart := at + off + Vector3(0, 0.145, 0)
				for k in 5:
					var a := turn + TAU * k / 5.0
					var next := a + TAU / 7.0
					b.tri(heart, heart + Vector3(cos(a) * 0.055, 0.02, sin(a) * 0.055), heart + Vector3(cos(next) * 0.055, 0.02, sin(next) * 0.055), petal, up)
				b.box(heart + Vector3(0, 0.012, 0), Vector3(0.024, 0.016, 0.024), Color("#e8a020"))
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
				b.blob(at + Vector3(0, 0.16, 0), Vector3(0.25, 0.2, 0.25), Color("#3f8a3a"))
				_leaves(b, at + Vector3(0, 0.16, 0), Vector3(0.25, 0.2, 0.25), Color("#4a9a42"), 18, 0.11, turn)
			b.smooth = false
		"frost_tuft":
			for i in 6:
				var off := Vector3(rng.randf_range(-0.14, 0.14), 0, rng.randf_range(-0.14, 0.14))
				blade.call(off, rng.randf_range(0.1, 0.22), off * 0.5, Color("#aab8b0").lightened(rng.randf() * 0.3))
		"ice":
			b.tex = "metal"
			for i in 3:
				var off := Vector3(rng.randf_range(-0.18, 0.18), 0, rng.randf_range(-0.18, 0.18))
				var lean := Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(0.14, 0.34), rng.randf_range(-0.08, 0.08))
				b.rod(at + off, at + off + lean, 0.05, 0.002, 5, Color("#bfe8f8"))
		"star_shard":
			b.tex = "metal"
			var lean := Vector3(rng.randf_range(-0.06, 0.06), rng.randf_range(0.1, 0.22), rng.randf_range(-0.06, 0.06))
			b.rod(at, at + lean, 0.035, 0.002, 4, Color("#bcd4ff"))
		"cog":
			b.tex = "metal"
			_gear(b, at + Vector3(0, 0.02, 0), rng.randf_range(0.08, 0.2), 0.035, 9, Color("#9a7a42").darkened(rng.randf() * 0.3), Vector3.UP, rng.randf() < 0.6)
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

## What is left when a tree has been felled.
static func stump(b: Builder, at: Vector3) -> void:
	var was := b.tex
	b.tex = "plank"
	b.frustum(at, 0.26, 0.2, 0.28, 8, Color("#6a4a2a"))
	b.frustum(at + Vector3(0, 0.28, 0), 0.19, 0.19, 0.02, 8, Color("#c8a468"))
	b.tex = was

## Crossed logs with flames standing out of them; the flames are a part apart,
## so that they can be made to flicker.
static func campfire() -> Node3D:
	var root := Node3D.new()
	var b := Builder.new()
	b.tex = "plank"
	for i in 4:
		var a := PI * i / 4.0
		b.rod(Vector3(cos(a) * 0.34, 0.07, sin(a) * 0.34), Vector3(-cos(a) * 0.34, 0.1, -sin(a) * 0.34), 0.07, 0.07, 5, Color("#5a3a1e"))
	root.add_child(b.node())
	var f := Builder.new()
	f.tex = "grain"
	f.frustum(Vector3(0, 0.08, 0), 0.22, 0.0, 0.62, 5, Color("#ff7a1a"))
	f.frustum(Vector3(0.1, 0.08, 0.05), 0.12, 0.0, 0.42, 4, Color("#ffb020"))
	f.frustum(Vector3(-0.08, 0.08, -0.07), 0.1, 0.0, 0.34, 4, Color("#ffe860"))
	var flame := f.node()
	flame.name = "flame"
	var glow := flame.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in flame.mesh.get_surface_count():
		flame.mesh.surface_set_material(i, glow)
	root.add_child(flame)
	return root

static func loot(item_id: String) -> MeshInstance3D:
	var b := Builder.new()
	var color := Color(DB.item(item_id).color)
	b.frustum(Vector3(0, 0.02, 0), 0.17, 0.03, 0.2, 4, color)
	b.box(Vector3(0.16, 0.05, 0.08), Vector3(0.1, 0.1, 0.1), color.darkened(0.2))
	return b.node()
