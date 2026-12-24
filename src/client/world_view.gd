class_name WorldView
extends Node3D
## Draws one region and everything in it, gliding between server ticks.

var map: GameMap
var terrain: Terrain
var _water: MeshInstance3D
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
	_marker.position = ground_at(tile)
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
	_roofs.clear()
	_static = Node3D.new()
	add_child(_static)
	map = GameMap.new(map_id)
	terrain = Terrain.new(map)
	var def := map.def
	var sky := Color(def.sky)
	var env := _env.environment
	env.background_color = sky
	# Distance fades into the sky, so the world has no visible edge.
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = sky
	env.fog_depth_begin = 24.0
	env.fog_depth_end = 52.0
	env.fog_density = 1.0
	_static.add_child(terrain.build())
	_water = terrain.water()
	if _water:
		_static.add_child(_water)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(def.seed) + 1
	var b := Models.Builder.new()
	b.tex = "brick"
	for t in map.walls:
		# Castle stone: courses of blocks with merlons on top.
		var at := terrain.on_ground(t)
		var stone := Color(def.edge).lightened(0.14)
		b.box(at + Vector3(0, 0.55, 0), Vector3(1.0, 1.3, 1.0), stone)
		b.box(at + Vector3(0, 1.22, 0), Vector3(1.06, 0.07, 1.06), stone.lightened(0.08))
		if (t.x + t.y) % 2 == 0:
			b.box(at + Vector3(0, 1.4, 0), Vector3(0.6, 0.3, 0.6), stone)
	b.tex = "plank"
	for t in map.path_tiles:
		# Rails where a road crosses water.
		for side in [Vector2i.UP, Vector2i.DOWN]:
			if terrain.map.def.water.any(func(r): return Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])).has_point(t)) and not map.path_tiles.has(t + side):
				var at := Vector3(t.x + 0.5, 0, t.y + 0.5 + side.y * 0.47)
				b.box(at + Vector3(0, 0.34, 0), Vector3(1.0, 0.07, 0.07), Color("#6a4a2a"))
				b.box(at + Vector3(-0.45, 0.14, 0), Vector3(0.09, 0.55, 0.09), Color("#5a3e22"))
	b.tex = "grain"
	for s in map.structures:
		var at := terrain.on_ground(s.pos)
		if s.type == "minhapi_statue" or s.type == "statue_small":
			var statue := Models.statue()
			statue.position = at + (Vector3(0, 0, 0.5) if s.type == "minhapi_statue" else Vector3.ZERO)
			statue.scale = Vector3.ONE * (1.0 if s.type == "minhapi_statue" else 0.42)
			_static.add_child(statue)
		elif s.type == "house":
			var roof := Models.Builder.new()
			Models.structure(b, s.type, at, roof)
			var node := roof.node()
			_static.add_child(node)
			_roofs.append({"node": node, "at": at})
		else:
			Models.structure(b, s.type, at)
	# Scenery goes in square patches, so what is out of view is not drawn, and
	# ground litter stops being drawn at a distance.
	var woods := {}
	var litter := {}
	for p in map.props:
		Models.prop(_patch(woods, p), def.prop, terrain.on_ground(p), Color(def.prop_color), rng)
	terrain.decorate(func(at: Vector3, big: bool) -> Models.Builder:
		return _patch(woods if big else litter, Vector2i(int(at.x), int(at.z)), "" if big else "grain"))
	_static.add_child(b.node())
	for patch in woods.values():
		_static.add_child(patch.node())
	for key in litter:
		var node: MeshInstance3D = litter[key].node()
		# Move the node to the patch's centre and the vertices back, so that
		# the range is measured from the patch, not from the corner of the map.
		var centre: Vector3 = node.mesh.get_aabb().get_center()
		node.mesh = _recentred(node.mesh, centre)
		node.position = centre
		node.visibility_range_end = LITTER_DISTANCE
		_static.add_child(node)
	for obj in map.objects:
		_place_object(obj, false)

const PATCH := 16
const LITTER_DISTANCE := 34.0

func _patch(patches: Dictionary, t: Vector2i, fixed: String = "") -> Models.Builder:
	var key := Vector2i(floori(float(t.x) / PATCH), floori(float(t.y) / PATCH))
	if not patches.has(key):
		patches[key] = Models.Builder.new()
		if fixed != "":
			patches[key].fixed = fixed
	return patches[key]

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
	node.position = ground_at(obj.pos) if def.model != "pool" else world_pos(obj.pos)
	_static.add_child(node)
	objects[obj.id] = {"node": node, "spent": spent}

func ground_at(t: Vector2i) -> Vector3:
	return terrain.on_ground(t) if terrain else world_pos(t)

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
		if p.doing != "":
			# Face what is being worked on.
			for obj in map.objects:
				if Sim._adjacent(obj.pos, p.pos):
					_face(m.node, world_pos(obj.pos) - world_pos(p.pos))
					break
	for event in s.events:
		if event.t == "fall":
			_burst(ground_at(Vector2i(event.x, event.y)) + Vector3(0, 0.6, 0), Color("#fff2b0"))
		if event.t == "hit":
			if event.style != "melee":
				_shot(Vector2i(event.fx, event.fy), Vector2i(event.x, event.y), event.style)
			var from := Vector2i(event.fx, event.fy)
			for m in movers.values():
				if m.data.pos == from:
					m.swing = 0.4
					var held: String = m.data.get("equip", {}).get("weapon", "")
					m.style = "sorcery" if event.style == "sorcery" else (DB.item(held).get("damage", "") if held != "" else "")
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
	var start := ground_at(from) + Vector3(0, 0.95, 0)
	var end := ground_at(to) + Vector3(0, 0.75, 0)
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
			b.frustum(ground_at(t) + Vector3(0, 0.05, 0), 0.62, 0.62, 0.02, 4, color, PI / 4.0)
	_hazards = b.node()
	add_child(_hazards)

func _mover(key: String, data: Dictionary, look: String, colors: Dictionary, equip: Dictionary, extra: Dictionary, stamp: String, seen: Dictionary) -> void:
	seen[key] = true
	var m: Dictionary = movers.get(key, {})
	var goal := ground_at(data.pos)
	if m.is_empty() or m.look != stamp:
		var node := Models.character(look, colors, equip, extra)
		node.position = goal if m.is_empty() else m.node.position
		if not m.is_empty():
			node.rotation.y = m.node.rotation.y
			m.node.queue_free()
		add_child(node)
		m = {"node": node, "path": [], "t": 0.0, "swing": m.get("swing", 0.0), "walk": 0.0, "look": stamp,
			"style": "", "tool": false, "tool_kind": ""}
		movers[key] = m
	m.data = data
	var path: Array = [m.node.position]
	for step in data.steps:
		path.append(ground_at(step))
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
	_clock += delta
	_hide_roofs()
	if _water:
		(_water.material_override as StandardMaterial3D).uv1_offset = Vector3(_clock * 0.035, 0, _clock * 0.02)
	for m in movers.values():
		_animate(m, delta)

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
	var moving: bool = m.path.size() > 1 and m.t < 1.0
	if moving:
		m.t = minf(m.t + delta / Sim.TICK, 1.0)
		var f: float = m.t * (m.path.size() - 1)
		var i := mini(int(f), m.path.size() - 2)
		node.position = m.path[i].lerp(m.path[i + 1], f - i)
		_face(node, m.path[i + 1] - m.path[i])
		m.walk += delta * 11.0
	m.swing = maxf(m.swing - delta, 0.0)
	var stride: float = sin(m.walk) * 0.7 if moving else 0.0
	var breath := sin(_clock * 2.2 + node.position.x)
	var pose := {"leg_l": Vector3(stride, 0, 0), "leg_r": Vector3(-stride, 0, 0),
		"arm_l": Vector3(-stride * 0.8, 0, -0.06 - breath * 0.012), "arm_r": Vector3(stride * 0.8, 0, 0.06 + breath * 0.012)}
	var doing: String = "" if moving else m.data.get("doing", "")
	var weapon: Node3D = node.get_node_or_null("arm_r/weapon")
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
		var t: float = sin((1.0 - m.swing / 0.4) * PI)
		match m.style:
			"stab":
				pose.arm_r = Vector3(-1.45 * t, 0, 0)
			"slash":
				pose.arm_r = Vector3(-1.9 * t, 0, 0.9 - 1.8 * (1.0 - m.swing / 0.4))
			"pierce":
				pose.arm_r = Vector3(-1.5 * t, 0, 0)
				pose.arm_l = Vector3(-1.5 * t, 0, 0.5 * t)
			"sorcery":
				pose.arm_r = Vector3(-2.5 * t, 0, 0.4 * t)
				pose.arm_l = Vector3(-2.5 * t, 0, -0.4 * t)
			_:
				pose.arm_r = Vector3(-2.4 * t, 0, 0)
	for part in pose:
		var limb: Node3D = node.get_node_or_null(part)
		if limb:
			limb.rotation = pose[part]
	var torso: Node3D = node.get_node_or_null("torso")
	if torso:
		torso.scale = Vector3(1.0, 1.0 + breath * 0.008, 1.0)
		torso.rotation.y = stride * 0.08
	# A small rise and fall with each step.
	if moving:
		node.position.y += absf(cos(m.walk)) * 0.035

## Puts the right tool in hand while working, and takes it away after.
func _hold_tool(m: Dictionary, doing: String) -> void:
	var kind: String = {"woodcutting": "bronze_battleaxe", "mining": "pickaxe", "smithing": "bronze_warhammer",
		"construction": "bronze_warhammer"}.get(doing, "")
	if m.tool_kind == kind:
		return
	m.tool_kind = kind
	var held: Node = m.node.get_node_or_null("arm_r/tool")
	if held:
		held.name = "old_tool"
		held.queue_free()
	m.tool = kind != ""
	var arm: Node3D = m.node.get_node_or_null("arm_r")
	if arm and kind != "":
		var b := Models.Builder.new()
		b.tex = "metal"
		if kind == "pickaxe":
			b.box(Vector3(0, -0.54, 0.26), Vector3(0.05, 0.05, 0.56), Color("#6a4a2a"))
			b.box(Vector3(0, -0.54, 0.52), Vector3(0.05, 0.44, 0.07), Color("#c08a50"))
		else:
			Models._weapon(b, kind)
		var mesh := b.node()
		mesh.name = "tool"
		arm.add_child(mesh)
