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
	"cube_temple": [0.05, "rock", "rubble"], "depths": [0.0, "plate", "scrap"], "frontier": [0.0, "marble", "stardust"], "frostpeak": [1.3, "snow", "frost"], "tower": [0.0, "marble", "scrap"], "seven_bridges": [0.3, "grass", "northern"], "citadel": [0.0, "rock", "blight"], "anchorage": [0.0, "plate", "stardust"], "temple_time": [0.0, "marble", "stardust"], "pale": [0.7, "snow", "frost"], "world": [0.75, "grass", "meadow"],
	"eastwold": [0.6, "grass", "northern"], "downs": [1.0, "grass", "rubble"], "marrowfen": [0.2, "grass", "blight"],
	"goldmere": [0.25, "grass", "meadow"], "blackmoor": [0.7, "dirt", "blight"], "highcrown": [0.4, "grass", "meadow"],
	"delve_mine": [0.0, "rock", "rubble"], "glowcave": [0.05, "rock", "glow"], "sunken_crypt": [0.0, "cobble", "rubble"],
	"bandit_hold": [0.0, "plank", "rubble"], "highcrown_keep": [0.0, "marble", ""], "artificers_hall": [0.0, "plank", ""], "undercity": [0.0, "cobble", "rubble"],
	"tide": [0.3, "sand", "meadow"], "lantern": [0.6, "grass", "frost"], "ember": [0.8, "dirt", "blight"], "oru": [0.5, "sand", "desert"],
}

var map: GameMap
var _amps := {}
var _buckets := {}  # "kind:chunk" -> tiles, so a patch finds its own quickly
var _heights := {}  # corner -> height
var _noise := FastNoiseLite.new()
var _flat := {}  # tiles that must stay level
var _calm := {}  # tiles under crags, which only rise smoothly

func _init(region: GameMap) -> void:
	map = region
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
		# Under a crag the ground is calmed but still rises to meet it; under a
		# building it is made level.
		var into: Dictionary = _calm if RAISED.has(s.type) else _flat
		for x in range(-1, area.x + 1):
			for y in range(-1, area.y + 1):
				into[origin + Vector2i(x, y)] = true

func theme_at(t: Vector2i) -> Array:
	var region := map.area_at(t, 6)
	# Newer lands say for themselves how they lie.
	var own: Dictionary = map.def if region == "" else map.def.areas[region]
	if own.has("relief"):
		return own.relief
	return THEMES.get(map.id if region == "" else region, [0.4, "grass", "meadow"])

## How hilly it is here, averaged so that regions meet without steps.
func _amplitude(c: Vector2i) -> float:
	var cell := Vector2i(floori(c.x / 4.0), floori(c.y / 4.0))
	if not _amps.has(cell):
		var sum := 0.0
		for d in [Vector2i(0, 0), Vector2i(-6, 0), Vector2i(6, 0), Vector2i(0, -6), Vector2i(0, 6)]:
			sum += theme_at(cell * 4 + d)[0]
		_amps[cell] = sum / 5.0
	return _amps[cell]

func _inside(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < map.size.x and t.y < map.size.y

const RAISED := {"mountain": [11.0, 2.6], "volcano": [13.0, 3.2], "hill": [7.0, 0.9], "ashhill": [7.0, 0.9]}  # reach, height
var _heaps := {}  # square of 16 -> [[at, reach, height]] that lift it

## How far the land itself is heaved up by the crags standing near.
func _uplift(c: Vector2i) -> float:
	if _heaps.is_empty():
		_heaps[Vector2i(-999, -999)] = []
		for s in map.structures:
			if not RAISED.has(s.type):
				continue
			var shape: Array = RAISED[s.type]
			var square := Vector2i(floori(s.pos.x / 16.0), floori(s.pos.y / 16.0))
			for x in range(-1, 2):
				for y in range(-1, 2):
					_heaps.get_or_add(square + Vector2i(x, y), []).append([Vector2(s.pos) + Vector2(0.5, 0.5), shape[0], shape[1]])
	var rise := 0.0
	for heap in _heaps.get(Vector2i(floori(c.x / 16.0), floori(c.y / 16.0)), []):
		var near: float = 1.0 - Vector2(c).distance_to(heap[0]) / heap[1]
		if near > 0.0:
			rise = maxf(rise, heap[2] * smoothstep(0.0, 1.0, near))
	return rise

## Height of the corner shared by tiles (x-1..x, y-1..y).
func corner(c: Vector2i) -> float:
	if _heights.has(c):
		return _heights[c]
	var h: float = _noise.get_noise_2d(c.x, c.y) * _amplitude(c) * 1.8
	var wet := false
	var level := false
	# Near a range the land stops heaving in mounds of its own, which would
	# bury the crags, and slopes gently up to them instead.
	var lift := _uplift(c)
	var rise := lift * 0.35
	h *= 1.0 - 0.8 * clampf(lift / 1.2, 0.0, 1.0)
	var calm := false
	for d in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
		calm = calm or _calm.has(c + d)
		var t: Vector2i = c + d
		wet = wet or map.water.has(t)
		level = level or _flat.has(t)
	# How far beyond the playable area: the land rises to close off the view.
	var out := maxf(maxf(1.0 - c.x, c.x - (map.size.x - 1.0)), maxf(1.0 - c.y, c.y - (map.size.y - 1.0)))
	if map.sea and out > -1.0:
		wet = true
	if wet:
		h = WATER_LEVEL - 0.14
	elif level:
		h = (h + rise) * 0.15
	elif calm:
		h = h * 0.15 + rise
	else:
		h += rise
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
	# Bridges carry you over the water; a road up a slope climbs with it.
	return Vector3(x, maxf(height(x, z), 0.02) if map.path_tiles.has(t) else height(x, z), z)

## Where a building's foot goes: the lowest ground under it, so that no corner
## hangs in the air on a slope.
func footing(at: Vector2i, size: Vector2i) -> Vector3:
	var origin := at - (size - Vector2i.ONE) / 2
	var low := height(at.x + 0.5, at.y + 0.5)
	for x in [origin.x, origin.x + size.x]:
		for y in [origin.y, origin.y + size.y]:
			low = minf(low, height(x, y))
	return Vector3(at.x + 0.5, low, at.y + 0.5)

func _tile_colour(t: Vector2i) -> Color:
	var rng := hash(t) % 1000 / 1000.0
	# A ragged border between one region's earth and the next.
	var ragged := t + Vector2i(hash(t) % 7 - 3, hash(t * 3) % 7 - 3)
	var style := map.ground_at_spot(ragged)
	var ground: Array = style.ground
	var base := Color(ground[hash(t * 7) % ground.size()])
	# Broad patches of lighter and darker ground.
	var patch := _noise.get_noise_2d(t.x * 2.3 + 40.0, t.y * 2.3)
	base = base.lightened(patch * 0.12) if patch > 0.0 else base.darkened(-patch * 0.14)
	if map.path_tiles.has(t):
		base = Color(map.style_at(t).path).darkened(rng * 0.1)
	if map.water.has(t):
		base = Color("#6a5a40")  # the river bed
	for d in GameMap.DIRS:
		if map.water.has(t + d) and not map.water.has(t) and not map.path_tiles.has(t):
			base = base.lerp(Color("#a8946a"), 0.45)  # a sandy bank
			break
	# Beaches: sand runs a little way up from the sea.
	if map.sea and not map.water.has(t) and not map.path_tiles.has(t):
		for reach in [2, 3]:
			if [Vector2i(reach, 0), Vector2i(-reach, 0), Vector2i(0, reach), Vector2i(0, -reach)].any(func(d): return map.water.has(t + d)):
				base = base.lerp(Color("#d8c48c"), 0.75 if reach == 2 else 0.4)
				break
	if map.in_pvp(t):
		base = base.lerp(Color("#8c2f3f"), 0.3)
	return Style.ground(Style.vivid(base), Vector3(t.x, 0, t.y))

# Each of these is asked for many times while a square is built: once is enough.
var _painted := {}  # tile -> colour
var _asides := {}  # corner -> shore_shift

func _colour_of(t: Vector2i) -> Color:
	if not _painted.has(t):
		_painted[t] = _tile_colour(t)
	return _painted[t]

func _aside(c: Vector2i) -> Vector2:
	if not _asides.has(c):
		_asides[c] = shore_shift(c)
	return _asides[c]

func _corner_colour(c: Vector2i) -> Color:
	var sum := Color(0, 0, 0)
	for d in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
		sum += _colour_of(c + d)
	return sum / 4.0

func _corner_normal(c: Vector2i) -> Vector3:
	return Vector3(corner(c + Vector2i(-1, 0)) - corner(c + Vector2i(1, 0)), 2.0, corner(c + Vector2i(0, -1)) - corner(c + Vector2i(0, 1))).normalized()

## How far a corner on the edge of water or road is drawn aside. A stair of
## whole tiles becomes a straight slant, a square corner is eased, and a straight
## edge stays put. Only the drawing moves: the game still counts in whole tiles.
func shore_shift(c: Vector2i) -> Vector2:
	var tiles := [c + Vector2i(-1, -1), c + Vector2i(0, -1), c + Vector2i(-1, 0), c]
	var road: Array = tiles.map(func(t): return map.path_tiles.has(t))
	var inside: Array = tiles.map(func(t): return map.water.has(t))
	if road.any(func(r): return r):
		# Jetties and bridges are built square.
		if inside.any(func(w): return w) or tiles.any(func(t): return map.path_tiles.has(t) and _beside_water(t)):
			return Vector2.ZERO
		inside = road
	var ways: Array[Vector2] = []
	if inside[1] != inside[3]:
		ways.append(Vector2.RIGHT)
	if inside[0] != inside[2]:
		ways.append(Vector2.LEFT)
	if inside[2] != inside[3]:
		ways.append(Vector2.DOWN)
	if inside[0] != inside[1]:
		ways.append(Vector2.UP)
	return (ways[0] + ways[1]) * 0.25 if ways.size() == 2 else Vector2.ZERO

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
		# Mostly each tile's own colour, so the ground reads as a patchwork.
		st.set_color(colours[c].lerp(_colour_of(t), Style.PATCHWORK))
		st.set_normal(_corner_normal(c))
		var aside := _aside(c)
		st.add_vertex(Vector3(c.x + aside.x, 0.0 if level else corner(c), c.y + aside.y))

## Nothing is here: beyond the edge of an island, or past the map of the sky.
func open_sky(t: Vector2i) -> bool:
	return map.def.has("islands") and (map.void_tiles.has(t) or not _inside(t))

## The ground of a rectangle of tiles: one surface per texture.
func build(rect: Rect2i) -> MeshInstance3D:
	var surfaces := {}
	var colours := {}
	_painted.clear()  # the look may have been changed since
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			var t := Vector2i(x, y)
			if open_sky(t):
				continue
			var kind: String = theme_at(t)[1]
			if map.path_tiles.has(t):
				var region := map.area_at(t, 6)
				var earthen := map.id == "world" and region in ["", "greenriver", "hermitage", "nefershal", "ironvale"]
				kind = "plank" if _beside_water(t) else ("dirt" if earthen else "cobble")
			elif map.water.has(t):
				kind = "sand"
			_quad(surfaces, colours, t, kind, kind == "plank")
			if kind == "plank":
				# Earth under the deck, so no sky shows at the bank.
				_quad(surfaces, colours, t, "sand", false)
	if surfaces.is_empty():
		return null
	var mesh := ArrayMesh.new()
	for kind in surfaces:
		surfaces[kind].commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, Textures.material(kind))
	var node := MeshInstance3D.new()
	node.mesh = mesh
	return node

func _beside_water(t: Vector2i) -> bool:
	return map.water.has(t + Vector2i.LEFT) or map.water.has(t + Vector2i.RIGHT) or map.water.has(t + Vector2i.UP) or map.water.has(t + Vector2i.DOWN)

static var _ripple: StandardMaterial3D

static func forget() -> void:
	_ripple = null

## The one water material, scrolled by the world view.
static func ripple() -> StandardMaterial3D:
	if _ripple == null:
		_ripple = Textures.material("water").duplicate()
		_ripple.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ripple.albedo_color = Color(1, 1, 1, 0.86)
	return _ripple

## A rippling sheet over the water tiles of a rectangle, or nothing.
func water(rect: Rect2i) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			var t := Vector2i(x, y)
			# Under bridges too, and out past the edge of an island world.
			if not (map.water.has(t) or (map.path_tiles.has(t) and _beside_water(t)) or (map.sea and not _inside(t))):
				continue
			any = true
			for i in [0, 1, 2, 0, 2, 3]:
				var c: Vector2i = t + [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)][i]
				st.set_color(Color("#3e8ab0").darkened(0.12 if hash(c) % 3 == 0 else 0.0))
				st.set_normal(Vector3.UP)
				var aside := _aside(c)
				st.add_vertex(Vector3(c.x + aside.x, WATER_LEVEL, c.y + aside.y))
	if not any:
		return null
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = ripple()
	return node

## Small things underfoot. They never block: the game does not know them.
## `patch` hands out the builder for a spot: big things, or small litter.
func decorate(rect: Rect2i, patch: Callable) -> void:
	var rng := RandomNumberGenerator.new()
	var taken := {}
	for obj in map.objects:
		if rect.has_point(obj.pos):
			taken[obj.pos] = true
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			var t := Vector2i(x, y)
			if open_sky(t) or (map.sea and not _inside(t)) or map.water.has(t) or map.path_tiles.has(t) or map.walls.has(t) or taken.has(t) or (_inside(t) and map.blocked.has(t)):
				continue
			# Seeded by the spot, so a patch looks the same every time it returns.
			rng.seed = hash(t) + int(map.def.seed)
			var roll := rng.randf()
			var at := Vector3(x + rng.randf_range(0.15, 0.85), 0, y + rng.randf_range(0.15, 0.85))
			at.y = height(at.x, at.z)
			var outside := not _inside(t) or x == 0 or y == 0 or x == map.size.x - 1 or y == map.size.y - 1
			if outside:
				# Woods, dunes or crags close off the horizon.
				if roll < 0.3:
					var style := map.style_at(Vector2i(clampi(x, 0, map.size.x - 1), clampi(y, 0, map.size.y - 1)))
					Models.prop(patch.call(at, true), style.prop, at, Color(style.prop_color).darkened(0.1), rng)
				continue
			var b: Models.Builder = patch.call(at, false)
			var near_water := false
			for d in GameMap.DIRS:
				near_water = near_water or map.water.has(t + d)
			if near_water and roll < 0.5:
				Models.decoration(b, "reeds", at, rng)
				continue
			var litter := ""
			match theme_at(t)[2]:
				"meadow":
					litter = "tuft" if roll < 0.16 else ("flower" if roll < 0.2 else ("pebbles" if roll < 0.215 else ("bush" if roll < 0.222 else "")))
				"northern":
					litter = "tuft" if roll < 0.14 else ("fern" if roll < 0.16 else ("pebbles" if roll < 0.18 else ("mushroom" if roll < 0.186 else "")))
				"desert":
					litter = "dry_tuft" if roll < 0.035 else ("pebbles" if roll < 0.06 else "")
				"blight":
					litter = "dry_tuft" if roll < 0.05 else ("pebbles" if roll < 0.075 else ("bone" if roll < 0.085 else ""))
				"rubble":
					litter = "pebbles" if roll < 0.06 else ""
				"stardust":
					litter = "star_shard" if roll < 0.035 else ("pebbles" if roll < 0.045 else "")
				"scrap":
					litter = "cog" if roll < 0.035 else ("pebbles" if roll < 0.05 else "")
				"frost":
					litter = "frost_tuft" if roll < 0.07 else ("ice" if roll < 0.085 else ("pebbles" if roll < 0.1 else ""))
				"glow":
					litter = "glowcap" if roll < 0.05 else ""
			if litter != "":
				Models.decoration(b, litter, at, rng)
