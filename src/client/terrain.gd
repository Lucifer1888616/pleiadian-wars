class_name Terrain
extends RefCounted
## The ground of one region: rolling where nothing stands on it, colours blended
## corner to corner, hills around the edge, and tufts and flowers underfoot.
## Heights are only for show; the game itself is played on a flat grid.

const MARGIN := 7  # tiles of hillside drawn beyond the playable edge
const WATER_LEVEL := -0.16
## amplitude of the rolling, tile texture, decoration kind
const THEMES := {
	"greenriver": [0.55, "grass", "meadow"], "sanctuary": [0.3, "grass", "meadow"], "aurelheim": [0.7, "grass", "northern"],
	"nefershal": [0.45, "sand", "desert"], "abbey": [0.08, "rock", "rubble"], "veil": [0.35, "grain", "glow"],
	"hermitage": [0.8, "grass", "northern"], "marches": [0.6, "dirt", "blight"], "ironvale": [0.5, "dirt", "rubble"],
	"cube_temple": [0.05, "rock", "rubble"],
}

var map: GameMap
var theme: Array
var _heights := {}  # corner -> height
var _noise := FastNoiseLite.new()
var _flat := {}  # tiles that must stay level

func _init(region: GameMap) -> void:
	map = region
	theme = THEMES.get(map.id, [0.4, "grass", "meadow"])
	_noise.seed = int(map.def.seed)
	_noise.frequency = 0.085
	for set_of in [map.walls, map.path_tiles]:
		for t in set_of:
			_flat[t] = true
	for obj in map.objects:
		_flat[obj.pos] = true
	for s in map.structures:
		var area: Vector2i = GameMap.STRUCTURES[s.type]
		var origin: Vector2i = s.pos - (area - Vector2i.ONE) / 2
		for x in range(-1, area.x + 1):
			for y in range(-1, area.y + 1):
				_flat[origin + Vector2i(x, y)] = true

func _inside(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < map.size.x and t.y < map.size.y

## Height of the corner shared by tiles (x-1..x, y-1..y).
func corner(c: Vector2i) -> float:
	if _heights.has(c):
		return _heights[c]
	var h: float = _noise.get_noise_2d(c.x, c.y) * theme[0] * 1.8
	var wet := false
	var level := false
	for d in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
		var t: Vector2i = c + d
		wet = wet or map.water.has(t)
		level = level or _flat.has(t)
	# How far beyond the playable area: the land rises to close off the view.
	var out := maxf(maxf(1.0 - c.x, c.x - (map.size.x - 1.0)), maxf(1.0 - c.y, c.y - (map.size.y - 1.0)))
	if wet:
		h = WATER_LEVEL - 0.14
	elif level:
		h *= 0.15
	if out > 0.0 and not wet:
		h += minf(out, 4.0) * 0.55 + _noise.get_noise_2d(c.x * 3.0, c.y * 3.0) * 0.8
	_heights[c] = h
	return h

## Height under a point in world units.
func height(x: float, z: float) -> float:
	var c := Vector2i(floori(x), floori(z))
	var tx := x - c.x
	var tz := z - c.y
	return lerpf(lerpf(corner(c), corner(c + Vector2i(1, 0)), tx), lerpf(corner(c + Vector2i(0, 1)), corner(c + Vector2i(1, 1)), tx), tz)

func on_ground(t: Vector2i) -> Vector3:
	var x := t.x + 0.5
	var z := t.y + 0.5
	# Bridges carry you over the water.
	return Vector3(x, 0.02 if map.path_tiles.has(t) else height(x, z), z)

func _tile_colour(t: Vector2i) -> Color:
	var rng := hash(t) % 1000 / 1000.0
	var ground: Array = map.def.ground
	var base := Color(ground[hash(t * 7) % ground.size()])
	# Broad patches of lighter and darker ground.
	var patch := _noise.get_noise_2d(t.x * 2.3 + 40.0, t.y * 2.3)
	base = base.lightened(patch * 0.22) if patch > 0.0 else base.darkened(-patch * 0.28)
	if map.path_tiles.has(t):
		base = Color(map.def.path).darkened(rng * 0.1)
	if map.water.has(t):
		base = Color("#6a5a40")  # the river bed
	for d in GameMap.DIRS:
		if map.water.has(t + d) and not map.water.has(t) and not map.path_tiles.has(t):
			base = base.lerp(Color("#a8946a"), 0.45)  # a sandy bank
			break
	if map.in_pvp(t):
		base = base.lerp(Color("#8c2f3f"), 0.3)
	return base

func _corner_colour(c: Vector2i) -> Color:
	var sum := Color(0, 0, 0)
	for d in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
		sum += _tile_colour(c + d)
	return sum / 4.0

func _corner_normal(c: Vector2i) -> Vector3:
	return Vector3(corner(c + Vector2i(-1, 0)) - corner(c + Vector2i(1, 0)), 2.0, corner(c + Vector2i(0, -1)) - corner(c + Vector2i(0, 1))).normalized()

func _quad(surfaces: Dictionary, colours: Dictionary, t: Vector2i, kind: String, level: bool) -> void:
	if not surfaces.has(kind):
		surfaces[kind] = SurfaceTool.new()
		surfaces[kind].begin(Mesh.PRIMITIVE_TRIANGLES)
	var st: SurfaceTool = surfaces[kind]
	var corners := [t, t + Vector2i(1, 0), t + Vector2i(1, 1), t + Vector2i(0, 1)]
	# Alternate the diagonal so slopes don't comb in one direction.
	for i in ([0, 1, 2, 0, 2, 3] if (t.x + t.y) % 2 == 0 else [0, 1, 3, 1, 2, 3]):
		var c: Vector2i = corners[i]
		if not colours.has(c):
			colours[c] = _corner_colour(c)
		st.set_color(colours[c])
		st.set_normal(_corner_normal(c))
		st.add_vertex(Vector3(c.x, 0.0 if level else corner(c), c.y))

## The ground mesh: one surface per texture.
func build() -> MeshInstance3D:
	var surfaces := {}
	var colours := {}
	for x in range(-MARGIN, map.size.x + MARGIN):
		for y in range(-MARGIN, map.size.y + MARGIN):
			var t := Vector2i(x, y)
			var kind: String = theme[1]
			if map.path_tiles.has(t):
				kind = "plank" if _beside_water(t) else ("dirt" if map.id in ["greenriver", "hermitage", "nefershal", "ironvale"] else "cobble")
			elif map.water.has(t):
				kind = "sand"
			_quad(surfaces, colours, t, kind, kind == "plank")
			if kind == "plank":
				# Earth under the deck, so no sky shows at the bank.
				_quad(surfaces, colours, t, "sand", false)
	var mesh := ArrayMesh.new()
	for kind in surfaces:
		surfaces[kind].commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, Textures.material(kind))
	var node := MeshInstance3D.new()
	node.mesh = mesh
	return node

func _beside_water(t: Vector2i) -> bool:
	return map.water.has(t + Vector2i.LEFT) or map.water.has(t + Vector2i.RIGHT) or map.water.has(t + Vector2i.UP) or map.water.has(t + Vector2i.DOWN)

## One rippling sheet over every water tile; scrolled by the world view.
func water() -> MeshInstance3D:
	if map.water.is_empty():
		return null
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var under: Dictionary = map.water.duplicate()
	for t in map.path_tiles:
		if _beside_water(t):
			under[t] = true
	for t in under:
		for i in [0, 1, 2, 0, 2, 3]:
			var c: Vector2i = t + [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)][i]
			st.set_color(Color("#4a86b8").darkened(0.1 if hash(c) % 3 == 0 else 0.0))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(c.x, WATER_LEVEL, c.y))
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	var material: StandardMaterial3D = Textures.material("water").duplicate()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(1, 1, 1, 0.86)
	node.material_override = material
	return node

## Small things underfoot. They never block: the game does not know them.
## `patch` hands out the builder for a spot: big things, or small litter.
func decorate(patch: Callable) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(map.def.seed) + 5
	var taken := {}
	for obj in map.objects:
		taken[obj.pos] = true
	for x in range(-MARGIN + 1, map.size.x + MARGIN - 1):
		for y in range(-MARGIN + 1, map.size.y + MARGIN - 1):
			var t := Vector2i(x, y)
			if map.water.has(t) or map.path_tiles.has(t) or map.walls.has(t) or taken.has(t) or (_inside(t) and map.blocked.has(t)):
				continue
			var roll := rng.randf()
			var at := Vector3(x + rng.randf_range(0.15, 0.85), 0, y + rng.randf_range(0.15, 0.85))
			at.y = height(at.x, at.z)
			var outside := not _inside(t) or x == 0 or y == 0 or x == map.size.x - 1 or y == map.size.y - 1
			if outside:
				# Woods, dunes or crags close off the horizon.
				if roll < 0.3:
					Models.prop(patch.call(at, true), map.def.prop, at, Color(map.def.prop_color).darkened(0.1), rng)
				continue
			var b: Models.Builder = patch.call(at, false)
			var near_water := false
			for d in GameMap.DIRS:
				near_water = near_water or map.water.has(t + d)
			if near_water and roll < 0.5:
				Models.decoration(b, "reeds", at, rng)
				continue
			match theme[2]:
				"meadow":
					if roll < 0.16:
						Models.decoration(b, "tuft", at, rng)
					elif roll < 0.2:
						Models.decoration(b, "flower", at, rng)
					elif roll < 0.215:
						Models.decoration(b, "pebbles", at, rng)
					elif roll < 0.222:
						Models.decoration(b, "bush", at, rng)
				"northern":
					if roll < 0.14:
						Models.decoration(b, "tuft", at, rng)
					elif roll < 0.16:
						Models.decoration(b, "fern", at, rng)
					elif roll < 0.18:
						Models.decoration(b, "pebbles", at, rng)
					elif roll < 0.186:
						Models.decoration(b, "mushroom", at, rng)
				"desert":
					if roll < 0.035:
						Models.decoration(b, "dry_tuft", at, rng)
					elif roll < 0.06:
						Models.decoration(b, "pebbles", at, rng)
				"blight":
					if roll < 0.05:
						Models.decoration(b, "dry_tuft", at, rng)
					elif roll < 0.075:
						Models.decoration(b, "pebbles", at, rng)
					elif roll < 0.085:
						Models.decoration(b, "bone", at, rng)
				"rubble":
					if roll < 0.06:
						Models.decoration(b, "pebbles", at, rng)
				"glow":
					if roll < 0.05:
						Models.decoration(b, "glowcap", at, rng)
