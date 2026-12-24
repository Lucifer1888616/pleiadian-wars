# SPDX-License-Identifier: MIT
## The rules of one mission. No nodes, drawing, sound or device input: callers
## pass in each player's held buttons and read back state and events, so the
## same code runs in the game and in headless tests.
extends RefCounted

const Data := preload("res://src/heroes.gd")

const GROUND := 208.0
const UPPER := 112.0
const GRAVITY := 720.0
const VIEW_W := 320.0
const STAND_H := 40.0
const CROUCH_H := 24.0
const BUTTONS := ["left", "right", "up", "down", "jump", "fire", "special", "tech", "swap"]
const TAG_KEYS := ["hero", "hp", "max_hp", "pistol", "rifle", "dual", "energy"]

var mission: Dictionary
var length := 2000.0
var players: Array = []
var enemies: Array = []
var bullets: Array = []
var fx: Array = []
var doors: Array = []
var crates: Array = []
var captives: Array = []
var terminals: Array = []
var relics: Array = []
var pickups: Array = []
var spawners: Array = []
var hazards: Array = []
var scroll := 0.0             # forced scrolling, pixels per second
var loops: Array = []         # stretches that repeat until enough consoles are on
var looped := 0
var gravity := 1.0
var belts: Array = []         # [x0, x1, floor, pixels per second]
var pylons: Array = []        # only Sir Jacob's melee breaks these
var trail: Array = []         # where the lead disciple has been (memory echo)
var echo_wait := 0.0
var lulls: Array = []         # [x0, x1, floor]: comfort that asks you to stay
var truce := false            # the ceasefire has taken hold
var integrity := 100.0        # a collapsing world, held together by stabilizers
var pending: Array = []        # enemies not yet on screen
var boss = null
var cam := 0.0
var time := 0.0
var phase := "advance"         # advance, defense, boss, cleared
var cleared_time := 0.0
var checkpoint := 40.0
var checkpoint_index := -1
var wipe_time := 0.0
var altar_hp := 0.0
var wave := -1
var wave_queue: Array = []
var wave_delay := 0.0
var events: Array = []         # {type: sfx|msg|music|shake, value}
var stats := {"kills": 0, "score": 0, "damage": 0, "continues": 0, "secrets": 0, "shots": 0}
var rng := RandomNumberGenerator.new()


func setup(data: Dictionary, heroes: Array, seed_value := 1) -> void:
	mission = data
	length = float(data.length)
	rng.seed = seed_value
	for d in data.get("doors", []):
		doors.append({"x": float(d.x), "y": floor_y(d.floor), "type": d.get("type", "plain"),
			"used": false, "open": 0.0, "revealed": d.get("type", "") != "hidden"})
	for c in data.get("crates", []):
		crates.append({"x": float(c[0]), "y": floor_y(c[1])})
	for c in data.get("captives", []):
		captives.append({"x": float(c[0]), "y": floor_y(c[1]), "freed": false, "t": 0.0})
	for c in data.get("terminals", []):
		terminals.append({"x": float(c[0]), "y": floor_y(c[1]), "on": false, "progress": 0.0,
			"who": c[2] if c.size() > 2 else ""})
	for c in data.get("relics", []):
		relics.append({"x": float(c[0]), "y": floor_y(c[1]), "taken": false})
	for c in data.get("pickups", []):
		pickups.append({"x": float(c[0]), "y": floor_y(c[1]), "kind": c[2]})
	scroll = float(data.get("scroll", 0.0))
	loops = data.get("loops", [])
	gravity = float(data.get("gravity", 1.0))
	belts = data.get("belts", [])
	lulls = data.get("lulls", [])
	for c in data.get("pylons", []):
		var kind: String = c[2] if c.size() > 2 else "jacob"
		var tough: int = 8 if kind == "jacob" else 6
		pylons.append({"x": float(c[0]), "y": floor_y(c[1]), "hp": tough, "max": tough, "kind": kind, "flash": 0.0})
	for h in data.get("hazards", []):
		hazards.append({"x": float(h.x), "y": floor_y(h.floor), "type": h.type, "on": float(h.get("on", 1.2)),
			"off": float(h.get("off", 1.8)), "phase": float(h.get("phase", 0.0)), "link": int(h.get("link", -1)),
			"age": -1.0})
	for s in data.get("spawners", []):
		spawners.append({"door": int(s.door), "type": s.type, "count": int(s.count), "every": float(s.every), "t": 1.0})
	_fill_pending(0.0)
	for i in heroes.size():
		players.append(_new_player(i, heroes[i], 40.0 + i * 18.0))


func floor_y(f) -> float:
	return UPPER if int(f) == 1 else GROUND


func arena_x() -> float:
	return length - VIEW_W


func _fill_pending(from_x: float) -> void:
	pending.clear()
	for e in mission.get("enemies", []):
		if float(e[0]) > from_x:
			pending.append(e)


func _new_player(index: int, hero: String, x: float) -> Dictionary:
	var h: Dictionary = Data.HEROES[hero]
	# The final equipment Min-Hapi grants after the siege.
	var blessed: bool = mission.get("blessed", false)
	var reserve: Array = []
	for other in mission.get("tag", []):
		if other != hero:
			var o: Dictionary = Data.HEROES[other]
			var hp: int = o.hp + (2 if blessed else 0)
			reserve.append({"hero": other, "hp": hp, "max_hp": hp, "pistol": o.pistol,
				"rifle": o.rifle + (30 if blessed else 0), "dual": 0, "energy": 100.0 if blessed else 60.0})
	var bonus := 2 if blessed else 0
	return {"lull": 0.0, "comfort": 0.0, "reserve": reserve, "swap_t": 0.0, "index": index, "hero": hero, "x": x, "y": GROUND, "vx": 0.0, "vy": 0.0, "face": 1,
		"grounded": true, "drop": 0.0, "crouch": false, "hp": h.hp + bonus, "max_hp": h.hp + bonus,
		"pistol": h.pistol, "rifle": h.rifle + bonus * 15, "dual": 0, "energy": 100.0 if blessed else 60.0, "inv": 1.0, "cool": 0.0,
		"shoot_t": 0.0, "melee_t": 0.0, "hurt_t": 0.0, "walk": 0.0, "door": -1, "door_t": 0.0,
		"down": false, "revive": 0.0, "dead_t": 0.0, "resonance": 0.0, "bastion": 0.0, "shield": false,
		"charge": 0.0, "camo": false, "regen": 0.0, "arm_t": 0.0, "prev": {}}


func emit(type: String, value = null) -> void:
	events.append({"type": type, "value": value})


func sfx(n: String) -> void:
	emit("sfx", n)


func platform_at(x: float, y: float) -> bool:
	if absf(y - GROUND) < 0.5:
		return true
	if absf(y - UPPER) < 0.5:
		for l in mission.get("ledges", []):
			if x >= float(l[0]) and x <= float(l[1]):
				return true
	return false


# ---------------------------------------------------------------- main step ---
func step(inputs: Array, dt: float) -> void:
	time += dt
	if phase == "cleared":
		cleared_time += dt
	for i in players.size():
		var held: Dictionary = inputs[i] if i < inputs.size() else {}
		var p: Dictionary = players[i]
		var pressed := {}
		for b in BUTTONS:
			pressed[b] = held.get(b, false) and not p.prev.get(b, false)
		_step_player(p, held, pressed, dt)
		p.prev = held.duplicate()
	_step_camera(dt)
	_step_echo(dt)
	_step_spawns(dt)
	for e in enemies:
		_step_enemy(e, dt)
	enemies = enemies.filter(func(e): return not (e.dead and e.t > 0.7))
	if boss != null:
		_step_boss(dt)
	_step_bullets(dt)
	_step_hazards(dt)
	_step_objectives(dt)
	_step_loops()
	_step_truce()
	_step_collapse(dt)
	_step_phase(dt)
	for f in fx:
		f.t += dt
	fx = fx.filter(func(f): return f.t < f.life)
	for d in doors:
		d.open = maxf(0.0, d.open - dt)


func alive_players() -> Array:
	return players.filter(func(p): return not p.down)


func _step_player(p: Dictionary, held: Dictionary, pressed: Dictionary, dt: float) -> void:
	var h: Dictionary = Data.HEROES[p.hero]
	for k in ["inv", "cool", "shoot_t", "melee_t", "hurt_t", "drop", "resonance", "bastion", "charge", "arm_t", "swap_t"]:
		p[k] = maxf(0.0, p[k] - dt)
	if p.down:
		p.dead_t += dt
		# A tag partner steps in for a fallen disciple.
		if p.dead_t > 1.0 and next_partner(p) >= 0:
			_tag(p)
			p.down = false
			p.inv = 2.0
		return
	p.energy = minf(100.0, p.energy + 4.0 * dt)
	p.shield = false

	# ---- inside a doorway: concealed and safe
	if p.door >= 0:
		p.door_t += dt
		doors[p.door].open = 0.0
		if p.hero == "moshe" and p.hp < p.max_hp and p.energy >= 25.0:
			p.regen += dt
			if p.regen >= 1.6:
				p.regen = 0.0
				p.energy -= 25.0
				p.hp += 1
				sfx("pickup")
		var left_behind: bool = scroll > 0.0 and doors[p.door].x < cam + 10.0
		if left_behind or p.door_t > 0.25 and (pressed.down or pressed.up or pressed.jump or pressed.fire):
			doors[p.door].open = 0.3
			p.door = -1
			p.inv = maxf(p.inv, 0.35)
			sfx("door")
		return

	var controllable: bool = p.hurt_t <= 0.0
	if suppressed(p):
		p.energy = maxf(0.0, p.energy - 18.0 * dt)
	controllable = _step_lull(p, pressed, dt) and controllable
	if pressed.get("swap", false) and controllable and p.grounded and p.swap_t <= 0.0 \
			and next_partner(p) >= 0:
		_tag(p)
		h = Data.HEROES[p.hero]
	var dir := 0
	if controllable:
		dir = int(held.get("right", false)) - int(held.get("left", false))
	p.crouch = controllable and p.grounded and held.get("down", false) and not held.get("jump", false)

	# ---- technique button
	if p.hero == "moshe":
		if held.get("tech", false) and p.energy > 1.0 and controllable and p.grounded:
			p.shield = true
			p.energy = maxf(0.0, p.energy - 22.0 * dt)
			if pressed.tech:
				sfx("shield")
	elif p.hero == "jacob":
		if pressed.tech and p.energy >= 25.0 and p.grounded and controllable:
			p.energy -= 25.0
			p.charge = 0.45
			p.inv = maxf(p.inv, 0.5)
			sfx("special")
	elif p.hero == "sean":
		if pressed.tech:
			if p.camo:
				p.camo = false
			elif p.energy >= 20.0:
				p.camo = true
				sfx("shield")
		if p.camo:
			p.energy -= 17.0 * dt
			if p.energy <= 0.0:
				p.energy = 0.0
				p.camo = false

	# ---- special ability
	if pressed.special and controllable:
		_special(p)

	# ---- movement
	var speed: float = h.speed
	if p.crouch or p.shield:
		speed = 0.0
	if p.melee_t > 0.0 or (p.shoot_t > 0.12 and p.grounded):
		speed = 0.0
	if dir != 0 and controllable:
		p.face = dir
	p.vx = dir * speed
	if p.charge > 0.0:
		p.vx = p.face * 230.0
		for k in pylons:
			if k.hp > 0 and k.flash <= 0.0 and absf(k.x - p.x) < 16 and absf(k.y - p.y) < 6:
				_hit_pylon(k, 3, p)
		for e in _targets():
			if _overlap(p.x + p.face * 10, p.y, 22, 40, e) and e.hit_cd <= 0.0:
				_damage_target(e, 3, p)
				e.hit_cd = 0.5
	p.x += p.vx * dt
	if p.vx != 0.0 and p.grounded:
		p.walk += dt * absf(p.vx) / 11.0

	if pressed.jump and p.grounded and controllable:
		if held.get("down", false) and p.y < GROUND - 1:
			p.drop = 0.22
			p.grounded = false
			p.vy = 30.0
		elif held.get("up", false) and p.y > UPPER + 1 and platform_at(p.x, UPPER):
			p.vy = -408.0 * sqrt(gravity)
			p.grounded = false
			sfx("jump")
		else:
			p.vy = -215.0 * (1.0 if gravity >= 1.0 else sqrt(gravity) * 1.1)
			p.grounded = false
			sfx("jump")

	_physics(p, dt)
	_ride_belt(p, dt)
	p.x = clampf(p.x, maxf(8.0, cam + 8.0), minf(length - 8.0, cam + VIEW_W - 8.0))

	# ---- doorways, revival
	var busy: bool = false
	if held.get("up", false) and p.grounded and controllable:
		for other in players:
			if other != p and other.down and absf(other.x - p.x) < 18 and absf(other.y - p.y) < 6:
				other.revive += dt
				busy = true
				if other.revive >= 1.2:
					other.down = false
					other.revive = 0.0
					other.hp = maxi(1, other.max_hp / 2)
					other.inv = 2.0
					sfx("rescue")
					emit("msg", "%s REVIVED" % Data.HEROES[other.hero].name)
		for t in terminals:
			if not t.on and absf(t.x - p.x) < 12 and absf(t.y - p.y) < 4:
				busy = true
		for i in doors.size():
			var d: Dictionary = doors[i]
			if not d.revealed and absf(d.x - p.x) < 16 and absf(d.y - p.y) < 4 and p.hero == "moshe":
				d.revealed = true
				sfx("terminal")
				emit("msg", "DIMENSIONAL PERCEPTION: HIDDEN DOOR")
				busy = true
	if not busy and pressed.up and not held.get("jump", false) and p.grounded and controllable and p.charge <= 0.0:
		for i in doors.size():
			var d: Dictionary = doors[i]
			if d.revealed and absf(d.x - p.x) < 11 and absf(d.y - p.y) < 4 and not _door_taken(i):
				_enter_door(p, i)
				return

	# ---- attack
	if pressed.fire and controllable and p.charge <= 0.0 and p.cool <= 0.0:
		if held.get("up", false):
			_heavy(p)
		else:
			_attack(p)
	elif held.get("fire", false) and controllable and p.charge <= 0.0 and p.cool <= 0.0 and p.rifle > 0:
		_attack(p)


func _physics(a: Dictionary, dt: float) -> void:
	if a.grounded:
		if not platform_at(a.x, a.y):
			a.grounded = false
			a.vy = 0.0
		return
	var before: float = a.y
	a.vy += GRAVITY * gravity * dt
	a.y += a.vy * dt
	if a.vy > 0.0:
		for level in [UPPER, GROUND]:
			if before <= level and a.y >= level and platform_at(a.x, level):
				if level == UPPER and a.get("drop", 0.0) > 0.0:
					continue
				a.y = level
				a.vy = 0.0
				a.grounded = true
				return


func _door_taken(i: int) -> bool:
	return players.any(func(p): return p.door == i)


func _enter_door(p: Dictionary, i: int) -> void:
	var d: Dictionary = doors[i]
	p.door = i
	p.door_t = 0.0
	p.regen = 0.0
	p.x = d.x
	p.shield = false
	sfx("door")
	if d.type == "false":
		_spring_trap(p, i)
		return
	if d.used:
		return
	d.used = true
	match d.type:
		"ammo":
			p.pistol = mini(99, p.pistol + 30)
			emit("msg", "PISTOL CELLS +30")
		"rifle":
			p.rifle = mini(99, p.rifle + 40)
			emit("msg", "PLEIADIAN PULSE RIFLE")
		"dual":
			p.dual = 30
			emit("msg", "TWIN PHOTONIC PISTOLS")
		"health":
			p.hp = p.max_hp
			emit("msg", "THE ANKH RESTORES YOU")
		"hidden":
			stats.secrets += 1
			stats.score += 1000
			p.energy = 100.0
			p.rifle = mini(99, p.rifle + 30)
			emit("msg", "SACRED CACHE FOUND")
		_:
			d.used = false
			return
	sfx("pickup")


## A counterfeit refuge throws the disciple back out and releases its keeper.
func _spring_trap(p: Dictionary, i: int) -> void:
	var d: Dictionary = doors[i]
	p.door = -1
	d.open = 0.6
	if not d.used:
		d.used = true
		spawn_enemy("usher", d.x, d.y, -p.face).alert = true
	p.inv = 0.0
	_hurt_player(p, 1, d.x + p.face * 8.0)
	emit("msg", "A COUNTERFEIT REFUGE")


func _attack(p: Dictionary) -> void:
	var h: Dictionary = Data.HEROES[p.hero]
	for e in _targets():
		var dx: float = (e.x - p.x) * p.face
		if dx > -4 and dx < h.reach + e.w * 0.5 and absf(e.y - p.y) < 20:
			_melee(p, h.reach, h.melee)
			return
	for k in pylons:
		var gap: float = (k.x - p.x) * p.face
		if k.hp > 0 and gap > -4 and gap < h.reach + 6 and absf(k.y - p.y) < 20:
			_melee(p, h.reach, h.melee)
			return
	var my: float = p.y - (15.0 if p.crouch else 27.0)
	var mx: float = p.x + p.face * 15.0
	var double := 2 if p.resonance > 0.0 else 1
	if p.rifle > 0:
		p.rifle -= 1
		p.cool = 0.14
		_bullet(mx, my, p.face * 330.0, 0.0, true, 2 * double, "rifle", p)
		sfx("rifle")
	elif p.pistol > 0:
		p.pistol -= 1
		p.cool = 0.2 if p.hero == "sean" else 0.26
		var kind := "orb" if p.hero == "sean" else "bolt"
		_bullet(mx, my, p.face * 270.0, 0.0, true, double, kind, p)
		if p.dual > 0:
			p.dual -= 1
			_bullet(mx - p.face * 6.0, my + 4.0, p.face * 270.0, 0.0, true, double, kind, p)
		sfx("shot")
	else:
		sfx("empty")
		_melee(p, h.reach, h.melee)
		return
	stats.shots += 1
	p.shoot_t = 0.2
	p.camo = false


func _melee(p: Dictionary, reach: float, dmg: int) -> void:
	p.melee_t = 0.3
	p.cool = 0.36
	p.camo = false
	sfx("melee")
	if p.resonance > 0.0:
		dmg *= 2
	for e in _targets():
		var dx: float = (e.x - p.x) * p.face
		if dx > -6 and dx < reach + e.w * 0.5 and absf(e.y - p.y) < 30:
			_damage_target(e, dmg, p, true)
	for k in pylons:
		var gap: float = (k.x - p.x) * p.face
		if k.hp > 0 and gap > -6 and gap < reach + 8 and absf(k.y - p.y) < 30:
			_hit_pylon(k, dmg, p)
	for b in bullets:
		if not b.friendly and absf(b.x - (p.x + p.face * 14)) < 16 and absf(b.y - (p.y - 22)) < 22:
			_reflect(b)


## Up + fire: each disciple's heavy weapon.
func _heavy(p: Dictionary) -> void:
	var h: Dictionary = Data.HEROES[p.hero]
	if p.hero == "jacob" and p.energy >= 30.0 and p.grounded:
		p.energy -= 30.0
		p.melee_t = 0.45
		p.cool = 0.7
		sfx("boom")
		emit("shake", 0.25)
		fx.append({"kind": "quake", "x": p.x, "y": p.y, "t": 0.0, "life": 0.35})
		for k in pylons:
			if k.hp > 0 and absf(k.x - p.x) < 72 and absf(k.y - p.y) < 20:
				_hit_pylon(k, 4, p)
		for e in _targets():
			if absf(e.x - p.x) < 72 and absf(e.y - p.y) < 20:
				_damage_target(e, 4, p, true)
				e.stun = 1.5 if e != boss else 0.4
		return
	_melee(p, h.reach + 4.0, h.melee + 1)
	if p.hero == "sean":
		for b in bullets:
			if not b.friendly and absf(b.x - p.x) < 34 and absf(b.y - (p.y - 22)) < 30:
				_reflect(b)


func _reflect(b: Dictionary) -> void:
	b.vx = -b.vx
	b.vy = 0.0
	b.friendly = true
	b.kind = "orb"
	sfx("shield")


func suppressed(p: Dictionary) -> bool:
	return pylons.any(func(k): return k.kind == "suppress" and k.hp > 0 and absf(k.x - p.x) < 100.0)


## False while a disciple has been lulled to rest. Jumping wakes them.
func _step_lull(p: Dictionary, pressed: Dictionary, dt: float) -> bool:
	var inside := false
	for l in lulls:
		if p.grounded and p.x >= float(l[0]) and p.x <= float(l[1]) and absf(p.y - floor_y(l[2])) < 1.0:
			inside = true
	if not inside:
		p.lull = move_toward(p.lull, 0.0, dt * 2.0)
		return true
	var before: float = p.lull
	p.lull += dt
	p.energy = maxf(0.0, p.energy - 12.0 * dt)
	p.comfort += dt
	if p.comfort >= 2.5 and p.hp < p.max_hp:
		p.comfort = 0.0
		p.hp += 1
		sfx("pickup")
	if p.lull < 2.5:
		return true
	if before < 2.5:
		emit("msg", "REST NOW. NOTHING IS ASKED OF YOU. (JUMP)")
	if pressed.get("jump", false):
		p.lull = -2.0
		return true
	return false


func _special(p: Dictionary) -> void:
	if suppressed(p):
		emit("msg", "ARCHONIC SUPPRESSION: BREAK THE OBELISK")
		return
	if p.energy < 60.0:
		emit("msg", "RESONANCE TOO LOW")
		return
	p.energy -= 60.0
	sfx("special")
	emit("shake", 0.2)
	match p.hero:
		"moshe":
			p.resonance = 7.0
			p.inv = maxf(p.inv, 0.5)
			emit("msg", "PROPHETIC RESONANCE")
		"jacob":
			p.bastion = 6.0
			emit("msg", "BASTION OF MIN-HAPI")
		"sean":
			emit("msg", "OPEN CURRENT")
			fx.append({"kind": "wave", "x": p.x, "y": p.y - 20, "t": 0.0, "life": 0.6})
			for e in enemies:
				if not e.dead and e.x > cam - 16 and e.x < cam + VIEW_W + 16:
					if e.type in ["drone", "cherub", "turret", "echo"]:
						_damage_target(e, 99, p)
					else:
						e.stun = 4.5
						e.shield = false
			if boss != null and not boss.dead:
				boss.stun = 2.5
				boss.shield = false
				boss.shield_cd = 9.0
			for d in doors:
				if not d.revealed and absf(d.x - p.x) < VIEW_W:
					d.revealed = true
					emit("msg", "OPEN CURRENT: PASSAGE REVEALED")
			bullets = bullets.filter(func(b): return b.friendly)


# ------------------------------------------------------------------ camera ---
func _step_camera(dt: float) -> void:
	var live := alive_players()
	if live.is_empty():
		return
	var target := 0.0
	for p in live:
		target += p.x + p.face * 30.0
	target = target / live.size() - VIEW_W * 0.45
	if live.size() > 1:
		# Never push the rearmost player off screen.
		var back := length
		for p in live:
			back = minf(back, p.x)
		target = minf(target, back - 16.0)
	var lo := 0.0
	var hi := length - VIEW_W
	if phase == "defense" or phase == "boss":
		lo = arena_x()
	elif not _gate_open():
		hi = minf(hi, arena_x() - 8.0)
	target = clampf(target, lo, hi)
	var next: float = move_toward(cam, target, (260.0 if phase != "advance" else 190.0) * dt)
	if scroll > 0.0 and phase == "advance":
		# The pursuit never waits and never goes back.
		next = minf(length - VIEW_W, maxf(next, cam + (scroll * dt if time > 3.0 else 0.0)))
		enemies = enemies.filter(func(e): return e.x > next - 40.0)
	cam = next


# ----------------------------------------------------------------- enemies ---
func spawn_enemy(type: String, x: float, y: float, face := -1) -> Dictionary:
	var s: Dictionary = Data.ENEMIES[type]
	var e := {"type": type, "x": x, "y": y, "vx": 0.0, "vy": 0.0, "face": face, "home": x, "hp": s.hp,
		"grounded": true, "drop": 0.0, "cool": rng.randf_range(0.6, 1.4), "aim": 0.0, "low": false,
		"stun": 0.0, "hit_cd": 0.0, "shoot_t": 0.0, "walk": 0.0, "dead": false, "t": 0.0, "alert": false,
		"other_floor": 0.0, "w": 18.0, "h": 40.0, "shield": type == "trooper" or type == "enforcer", "siege": false, "burst": 0.0}
	if type == "turret":
		e.h = 30.0
	if type == "hatchling" or type == "crawler":
		e.h = 20.0
	if is_flyer(type):
		e.y = y - 30.0
		e.base = e.y
		e.h = 14.0
		e.grounded = false
	enemies.append(e)
	return e


func _step_spawns(dt: float) -> void:
	for i in range(pending.size() - 1, -1, -1):
		var q = pending[i]
		if float(q[0]) < cam + VIEW_W + 24:
			spawn_enemy(q[2], float(q[0]), floor_y(q[1]))
			pending.remove_at(i)
	if phase != "advance":
		return
	for s in spawners:
		var d: Dictionary = doors[s.door]
		if s.count <= 0 or d.x < cam - 8 or d.x > cam + VIEW_W + 8 or _door_taken(s.door):
			continue
		s.t -= dt
		if s.t <= 0.0:
			s.t = s.every
			s.count -= 1
			d.open = 0.6
			var e := spawn_enemy(s.type, d.x, d.y, -1)
			e.alert = true
			sfx("door")


## The closest player an enemy at (x, y) can currently see.
func _seen(e: Dictionary, reach: float, any_floor := false):
	var best = null
	var best_d := reach
	for p in players:
		if p.down or p.door >= 0 or p.camo:
			continue
		if not any_floor and absf(p.y - e.y) > 26:
			continue
		var d: float = absf(p.x - e.x)
		if d < best_d:
			best = p
			best_d = d
	return best


func _step_enemy(e: Dictionary, dt: float) -> void:
	e.hit_cd = maxf(0.0, e.hit_cd - dt)
	if e.dead:
		e.t += dt
		if not e.grounded and not is_flyer(e.type):
			_physics(e, dt)
		return
	var s: Dictionary = Data.ENEMIES[e.type]
	e.shoot_t = maxf(0.0, e.shoot_t - dt)
	if e.stun > 0.0:
		e.stun -= dt
		e.aim = 0.0
		if not is_flyer(e.type):
			_physics(e, dt)
		return
	e.cool -= dt
	e.vx = 0.0
	if e.type == "echo":
		if not trail.is_empty():
			e.x = trail[0].x
			e.y = trail[0].y
			e.face = trail[0].face
		for p in players:
			if absf(p.x - e.x) < 9 and absf(p.y - e.y) < 30:
				_hurt_player(p, 1, p.x)
		return
	if e.burst > 0.0:
		e.burst -= dt
		if e.burst <= 0.0:
			e.low = not e.low
			e.shoot_t = 0.25
			_bullet(e.x + e.face * 16, e.y - (15.0 if e.low else 30.0), e.face * 125.0, 0.0, false, 1, "heavy", e)
			sfx("enemy_shot")

	if is_flyer(e.type):
		var p = _seen(e, s.range, true)
		e.walk += dt * 6.0
		e.y = e.base + sin(e.walk * 0.7) * 6.0
		if p != null:
			e.face = 1 if p.x > e.x else -1
			if absf(p.x - e.x) > 60:
				e.x += e.face * s.speed * dt
			if e.cool <= 0.0:
				e.cool = s.cool
				var dir := Vector2(p.x - e.x, (p.y - 20) - e.y).normalized() * 110.0
				_bullet(e.x + e.face * 8, e.y, dir.x, dir.y, false, 1, "enemy", e)
				sfx("enemy_shot")
		return

	if e.get("peace", false):
		e.aim = 0.0
		_physics(e, dt)
		return
	var altar := altar_x()
	var target = _seen(e, s.range)
	if target == null and e.alert:
		target = _seen(e, 400.0)
	if mission.get("ceasefire", false):
		var rival = _rival(e, s.range)
		if rival != null and (target == null or absf(rival.x - e.x) < absf(target.x - e.x)):
			target = rival

	if e.aim > 0.0:
		e.aim -= dt
		if e.aim <= 0.0:
			_enemy_strike(e, s)
	elif e.siege and (target == null or absf(target.x - e.x) > 90):
		# Defence phase: press on towards the altar.
		var d: float = altar - e.x
		e.face = 1 if d > 0 else -1
		if absf(d) > 20:
			e.vx = e.face * s.speed * 0.8
		elif e.cool <= 0.0:
			e.aim = s.aim
	elif target != null:
		e.alert = true
		e.face = 1 if target.x > e.x else -1
		var d: float = absf(target.x - e.x)
		if is_brawler(e.type) or e.type == "mantid" and e.cool > 0.6:
			if d > 20:
				e.vx = e.face * s.speed
			elif e.cool <= 0.0:
				e.aim = s.aim
		elif d > 130:
			e.vx = e.face * s.speed
		elif e.cool <= 0.0:
			e.aim = s.aim
			e.low = rng.randf() < 0.35
		elif d < 36 and e.cool > 0.5:
			e.vx = -e.face * s.speed * 0.6
	else:
		# Patrol around the post.
		if absf(e.x - e.home) > 36:
			e.face = 1 if e.home > e.x else -1
		e.vx = e.face * s.speed * 0.5

	# Follow a player to the other storey after a while.
	var far = _seen(e, 120.0, true)
	if e.type != "turret" and e.alert and far != null and absf(far.y - e.y) > 40 and far.grounded and e.grounded:
		e.other_floor += dt
		if e.other_floor > 2.4:
			e.other_floor = 0.0
			if far.y < e.y and platform_at(e.x, UPPER):
				e.vy = -408.0 * sqrt(gravity)
				e.grounded = false
			elif far.y > e.y:
				e.drop = 0.25
				e.grounded = false
				e.vy = 30.0
	e.drop = maxf(0.0, e.drop - dt)
	if e.vx != 0.0:
		var nx: float = e.x + e.vx * dt
		if e.y < GROUND - 1 and e.grounded and not platform_at(nx, e.y):
			e.face = -e.face
		else:
			e.x = clampf(nx, 8.0, length - 8.0)
			e.walk += dt * absf(e.vx) / 11.0
	_physics(e, dt)
	if e.type != "turret":
		_ride_belt(e, dt)


func is_flyer(type: String) -> bool:
	return type == "drone" or type == "cherub"


## Which army a simulated soldier was written into.
func faction(type: String) -> int:
	return 1 if type == "pleiad" else 0


## The nearest soldier of the other army, while the recursive war still runs.
func _rival(e: Dictionary, reach: float):
	var best = null
	for o in enemies:
		if not o.dead and faction(o.type) != faction(e.type) and absf(o.y - e.y) < 26 and absf(o.x - e.x) < reach:
			reach = absf(o.x - e.x)
			best = o
	return best


func is_brawler(type: String) -> bool:
	return type in ["acolyte", "hatchling", "vessel", "crawler"]


func _enemy_strike(e: Dictionary, s: Dictionary) -> void:
	e.cool = s.cool * rng.randf_range(0.85, 1.25)
	if e.siege and absf(e.x - altar_x()) <= 24:
		altar_hp = maxf(0.0, altar_hp - 3.0)
		e.shoot_t = 0.25
		sfx("hit")
		return
	if is_brawler(e.type) or e.type == "mantid" and _seen(e, 30.0) != null:
		e.shoot_t = 0.3
		sfx("melee")
		for p in players:
			if absf(p.y - e.y) < 24 and absf(p.x - (e.x + e.face * 14)) < 16:
				_hurt_player(p, 1, e.x)
		return
	e.shoot_t = 0.25
	var y: float = e.y - (15.0 if e.low else (24.0 if e.type == "turret" else 30.0))
	var heavy: bool = e.type == "trooper"
	if e.type == "inquisitor":
		e.burst = 0.55
	_bullet(e.x + e.face * 16, y, e.face * (165.0 if heavy else 135.0), 0.0, false,
		2 if heavy else 1, "heavy" if heavy else "enemy", e)
	bullets[-1].army = faction(e.type)
	sfx("enemy_shot")


func altar_x() -> float:
	return arena_x() + 160.0


# ----------------------------------------------------------------- targets ---
func _targets() -> Array:
	var out: Array = enemies.filter(func(e): return not e.dead and not e.get("peace", false))
	if boss != null and not boss.dead:
		out.append(boss)
	return out


func _overlap(x: float, y: float, w: float, h: float, e: Dictionary) -> bool:
	return absf(x - e.x) < (w + e.w) * 0.5 and y > e.y - e.h and y - h < e.y


func _damage_target(e: Dictionary, dmg: int, p, melee := false) -> void:
	if e.dead:
		return
	if e == boss:
		if boss.shield:
			sfx("shield")
			return
		if boss.blink > 0.0:
			return
		boss.hp -= dmg
		boss.flash = 0.1
		sfx("hit")
		if boss.hp <= 0 and boss.lives > 1:
			boss.lives -= 1
			boss.hp = boss.max_hp / 2
			boss.blink = 1.2
			boss.stun = 1.2
			emit("msg", Data.BOSSES[boss.kind].get("revive", "THE RECURSION RAISES THE WARMASTER AGAIN"))
			sfx("special")
			return
		if boss.hp <= 0:
			boss.dead = true
			boss.t = 0.0
			stats.score += 5000
			stats.kills += 1
			sfx("boom")
			emit("shake", 1.0)
		return
	e.hp -= dmg
	e.alert = true
	sfx("hit")
	fx.append({"kind": "spark", "x": e.x, "y": e.y - e.h * 0.6, "t": 0.0, "life": 0.15})
	if e.hp <= 0:
		e.dead = true
		e.t = 0.0
		stats.kills += 1
		stats.score += Data.ENEMIES[e.type].score
		if p != null and p is Dictionary and p.has("energy"):
			p.energy = minf(100.0, p.energy + 8.0)
		if is_flyer(e.type) or e.type == "turret":
			fx.append({"kind": "boom", "x": e.x, "y": e.y, "t": 0.0, "life": 0.45})
			sfx("boom")
		var roll := rng.randf()
		if roll < 0.32:
			pickups.append({"x": e.x, "y": GROUND if is_flyer(e.type) else e.y, "kind": "ammo"})
		elif roll < 0.42:
			pickups.append({"x": e.x, "y": GROUND if is_flyer(e.type) else e.y, "kind": "energy"})
	elif melee and not e.type in ["trooper", "enforcer"]:
		e.stun = 0.25


# ----------------------------------------------------------------- bullets ---
func _bullet(x: float, y: float, vx: float, vy: float, friendly: bool, dmg: int, kind: String, owner_ref) -> void:
	bullets.append({"x": x, "y": y, "vx": vx, "vy": vy, "friendly": friendly, "dmg": dmg, "kind": kind,
		"owner": owner_ref.get("index", -1), "from": owner_ref.x, "life": 2.2, "g": 0.0})


func _step_bullets(dt: float) -> void:
	var keep: Array = []
	for b in bullets:
		b.life -= dt
		b.vy += b.g * dt
		var steps := 1 + int(Vector2(b.vx, b.vy).length() * dt / 6.0)
		var alive: bool = b.life > 0.0
		for i in steps:
			if not alive:
				break
			b.x += b.vx * dt / steps
			b.y += b.vy * dt / steps
			alive = _bullet_hit(b)
		if alive and b.x > cam - 40 and b.x < cam + VIEW_W + 40 and b.y < GROUND + 8 and b.y > -20:
			keep.append(b)
	bullets = keep


## False once the bullet has been used up.
func _bullet_hit(b: Dictionary) -> bool:
	if b.friendly:
		for k in pylons:
			if k.hp > 0 and absf(b.x - k.x) < 8 and b.y > k.y - 44 and b.y <= k.y:
				if k.kind == "jacob":
					sfx("shield")
				else:
					_hit_pylon(k, b.dmg, {})
				return false
	# Crates stop shots, except ones fired from right behind them.
	for c in crates:
		if absf(b.x - c.x) < 11 and b.y > c.y - 21 and b.y <= c.y and absf(b.from - c.x) > 26:
			fx.append({"kind": "spark", "x": b.x, "y": b.y, "t": 0.0, "life": 0.12})
			return false
	if b.friendly:
		var shooter = players[b.owner] if b.owner >= 0 and b.owner < players.size() else null
		for e in _targets():
			if absf(b.x - e.x) < e.w * 0.5 + 2 and b.y > e.y - e.h and b.y < e.y + 1:
				if e != boss and e.shield and e.stun <= 0.0 and b.y < e.y - 20 and signf(b.vx) == -e.face:
					sfx("shield")
					fx.append({"kind": "spark", "x": b.x, "y": b.y, "t": 0.0, "life": 0.12})
					return false
				_damage_target(e, b.dmg, shooter)
				return false
		return true
	if mission.get("ceasefire", false) and b.has("army"):
		for o in enemies:
			if not o.dead and faction(o.type) != b.army and absf(b.x - o.x) < 8 and b.y > o.y - o.h and b.y < o.y:
				o.hp -= 1
				if o.hp <= 0:
					o.dead = true
					o.t = 0.0
				return false
	for p in players:
		if p.down or p.door >= 0:
			continue
		if p.bastion > 0.0 and Vector2(b.x - p.x, b.y - (p.y - 20)).length() < 46.0:
			sfx("shield")
			return false
		var height := CROUCH_H if p.crouch else STAND_H
		if p.shield and signf(b.vx) == -p.face and absf(b.x - (p.x + p.face * 14)) < 6 and b.y > p.y - 44 and b.y < p.y:
			p.energy = maxf(0.0, p.energy - 6.0)
			sfx("shield")
			return false
		if absf(b.x - p.x) < 8 and b.y > p.y - height and b.y < p.y:
			if p.resonance > 0.0:
				_reflect(b)
				return true
			_hurt_player(p, b.dmg, b.x - b.vx)
			return false
	return true


func _hurt_player(p: Dictionary, dmg: int, from_x: float) -> void:
	if p.down or p.door >= 0 or p.inv > 0.0 or phase == "cleared":
		return
	if p.resonance > 0.0 or p.bastion > 0.0:
		return
	if p.shield and signf(from_x - p.x) == p.face:
		p.energy = maxf(0.0, p.energy - 12.0)
		sfx("shield")
		return
	if p.hero == "jacob" and dmg > 1:
		dmg -= 1
	p.hp -= dmg
	stats.damage += dmg
	p.inv = 1.3
	p.hurt_t = 0.22
	p.camo = false
	p.x -= signf(from_x - p.x) * 4.0
	sfx("hurt")
	emit("shake", 0.15)
	if p.hp <= 0:
		p.hp = 0
		p.down = true
		p.dead_t = 0.0
		p.revive = 0.0
		p.grounded = true
		p.y = UPPER if p.y <= UPPER + 1 and platform_at(p.x, UPPER) else GROUND


# ----------------------------------------------------------------- hazards ---
## "off", "warn" (about to fire) or "on".
func hazard_state(h: Dictionary) -> String:
	if h.link >= 0 and h.link < terminals.size() and terminals[h.link].on:
		return "off"
	if h.age >= 0.0:           # conjured by a boss: warns once, fires once
		return "warn" if h.age < 0.8 else "on"
	var t: float = fmod(time + h.phase, h.on + h.off)
	if t >= h.off:
		return "on"
	return "warn" if t >= h.off - 0.5 else "off"


func _step_hazards(dt: float) -> void:
	for h in hazards:
		if h.age >= 0.0:
			h.age += dt
		if hazard_state(h) != "on":
			continue
		for p in players:
			var half: float = 9.0 if h.type == "vent" else 6.0
			if absf(p.x - h.x) < half and p.y > h.y - 40.0 and p.y - 36.0 < h.y:
				_hurt_player(p, 1, p.x)
	hazards = hazards.filter(func(h): return h.age < 1.6)


# -------------------------------------------------------------- objectives ---
func _step_objectives(dt: float) -> void:
	for c in captives:
		if c.freed:
			c.t += dt
			continue
		for p in alive_players():
			if p.door < 0 and absf(p.x - c.x) < 12 and absf(p.y - c.y) < 6:
				c.freed = true
				stats.score += 500
				p.energy = minf(100.0, p.energy + 20.0)
				sfx("rescue")
				emit("msg", "%s FREED  %d/%d" % [mission.get("captive_name", "ATTENDANT"), rescued(), captives.size()])
	for i in terminals.size():
		var t: Dictionary = terminals[i]
		if t.on:
			continue
		var working := false
		for p in alive_players():
			if p.door < 0 and p.prev.get("up", false) and absf(p.x - t.x) < 12 and absf(p.y - t.y) < 6:
				if t.who != "" and p.hero != t.who:
					emit("msg", "ONLY %s CAN READ THIS" % Data.HEROES[t.who].name)
					continue
				working = true
				t.progress += dt * (2.0 if p.hero == "sean" else 1.0)
		if not working:
			t.progress = maxf(0.0, t.progress - dt)
		if t.progress >= 1.0:
			t.on = true
			integrity = minf(100.0, integrity + 40.0)
			stats.score += 800
			sfx("terminal")
			var titles: Array = mission.get("terminal_titles", [])
			var title: String = titles[i] if i < titles.size() else mission.get("terminal_name", "WARD RESTORED")
			emit("msg", "%s  %d/%d" % [title, terminals_on(), terminals.size()])
	for r in relics:
		if r.taken:
			continue
		for p in alive_players():
			if p.door < 0 and absf(p.x - r.x) < 12 and absf(p.y - r.y) < 6:
				r.taken = true
				stats.score += 800
				sfx("terminal")
				emit("msg", "%s  %d/%d" % [mission.get("relic_name", "RECORD"), relics_taken(), relics.size()])
	for i in range(pickups.size() - 1, -1, -1):
		var k: Dictionary = pickups[i]
		for p in alive_players():
			if p.door < 0 and absf(p.x - k.x) < 10 and absf(p.y - k.y) < 6:
				match k.kind:
					"ammo": p.pistol = mini(99, p.pistol + 12)
					"rifle": p.rifle = mini(99, p.rifle + 24)
					"dual": p.dual = 30
					"ankh": p.hp = mini(p.max_hp, p.hp + 2)
					"energy": p.energy = minf(100.0, p.energy + 35.0)
				sfx("pickup")
				pickups.remove_at(i)
				break


## Stabilizers buy time; if the world comes apart, start from the checkpoint.
func _step_collapse(dt: float) -> void:
	var seconds: float = float(mission.get("collapse", 0.0))
	if seconds <= 0.0 or phase != "advance":
		return
	integrity = maxf(0.0, integrity - 100.0 / seconds * dt)
	if integrity <= 0.0:
		emit("msg", "THE WORLD COMES APART")
		integrity = 100.0
		_continue()


## With every beacon lit the recursion stops issuing orders.
func _step_truce() -> void:
	if truce or not mission.get("ceasefire", false) or not _gate_open():
		return
	truce = true
	stats.fallen = stats.kills
	spawners.clear()
	pending.clear()
	bullets.clear()
	for e in enemies:
		e.peace = true
		e.vx = 0.0
	sfx("rescue")
	emit("msg", "CEASEFIRE. THE SOLDIERS LOWER THEIR ARMS")


## Recursive paths: cross "at" too early and everyone is back at "to".
func _step_loops() -> void:
	if phase != "advance":
		return
	for l in loops:
		if terminals_on() >= int(l.until) or not alive_players().any(func(p): return p.x >= float(l.at)):
			continue
		var back: float = float(l.at) - float(l.to)
		looped += 1
		for p in players:
			p.x = maxf(8.0, p.x - back)
			p.door = -1
			p.inv = maxf(p.inv, 1.0)
		cam = maxf(0.0, cam - back)
		bullets.clear()
		enemies.clear()
		hazards = hazards.filter(func(h): return h.age < 0.0)
		_fill_pending(float(l.to) + 200.0)
		sfx("special")
		emit("shake", 0.4)
		emit("msg", "YOU HAVE LIVED THIS BEFORE")
		return


## Index of the next waiting disciple who can still fight, or -1.
func next_partner(p: Dictionary) -> int:
	for i in p.reserve.size():
		if p.reserve[i].hp > 0:
			return i
	return -1


func _tag(p: Dictionary) -> void:
	var incoming: Dictionary = p.reserve.pop_at(next_partner(p))
	var out := {}
	for k in TAG_KEYS:
		out[k] = p[k]
		p[k] = incoming[k]
	p.reserve.append(out)
	p.swap_t = 0.8
	p.camo = false
	p.resonance = 0.0
	p.bastion = 0.0
	p.charge = 0.0
	p.inv = maxf(p.inv, 0.5)
	sfx("special")
	emit("msg", "%s TAGS IN" % Data.HEROES[p.hero].name)


func _hit_pylon(k: Dictionary, dmg: int, p: Dictionary) -> void:
	if k.kind == "jacob" and p.hero != "jacob":
		sfx("shield")
		emit("msg", "ONLY SIR JACOB CAN BREAK THIS")
		return
	k.hp -= dmg
	k.flash = 0.5
	sfx("hit")
	if k.hp <= 0:
		stats.score += 800
		sfx("boom")
		fx.append({"kind": "boom", "x": k.x, "y": k.y - 20, "t": 0.0, "life": 0.45})
		var title: String = {"jacob": "PYLON SHATTERED", "suppress": "OBELISK BROKEN",
			"projector": mission.get("projector_title", "PROJECTOR DESTROYED"), "core": "CORE SILENCED"}[k.kind]
		if k.kind == "core":
			title = "CORE OF %s SILENCED" % Data.FACES[mini(pylons.find(k), 5)][0]
		emit("msg", title)


func pylons_broken() -> int:
	return pylons.filter(func(k): return k.hp <= 0 and k.kind != "projector").size()


func _ride_belt(a: Dictionary, dt: float) -> void:
	if not a.grounded:
		return
	for l in belts:
		if a.x >= float(l[0]) and a.x <= float(l[1]) and absf(a.y - floor_y(l[2])) < 1.0:
			a.x = clampf(a.x + float(l[3]) * dt, 8.0, length - 8.0)


## The memory echo walks where you walked a few seconds ago. Keep moving.
func _step_echo(dt: float) -> void:
	for k in pylons:
		k.flash = maxf(0.0, k.flash - dt)
	if not mission.has("echo") or phase != "advance":
		trail.clear()
		return
	var lead = null
	for p in players:
		if not p.down and p.door < 0:
			lead = p
			break
	if lead == null:
		return
	var echo = null
	for e in enemies:
		if e.type == "echo" and not e.dead:
			echo = e
	echo_wait = maxf(0.0, echo_wait - dt)
	if echo == null:
		if echo_wait > 0.0:
			trail.clear()
			return
		trail.append({"x": lead.x, "y": lead.y, "face": lead.face})
		if trail.size() > int(float(mission.echo.delay) * 60.0):
			spawn_enemy("echo", trail[0].x, trail[0].y)
			echo_wait = 0.01
		return
	echo_wait = 6.0       # quiet time once it is destroyed
	trail.append({"x": lead.x, "y": lead.y, "face": lead.face})
	trail.pop_front()


func rescued() -> int:
	return captives.filter(func(c): return c.freed).size()


func terminals_on() -> int:
	return terminals.filter(func(c): return c.on).size()


func relics_taken() -> int:
	return relics.filter(func(c): return c.taken).size()


func _gate_open() -> bool:
	var req: Dictionary = mission.get("require", {})
	return terminals_on() >= int(req.get("terminals", 0)) and rescued() >= int(req.get("captives", 0)) \
		and relics_taken() >= int(req.get("relics", 0)) and pylons_broken() >= int(req.get("pylons", 0))


func objective_text() -> String:
	var req: Dictionary = mission.get("require", {})
	match phase:
		"defense":
			return "DEFEND THE ALTAR  WAVE %d/%d" % [wave + 1, mission.defense.size()]
		"boss":
			var target: String = mission.boss.short
			return "DEFEAT %s" % target if target in ["NEKHAR-6", "TITAN-12", "VARKON REX"] else "DEFEAT THE %s" % target
		"cleared":
			return "MISSION COMPLETE"
	var parts: Array = []
	if int(req.get("terminals", 0)) > terminals_on():
		parts.append("%s %d/%d" % [mission.get("terminal_short", "WARDS"), terminals_on(), int(req.terminals)])
	if int(req.get("captives", 0)) > rescued():
		parts.append("%s %d/%d" % [mission.get("captive_short", "RESCUE"), rescued(), int(req.captives)])
	if int(req.get("relics", 0)) > relics_taken():
		parts.append("%s %d/%d" % [mission.get("relic_short", "RECORDS"), relics_taken(), int(req.relics)])
	if int(req.get("pylons", 0)) > pylons_broken():
		parts.append(mission.get("pylon_short", "PYLONS") + " %d/%d" % [pylons_broken(), int(req.pylons)])
	if parts.is_empty():
		return mission.get("gate_text", "REACH THE SANCTUM") + " >"
	return "  ".join(parts)


# ------------------------------------------------------------------- phases ---
func _step_phase(dt: float) -> void:
	var live := alive_players()
	if live.is_empty():
		wipe_time += dt
		if wipe_time > 2.0:
			_continue()
		return
	wipe_time = 0.0
	var cps: Array = mission.get("checkpoints", [])
	for i in range(checkpoint_index + 1, cps.size()):
		if live.any(func(p): return p.x >= float(cps[i])):
			checkpoint_index = i
			checkpoint = float(cps[i])
			emit("msg", "CHECKPOINT")
	match phase:
		"advance":
			if cam >= arena_x() - 4.0 and _gate_open():
				_enter_arena()
		"defense":
			_step_defense(dt)
		"boss":
			if boss.dead and boss.t > 2.2:
				phase = "cleared"
				cleared_time = 0.0
				for e in enemies:
					if not e.dead:
						e.dead = true
				bullets.clear()
				emit("music", "victory")


func _enter_arena() -> void:
	for p in players:
		if p.x < arena_x():
			p.x = arena_x() + 16.0 + p.index * 14.0
			p.y = GROUND
			p.grounded = true
			p.door = -1
	cam = arena_x()
	checkpoint = arena_x() + 24.0
	enemies = enemies.filter(func(e): return e.x >= arena_x())
	pending.clear()
	if mission.has("defense"):
		phase = "defense"
		altar_hp = 100.0
		wave = -1
		wave_queue.clear()
		wave_delay = 2.0
		emit("msg", "DEFEND THE SANCTUARY ALTAR")
	else:
		_start_boss()


func _step_defense(dt: float) -> void:
	if altar_hp <= 0.0:
		emit("msg", "THE ALTAR HAS FALLEN")
		_continue()
		return
	var active := enemies.filter(func(e): return not e.dead).size()
	if wave_queue.is_empty() and active == 0:
		wave_delay -= dt
		if wave_delay <= 0.0:
			wave += 1
			if wave >= mission.defense.size():
				_start_boss()
				return
			wave_queue = (mission.defense[wave] as Array).duplicate()
			# Larger teams face a few more infiltrators.
			for i in players.size() - 1:
				wave_queue.append("legionnaire")
			wave_delay = 0.0
			emit("msg", "WAVE %d" % (wave + 1))
	elif not wave_queue.is_empty():
		wave_delay -= dt
		if wave_delay <= 0.0 and active < 3 + players.size():
			wave_delay = 1.6
			var from_left := wave_queue.size() % 2 == 0
			var x := arena_x() + (10.0 if from_left else VIEW_W - 10.0)
			var e := spawn_enemy(wave_queue.pop_front(), x, GROUND, 1 if from_left else -1)
			e.siege = not is_flyer(e.type)
			if wave_queue.is_empty():
				wave_delay = 2.0


# -------------------------------------------------------------------- bosses ---
func _start_boss() -> void:
	phase = "boss"
	var b: Dictionary = mission.boss
	var hp := int(b.hp * (1.0 + 0.55 * (players.size() - 1)))
	boss = {"kind": b.kind, "x": arena_x() + 270.0, "y": GROUND, "vx": 0.0, "vy": 0.0, "face": -1,
		"hp": hp, "max_hp": hp, "grounded": true, "drop": 0.0, "dead": false, "t": 0.0, "cool": 2.0,
		"aim": 0.0, "attack": "", "shots": 0, "shot_t": 0.0, "stun": 0.0, "hit_cd": 0.0, "flash": 0.0,
		"blink": 0.0, "shield": false, "shield_cd": 6.0, "walk": 0.0, "charge": 0.0, "summoned": false,
		"w": 26.0, "h": 60.0, "type": "boss", "shoot_t": 0.0, "flies": false}
	var spec: Dictionary = Data.BOSSES[b.kind]
	boss.lives = spec.get("lives", 1)
	boss.face_index = -1
	boss.w = spec.w
	boss.h = spec.h
	if spec.get("flies", false):
		boss.flies = true
		boss.y = 170.0
		boss.grounded = false
	emit("msg", b.name)
	emit("music", "boss")


func _nearest(x: float):
	var best = null
	for p in players:
		if not p.down and p.door < 0 and not p.camo:
			if best == null or absf(p.x - x) < absf(best.x - x):
				best = p
	return best


func _step_boss(dt: float) -> void:
	var b: Dictionary = boss
	b.t += dt
	b.flash = maxf(0.0, b.flash - dt)
	b.blink = maxf(0.0, b.blink - dt)
	b.hit_cd = maxf(0.0, b.hit_cd - dt)
	b.shoot_t = maxf(0.0, b.shoot_t - dt)
	if b.dead:
		if b.t < 2.0 and rng.randf() < dt * 14.0:
			fx.append({"kind": "boom", "x": b.x + rng.randf_range(-24, 24), "y": b.y - rng.randf_range(4, 60),
				"t": 0.0, "life": 0.45})
			sfx("boom")
		return
	var lo := arena_x() + 20.0
	var hi := length - 20.0
	var rage: bool = b.hp <= b.max_hp / 2
	var spec: Dictionary = Data.BOSSES[b.kind]
	# Projectors hold up the impostor's shield until every one is broken.
	if pylons.any(func(k): return k.kind == "projector"):
		b.shield = pylons.any(func(k): return k.kind == "projector" and k.hp > 0)
	if spec.get("shields", false) and b.stun <= 0.0:
		b.shield_cd -= dt
		if b.shield_cd <= 0.0:
			b.shield = not b.shield
			b.shield_cd = 2.5 if b.shield else 6.0
	if b.flies:
		b.walk += dt * (1.6 if rage else 1.1)
		if b.stun <= 0.0:
			b.x = arena_x() + 160.0 + sin(b.walk * 0.6) * 125.0
			b.y = 170.0 + sin(b.walk * 1.7) * 34.0
	if b.stun > 0.0:
		b.stun -= dt
		b.aim = 0.0
		b.shots = 0
		b.charge = 0.0
		return
	var p = _nearest(b.x)
	if p == null:
		if not b.flies:
			_physics(b, dt)
		return
	if b.charge <= 0.0 and b.shots <= 0:
		b.face = 1 if p.x > b.x else -1
	# Grounded bosses hurt on contact; the floating construct only with its weapons.
	for q in players:
		if not b.flies and absf(q.x - b.x) < b.w * 0.5 + 6 and q.y > b.y - b.h and q.y - 36 < b.y:
			_hurt_player(q, 1, b.x)

	if b.kind == "commander" and rage and not b.summoned:
		b.summoned = true
		emit("msg", "REINFORCEMENTS!")
		for x in [lo, hi]:
			spawn_enemy("legionnaire", x, GROUND).alert = true

	if b.charge > 0.0:
		b.charge -= dt
		b.x = clampf(b.x + b.face * 190.0 * dt, lo, hi)
	elif b.shots > 0:
		b.shot_t -= dt
		if b.shot_t <= 0.0:
			_boss_fire(b, p)
	elif b.aim > 0.0:
		b.aim -= dt
		if b.aim <= 0.0:
			_boss_begin(b, p, rage)
	else:
		b.cool -= dt
		if not b.flies:
			var d: float = p.x - b.x
			var speed: float = spec.speed
			if absf(d) > 120:
				b.x += signf(d) * speed * dt
				b.walk += dt * speed / 11.0
			elif absf(d) < 70 and b.kind != "siege":
				b.x -= signf(d) * speed * 0.7 * dt
				b.walk += dt * speed / 11.0
			b.x = clampf(b.x, lo, hi)
		if b.cool <= 0.0:
			var choices: Array = spec.attacks
			if spec.get("faces", false):
				var index := clampi(int((1.0 - float(b.hp) / b.max_hp) * 6.0), 0, 5)
				if index != b.face_index:
					b.face_index = index
					emit("msg", "FACE %d: %s" % [index + 1, Data.FACES[index][0]])
				choices = Data.FACES[index][1]
			b.attack = choices[rng.randi() % choices.size()]
			b.aim = 0.45 if rage else 0.65
			sfx("blip")
	if not b.flies:
		_physics(b, dt)
		b.drop = maxf(0.0, b.drop - dt)


func _boss_begin(b: Dictionary, p: Dictionary, rage: bool) -> void:
	b.cool = rng.randf_range(0.7, 1.3) if rage else rng.randf_range(1.2, 1.9)
	match b.attack:
		"volley", "low", "aimed":
			b.shots = 4 if rage else 3
			b.shot_t = 0.0
		"rain":
			b.shots = 5 if rage else 3
			b.shot_t = 0.0
		"lob":
			for i in (3 if rage else 2):
				var t: float = 0.9 + i * 0.22
				var sy: float = b.y - b.h + 8
				_bullet(b.x, sy, (p.x - b.x) / t, (p.y - 6 - sy - 0.5 * 420.0 * t * t) / t, false, 1, "heavy", b)
				bullets[-1].g = 420.0
			sfx("enemy_shot")
		"bombs":
			for k in (5 if rage else 3):
				_bullet(b.x + (k - 1) * 26.0, b.y, (k - 1) * 14.0, 20.0, false, 1, "heavy", b)
				bullets[-1].g = 130.0 + k * 25.0
			sfx("enemy_shot")
		"brood":
			var spawn: String = Data.BOSSES[b.kind].get("brood", "hatchling")
			if enemies.filter(func(e): return not e.dead).size() < 3:
				for x in [b.x - 30.0, b.x + 30.0]:
					spawn_enemy(spawn, clampf(x, arena_x() + 10.0, length - 10.0), GROUND).alert = true
				sfx("door")
		"flames":
			# Sacred-fire traps open under the disciples; the glow gives warning.
			for q in alive_players():
				for off in ([-34.0, 0.0, 34.0] if rage else [0.0]):
					hazards.append({"x": q.x + off, "y": GROUND if q.y > UPPER + 1 else UPPER, "type": "vent",
						"on": 0.8, "off": 0.8, "phase": 0.0, "link": -1, "age": 0.0})
			sfx("blip")
		"leap":
			if b.grounded:
				if b.y > UPPER + 1 and platform_at(b.x, UPPER):
					b.vy = -408.0 * sqrt(gravity)
					b.grounded = false
				elif b.y < GROUND - 1:
					b.drop = 0.25
					b.vy = 30.0
					b.grounded = false
		"quake":
			emit("shake", 0.35)
			sfx("boom")
			for dir in [-1, 1]:
				_bullet(b.x + dir * 20, b.y - 5, dir * 120.0, 0.0, false, 1, "heavy", b)
		"charge":
			b.charge = 0.7
			b.face = 1 if p.x > b.x else -1
		"blink":
			b.blink = 0.4
			b.x = clampf(p.x - p.face * 46.0, arena_x() + 24.0, length - 24.0)
			b.y = GROUND if p.y > UPPER + 1 or not platform_at(b.x, UPPER) else UPPER
			b.grounded = true
			b.face = 1 if p.x > b.x else -1
			b.cool = 0.5
		"fan":
			for k in [-0.28, 0.0, 0.28]:
				_bullet(b.x + b.face * 16, b.y - 30, cos(k) * b.face * 140.0, sin(k) * 140.0, false, 1, "heavy", b)
			sfx("enemy_shot")


func _boss_fire(b: Dictionary, p: Dictionary) -> void:
	b.shots -= 1
	b.shot_t = 0.3
	b.shoot_t = 0.2
	sfx("enemy_shot")
	match b.attack:
		"rain":
			_bullet(arena_x() + rng.randf_range(16, VIEW_W - 16), 30.0, 0.0, 105.0, false, 1, "heavy", b)
			b.shot_t = 0.28
		"aimed":
			var dir := Vector2(p.x - b.x, (p.y - 18) - b.y).normalized() * 140.0
			_bullet(b.x, b.y - b.h * 0.5, dir.x, dir.y, false, 1, "heavy", b)
		"low":
			_bullet(b.x + b.face * 34, b.y - 12, b.face * 150.0, 0.0, false, 1, "heavy", b)
		_:
			# Alternate high and low so the player has to stand and crouch.
			var y: float = b.y - (30.0 if b.shots % 2 == 0 else 15.0)
			_bullet(b.x + b.face * 22, y, b.face * 160.0, 0.0, false, 1, "enemy", b)


# ----------------------------------------------------------------- restart ---
func _continue() -> void:
	stats.continues += 1
	wipe_time = 0.0
	bullets.clear()
	enemies.clear()
	hazards = hazards.filter(func(h): return h.age < 0.0)
	trail.clear()
	echo_wait = 0.0
	integrity = 100.0
	boss = null
	var was := phase
	phase = "advance"
	for i in players.size():
		var p: Dictionary = players[i]
		var n := _new_player(i, p.hero, checkpoint + i * 16.0)
		n.inv = 2.0
		n.pistol = maxi(n.pistol, 32)
		n.prev = p.prev
		players[i] = n
	cam = clampf(checkpoint - 80.0, 0.0, length - VIEW_W)
	# Supplies return so a retry never starts starved.
	for d in doors:
		if d.type != "hidden" and d.type != "false":
			d.used = false
	for s in spawners:
		s.t = 1.5
	if was == "defense" or was == "boss":
		cam = arena_x()
		# A boss reached after the altar held does not repeat the waves.
		if was == "boss":
			_start_boss()
		else:
			_enter_arena()
	else:
		_fill_pending(checkpoint + 60.0)
		emit("music", mission.get("music", "mission"))
	emit("msg", "THE ANKH CALLS YOU BACK")
