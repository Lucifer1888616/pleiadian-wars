class_name WorldView
extends Node3D
## Draws one region and everything in it, gliding between server ticks.

var map: GameMap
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
	_env.environment.ambient_light_color = Color("#c8ccdc")
	_env.environment.ambient_light_energy = 0.55
	add_child(_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 38, 0)
	sun.light_energy = 0.85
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
	_marker.position = world_pos(tile)
	_marker.visible = true
	_marker_time = 1.2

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
	objects.clear()
	if _static:
		_static.queue_free()
	_static = Node3D.new()
	add_child(_static)
	map = GameMap.new(map_id)
	var def := map.def
	_env.environment.background_color = Color(def.sky)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(def.seed) + 1
	var b := Models.Builder.new()
	var ground: Array = def.ground
	for x in map.size.x:
		for y in map.size.y:
			var t := Vector2i(x, y)
			var color := Color(ground[rng.randi() % ground.size()])
			var height := 0.0
			if map.path_tiles.has(t):
				color = Color(def.path).darkened(rng.randf_range(0.0, 0.08))
			if map.in_pvp(t):
				color = color.lerp(Color("#8c2f3f"), 0.45)
				# Red posts mark where the law ends.
				var west := t + Vector2i.LEFT
				if not map.in_pvp(west) and west.x > 0 and y % 3 == 0:
					b.frustum(Vector3(x + 0.1, 0, y + 0.5), 0.09, 0.05, 0.8, 4, Color("#e0e0e0"))
					b.frustum(Vector3(x + 0.1, 0.8, y + 0.5), 0.14, 0.0, 0.25, 4, Color("#ff3040"))
			if map.water.has(t):
				color = Color("#3f7fae")
				height = -0.12
			var edge := x == 0 or y == 0 or x == map.size.x - 1 or y == map.size.y - 1
			var v := [Vector3(x, height, y), Vector3(x + 1, height, y), Vector3(x + 1, height, y + 1), Vector3(x, height, y + 1)]
			b.quad(v[0], v[1], v[2], v[3], color, Vector3(x + 0.5, -10, y + 0.5))
			if edge:
				b.frustum(Vector3(x + 0.5, -0.1, y + 0.5), 0.78, 0.3, rng.randf_range(0.8, 2.0), 5, Color(def.edge), rng.randf() * TAU)
			elif map.walls.has(t):
				# Castle stone: a course of blocks with merlons on top.
				var at := Vector3(x + 0.5, 0, y + 0.5)
				var stone := Color(def.edge).lightened(0.12)
				b.box(at + Vector3(0, 0.6, 0), Vector3(1.0, 1.2, 1.0), stone)
				b.box(at + Vector3(0, 0.4, 0), Vector3(1.03, 0.07, 1.03), stone.darkened(0.2))
				if (x + y) % 2 == 0:
					b.box(at + Vector3(0, 1.34, 0), Vector3(0.62, 0.28, 0.62), stone)
	for s in map.structures:
		if s.type == "minhapi_statue":
			var statue := Models.statue()
			statue.position = world_pos(s.pos) + Vector3(0, 0, 0.5)
			_static.add_child(statue)
		elif s.type == "statue_small":
			var small := Models.statue()
			small.position = world_pos(s.pos)
			small.scale = Vector3.ONE * 0.42
			_static.add_child(small)
		else:
			Models.structure(b, s.type, world_pos(s.pos))
	for p in map.props:
		Models.prop(b, def.prop, world_pos(p), Color(def.prop_color), rng)
	_static.add_child(b.node())
	for obj in map.objects:
		_place_object(obj, false)

func _place_object(obj: Dictionary, spent: bool) -> void:
	var def: Dictionary = DB.table("objects")[obj.type]
	var node := Models.object(def.model, Color(def.color), spent)
	node.position = world_pos(obj.pos)
	_static.add_child(node)
	objects[obj.id] = {"node": node, "spent": spent}

func apply(s: Dictionary) -> void:
	load_map(s.map)
	me = s.you.id
	for obj in map.objects:
		var spent: bool = obj.id in s.depleted
		if objects[obj.id].spent != spent:
			objects[obj.id].node.queue_free()
			_place_object(obj, spent)
	var seen := {}
	for p in s.players:
		var skin: String = Models.SPECIES_SKIN[p.species][p.look.skin] if Models.SPECIES_SKIN.has(p.species) else PlayerState.LOOKS.skin[p.look.skin]
		var colors := {"cloth": PlayerState.LOOKS.tunic[p.look.tunic], "skin": skin, "hair": PlayerState.LOOKS.hair[p.look.hair]}
		_mover("p%d" % p.id, p, p.species, colors, p.equip, {}, "%s%s%s" % [p.species, p.equip, p.look], seen)
	for n in s.npcs:
		var def: Dictionary = DB.table("npcs")[n.type]
		var equip: Dictionary = def.get("wears", {})
		if equip.is_empty() and def.hostile and def.look in ["goblin", "cultist", "skeleton"]:
			equip = {"weapon": "iron_shortsword" if def.style == "melee" else "pilgrim_scepter"}
		var extra: Dictionary = def
		if def.look == "cultist" and not def.has("hood"):
			extra = {"hood": def.colors.cloth, "robe": true, "trim": "#c8283a"}
		_mover("n%d" % n.id, n, def.look, def.colors, equip, extra, n.type, seen)
		movers["n%d" % n.id].node.scale = Vector3.ONE * float(def.get("scale", 1.0))
	for key in movers.keys():
		if not seen.has(key):
			movers[key].node.queue_free()
			movers.erase(key)
	_show_hazards(s.hazards)
	var here := {}
	for g in s.ground:
		here[g.id] = true
		if not loot.has(g.id):
			var node := Models.loot(g.item)
			node.position = world_pos(g.pos)
			add_child(node)
			loot[g.id] = {"node": node}
		loot[g.id].data = g
	for id in loot.keys():
		if not here.has(id):
			loot[id].node.queue_free()
			loot.erase(id)
	for p in s.players:
		var m: Dictionary = movers["p%d" % p.id]
		if p.doing == "work":
			# Face what is being worked on.
			for obj in map.objects:
				if Sim._adjacent(obj.pos, p.pos):
					_face(m.node, world_pos(obj.pos) - world_pos(p.pos))
					break
	for event in s.events:
		if event.t == "fall":
			_burst(world_pos(Vector2i(event.x, event.y)) + Vector3(0, 0.6, 0), Color("#fff2b0"))
		if event.t == "hit":
			if event.style != "melee":
				_shot(Vector2i(event.fx, event.fy), Vector2i(event.x, event.y), event.style)
			var from := Vector2i(event.fx, event.fy)
			for m in movers.values():
				if m.data.pos == from:
					m.swing = 0.4
					_face(m.node, world_pos(Vector2i(event.x, event.y)) - world_pos(from))
					break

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
	var start := world_pos(from) + Vector3(0, 0.95, 0)
	var end := world_pos(to) + Vector3(0, 0.75, 0)
	node.position = start
	if start.distance_squared_to(end) > 0.01:
		node.look_at(end)
	_effects.append({"node": node, "from": start, "to": end, "t": 0.0, "life": 0.28, "grow": 0.0})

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
			b.frustum(world_pos(t) + Vector3(0, 0.02, 0), 0.62, 0.62, 0.02, 4, color, PI / 4.0)
	_hazards = b.node()
	add_child(_hazards)

func _mover(key: String, data: Dictionary, look: String, colors: Dictionary, equip: Dictionary, extra: Dictionary, stamp: String, seen: Dictionary) -> void:
	seen[key] = true
	var m: Dictionary = movers.get(key, {})
	var goal := world_pos(data.pos)
	if m.is_empty() or m.look != stamp:
		var node := Models.character(look, colors, equip, extra)
		node.position = goal if m.is_empty() else m.node.position
		if not m.is_empty():
			node.rotation.y = m.node.rotation.y
			m.node.queue_free()
		add_child(node)
		m = {"node": node, "path": [], "t": 0.0, "swing": m.get("swing", 0.0), "walk": 0.0, "look": stamp}
		movers[key] = m
	m.data = data
	var path: Array = [m.node.position]
	for step in data.steps:
		path.append(world_pos(step))
	if data.steps.is_empty() or m.node.position.distance_to(goal) > 5.0:
		m.node.position = goal
		path = []
	m.path = path
	m.t = 0.0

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
	for m in movers.values():
		var node: Node3D = m.node
		var moving: bool = m.path.size() > 1 and m.t < 1.0
		if moving:
			m.t = minf(m.t + delta / Sim.TICK, 1.0)
			var f: float = m.t * (m.path.size() - 1)
			var i := mini(int(f), m.path.size() - 2)
			node.position = m.path[i].lerp(m.path[i + 1], f - i)
			_face(node, m.path[i + 1] - m.path[i])
			m.walk += delta * 11.0
		var swing: float = sin(m.walk) * 0.65 if moving else 0.0
		m.swing = maxf(m.swing - delta, 0.0)
		for part in [["leg_l", swing], ["leg_r", -swing], ["arm_l", -swing], ["arm_r", swing]]:
			var limb: Node3D = node.get_node_or_null(part[0])
			if limb:
				limb.rotation.x = part[1]
		var arm: Node3D = node.get_node_or_null("arm_r")
		if arm and not moving and m.data.get("doing", "") == "work":
			m.walk += delta * 7.0
			arm.rotation.x = -0.9 - absf(sin(m.walk)) * 0.8
		if arm and m.swing > 0.0:
			arm.rotation.x = -sin(m.swing / 0.4 * PI) * 1.8
