# SPDX-License-Identifier: MIT
extends RefCounted
## Draws a World and its HUD onto a CanvasItem.

const A := preload("res://src/assets.gd")
const Heroes := preload("res://src/heroes.gd")
const World := preload("res://src/world.gd")

const ANIMS := ["idle0", "idle1", "walk0", "walk1", "walk2", "walk3", "walk4", "walk5", "crouch", "jump0",
	"jump1", "shoot0", "shoot1", "cshoot0", "cshoot1", "melee0", "melee1", "melee2", "hurt", "dead0",
	"dead1", "dead2"]
const BOSS_ANIMS := ["idle0", "idle1", "walk0", "walk1", "shoot0", "shoot1", "hurt", "dead0"]
const PCOL := [Color("49ffb6"), Color("49dbff"), Color("ffdb24")]


static func frame(c: CanvasItem, sheet: String, name: String, feet: Vector2, face: int,
		mod := Color.WHITE) -> void:
	var i := ANIMS.find(name)
	c.draw_set_transform(feet.round(), 0.0, Vector2(face, 1))
	c.draw_texture_rect_region(A.tex("sprites/" + sheet), Rect2(-26, -55, 56, 56), Rect2(i * 56, 0, 56, 56), mod)
	c.draw_set_transform(Vector2.ZERO)


static func hero_anim(p: Dictionary, time: float) -> String:
	if p.down:
		return "dead%d" % mini(2, int(p.dead_t * 9))
	if p.hurt_t > 0.0:
		return "hurt"
	if p.melee_t > 0.0:
		return "melee0" if p.melee_t > 0.24 else ("melee1" if p.melee_t > 0.1 else "melee2")
	if p.charge > 0.0:
		return "melee1"
	if not p.grounded:
		return "jump0" if p.vy < 0 else "jump1"
	if p.crouch:
		return ("cshoot1" if p.shoot_t > 0.12 else "cshoot0") if p.shoot_t > 0 else "crouch"
	if p.shoot_t > 0.0:
		return "shoot1" if p.shoot_t > 0.12 else "shoot0"
	if absf(p.vx) > 1.0:
		return "walk%d" % (int(p.walk) % 6)
	return "idle%d" % (int(time * 2.0) % 2)


static func draw_world(c: CanvasItem, w, shake: float) -> void:
	var theme: String = w.mission.theme
	var cam: float = round(w.cam)
	var ox := -cam
	var oy := 0.0
	if shake > 0.0:
		ox += round(randf_range(-2, 2))
		oy = round(randf_range(-2, 2))

	var far := A.tex("bg/far_" + theme)
	var fx0 := -fmod(cam * 0.3, 512.0)
	for k in 2:
		c.draw_texture(far, Vector2(fx0 + k * 512, 0))
	var wall := A.tex("bg/wall_" + theme)
	var wx0: float = ox - floorf(ox / 256.0) * 256.0 - 256.0
	for k in 3:
		c.draw_texture(wall, Vector2(wx0 + k * 256, 16 + oy))

	# upper walk
	var floor_tex := A.tex("bg/floor_" + theme)
	for l in w.mission.get("ledges", []):
		var x := float(l[0])
		while x < float(l[1]):
			var seg := minf(32.0, float(l[1]) - x)
			if x + seg > cam and x < cam + 320:
				c.draw_texture_rect_region(floor_tex, Rect2(x + ox, World.UPPER + oy, seg, 16), Rect2(0, 0, seg, 16))
			x += 32.0

	# doors
	var door_tex := A.tex("sprites/door_" + theme)
	for i in w.doors.size():
		var d: Dictionary = w.doors[i]
		if d.x < cam - 20 or d.x > cam + 340:
			continue
		var pos := Vector2(d.x - 16 + ox, d.y - 48 + oy)
		if not d.revealed:
			# A hidden door only shimmers.
			var a := 0.25 + 0.2 * sin(w.time * 4.0)
			if w.players.any(func(p): return p.hero == "moshe" and absf(p.x - d.x) < 60):
				c.draw_texture_rect_region(door_tex, Rect2(pos, Vector2(32, 48)), Rect2(0, 0, 32, 48), Color(0.4, 1, 0.8, a))
			continue
		var fr := 0
		if d.open > 0.0:
			fr = 2 if d.open > 0.25 else 1
		c.draw_texture_rect_region(door_tex, Rect2(pos, Vector2(32, 48)), Rect2(fr * 32, 0, 32, 48))
		if not d.used and d.type != "plain":
			# A counterfeit door advertises healing; a prophet sees it flicker.
			var icon: int = {"ammo": 0, "rifle": 1, "dual": 2, "health": 3, "hidden": 4, "false": 3}.get(d.type, 0)
			if d.type == "false" and int(w.time * 9) % 7 == 0 and w.players.any(func(p): return p.hero == "moshe" and absf(p.x - d.x) < 90):
				A.text(c, pos + Vector2(16, -26), "FALSE", A.RED, 1)
			c.draw_rect(Rect2(pos.x + 8, pos.y - 17, 16, 16), Color(0, 0, 0, 0.65))
			c.draw_texture_rect_region(A.tex("sprites/pickups"), Rect2(pos.x + 8, pos.y - 17, 16, 16), Rect2(icon * 16, 0, 16, 16))
		for p in w.players:
			if p.door == i:
				A.text(c, pos + Vector2(16, 14 + p.index * 8), "P%d" % (p.index + 1), PCOL[p.index], 1)

	for h in w.hazards:
		var state: String = w.hazard_state(h)
		var hx: float = h.x + ox
		var hy: float = h.y + oy
		if h.type == "laser":
			c.draw_rect(Rect2(hx - 4, hy - 46, 8, 3), Color("6d6d92"))
			c.draw_rect(Rect2(hx - 4, hy - 2, 8, 2), Color("6d6d92"))
			if state == "on":
				c.draw_rect(Rect2(hx - 2, hy - 43, 4, 41), Color(1, 0.15, 0.3, 0.55))
				c.draw_rect(Rect2(hx - 0.5, hy - 43, 1, 41), Color.WHITE)
			elif state == "warn" and int(w.time * 16) % 2 == 0:
				c.draw_rect(Rect2(hx - 0.5, hy - 43, 1, 41), Color(1, 0.3, 0.3, 0.8))
		else:
			c.draw_rect(Rect2(hx - 10, hy - 2, 20, 2), Color("492424"))
			if state == "on":
				for k in 5:
					var height: float = 22.0 + 16.0 * absf(sin(w.time * 17.0 + k * 1.9))
					c.draw_rect(Rect2(hx - 10 + k * 4, hy - height, 4, height), Color("ff6d00") if k % 2 == 0 else Color("ffb600"))
					c.draw_rect(Rect2(hx - 9 + k * 4, hy - height * 0.45, 2, height * 0.45), Color("ffffb6"))
			elif state == "warn":
				for k in 4:
					var rise: float = fmod(w.time * 30.0 + k * 5.0, 14.0)
					c.draw_rect(Rect2(hx - 8 + k * 5, hy - 3 - rise, 2, 2), Color("ffb600"))

	for l in w.belts:
		var by: float = w.floor_y(l[2]) + oy
		var x0 := float(l[0])
		var x1 := float(l[1])
		c.draw_rect(Rect2(x0 + ox, by - 2, x1 - x0, 3), Color("242449"))
		var x: float = x0 + fposmod(w.time * float(l[3]), 12.0)
		while x < x1 - 4:
			var d: float = signf(float(l[3]))
			c.draw_line(Vector2(x + ox, by - 2), Vector2(x + ox + 3 * d, by - 1), A.GOLD)
			c.draw_line(Vector2(x + ox + 3 * d, by - 1), Vector2(x + ox, by), A.GOLD)
			x += 12.0

	for k in w.pylons:
		if k.hp <= 0:
			c.draw_rect(Rect2(k.x - 7 + ox, k.y - 4 + oy, 14, 4), Color("6d246d"))
			continue
		var tint := Color(2, 2, 2) if k.flash > 0.4 else Color.WHITE
		c.draw_texture(A.tex("sprites/pylon" if k.kind == "jacob" else "sprites/" + k.kind), Vector2(k.x - 10 + ox, k.y - 43 + oy).round(), tint)
		c.draw_rect(Rect2(k.x - 8 + ox, k.y - 48 + oy, 16.0 * k.hp / k.max, 2), A.RED)

	for l in w.lulls:
		var ly: float = w.floor_y(l[2]) + oy
		var x0 := float(l[0]) + ox
		var wide := float(l[1]) - float(l[0])
		c.draw_rect(Rect2(x0, ly - 60, wide, 60), Color(1.0, 0.92, 0.5, 0.16 + 0.05 * sin(w.time * 2.0)))
		for k in int(wide / 14.0):
			var rise: float = fmod(w.time * 9.0 + k * 17.0, 56.0)
			c.draw_rect(Rect2(x0 + k * 14 + 5, ly - 3 - rise, 2, 2), Color(1.0, 0.98, 0.7, 0.8))

	var term := A.tex("sprites/terminal")
	for t in w.terminals:
		c.draw_texture_rect_region(term, Rect2(t.x - 12 + ox, t.y - 31 + oy, 24, 32), Rect2(24 if t.on else 0, 0, 24, 32))
		if not t.on:
			if t.progress > 0.0:
				c.draw_rect(Rect2(t.x - 11 + ox, t.y - 38 + oy, 22, 4), Color.BLACK)
				c.draw_rect(Rect2(t.x - 10 + ox, t.y - 37 + oy, 20 * t.progress, 2), A.JADE)
			elif w.players.any(func(p): return absf(p.x - t.x) < 30 and absf(p.y - t.y) < 4):
				A.text(c, Vector2(t.x + ox, t.y - 42 + oy), "HOLD UP" if t.who == "" else t.who + " ONLY", A.GOLD, 1)

	var cap := A.tex("sprites/captive")
	var vats: bool = w.mission.get("captive_sprite", "") == "vat"
	for k in w.captives:
		if vats:
			var vf := 2 if k.freed else int(w.time * 2.0) % 2
			c.draw_texture_rect_region(A.tex("sprites/vat"), Rect2(k.x - 14 + ox, k.y - 47 + oy, 28, 48),
				Rect2(vf * 28, 0, 28, 48))
			continue
		if k.freed and k.t > 2.0:
			continue
		var f := 2 if k.freed else int(w.time * 2.0) % 2
		c.draw_texture_rect_region(cap, Rect2(k.x - 12 + ox, k.y - 31 + oy, 24, 32), Rect2(f * 24, 0, 24, 32),
			Color(1, 1, 1, 1.0 - clampf(k.t - 1.2, 0.0, 0.8)))

	var icons := A.tex("sprites/pickups")
	var bob: float = round(sin(w.time * 5.0))
	for r in w.relics:
		if not r.taken:
			c.draw_texture_rect_region(icons, Rect2(r.x - 8 + ox, r.y - 18 + bob + oy, 16, 16), Rect2(80, 0, 16, 16))
	for k in w.pickups:
		var i: int = {"ammo": 0, "rifle": 1, "dual": 2, "ankh": 3, "energy": 4}[k.kind]
		c.draw_texture_rect_region(icons, Rect2(k.x - 8 + ox, k.y - 16 + bob + oy, 16, 16), Rect2(i * 16, 0, 16, 16))

	if (w.phase == "defense" or w.phase == "boss") and w.mission.has("defense"):
		var ax: float = w.altar_x() + ox
		c.draw_texture(A.tex("sprites/altar"), Vector2(ax - 24, World.GROUND - 39 + oy))
		if w.phase == "defense":
			c.draw_rect(Rect2(ax - 26, World.GROUND - 49 + oy, 52, 5), Color.BLACK)
			c.draw_rect(Rect2(ax - 25, World.GROUND - 48 + oy, 50 * w.altar_hp / 100.0, 3),
				A.JADE if w.altar_hp > 35 else A.RED)

	if w.mission.get("prisoner", false) and (w.phase == "boss" or w.phase == "cleared"):
		var at := Vector2(w.arena_x() + 130 + ox, World.GROUND + oy)
		var free: bool = w.phase == "cleared"
		frame(c, "moshe", "idle0" if free else "crouch", at, 1)
		if not free:
			c.draw_rect(Rect2(at.x - 16, at.y - 48, 32, 3), Color("b624db"))
			for k in 5:
				c.draw_rect(Rect2(at.x - 14 + k * 7, at.y - 46, 1, 46), Color(0.8, 0.2, 1.0, 0.8))

	for e in w.enemies:
		if e.x < cam - 40 or e.x > cam + 360:
			continue
		var pos := Vector2(e.x + ox, e.y + oy)
		var mod := Color(0.6, 0.9, 1.0) if e.stun > 0.0 else Color.WHITE
		if e.type == "drone" or e.type == "cherub":
			if not e.dead:
				c.draw_set_transform(pos.round(), 0.0, Vector2(e.face, 1))
				c.draw_texture_rect_region(A.tex("sprites/" + e.type), Rect2(-12, -14, 24, 20),
					Rect2((int(w.time * 8) % 2) * 24, 0, 24, 20), mod)
				c.draw_set_transform(Vector2.ZERO)
			continue
		if e.type == "turret":
			if not e.dead:
				c.draw_set_transform(pos.round(), 0.0, Vector2(e.face, 1))
				c.draw_texture_rect_region(A.tex("sprites/turret"), Rect2(-14, -31, 28, 32),
					Rect2(28 if e.aim > 0.0 or e.shoot_t > 0.0 else 0, 0, 28, 32), mod)
				c.draw_set_transform(Vector2.ZERO)
				if e.aim > 0.0 and e.aim < 0.35:
					A.text(c, pos + Vector2(0, -44), "!", A.RED, 1)
			continue
		if e.type == "echo":
			if not e.dead:
				frame(c, w.players[0].hero, "walk%d" % (int(w.time * 8) % 6), pos, e.face, Color(0.8, 0.3, 1.0, 0.6))
			continue
		var anim := "idle0"
		if e.dead:
			anim = "dead%d" % mini(2, int(e.t * 9))
			mod.a = 1.0 - clampf((e.t - 0.4) * 3.0, 0.0, 1.0)
		elif e.stun > 0.0:
			anim = "hurt"
		elif e.shoot_t > 0.0:
			anim = "melee1" if e.type in ["acolyte", "mantid", "vessel", "hatchling", "crawler"] else ("cshoot1" if e.low else "shoot1")
		elif e.aim > 0.0:
			anim = "melee0" if e.type in ["acolyte", "mantid", "vessel", "hatchling", "crawler"] else ("cshoot0" if e.low else "shoot0")
		elif not e.grounded:
			anim = "jump0"
		elif e.vx != 0.0:
			anim = "walk%d" % (int(e.walk) % 6)
		frame(c, Heroes.ENEMIES[e.type].sheet, anim, pos, e.face, mod)
		if e.shield and e.stun <= 0.0 and not e.dead:
			c.draw_rect(Rect2(pos.x + e.face * 12 - 2, pos.y - 38, 3, 20), Color(1, 0.3, 0.3, 0.75))
		if e.aim > 0.0 and e.aim < 0.3 and not e.dead:
			A.text(c, pos + Vector2(0, -52), "!", A.RED, 1)

	if w.boss != null:
		_draw_boss(c, w, Vector2(w.boss.x + ox, w.boss.y + oy))

	for p in w.players:
		_draw_hero(c, w, p, Vector2(p.x + ox, p.y + oy))

	var crate := A.tex("sprites/crate")
	for k in w.crates:
		c.draw_texture(crate, Vector2(k.x - 12 + ox, k.y - 21 + oy).round())
	var rail := A.tex("bg/rail_" + theme)
	for l in w.mission.get("ledges", []):
		var x := float(l[0])
		while x < float(l[1]):
			var seg := minf(32.0, float(l[1]) - x)
			if x + seg > cam and x < cam + 320:
				c.draw_texture_rect_region(rail, Rect2(x + ox, World.UPPER - 7 + oy, seg, 7), Rect2(0, 0, seg, 7),
					Color(1, 1, 1, 0.75))
			x += 32.0

	var bolts := A.tex("sprites/bolts")
	for b in w.bullets:
		var i: int = {"bolt": 0, "rifle": 1, "enemy": 2, "heavy": 3, "orb": 4}[b.kind]
		var ang := Vector2(b.vx, b.vy).angle()
		c.draw_set_transform(Vector2(b.x + ox, b.y + oy).round(), ang, Vector2.ONE)
		c.draw_texture_rect_region(bolts, Rect2(-8, -4, 16, 8), Rect2(i * 16, 0, 16, 8))
		c.draw_set_transform(Vector2.ZERO)

	for f in w.fx:
		var pos := Vector2(f.x + ox, f.y + oy)
		var q: float = f.t / f.life
		match f.kind:
			"boom":
				c.draw_texture_rect_region(A.tex("sprites/boom"), Rect2(pos.x - 16, pos.y - 16, 32, 32),
					Rect2(int(q * 5.99) * 32, 0, 32, 32))
			"spark":
				c.draw_line(pos + Vector2(-3, 0), pos + Vector2(3, 0), Color.WHITE)
				c.draw_line(pos + Vector2(0, -3), pos + Vector2(0, 3), A.GOLD)
			"wave":
				c.draw_arc(pos, q * 200.0, 0, TAU, 48, Color(0.3, 1, 0.8, 1.0 - q), 2.0)
			"quake":
				for dir in [-1, 1]:
					c.draw_rect(Rect2(pos.x + dir * q * 70 - 4, pos.y - 10 * (1.0 - q), 8, 10 * (1.0 - q)), A.GOLD)

	if w.mission.get("dark", false):
		_darkness(c, w, ox, oy)

	# floor in front of everything that stands on it
	var gx: float = ox - floorf(ox / 32.0) * 32.0 - 32.0
	for k in 12:
		c.draw_texture(floor_tex, Vector2(gx + k * 32, World.GROUND + oy))


## Sixteen-bit darkness: 8px cells shaded in steps by distance to a light.
static func _darkness(c: CanvasItem, w, ox: float, oy: float) -> void:
	var lights: Array = []
	for p in w.players:
		var reach := 150.0 if p.resonance > 0.0 else 78.0
		lights.append(Vector3(p.x + ox + p.face * 18, p.y - 22 + oy, reach))
	for b in w.bullets:
		lights.append(Vector3(b.x + ox, b.y + oy, 30.0))
	for t in w.terminals:
		if t.on:
			lights.append(Vector3(t.x + ox, t.y - 20 + oy, 60.0))
	for f in w.fx:
		if f.kind == "boom" or f.kind == "wave":
			lights.append(Vector3(f.x + ox, f.y + oy, 190.0 if f.kind == "wave" else 55.0))
	if w.boss != null:
		lights.append(Vector3(w.boss.x + ox, w.boss.y - 34 + oy, 66.0))
	for gy in range(0, 27):
		for gx in range(0, 40):
			var at := Vector2(gx * 8 + 4, gy * 8 + 4)
			var best := 9.0
			for l in lights:
				best = minf(best, Vector2(at.x - l.x, at.y - l.y).length() / l.z)
			var a := 0.9 if best > 1.0 else (0.66 if best > 0.82 else (0.36 if best > 0.62 else 0.0))
			if a > 0.0:
				c.draw_rect(Rect2(gx * 8, gy * 8, 8, 8), Color(0.0, 0.0, 0.05, a))
	# Eyes and telegraphs stay visible so the dark is tense, not unfair.
	for e in w.enemies:
		if not e.dead:
			var head := Vector2(e.x + ox + e.face * 3, e.y + oy - e.h + (7 if e.h > 25 else 8))
			c.draw_rect(Rect2(head.round(), Vector2(2, 1)), A.RED)
			if e.aim > 0.0 and e.aim < 0.3:
				A.text(c, head + Vector2(-3, -16), "!", A.RED, 1)


static func _draw_hero(c: CanvasItem, w, p: Dictionary, pos: Vector2) -> void:
	if p.door >= 0:
		return
	var mod := Color.WHITE
	if p.inv > 0.0 and p.resonance <= 0.0 and int(w.time * 20) % 2 == 0 and not p.down:
		mod.a = 0.35
	if p.camo:
		mod = Color(0.6, 1.0, 0.95, 0.35)
	if p.resonance > 0.0:
		_seven_arms(c, pos, p.face, w.time, minf(1.0, p.resonance))
	if p.charge > 0.0:
		for k in [2, 1]:
			frame(c, p.hero, "melee1", pos - Vector2(p.face * k * 11, 0), p.face, Color(0.4, 1, 0.8, 0.25))
	frame(c, p.hero, hero_anim(p, w.time), pos, p.face, mod)
	if p.lull >= 2.5:
		A.text(c, pos + Vector2(0, -62), "JUMP!", A.GOLD, 1)
	if p.shield:
		c.draw_arc(pos + Vector2(p.face * 6, -22), 19, -1.2 if p.face > 0 else PI - 1.2,
			1.2 if p.face > 0 else PI + 1.2, 16, Color(0.3, 1, 0.8, 0.9), 2.0)
	if p.bastion > 0.0:
		var a := minf(1.0, p.bastion) * 0.8
		c.draw_circle(pos + Vector2(0, -20), 46, Color(1, 0.86, 0.15, 0.10 * a))
		c.draw_arc(pos + Vector2(0, -20), 46, 0, TAU, 40, Color(1, 0.86, 0.15, a), 2.0)
	if p.down:
		A.text(c, pos + Vector2(0, -30), "HOLD UP TO REVIVE", A.RED, 1)
		if p.revive > 0.0:
			c.draw_rect(Rect2(pos.x - 10, pos.y - 20, 20 * p.revive / 1.2, 2), A.JADE)
	elif w.players.size() > 1:
		A.text(c, pos + Vector2(0, -52), "P%d" % (p.index + 1), PCOL[p.index], 1)


## Seven spectral emerald arms: three pairs and one raised ceremonial arm.
static func _seven_arms(c: CanvasItem, feet: Vector2, face: int, time: float, alpha: float) -> void:
	var heart := feet + Vector2(-face * 2, -27)
	var spec := [-PI / 2.0]
	for side in [-1, 1]:
		for k in 3:
			spec.append(-PI / 2.0 + side * (0.75 + k * 0.62))
	for i in spec.size():
		var a: float = spec[i] + sin(time * 5.0 + i) * 0.12
		var reach := 1.0 + 0.08 * sin(time * 8.0 + i * 2.0)
		var elbow := heart + Vector2.from_angle(a) * 15.0 * reach
		var hand := elbow + Vector2.from_angle(a + (-0.45 if cos(a) > 0 else 0.45)) * 13.0 * reach
		c.draw_line(heart, elbow, Color(0.0, 0.85, 0.55, 0.55 * alpha), 4.0)
		c.draw_line(elbow, hand, Color(0.3, 1.0, 0.72, 0.65 * alpha), 3.0)
		c.draw_circle(hand, 3.0, Color(0.75, 1.0, 0.9, 0.85 * alpha))
		c.draw_circle(elbow, 1.5, Color(1.0, 0.86, 0.15, 0.9 * alpha))


static func _draw_boss(c: CanvasItem, w, pos: Vector2) -> void:
	var b: Dictionary = w.boss
	var anim := "idle%d" % (int(w.time * 2.0) % 2)
	if b.dead:
		anim = "dead0" if b.t > 0.9 else "hurt"
	elif b.stun > 0.0 or b.flash > 0.05:
		anim = "hurt"
	elif b.shoot_t > 0.0 or b.charge > 0.0:
		anim = "shoot1"
	elif b.aim > 0.0 or b.shots > 0:
		anim = "shoot0"
	elif not b.flies and absf(b.x - b.get("last_x", b.x)) > 0.1:
		anim = "walk%d" % (int(b.walk) % 2)
	b.last_x = b.x
	var mod := Color.WHITE
	if b.flash > 0.0:
		mod = Color(1.8, 1.8, 1.8)
	if b.blink > 0.0:
		mod.a = 0.25
	if b.dead:
		mod.a = 1.0 - clampf(b.t - 1.4, 0.0, 1.0)
	var i := BOSS_ANIMS.find(anim)
	var feet := pos + (Vector2(0, 14) if b.flies else Vector2.ZERO)
	c.draw_set_transform(feet.round(), 0.0, Vector2(b.face, 1))
	c.draw_texture_rect_region(A.tex("sprites/boss_" + b.kind), Rect2(-48, -84, 96, 88), Rect2(i * 96, 0, 96, 88), mod)
	c.draw_set_transform(Vector2.ZERO)
	if b.shield:
		c.draw_arc(pos + Vector2(0, -b.h * 0.5), 32, 0, TAU, 32, Color(0.3, 0.8, 1.0, 0.8), 2.0)
	if b.aim > 0.0 and not b.dead:
		A.text(c, pos + Vector2(0, -b.h - 14), "!", A.RED, 1)


static func draw_hud(c: CanvasItem, w) -> void:
	var n: int = w.players.size()
	var width := 320.0 / n
	for i in n:
		var p: Dictionary = w.players[i]
		var x := i * width
		c.draw_rect(Rect2(x + 1, 1, width - 2, 25), Color(0, 0, 0, 0.72))
		A.text(c, Vector2(x + 3, 3), Heroes.HEROES[p.hero].name.split(" ")[-1] if n > 1 else Heroes.HEROES[p.hero].name, PCOL[i])
		for k in p.max_hp:
			var full: bool = k < p.hp
			c.draw_rect(Rect2(x + 3 + k * 6, 12, 4, 6), (A.RED if p.hp <= 2 else A.JADE) if full else Color(0.25, 0.25, 0.3))
		c.draw_rect(Rect2(x + 3, 20, 54, 4), Color(0.2, 0.2, 0.3))
		c.draw_rect(Rect2(x + 3, 20, 54 * p.energy / 100.0, 4), A.GOLD if p.energy >= 60 else Color("b69224"))
		var ammo := "RFL %d" % p.rifle if p.rifle > 0 else ("%s %d" % ["TWN" if p.dual > 0 else "PST", p.pistol] if p.pistol > 0 else "BLADE")
		if n == 1:
			A.text(c, Vector2(maxi(64, 9 + p.max_hp * 6), 12), ammo, A.WHITE)
		else:
			A.text(c, Vector2(x + width - 4, 17), ammo, A.WHITE, 2)
	for p in w.players:
		if not p.reserve.is_empty():
			var waiting: Array = p.reserve.map(func(r): return "%s %d" % [r.hero, r.hp])
			A.text(c, Vector2(108, 3) if n == 1 else Vector2(p.index * width + 3, 48), " ".join(waiting), A.DIM)
	if w.mission.has("collapse") and w.phase == "advance":
		c.draw_rect(Rect2(59, 39, 202, 6), Color.BLACK)
		c.draw_rect(Rect2(60, 40, 2.0 * w.integrity, 4), A.JADE if w.integrity > 35.0 else A.RED)
	if n == 1:
		A.text(c, Vector2(316, 3), "%06d" % w.stats.score, A.GOLD, 2)
		A.text(c, Vector2(316, 14), "%d:%02d" % [int(w.time) / 60, int(w.time) % 60], A.DIM, 2)
	c.draw_rect(Rect2(0, 27, 320, 10), Color(0, 0, 0, 0.5))
	A.text(c, Vector2(160, 28), w.objective_text(), A.WHITE, 1)
	if w.boss != null and not w.boss.dead:
		c.draw_rect(Rect2(59, 39, 202, 7), Color.BLACK)
		c.draw_rect(Rect2(60, 40, 200.0 * w.boss.hp / w.boss.max_hp, 5), A.RED)
