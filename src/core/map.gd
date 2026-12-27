class_name GameMap
extends RefCounted
## A square-grid region built deterministically from data/maps.json.

## Footprints of buildings and monuments, in tiles.
const STRUCTURES := {
	"house": Vector2i(3, 3), "tower": Vector2i(2, 2), "well": Vector2i(1, 1), "fence": Vector2i(1, 1),
	"column": Vector2i(1, 1), "banner_emerald": Vector2i(1, 1), "banner_sapphire": Vector2i(1, 1),
	"throne": Vector2i(1, 1), "pylon": Vector2i(2, 1), "obelisk_tall": Vector2i(1, 1), "minhapi_statue": Vector2i(3, 2),
	"statue_small": Vector2i(1, 1), "tent": Vector2i(3, 2), "ruin_house": Vector2i(3, 3), "palisade": Vector2i(1, 1),
	"black_cube": Vector2i(3, 3), "mountain": Vector2i(7, 6), "hill": Vector2i(5, 4), "ashhill": Vector2i(5, 4),
	"fountain": Vector2i(3, 3), "stall": Vector2i(3, 2), "lamp": Vector2i(1, 1),
	"great_tree": Vector2i(3, 3), "volcano": Vector2i(9, 8), "crystal_spire": Vector2i(2, 2), "stone_ring": Vector2i(5, 5), "great_gear": Vector2i(3, 2), "star_arch": Vector2i(1, 1), "tomb": Vector2i(2, 2), "impossible_tower": Vector2i(3, 3), "pipe_stack": Vector2i(1, 1), "clockface": Vector2i(5, 1), "last_gate": Vector2i(5, 1), "banner_black": Vector2i(1, 1), "temple": Vector2i(7, 2), "monastery": Vector2i(5, 3),
}

## The order a route tries its steps in: the straight ways before the slanted,
## so a walk goes direct and turns once, as players of the period expect.
const ORDER: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(-1, 1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1)]

const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0),
	Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1)]

var id: String
var def: Dictionary
var size: Vector2i
var spawn: Vector2i
var blocked := {}
var water := {}
var walls := {}
var void_tiles := {}  # open sky: nothing to stand on, nothing drawn
var path_tiles := {}
var sea := false  # beyond the edge there is only water
var reefs := {}  # water a boat goes round: shoals and wrecks
var props: Array[Vector2i] = []
var structures: Array = []  # {type, pos}
var objects: Array = []  # {id, type, pos}

func _init(map_id: String) -> void:
	id = map_id
	def = DB.table("maps")[map_id]
	size = Vector2i(int(def.size[0]), int(def.size[1]))
	spawn = Vector2i(int(def.spawn[0]), int(def.spawn[1]))
	_fill(def.water, water)
	_fill(def.walls, walls)
	_fill(def.paths, path_tiles)
	# Where a road crosses water there is a bridge.
	for t in path_tiles:
		water.erase(t)
	sea = def.get("sea", false)
	for t in water:
		blocked[t] = true
	for t in walls:
		blocked[t] = true
	if def.has("islands"):
		var land := {}
		_fill(def.islands, land)
		for x in size.x:
			for y in size.y:
				var t := Vector2i(x, y)
				if not land.has(t) and not path_tiles.has(t):
					void_tiles[t] = true
					blocked[t] = true
	var keep: Array[Vector2i] = [spawn]
	for entry in def.objects:
		var pos := Vector2i(int(entry[1]), int(entry[2]))
		objects.append({"id": objects.size(), "type": entry[0], "pos": pos})
		blocked[pos] = true
		if DB.table("objects")[entry[0]].get("afloat", false):
			reefs[pos] = true
		if not DB.table("objects")[entry[0]].model in ["pool", "shoal", "wreck", "spot"]:
			water.erase(pos)
		keep.append(pos)
	for entry in def.npcs:
		keep.append(Vector2i(int(entry[1]), int(entry[2])))
	for entry in def.get("structures", []):
		var at := Vector2i(int(entry[1]), int(entry[2]))
		var area: Vector2i = STRUCTURES[entry[0]]
		var origin := at - (area - Vector2i.ONE) / 2
		for x in area.x:
			for y in area.y:
				blocked[origin + Vector2i(x, y)] = true
		structures.append({"type": entry[0], "pos": at})
	# Nothing sprouts against a wall, where its boughs would pass through it.
	var yards := {}
	for s in structures:
		if s.type in ["mountain", "hill", "ashhill", "volcano"]:
			continue
		var area: Vector2i = STRUCTURES[s.type]
		var origin: Vector2i = s.pos - (area - Vector2i.ONE) / 2
		for x in range(-1, area.x + 1):
			for y in range(-1, area.y + 1):
				yards[origin + Vector2i(x, y)] = true
	_scatter(keep, yards)

## Trees, rocks and the like, so many per region, never crowding what matters.
func _scatter(keep: Array[Vector2i], yards: Dictionary) -> void:
	var reserved := yards.duplicate()
	for k in keep:
		for dx in range(-2, 3):
			for dy in range(-2, 3):
				reserved[k + Vector2i(dx, dy)] = true
	var rng := RandomNumberGenerator.new()
	rng.seed = int(def.seed)
	var plans: Array = [[Rect2i(Vector2i.ONE, size - Vector2i(2, 2)), int(def.scatter), ""]]
	if def.has("areas"):
		# The continents over the sea are sown last, so that adding them
		# moves no tree on the land that was there before.
		var far: Array = []
		for id_of in def.areas:
			var area: Dictionary = def.areas[id_of]
			var rect := area_rect(id_of)
			reserved[Vector2i(int(area.spawn[0]), int(area.spawn[1]))] = true
			(far if area.has("isle") else plans).append([rect.grow(-1), int(area.scatter), id_of])
		# The open country between the regions.
		var wild := _rect(def.wild) if def.has("wild") else Rect2i(Vector2i.ZERO, size)
		plans.append([wild.grow(-1), wild.size.x * wild.size.y / 22, "wild"])
		plans.append_array(far)
	for plan in plans:
		var rect: Rect2i = plan[0]
		var groves := FastNoiseLite.new()
		groves.seed = int(def.seed) + 5
		groves.frequency = 0.075
		var thick: bool = int(plan[1]) >= 40
		for i in (int(plan[1]) * 2 if thick else int(plan[1])):
			var p := Vector2i(rng.randi_range(rect.position.x, rect.end.x - 1), rng.randi_range(rect.position.y, rect.end.y - 1))
			if blocked.has(p) or path_tiles.has(p) or reserved.has(p):
				continue
			# Where much grows, it grows together, with open ground between.
			if thick and groves.get_noise_2d(p.x, p.y) < 0.08:
				continue
			if plan[2] == "wild" and not area_at(p, 0).is_empty():
				continue
			if plan[2] != "" and plan[2] != "wild" and _tidied(p):
				continue
			blocked[p] = true
			props.append(p)

## The named place at a spot, or "".
func place_at(p: Vector2i) -> String:
	for place in def.get("places", []):
		if _rect(place.rect).has_point(p):
			return place.name
	return ""

## Streets and courtyards are kept free of trees and rocks.
func _tidied(p: Vector2i) -> bool:
	return def.get("places", []).any(func(place): return place.clear and _rect(place.rect).has_point(p))

static func _rect(r: Array) -> Rect2i:
	return Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3]))

func area_rect(id_of: String) -> Rect2i:
	var area: Dictionary = def.areas[id_of]
	return Rect2i(int(area.at[0]), int(area.at[1]), int(area.size[0]), int(area.size[1]))

## The named region at a spot, or "" in open country. `near` widens the search.
func area_at(p: Vector2i, near: int = 0) -> String:
	var best := ""
	var best_d := near + 1
	# Only the regions that reach this square of the map need asking.
	var candidates: Array = _areas_near(p) if near <= REACH else _all_areas()
	for entry in candidates:
		var id_of: String = entry[0]
		var rect: Rect2i = entry[1]
		var d := maxi(maxi(rect.position.x - p.x, p.x - rect.end.x + 1), maxi(rect.position.y - p.y, p.y - rect.end.y + 1))
		if d < best_d:
			best = id_of
			best_d = maxi(d, 0)
	return best

const BUCKET := 16  # tiles to a side of the squares regions are sorted into
const REACH := 8  # how far outside a region a lookup may ask and still be quick

var _every_area: Array = []  # [id, rect], in the data's order
var _bucketed := {}  # square -> the entries of _every_area that reach it

func _all_areas() -> Array:
	if _every_area.is_empty():
		for id_of in def.get("areas", {}):
			_every_area.append([id_of, area_rect(id_of)])
	return _every_area

func _areas_near(p: Vector2i) -> Array:
	var square := Vector2i(floori(float(p.x) / BUCKET), floori(float(p.y) / BUCKET))
	if not _bucketed.has(square):
		var ground := Rect2i(square * BUCKET, Vector2i(BUCKET, BUCKET)).grow(REACH + 1)
		_bucketed[square] = _all_areas().filter(func(entry): return ground.intersects(entry[1]))
	return _bucketed[square]

var _warp: FastNoiseLite

const TREES := {"oak": "Tree", "pine": "Pine", "snow_pine": "Snowy pine", "palm": "Palm", "dead_tree": "Dead tree"}
var _standing := {}  # tile -> true, for the scenery that was scattered

## What sort of tree of the scenery stands at a spot, or "" if none does.
func tree_at(p: Vector2i) -> String:
	if _standing.is_empty():
		for at in props:
			_standing[at] = true
	if not _standing.has(p):
		return ""
	var kind: String = style_at(p).prop
	return kind if TREES.has(kind) else ""

## The look of the ground itself, which wanders across the borders of regions
## as soil does, rather than changing along a ruled line.
func ground_at_spot(p: Vector2i) -> Dictionary:
	if not sea:
		return style_at(p)
	if _warp == null:
		_warp = FastNoiseLite.new()
		_warp.seed = 11
		_warp.frequency = 0.045
	var shift := Vector2i(roundi(_warp.get_noise_2d(p.x, p.y) * 16.0), roundi(_warp.get_noise_2d(p.x + 731.0, p.y - 219.0) * 16.0))
	return style_at(p + shift)

## The look of a spot: its region's colours and scenery, else the map's own.
func style_at(p: Vector2i, near: int = 6) -> Dictionary:
	var id_of := area_at(p, near)
	return def if id_of == "" else def.areas[id_of]

func _fill(rects: Array, into: Dictionary) -> void:
	for r in rects:
		for x in range(int(r[0]), int(r[0]) + int(r[2])):
			for y in range(int(r[1]), int(r[1]) + int(r[3])):
				into[Vector2i(x, y)] = true

## True inside the region's opt-in player combat rectangle, if it has one.
func in_pvp(p: Vector2i) -> bool:
	var zones: Array = def.get("pvp", [])
	if zones.size() > 0 and not zones[0] is Array:
		zones = [zones]
	return zones.any(func(r): return Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])).has_point(p))

func walkable(p: Vector2i) -> bool:
	return p.x >= 1 and p.y >= 1 and p.x < size.x - 1 and p.y < size.y - 1 and not blocked.has(p)

## Open water a boat can be on.
func sailable(p: Vector2i) -> bool:
	return p.x >= 1 and p.y >= 1 and p.x < size.x - 1 and p.y < size.y - 1 and water.has(p) and not reefs.has(p)

func _open(p: Vector2i, boat: bool) -> bool:
	return sailable(p) if boat else walkable(p)

func can_step(from: Vector2i, to: Vector2i, boat: bool = false) -> bool:
	if not _open(to, boat):
		return false
	var d := to - from
	# No cutting corners diagonally.
	if d.x != 0 and d.y != 0:
		return _open(from + Vector2i(d.x, 0), boat) and _open(from + Vector2i(0, d.y), boat)
	return true

const FAR := 20  # beyond this, the engine's A* finds the way
const SEARCH_LIMIT := 2500

var _grids := {}  # boat? -> AStarGrid2D
var _parts := {}  # boat? -> which connected stretch each tile belongs to

## Labels every open tile with the stretch of land (or water) it is part of.
func _label(boat: bool) -> PackedInt32Array:
	var wide := size.x
	var open := PackedByteArray()
	open.resize(wide * size.y)
	for t in (water if boat else {}):
		if sailable(t):
			open[t.y * wide + t.x] = 1
	if not boat:
		for y in range(1, size.y - 1):
			for x in range(1, wide - 1):
				if not blocked.has(Vector2i(x, y)):
					open[y * wide + x] = 1
	# The edge is never open, so a neighbour's index is always on the map.
	var part := PackedInt32Array()
	part.resize(open.size())
	var count := 0
	var queue := PackedInt32Array()
	for start in open.size():
		if open[start] == 0 or part[start] != 0:
			continue
		count += 1
		part[start] = count
		queue.append(start)
		while not queue.is_empty():
			var cur := queue[queue.size() - 1]
			queue.resize(queue.size() - 1)
			# Diagonal steps need both sides open, so four ways are enough.
			for next in [cur - 1, cur + 1, cur - wide, cur + wide]:
				if open[next] == 1 and part[next] == 0:
					part[next] = count
					queue.append(next)
	return part

## The tile nearest `toward` that can be walked to from `from`. A search for
## anywhere else would comb the whole map before giving up.
func _reachable(from: Vector2i, toward: Vector2i, boat: bool) -> Vector2i:
	if not _parts.has(boat):
		_parts[boat] = _label(boat)
	var part: PackedInt32Array = _parts[boat]
	var mine := part[from.y * size.x + from.x] if _open(from, boat) else 0
	if mine == 0 or (_open(toward, boat) and part[toward.y * size.x + toward.x] == mine):
		return toward
	for r in range(1, maxi(size.x, size.y)):
		var best := toward
		var best_d := INF
		for i in range(-r, r + 1):
			for t in [toward + Vector2i(i, -r), toward + Vector2i(i, r), toward + Vector2i(-r, i), toward + Vector2i(r, i)]:
				if _open(t, boat) and part[t.y * size.x + t.x] == mine and float(toward.distance_squared_to(t)) < best_d:
					best = t
					best_d = toward.distance_squared_to(t)
		if best_d < INF:
			return best
	return from

## Builds the route tables now, so the first long walk does not stall a tick.
func prepare() -> void:
	for boat in ([false, true] if sea else [false]):
		_route_grid(boat)
		if not _parts.has(boat):
			_parts[boat] = _label(boat)

func _route_grid(boat: bool) -> AStarGrid2D:
	var _grid: AStarGrid2D = _grids.get(boat)
	if _grid == null:
		_grid = AStarGrid2D.new()
		_grids[boat] = _grid
		_grid.region = Rect2i(Vector2i.ZERO, size)
		# The same rule as can_step: no cutting corners.
		_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_grid.update()
		if boat:
			_grid.fill_solid_region(Rect2i(Vector2i.ZERO, size))
			for t in water:
				if sailable(t):
					_grid.set_point_solid(t, false)
		else:
			_grid.fill_solid_region(Rect2i(0, 0, size.x, 1))
			_grid.fill_solid_region(Rect2i(0, size.y - 1, size.x, 1))
			_grid.fill_solid_region(Rect2i(0, 0, 1, size.y))
			_grid.fill_solid_region(Rect2i(size.x - 1, 0, 1, size.y))
			for t in blocked:
				if t.x >= 0 and t.y >= 0 and t.x < size.x and t.y < size.y:
					_grid.set_point_solid(t)
	return _grid

func _astar(from: Vector2i, toward: Vector2i, boat: bool) -> Array[Vector2i]:
	var _grid := _route_grid(boat)
	var to := _reachable(from, toward.clamp(Vector2i.ZERO, size - Vector2i.ONE), boat)
	var path: Array[Vector2i] = _grid.get_id_path(from, to, true)
	if not path.is_empty():
		path.pop_front()
	return path

## The way to the first tile accepted by goal; if none is reachable, to the
## reachable tile nearest `toward`. Nearby targets are searched exactly;
## distant ones are first approached with A*.
func find_path(from: Vector2i, goal: Callable, toward: Vector2i, boat: bool = false) -> Array[Vector2i]:
	if maxi(absi(toward.x - from.x), absi(toward.y - from.y)) > FAR:
		return _astar(from, toward, boat)
	var parent := {from: from}
	var queue: Array[Vector2i] = [from]
	var best := from
	var best_d := from.distance_squared_to(toward)
	var found := false
	var head := 0
	while head < queue.size() and head < SEARCH_LIMIT:
		var cur := queue[head]
		head += 1
		if goal.call(cur):
			best = cur
			found = true
			break
		var d := cur.distance_squared_to(toward)
		if d < best_d:
			best_d = d
			best = cur
		for dir in ORDER:
			var next := cur + dir
			if not parent.has(next) and can_step(cur, next, boat):
				parent[next] = cur
				queue.append(next)
	if not found and head < queue.size():
		return _astar(from, toward, boat)  # a long way round
	var path: Array[Vector2i] = []
	while best != from:
		path.push_front(best)
		best = parent[best]
	return path

func line_of_sight(a: Vector2i, b: Vector2i) -> bool:
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y))
	for i in range(1, steps):
		var p := Vector2i(Vector2(a).lerp(Vector2(b), float(i) / steps).round())
		if walls.has(p):
			return false
	return true
