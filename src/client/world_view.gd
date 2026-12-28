class_name WorldView
extends Node3D
## Draws one region and everything in it, gliding between server ticks.

var map: GameMap
var terrain: Terrain
var _spent: Array = []
var _around := Vector2i.ZERO
var _clock := 0.0
var _roofs: Array = []  # {node, at}
var movers := {}  # "p1" / "n5" -> {node, path, t, swing, data, look}
var loot := {}
var objects := {}  # object id -> {node, spent}
var me := 0
var _static: Node3D
var _env: WorldEnvironment
var _marker: MeshInstance3D
var _marker_time := 0.0
var _hazards: MeshInstance3D
var _effects: Array = []  # {node, from, to, t, life, grow}

func _ready() -> void:
	_env = WorldEnvironment.new()
	_env.environment = Environment.new()
	_env.environment.background_mode = Environment.BG_COLOR
	_env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.environment.ambient_light_color = Style.SHADOW
	_env.environment.ambient_light_energy = 0.62
	add_child(_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 38, 0)
	sun.light_energy = 0.95
	sun.light_color = Style.SUN
	add_child(sun)
	var b := Models.Builder.new()
	b.frustum(Vector3(0, 0.03, 0), 0.34, 0.34, 0.01, 4, Color("#ffe14a"))
	b.frustum(Vector3(0, 0.04, 0), 0.22, 0.22, 0.01, 4, Color("#c23b2a"))
	_marker = b.node()
	_marker.visible = false
	add_child(_marker)

static func world_pos(p: Vector2i) -> Vector3:
	return Vector3(p.x + 0.5, 0, p.y + 0.5)

func mark(tile: Vector2i) -> void:
	_marker.position = ground_at(tile)
	_marker.visible = true
	_marker_time = 1.2

const CHUNK := 24
## Per detail level: chunks built around the player, how far past the player the
## air stays clear and then closes, and how far ground litter is drawn (0 leaves
## it out). Nothing beyond the fog is drawn at all.
const DETAIL := [
	{"near": 1, "clear": 5.0, "gone": 17.0, "litter": 0.0},
	{"near": 2, "clear": 9.0, "gone": 27.0, "litter": 22.0},
	{"near": 2, "clear": 11.0, "gone": 37.0, "litter": 34.0},
]
var detail := 2

var _chunks := {}  # chunk -> Node3D
var _sorted := {}  # chunk -> {walls, structures, props, objects}
var _stars: Node3D
var _jobs: Array = []  # pieces of chunks still to build
const BUDGET_USEC := 7000  # of each frame, for building scenery
const TREES_AT_ONCE := 6
const ATTACK_TIME := 0.6  # one blow: drawn back, struck, recovered
const FIGHTING := 6.0  # seconds a health bar stays after the last blow
var fires := {}  # id -> {node, pos}
const GROVE := 8  # trees are meshed in squares this many tiles on a side
var felled := {}  # tile -> true, for the stumps in view
var _groves := {}  # square -> {node, trees: [tile]}
var _dying: Array = []  # creatures falling: {node, t}
const SIGHT := 16  # tiles about the player that a new view waits for
var _known := {}  # map id -> [map, terrain, what stands in each chunk]

func load_map(map_id: String) -> void:
	if map != null and map.id == map_id:
		return
	for fx in _effects:
		fx.node.queue_free()
	_effects.clear()
	for entry in movers.values() + loot.values():
		entry.node.queue_free()
	movers.clear()
	loot.clear()
	for entry in fires.values():
		entry.node.queue_free()
	fires.clear()
	objects.clear()
	_roofs.clear()
	_chunks.clear()
	_jobs.clear()
	_groves.clear()
	felled.clear()
	if _static:
		_static.queue_free()
	_static = Node3D.new()
	add_child(_static)
	# A place once laid out is kept: coming back out of a door should not mean
	# building the whole continent over again.
	if not _known.has(map_id):
		map = GameMap.new(map_id)
		terrain = Terrain.new(map)
		_sort_into_chunks()
		_known[map_id] = [map, terrain, _sorted]
	map = _known[map_id][0]
	terrain = _known[map_id][1]
	_sorted = _known[map_id][2]
	var env := _env.environment
	if _stars:
		_stars.queue_free()
		_stars = null
	if map.def.get("stars", false):
		_stars = Models.starfield()
		_static.add_child(_stars)
	env.background_color = Style.sky(Color(map.def.sky))
	# Distance fades into the sky, so the world has no visible edge.
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Style.sky(Color(map.def.sky))
	see_from(13.0, null)
	env.fog_density = 1.0

## Throws away everything drawn and draws it again, after the look has changed.
func restyle() -> void:
	Textures.forget()
	Terrain.forget()
	_known.clear()
	for child in get_children():
		if child is DirectionalLight3D:
			child.light_color = Style.SUN
	_env.environment.ambient_light_color = Style.SHADOW
	if map != null:
		var id := map.id
		map = null
		load_map(id)

## Keeps the fog and the far plane in step with how far back the camera sits.
func see_from(distance: float, camera: Camera3D) -> void:
	var level: Dictionary = DETAIL[detail]
	_env.environment.fog_depth_begin = distance + level.clear
	_env.environment.fog_depth_end = distance + level.gone
	if camera:
		# The starry places keep their sky.
		camera.far = 200.0 if _stars else distance + level.gone + 4.0

## Rebuilds the scenery around the player at a new level of detail.
func set_detail(level: int) -> void:
	if level == detail:
		return
	detail = level
	if map:
		var id := map.id
		map = null
		load_map(id)
		stream(_around, _spent, true)

static func chunk_of(t: Vector2i) -> Vector2i:
	return Vector2i(floori(float(t.x) / CHUNK), floori(float(t.y) / CHUNK))

## One pass over the map, so that building a chunk only looks at its own things.
func _sort_into_chunks() -> void:
	_sorted = {}  # a new one: the old may be kept for another map
	var into := func(at: Vector2i, kind: String, value: Variant):
		var key := chunk_of(at)
		if not _sorted.has(key):
			_sorted[key] = {"walls": [], "structures": [], "props": [], "objects": []}
		_sorted[key][kind].append(value)
	for t in map.walls:
		into.call(t, "walls", t)
	for s in map.structures:
		into.call(s.pos, "structures", s)
	for p in map.props:
		into.call(p, "props", p)
	for obj in map.objects:
		into.call(obj.pos, "objects", obj)

## Builds what is near `around` and drops what is far. One chunk a call once
## the first ring is in place, so walking never stutters for long.
func stream(around: Vector2i, spent: Array, at_once: bool = false) -> void:
	var here := chunk_of(around)
	var near: int = DETAIL[detail].near
	for key in _chunks.keys():
		if maxi(absi(key.x - here.x), absi(key.y - here.y)) > near + 1:
			for obj in _sorted.get(key, {}).get("objects", []):
				objects.erase(obj.id)
			_roofs = _roofs.filter(func(r): return r.chunk != key)
			_chunks[key].queue_free()
			_chunks.erase(key)
	var missing: Array = []
	var low := chunk_of(Vector2i(-Terrain.MARGIN, -Terrain.MARGIN))
	var high := chunk_of(map.size + Vector2i(Terrain.MARGIN, Terrain.MARGIN))
	for dx in range(-near, near + 1):
		for dy in range(-near, near + 1):
			var key := here + Vector2i(dx, dy)
			if key.x >= low.x and key.y >= low.y and key.x <= high.x and key.y <= high.y and not _chunks.has(key):
				missing.append(key)
	missing.sort_custom(func(a, b): return (a - here).length_squared() < (b - here).length_squared())
	if at_once:
		# Only what is close is waited for. The rest fills in, out in the fog,
		# over the next frames.
		var seen := Rect2i(around - Vector2i(SIGHT, SIGHT), Vector2i(SIGHT, SIGHT) * 2)
		var close := func(key: Vector2i) -> bool: return seen.intersects(Rect2i(key * CHUNK, Vector2i(CHUNK, CHUNK)))
		for key in missing.filter(close):
			_build_chunk(key, spent)
		_work(true)
		missing = missing.filter(func(key): return not close.call(key))
	for key in missing:
		_build_chunk(key, spent)
	_work()

## Runs queued building until this frame's share is used, or all of it.
func _work(everything: bool = false) -> void:
	var start := Time.get_ticks_usec()
	while not _jobs.is_empty() and (everything or Time.get_ticks_usec() - start < BUDGET_USEC):
		var job: Array = _jobs.pop_front()
		# The chunk may have been dropped while its work was waiting.
		if is_instance_valid(job[0]) and not job[0].is_queued_for_deletion():
			job[1].call()

func _build_chunk(key: Vector2i, spent: Array) -> void:
	var root := Node3D.new()
	_static.add_child(root)
	_chunks[key] = root
	var bounds := Rect2i(Vector2i(-Terrain.MARGIN, -Terrain.MARGIN), map.size + Vector2i(Terrain.MARGIN, Terrain.MARGIN) * 2)
	var rect := Rect2i(key * CHUNK, Vector2i(CHUNK, CHUNK)).intersection(bounds)
	if rect.size.x <= 0 or rect.size.y <= 0:
		return
	var things: Dictionary = _sorted.get(key, {"walls": [], "structures": [], "props": [], "objects": []})
	# The ground is the dearest part, so it is made a quarter at a time.
	var half_size := Vector2i(rect.size.x / 2, rect.size.y / 2)
	for quarter in 4:
		var offset := Vector2i(quarter % 2, quarter / 2)
		var part := Rect2i(rect.position + half_size * offset, half_size + (rect.size - half_size * 2) * offset)
		_jobs.append([root, func():
			if part.size.x <= 0 or part.size.y <= 0:
				return
			var ground := terrain.build(part)
			if ground:
				root.add_child(ground)
			var water := terrain.water(part)
			if water:
				root.add_child(water)])
	# Buildings and trees go up a few at a time into one mesh apiece, which is
	# handed over when the last of them is in it.
	var b := Models.Builder.new()
	_jobs.append([root, func():
		# Islands have rock hanging beneath their edges.
		if map.def.has("islands"):
			b.tex = "rock"
			for x in range(rect.position.x, rect.end.x):
				for y in range(rect.position.y, rect.end.y):
					var t := Vector2i(x, y)
					if terrain.open_sky(t):
						continue
					var edge := GameMap.DIRS.slice(0, 4).any(func(d): return terrain.open_sky(t + d))
					if edge:
						Models.underside(b, Vector3(t.x + 0.5, 0, t.y + 0.5), Color(map.def.edge), t)
		b.tex = "brick"
		for t in things.walls:
			# Castle stone: courses of blocks with merlons on top.
			var at := terrain.on_ground(t)
			var stone := Color(map.style_at(t).edge).lightened(0.14)
			if map.def.get("wall_style", "") == "rock":
				Models.rock_wall(b, at, stone, t)
			else:
				Models.wall(b, at, stone, t)
		b.tex = "plank"
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				var t := Vector2i(x, y)
				if not map.path_tiles.has(t):
					continue
				# Rails where a road crosses water.
				for side in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					if map.water.has(t + side):
						var across: bool = side.y != 0
						var at := Vector3(t.x + 0.5 + side.x * 0.47, 0, t.y + 0.5 + side.y * 0.47)
						b.box(at + Vector3(0, 0.34, 0), Vector3(1.0 if across else 0.07, 0.07, 0.07 if across else 1.0), Color("#6a4a2a"))
						b.box(at + Vector3(0, 0.14, 0), Vector3(0.09, 0.55, 0.09), Color("#5a3e22"))])
	for s in things.structures:
		_jobs.append([root, func(): _raise(s, b, root, key)])
	_jobs.append([root, func():
		if not b.parts.is_empty():
			root.add_child(b.node())])
	# Trees are meshed by small squares, so that felling one redraws only its own.
	var squares := {}
	for p in things.props:
		squares.get_or_add(Vector2i(floori(float(p.x) / GROVE), floori(float(p.y) / GROVE)), []).append(p)
	for square in squares:
		_jobs.append([root, func():
			_groves[square] = {"node": null, "root": root, "trees": squares[square]}
			_grow(square)])
	# Ground litter, in two halves; it stops being drawn at a distance.
	for half in (2 if DETAIL[detail].litter > 0.0 else 0):
		var strip := Rect2i(rect.position + Vector2i(half * (rect.size.x / 2), 0), Vector2i(rect.size.x / 2 + half * (rect.size.x % 2), rect.size.y))
		_jobs.append([root, func():
			var litter := Models.Builder.new()
			litter.fixed = "grain"
			var beyond := Models.Builder.new()  # trees past the edge of the map
			terrain.decorate(strip, func(_at: Vector3, big: bool) -> Models.Builder:
				return beyond if big else litter)
			if not beyond.parts.is_empty():
				root.add_child(beyond.node())
			if not litter.parts.is_empty():
				var node: MeshInstance3D = litter.node()
				# Measured from the chunk's middle, not the corner of the world.
				var centre: Vector3 = node.mesh.get_aabb().get_center()
				node.mesh = _recentred(node.mesh, centre)
				node.position = centre
				node.visibility_range_end = DETAIL[detail].litter
				root.add_child(node)])
	# Objects appear with the ground they stand on.
	# one job each: a crowded square held many, and building them all at once stuck
	for obj in things.objects:
		_jobs.append([root, func(): _place_object(obj, obj.id in _spent)])

## Draws one square of scenery, with stumps where trees are down.
func _grow(square: Vector2i) -> void:
	var grove: Dictionary = _groves[square]
	if not is_instance_valid(grove.root):
		_groves.erase(square)
		return
	if grove.node != null and is_instance_valid(grove.node):
		grove.node.queue_free()
		grove.node = null
	var woods := Models.Builder.new()
	var rng := RandomNumberGenerator.new()
	for p in grove.trees:
		rng.seed = hash(p)
		var style := map.style_at(p)
		if felled.has(p):
			Models.stump(woods, terrain.on_ground(p))
		else:
			Models.prop(woods, style.prop, terrain.on_ground(p), Color(style.prop_color), rng)
	if not woods.parts.is_empty():
		grove.node = woods.node()
		grove.root.add_child(grove.node)

## One building, added to its chunk's mesh.
func _raise(s: Dictionary, b: Models.Builder, root: Node3D, key: Vector2i) -> void:
	# A building stands on the lowest ground under it; a crag, which has broad
	# skirts of its own, on the ground at its middle.
	var at := terrain.on_ground(s.pos) - Vector3(0, 0.15, 0) if Terrain.RAISED.has(s.type) \
		else terrain.footing(s.pos, GameMap.STRUCTURES[s.type])
	b.tex = "grain"
	if s.type == "minhapi_statue" or s.type == "statue_small":
		var statue := Models.statue()
		statue.position = at + (Vector3(0, 0, 0.5) if s.type == "minhapi_statue" else Vector3.ZERO)
		statue.scale = Vector3.ONE * (1.0 if s.type == "minhapi_statue" else 0.42)
		root.add_child(statue)
	elif s.type == "house":
		var roof := Models.Builder.new()
		Models.structure(b, s.type, at, roof)
		var node := roof.node()
		root.add_child(node)
		_roofs.append({"node": node, "at": at, "chunk": key})
	elif s.type in ["mountain", "hill", "ashhill"]:
		var ground := Color(map.ground_at_spot(s.pos).ground[0])
		if s.type == "mountain":
			Models.mountain(b, at, ground)
		else:
			Models.hill(b, at, ground)
	else:
		Models.structure(b, s.type, at)

static func _recentred(mesh: ArrayMesh, centre: Vector3) -> ArrayMesh:
	var out := ArrayMesh.new()
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for v in points.size():
			points[v] -= centre
		arrays[Mesh.ARRAY_VERTEX] = points
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(i, mesh.surface_get_material(i))
	return out

func _place_object(obj: Dictionary, spent: bool) -> void:
	var def: Dictionary = DB.table("objects")[obj.type]
	var node := Models.object(def.model, Color(def.color), spent)
	# Pools lie in the water; everything else stands on the ground.
	# What lies on the water sits at its surface, not on the bed beneath.
	node.position = world_pos(obj.pos) if def.model in ["pool", "spot", "shoal"] else ground_at(obj.pos)
	if def.get("afloat", false):
		node.position = _afloat(obj.pos)
	_chunks[chunk_of(obj.pos)].add_child(node)
	objects[obj.id] = {"node": node, "spent": spent}

func ground_at(t: Vector2i) -> Vector3:
	return terrain.on_ground(t) if terrain else world_pos(t)

func apply(s: Dictionary) -> void:
	var fresh: bool = map == null or map.id != s.map
	load_map(s.map)
	me = s.you.id
	_spent = s.depleted
	for p in s.players:
		if p.id == me:
			# A new map, or a long jump, is built whole before it is shown.
			var jumped: bool = fresh or maxi(absi(p.pos.x - _around.x), absi(p.pos.y - _around.y)) > CHUNK
			_around = p.pos
			stream(_around, _spent, jumped)
	for id in objects.keys():
		var spent: bool = id in s.depleted
		if objects[id].spent != spent:
			objects[id].node.queue_free()
			_place_object(map.objects[id], spent)
	var seen := {}
	for p in s.players:
		var skin: String = Models.SPECIES_SKIN[p.species][p.look.skin] if Models.SPECIES_SKIN.has(p.species) else PlayerState.LOOKS.skin[p.look.skin]
		var colors := {"cloth": PlayerState.LOOKS.tunic[p.look.tunic], "skin": skin, "hair": PlayerState.LOOKS.hair[p.look.hair]}
		_mover("p%d" % p.id, p, p.species, colors, p.equip, {}, "%s%s%s%s" % [p.species, p.equip, p.look, p.get("aboard", false)], seen)
	for n in s.npcs:
		var def: Dictionary = DB.table("npcs")[n.type]
		var equip: Dictionary = def.get("wears", {})
		if equip.is_empty() and def.hostile and def.look in ["goblin", "cultist", "skeleton"]:
			equip = {"weapon": "iron_shortsword" if def.style == "melee" else "pilgrim_scepter"}
		var extra: Dictionary = def
		if def.look == "goblin":
			equip = {"weapon": "bronze_spear" if n.id % 2 else "bronze_mace"}
		if def.look == "cultist" and not def.has("hood"):
			extra = {"hood": def.colors.cloth, "robe": true, "trim": "#c8283a"}
		_mover("n%d" % n.id, n, def.look, def.colors, equip, extra, n.type, seen)
		movers["n%d" % n.id].node.scale = Vector3.ONE * float(def.get("scale", 1.0))
	var fell := {}
	for event in s.events:
		if event.t in ["level", "fireworks"]:
			var whose: Dictionary = movers.get("p%d" % int(event.get("pid", me)), {})
			if not whose.is_empty():
				_fireworks(whose.node.position)
		if event.t == "emote":
			var doer: Dictionary = movers.get("p%d" % int(event.pid), {})
			if not doer.is_empty():
				doer.emote = event.name
				doer.emoting = EMOTE_TIME
		if event.t == "recall":
			_burst(ground_at(Vector2i(event.x, event.y)) + Vector3(0, 0.8, 0), Color("#ffd870"))
		if event.t == "fall":
			fell[Vector2i(event.x, event.y)] = true
	for key in movers.keys():
		if not seen.has(key):
			var gone: Dictionary = movers[key]
			if key.begins_with("n") and fell.has(gone.data.pos):
				_dying.append({"node": gone.node, "t": 0.0, "scale": gone.node.scale})
			else:
				gone.node.queue_free()
			movers.erase(key)
	_show_hazards(s.hazards)
	var down := {}
	for at in s.get("felled", []):
		down[at] = true
	if down.hash() != felled.hash():
		var changed := {}
		for at in down.keys() + felled.keys():
			if down.has(at) != felled.has(at):
				changed[Vector2i(floori(float(at.x) / GROVE), floori(float(at.y) / GROVE))] = true
		felled = down
		for square in changed:
			if _groves.has(square):
				_grow(square)
	var alight := {}
	for f in s.get("fires", []):
		alight[f.id] = true
		if not fires.has(f.id):
			var node := Models.campfire()
			node.position = ground_at(f.pos)
			add_child(node)
			fires[f.id] = {"node": node, "pos": f.pos}
	for id in fires.keys():
		if not alight.has(id):
			fires[id].node.queue_free()
			fires.erase(id)
	var here := {}
	for g in s.ground:
		here[g.id] = true
		if not loot.has(g.id):
			var node := Models.loot(g.item)
			node.position = ground_at(g.pos)
			add_child(node)
			loot[g.id] = {"node": node}
		loot[g.id].data = g
	for id in loot.keys():
		if not here.has(id):
			loot[id].node.queue_free()
			loot.erase(id)
	for p in s.players:
		var m: Dictionary = movers["p%d" % p.id]
		if p.doing != "" and p.face != null:
			# A tree of the scenery is not an object: the server says which.
			_turn(m, world_pos(p.face) - world_pos(p.pos))
		elif p.doing != "":
			# Face what is being worked on.
			for obj in map.objects:
				if Sim._adjacent(obj.pos, p.pos):
					_turn(m, world_pos(obj.pos) - world_pos(p.pos))
					break
	for event in s.events:
		if event.t == "fall":
			_burst(ground_at(Vector2i(event.x, event.y)) + Vector3(0, 0.6, 0), Color("#fff2b0"))
		if event.t == "hit":
			if event.style != "melee":
				_shot(Vector2i(event.fx, event.fy), Vector2i(event.x, event.y), event.style)
			var from := Vector2i(event.fx, event.fy)
			var at := Vector2i(event.x, event.y)
			var striker := {}
			var struck := {}
			for m in movers.values():
				if striker.is_empty() and m.data.pos == from:
					striker = m
				elif struck.is_empty() and m.data.pos == at:
					struck = m
			if not striker.is_empty():
				striker.swing = ATTACK_TIME
				striker.combat = FIGHTING
				var held: String = striker.data.get("equip", {}).get("weapon", "")
				striker.style = "sorcery" if event.style == "sorcery" else (DB.item(held).get("damage", "") if held != "" else "")
				_turn(striker, world_pos(at) - world_pos(from))
			if not struck.is_empty():
				struck.combat = FIGHTING
				struck.flinch = 0.45  # the first part of this passes before the blow lands
				# a blow that does nothing was caught on the shield, if there is one
				if event.dmg == 0 and struck.data.get("equip", {}).has("shield"):
					struck.block = 0.55
				# whoever is struck looks round at the one who did it
				if struck.queue.is_empty():
					_turn(struck, world_pos(from) - world_pos(at))

## A bolt that flies from shooter to target within one tick.
func _shot(from: Vector2i, to: Vector2i, style: String) -> void:
	var b := Models.Builder.new()
	var color := Color("#d8c098") if style == "archery" else Color("#9dffb0")
	if style == "archery":
		b.box(Vector3.ZERO, Vector3(0.04, 0.04, 0.5), color)
		b.box(Vector3(0, 0, 0.27), Vector3(0.08, 0.08, 0.08), Color("#8a8f96"))
	else:
		b.frustum(Vector3(0, -0.14, 0), 0.0, 0.13, 0.14, 4, color)
		b.frustum(Vector3.ZERO, 0.13, 0.0, 0.14, 4, color)
	var node := b.node()
	add_child(node)
	var start := ground_at(from) + Vector3(0, 0.95, 0)
	var end := ground_at(to) + Vector3(0, 0.75, 0)
	node.position = start
	if start.distance_squared_to(end) > 0.01:
		node.look_at(end)
	_effects.append({"node": node, "from": start, "to": end, "t": 0.0, "life": 0.28, "grow": 0.0})

const EMOTE_TIME := 2.4

## Three bursts of coloured sparks above a head, one after another.
func _fireworks(at: Vector3) -> void:
	var colours := [Color("#ffe040"), Color("#ff4a6a"), Color("#50d8ff")]
	for i in 3:
		var up := at + Vector3((i - 1) * 0.7, 2.3 + i * 0.35, 0)
		get_tree().create_timer(i * 0.3).timeout.connect(func():
			if is_inside_tree():
				_sparks(up, colours[i]))

## A ball of fine sparks that opens and fades.
func _sparks(at: Vector3, colour: Color) -> void:
	var b := Models.Builder.new()
	b.fixed = "grain"
	for i in 26:
		# spread evenly over a sphere
		var y := 1.0 - (i + 0.5) / 13.0
		var r := sqrt(1.0 - y * y)
		var turn := i * 2.39996
		var at_i := Vector3(cos(turn) * r, y, sin(turn) * r) * 0.3
		b.box(at_i, Vector3.ONE * 0.03, colour if i % 3 else Color.WHITE)
	var node := b.node()
	node.position = at
	add_child(node)
	_effects.append({"node": node, "from": at, "to": at + Vector3(0, -0.15, 0), "t": 0.0, "life": 0.7, "grow": 2.2})

## Arms, head and body for a gesture, `u` seconds into it.
static func emote_pose(name: String, u: float, pose: Dictionary) -> void:
	var wag := sin(u * 9.0)
	match name:
		"wave":
			pose.arm_r = Vector3(-2.7, 0, 0.35 + wag * 0.35)
		"bow":
			var down := sin(clampf(u / EMOTE_TIME, 0.0, 1.0) * PI)
			pose["torso"] = Vector3(0.85 * down, 0, 0)
			pose.arm_r = Vector3(-0.5 * down, 0, 0.5 * down)
		"cheer":
			var hop := absf(sin(u * 6.0))
			pose.arm_r = Vector3(-2.9, 0, 0.4 + hop * 0.2)
			pose.arm_l = Vector3(-2.9, 0, -0.4 - hop * 0.2)
		"dance":
			pose.arm_r = Vector3(-1.3 - wag * 0.9, 0, 0.6)
			pose.arm_l = Vector3(-1.3 + wag * 0.9, 0, -0.6)
			pose.leg_l = Vector3(maxf(wag, 0.0) * 0.7, 0, 0)
			pose.leg_r = Vector3(maxf(-wag, 0.0) * 0.7, 0, 0)
			pose["torso"] = Vector3(0, sin(u * 4.5) * 0.45, 0)
		"yes":
			pose["torso/head"] = Vector3(maxf(sin(u * 8.0), 0.0) * 0.45, 0, 0)
		"no":
			pose["torso/head"] = Vector3(0, sin(u * 8.0) * 0.6, 0)
		"think":
			pose.arm_r = Vector3(-1.9, 0, -0.45)
			pose["torso/head"] = Vector3(0.1, 0.15, 0.2)
		"laugh":
			pose["torso"] = Vector3(-0.2 + absf(wag) * 0.18, 0, 0)
			pose["torso/head"] = Vector3(-0.35, 0, 0)
			pose.arm_r = Vector3(-0.6, 0, -0.5)
			pose.arm_l = Vector3(-0.6, 0, 0.5)

## Shards flying apart where a creature fell.
func _burst(at: Vector3, color: Color) -> void:
	var b := Models.Builder.new()
	for i in 8:
		var a := TAU * i / 8.0
		b.box(Vector3(cos(a) * 0.3, sin(a * 3.0) * 0.18, sin(a) * 0.3), Vector3(0.09, 0.09, 0.09), color)
	var node := b.node()
	node.position = at
	add_child(node)
	_effects.append({"node": node, "from": at, "to": at + Vector3(0, 0.5, 0), "t": 0.0, "life": 0.5, "grow": 2.0})

## Red squares on the tiles about to erupt, brighter as the moment nears.
func _show_hazards(list: Array) -> void:
	if _hazards:
		_hazards.queue_free()
		_hazards = null
	if list.is_empty():
		return
	var b := Models.Builder.new()
	for h in list:
		var color := Color("#ff2a1a") if h.ticks <= 1 else Color("#ff9a2a")
		for t in h.tiles:
			b.frustum(ground_at(t) + Vector3(0, 0.05, 0), 0.62, 0.62, 0.02, 4, color, PI / 4.0)
	_hazards = b.node()
	add_child(_hazards)

func _mover(key: String, data: Dictionary, look: String, colors: Dictionary, equip: Dictionary, extra: Dictionary, stamp: String, seen: Dictionary) -> void:
	seen[key] = true
	var m: Dictionary = movers.get(key, {})
	var aboard: bool = data.get("aboard", false)
	var goal := _afloat(data.pos) if aboard else ground_at(data.pos)
	if m.is_empty() or m.look != stamp:
		var node := Models.character(look, colors, equip, extra)
		node.position = goal if m.is_empty() else m.node.position
		if not m.is_empty():
			node.rotation.y = m.node.rotation.y
			m.node.queue_free()
		if aboard:
			var boat := Models.skiff()
			boat.position.y = -0.02
			node.add_child(boat)
		add_child(node)
		m = {"node": node, "queue": m.get("queue", []), "from": m.get("from", node.position), "t": m.get("t", 0.0), "swing": m.get("swing", 0.0),
			"walk": m.get("walk", 0.0), "look": stamp, "style": "", "tool": false, "tool_kind": "", "face": node.rotation.y,
			"combat": m.get("combat", 0.0), "flinch": 0.0, "gait": 1,
			"block": 0.0, "emote": "", "emoting": 0.0}
		movers[key] = m
	m.data = data
	if not data.steps.is_empty():
		m.gait = data.steps.size()
		if m.queue.is_empty():
			m.from = m.node.position
			m.t = 0.0
		for step in data.steps:
			m.queue.append(_afloat(step) if aboard else ground_at(step))
	# Too far behind to walk it off (a jump, a gate, a lost second): be there.
	if m.node.position.distance_to(goal) > 7.0 or (m.queue.is_empty() and m.node.position.distance_to(goal) > 0.01):
		m.queue.clear()
		m.node.position = goal
		m.from = goal

static func _turn(m: Dictionary, dir: Vector3) -> void:
	if dir.length_squared() > 0.001:
		m.face = atan2(dir.x, dir.z)

## Walks along the tiles waiting, at the pace they were walked: a tile a tick,
## or two at a run, a little faster if some have piled up.
func _advance(m: Dictionary, delta: float) -> bool:
	if m.queue.is_empty():
		return false
	var pace := float(m.gait) / Sim.TICK
	if m.queue.size() > m.gait + 1:
		pace *= 1.0 + 0.25 * (m.queue.size() - m.gait - 1)
	m.t += delta * pace
	while m.t >= 1.0 and not m.queue.is_empty():
		m.from = m.queue.pop_front()
		m.t -= 1.0
	if m.queue.is_empty():
		m.node.position = m.from
		m.t = 0.0
		return true
	m.node.position = m.from.lerp(m.queue[0], m.t)
	_turn(m, m.queue[0] - m.from)
	return true

## Where a boat rides.
func _afloat(tile: Vector2i) -> Vector3:
	return Vector3(tile.x + 0.5, Terrain.WATER_LEVEL, tile.y + 0.5)

static func _face(node: Node3D, dir: Vector3) -> void:
	if dir.length_squared() > 0.001:
		node.rotation.y = atan2(dir.x, dir.z)

func _process(delta: float) -> void:
	_marker_time -= delta
	if _marker_time <= 0.0:
		_marker.visible = false
	for i in range(_effects.size() - 1, -1, -1):
		var fx: Dictionary = _effects[i]
		fx.t += delta / fx.life
		if fx.t >= 1.0:
			fx.node.queue_free()
			_effects.remove_at(i)
			continue
		fx.node.position = fx.from.lerp(fx.to, fx.t)
		if fx.grow > 0.0:
			fx.node.scale = Vector3.ONE * (1.0 + fx.grow * fx.t) * (1.0 - fx.t * fx.t)
	_clock += delta
	for f in fires.values():
		var flame: Node3D = f.node.get_node("flame")
		flame.scale = Vector3(1.0, 0.85 + 0.2 * absf(sin(_clock * 9.0 + f.pos.x)), 1.0)
		flame.rotation.y += delta * 3.0
	if _stars and is_instance_valid(_stars):
		_stars.position = Vector3(_around.x, 0, _around.y)
	_hide_roofs()
	if map:
		stream(_around, _spent)
		Terrain.ripple().uv1_offset = Vector3(_clock * 0.035, 0, _clock * 0.02)
		# The sky takes on the colour of the region you are walking into.
		var env := _env.environment
		var sky := env.background_color.lerp(Style.sky(Color(map.style_at(_around).sky)), minf(delta * 1.2, 1.0))
		env.background_color = sky
		env.fog_light_color = sky
	for m in movers.values():
		_animate(m, delta)
	for i in range(_dying.size() - 1, -1, -1):
		var body: Dictionary = _dying[i]
		body.t += delta
		var node: Node3D = body.node
		# over onto its back, then away into the ground
		node.rotation.x = -PI / 2.0 * minf(body.t / 0.45, 1.0) ** 2
		if body.t > 0.8:
			node.position.y -= delta * 0.9
		if body.t > 1.5:
			node.queue_free()
			_dying.remove_at(i)

## A roof between the camera and you, or over you, is taken off.
func _hide_roofs() -> void:
	var camera := get_viewport().get_camera_3d()
	var own: Dictionary = movers.get("p%d" % me, {})
	if camera == null or own.is_empty():
		return
	var at: Vector3 = own.node.position
	var toward := camera.global_position - at
	var flat := Vector2(toward.x, toward.z).normalized()
	for roof in _roofs:
		var d := Vector2(roof.at.x - at.x, roof.at.z - at.z)
		var along := d.dot(flat)
		var across := absf(d.cross(flat))
		roof.node.visible = not (d.length() < 2.2 or (along > 0.0 and along < 6.0 and across < 2.4))

## Legs stride, the body bobs and breathes, and arms act out what is being done.
func _animate(m: Dictionary, delta: float) -> void:
	var node: Node3D = m.node
	var moving := _advance(m, delta)
	var running: bool = moving and m.gait >= 2 and not m.data.get("aboard", false)
	if moving:
		m.walk += delta * (15.0 if running else 10.5)
	node.rotation.y = lerp_angle(node.rotation.y, m.face, 1.0 - exp(-delta * 16.0))
	m.swing = maxf(m.swing - delta, 0.0)
	m.combat = maxf(m.combat - delta, 0.0)
	m.flinch = maxf(m.flinch - delta, 0.0)
	var reach := 1.05 if running else 0.65
	var stride: float = sin(m.walk) * reach if moving and not m.data.get("aboard", false) else 0.0
	var breath := sin(_clock * 2.2 + node.position.x)
	var pose := {"leg_l": Vector3(stride, 0, 0), "leg_r": Vector3(-stride, 0, 0),
		"arm_l": Vector3(-stride * 0.8, 0, -0.06 - breath * 0.012), "arm_r": Vector3(stride * 0.8, 0, 0.06 + breath * 0.012)}
	var doing: String = "" if moving else m.data.get("doing", "")
	var weapon: Node3D = node.get_node_or_null("arm_r/elbow/weapon")
	_hold_tool(m, doing)
	if weapon:
		weapon.visible = not m.tool
	if doing != "":
		m.walk += delta * 6.5
		var beat := absf(sin(m.walk * 0.5))  # slow lift, quick fall
		match doing:
			"woodcutting":
				pose.arm_r = Vector3(-1.5, 0, 0.9 - beat * 1.4)
				pose.arm_l = Vector3(-1.2, 0, 0.3 - beat * 0.5)
			"mining", "smithing", "construction", "archaeology":
				pose.arm_r = Vector3(-0.5 - beat * 2.0, 0, 0)
				pose.arm_l = Vector3(-0.7, 0, 0.1)
			"fishing":
				pose.arm_r = Vector3(-1.0 - breath * 0.08, 0, 0)
				pose.arm_l = Vector3(-0.9 - breath * 0.08, 0, 0.2)
			"devotion", "contemplation":
				pose.arm_r = Vector3(-1.9 - breath * 0.1, 0, 0.35)
				pose.arm_l = Vector3(-1.9 - breath * 0.1, 0, -0.35)
			_:
				pose.arm_r = Vector3(-0.9 - beat * 0.5, 0, 0)
				pose.arm_l = Vector3(-0.9 - (1.0 - beat) * 0.5, 0, 0)
	if m.swing > 0.0:
		var u: float = 1.0 - m.swing / ATTACK_TIME
		# drawn back for a third, struck fast, then brought home
		var wind := smoothstep(0.0, 0.3, u) * (1.0 - smoothstep(0.3, 0.48, u))
		var blow := smoothstep(0.3, 0.48, u) * (1.0 - smoothstep(0.62, 1.0, u))
		match m.style:
			"stab":
				pose.arm_r = Vector3(0.7 * wind - 1.6 * blow, 0, 0)
			"slash":
				pose.arm_r = Vector3(-1.2 * wind - 1.5 * blow, 0, 1.3 * wind - 0.9 * blow)
			"pierce":
				pose.arm_l = Vector3(-1.55 * maxf(wind, blow), 0, 0.15)
				pose.arm_r = Vector3(-1.45 * maxf(wind, blow), 0, -0.4 * blow + 0.5 * wind)
			"sorcery":
				pose.arm_r = Vector3(-2.7 * wind - 1.5 * blow, 0, 0.45 * wind)
				pose.arm_l = Vector3(-2.7 * wind - 1.5 * blow, 0, -0.45 * wind)
			_:
				pose.arm_r = Vector3(-2.7 * wind - 0.9 * blow, 0, 0)
	m.block = maxf(m.block - delta, 0.0)
	if m.block > 0.0 and m.swing <= 0.0:
		# the shield comes up across the chest and goes down again
		var up := sin(clampf(m.block / 0.55, 0.0, 1.0) * PI)
		pose.arm_l = pose.arm_l.lerp(Vector3(-1.25, 0, 0.55), up)
	# Between blows a fighter stands ready: knees bent, hands up.
	var ready: bool = m.combat > 0.0 and not moving and m.swing <= 0.0 and doing == "" and not node.has_meta("beast")
	if ready:
		pose.arm_r = Vector3(-0.55, 0, 0.12)
		pose.arm_l = Vector3(-0.5, 0, -0.12)
		pose.leg_l = Vector3(-0.22, 0, -0.06)
		pose.leg_r = Vector3(0.16, 0, 0.06)
	# Knees give as the leg swings through; elbows are never quite straight.
	var lift: float = cos(m.walk) if moving else 0.0
	pose["leg_l/knee"] = Vector3(maxf(-lift, 0.0) * 0.95, 0, 0)
	pose["leg_r/knee"] = Vector3(maxf(lift, 0.0) * 0.95, 0, 0)
	if ready:
		pose["leg_l/knee"] = Vector3(0.32, 0, 0)
		pose["leg_r/knee"] = Vector3(0.2, 0, 0)
	for arm in ["arm_l", "arm_r"]:
		var raised: float = absf(pose[arm].x)
		var bend := -0.1 - raised * 0.25
		if running and m.swing <= 0.0:
			bend = -1.25
		elif moving:
			bend = -0.22 - maxf(-pose[arm].x, 0.0) * 0.5
		elif doing != "":
			bend = -0.55
		elif m.swing > 0.0:
			bend = -0.1 - (m.swing / ATTACK_TIME) * 0.7
		pose[arm + "/elbow"] = Vector3(bend, 0, 0)
	if node.has_meta("beast"):
		_beast_pose(m, pose, stride, lift, moving)
	m.emoting = 0.0 if moving else maxf(m.emoting - delta, 0.0)
	if m.emoting > 0.0 and not node.has_meta("beast"):
		emote_pose(m.emote, EMOTE_TIME - m.emoting, pose)
		if m.emote in ["yes", "no", "think", "laugh"] and not pose.has("torso/head"):
			pose["torso/head"] = Vector3.ZERO
	elif node.has_node("torso/head") and not node.has_meta("beast"):
		pose["torso/head"] = Vector3.ZERO
	for part in pose:
		var limb: Node3D = node.get_node_or_null(part)
		if limb:
			limb.rotation = pose[part]
	var torso: Node3D = node.get_node_or_null("torso")
	if torso:
		torso.scale = Vector3(1.0, 1.0 + breath * 0.008, 1.0)
		torso.rotation.y = stride * 0.08
		# leaning into a run; knocked back by a blow
		var hurt: float = sin(clampf(m.flinch / 0.25, 0.0, 1.0) * PI) if m.flinch < 0.25 else 0.0
		torso.rotation.x = (0.14 if running else 0.0) - 0.28 * hurt
		if m.emoting > 0.0 and pose.has("torso"):
			torso.rotation = pose["torso"]
	# A small rise and fall with each step.
	if moving:
		node.position.y += absf(cos(m.walk)) * 0.035

## Four (or two, or six) legs: every knee gives, heads graze, and an attack is
## a lunge rather than a swung arm.
func _beast_pose(m: Dictionary, pose: Dictionary, stride: float, lift: float, moving: bool) -> void:
	pose["arm_l"] = Vector3(-stride * 0.8, 0, 0)
	pose["arm_r"] = Vector3(stride * 0.8, 0, 0)
	pose.erase("arm_l/elbow")
	pose.erase("arm_r/elbow")
	pose["arm_l/knee"] = Vector3(maxf(lift, 0.0) * 0.6, 0, 0)
	pose["arm_r/knee"] = Vector3(maxf(-lift, 0.0) * 0.6, 0, 0)
	var lunge: float = sin((1.0 - m.swing / ATTACK_TIME) * PI) if m.swing > 0.0 else 0.0
	if m.flinch > 0.0 and m.flinch < 0.25:
		lunge -= sin(m.flinch / 0.25 * PI) * 0.6
	var torso: Node3D = m.node.get_node("torso")
	torso.position.z = lunge * 0.16
	var graze := 0.0
	if not moving and lunge == 0.0 and m.node.has_meta("graze"):
		var speed: float = m.node.get_meta("graze")
		graze = clampf(sin(_clock * 0.22 + m.node.position.x * 1.7 + m.node.position.z) * 2.5, 0.0, 1.0)
		graze *= 0.85 + 0.15 * sin(_clock * 3.0 * speed)
	var head: Node3D = torso.get_node_or_null("head")
	if head:
		head.rotation.x = graze - lunge * 0.3

## Puts the right tool in hand while working, and takes it away after.
func _hold_tool(m: Dictionary, doing: String) -> void:
	var kind: String = {"woodcutting": "hatchet", "mining": "pickaxe", "smithing": "bronze_warhammer",
		"construction": "bronze_warhammer"}.get(doing, "")
	# The very thing carried, where the server says which.
	if doing != "" and m.data.get("tool", "") != "":
		kind = m.data.tool
	if m.tool_kind == kind:
		return
	m.tool_kind = kind
	var held: Node = m.node.get_node_or_null("arm_r/elbow/tool")
	if held:
		held.name = "old_tool"
		held.queue_free()
	m.tool = kind != ""
	var arm: Node3D = m.node.get_node_or_null("arm_r/elbow")
	if arm and kind != "":
		var b := Models.Builder.new()
		b.tex = "metal"
		if kind.ends_with("hammer"):
			Models._weapon(b, kind)
		else:
			Models.tool_in_hand(b, kind)
		var mesh := b.node()
		mesh.name = "tool"
		# Tools are laid out about the same grip as weapons.
		mesh.position.y = 0.255
		arm.add_child(mesh)
