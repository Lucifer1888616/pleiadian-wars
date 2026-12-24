class_name GameMap
extends RefCounted
## A square-grid region built deterministically from data/maps.json.

## Footprints of buildings and monuments, in tiles.
const STRUCTURES := {
	"house": Vector2i(3, 3), "tower": Vector2i(2, 2), "well": Vector2i(1, 1), "fence": Vector2i(1, 1),
	"column": Vector2i(1, 1), "banner_emerald": Vector2i(1, 1), "banner_sapphire": Vector2i(1, 1),
	"throne": Vector2i(1, 1), "pylon": Vector2i(2, 1), "obelisk_tall": Vector2i(1, 1), "minhapi_statue": Vector2i(3, 2),
	"statue_small": Vector2i(1, 1), "tent": Vector2i(3, 2), "ruin_house": Vector2i(3, 3), "palisade": Vector2i(1, 1),
	"black_cube": Vector2i(3, 3), "banner_black": Vector2i(1, 1), "temple": Vector2i(7, 2), "monastery": Vector2i(5, 3),
}

const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0),
	Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1)]

var id: String
var def: Dictionary
var size: Vector2i
var spawn: Vector2i
var blocked := {}
var water := {}
var walls := {}
var path_tiles := {}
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
	for t in water:
		blocked[t] = true
	for t in walls:
		blocked[t] = true
	var keep: Array[Vector2i] = [spawn]
	for entry in def.objects:
		var pos := Vector2i(int(entry[1]), int(entry[2]))
		objects.append({"id": objects.size(), "type": entry[0], "pos": pos})
		blocked[pos] = true
		if DB.table("objects")[entry[0]].model != "pool":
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
	var rng := RandomNumberGenerator.new()
	rng.seed = int(def.seed)
	for i in int(def.scatter):
		var p := Vector2i(rng.randi_range(1, size.x - 2), rng.randi_range(1, size.y - 2))
		var clear := not blocked.has(p) and not path_tiles.has(p)
		for k in keep:
			if maxi(absi(k.x - p.x), absi(k.y - p.y)) <= 2:
				clear = false
		if clear:
			blocked[p] = true
			props.append(p)

func _fill(rects: Array, into: Dictionary) -> void:
	for r in rects:
		for x in range(int(r[0]), int(r[0]) + int(r[2])):
			for y in range(int(r[1]), int(r[1]) + int(r[3])):
				into[Vector2i(x, y)] = true

## True inside the region's opt-in player combat rectangle, if it has one.
func in_pvp(p: Vector2i) -> bool:
	var r: Array = def.get("pvp", [])
	return r.size() == 4 and Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])).has_point(p)

func walkable(p: Vector2i) -> bool:
	return p.x >= 1 and p.y >= 1 and p.x < size.x - 1 and p.y < size.y - 1 and not blocked.has(p)

func can_step(from: Vector2i, to: Vector2i) -> bool:
	if not walkable(to):
		return false
	var d := to - from
	# No cutting corners diagonally.
	if d.x != 0 and d.y != 0:
		return walkable(from + Vector2i(d.x, 0)) and walkable(from + Vector2i(0, d.y))
	return true

## Breadth-first search to the first tile accepted by goal; if none is
## reachable, to the reachable tile nearest `toward`.
func find_path(from: Vector2i, goal: Callable, toward: Vector2i) -> Array[Vector2i]:
	var parent := {from: from}
	var queue: Array[Vector2i] = [from]
	var best := from
	var best_d := from.distance_squared_to(toward)
	var head := 0
	while head < queue.size():
		var cur := queue[head]
		head += 1
		if goal.call(cur):
			best = cur
			break
		var d := cur.distance_squared_to(toward)
		if d < best_d:
			best_d = d
			best = cur
		for dir in DIRS:
			var next := cur + dir
			if not parent.has(next) and can_step(cur, next):
				parent[next] = cur
				queue.append(next)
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
