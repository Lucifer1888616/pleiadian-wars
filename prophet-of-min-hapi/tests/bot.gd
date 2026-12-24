# SPDX-License-Identifier: MIT
## A scripted player that only presses buttons. Used by the tests and tools.
extends RefCounted

const World := preload("res://src/world.gd")

var tick := 0
var side := {}


func inputs(w, p: Dictionary) -> Dictionary:
	tick += 1
	var out := {}
	if p.down:
		return out
	if p.door >= 0:
		if tick % 30 == 0:
			out["down"] = true
		return out
	var job := _job(w, p)
	if job != "" and p.hero != job and p.reserve.any(func(r): return r.hero == job and r.hp > 0) and p.grounded:
		if tick % 10 == 0:
			out["swap"] = true
			return out
	# Fight whatever is close on this storey.
	var foe = null
	var warded: bool = w.pylons.any(func(k): return k.kind == "projector" and k.hp > 0)
	for e in w._targets():
		if e == w.boss and warded:
			continue
		# In the endless war, only deal with what is in the way.
		if e != w.boss and w.mission.get("ceasefire", false) and absf(e.x - p.x) > 70:
			continue
		if e.x > w.cam - 4 and e.x < w.cam + 324 and absf(e.y - p.y) < (60 if e == w.boss or w.is_flyer(e.type) else 30):
			if foe == null or absf(e.x - p.x) < absf(foe.x - p.x):
				foe = e
	if p.lull >= 2.4 and tick % 4 == 0:
		out["jump"] = true
		return out
	var low_shot := false
	var high_shot := false
	for b in w.bullets:
		if b.friendly or absf(b.x - p.x) > 46 or signf(p.x - b.x) != signf(b.vx):
			continue
		if b.y > p.y - 20 and b.y < p.y:
			low_shot = true
		elif b.y >= p.y - 40 and b.y <= p.y - 24:
			high_shot = true
	if p.energy >= 60 and (w.phase == "boss" or w.phase == "defense") and tick % 20 == 0:
		out["special"] = true
	if foe != null:
		var dir := "right" if foe.x > p.x else "left"
		var d: float = absf(foe.x - p.x)
		var empty: bool = p.pistol <= 0 and p.rifle <= 0
		var reach: float = 14.0 + foe.w * 0.5 if empty else 150.0
		if p.face != (1 if dir == "right" else -1) or d > reach:
			out[dir] = true
		elif w.boss != null and foe == w.boss and d < 40:
			out["left" if dir == "right" else "right"] = true
		var low_target: bool = foe != w.boss and (foe.type in ["hatchling", "crawler"] or foe.get("shield", false) and foe.get("stun", 0.0) <= 0.0)
		if (low_target and (not empty)) or (high_shot and p.grounded) or (w.is_flyer(foe.type) and foe.y > p.y - 22):
			out["down"] = true
		if tick % 8 < 4:
			out["fire"] = true
		if w.is_flyer(foe.type) and foe.y < p.y - 36 and p.grounded and tick % 30 == 0:
			out["jump"] = true
		if foe == w.boss and foe.y - foe.h * 0.2 < p.y - 34 and p.grounded and tick % 24 == 0:
			out["jump"] = true
		if low_shot and p.grounded:
			out["jump"] = true
		return out
	var goal := _goal(w, p)
	if goal.get("smash", false) and absf(goal.y - p.y) < 8 and absf(goal.x - p.x) < 20:
		if p.face != (1 if goal.x > p.x else -1):
			out["right" if goal.x > p.x else "left"] = true
		elif tick % 8 < 4:
			out["fire"] = true
		return out
	var gx: float = goal.x
	var gy: float = goal.y
	if absf(gy - p.y) > 8 and p.grounded:
		# Change storey at a spot where the upper walk exists.
		var at := gx
		if gy < p.y:
			if absf(p.x - at) > 6:
				out["right" if at > p.x else "left"] = true
			elif tick % 4 == 0:
				out["up"] = true
				out["jump"] = true
			return out
		elif tick % 4 == 0:
			out["down"] = true
			out["jump"] = true
			return out
	# Wait out a beam or flame directly ahead.
	for h in w.hazards:
		var ahead: float = (h.x - p.x) * (1.0 if gx > p.x else -1.0)
		if absf(h.y - p.y) < 8 and ahead > 9 and ahead < 24 and w.hazard_state(h) != "off":
			return out
	if low_shot and p.grounded:
		out["jump"] = true
	if high_shot and p.grounded:
		out["down"] = true
		return out
	if absf(gx - p.x) > 6:
		out["right" if gx > p.x else "left"] = true
	elif goal.get("use", false):
		out["up"] = true
	return out


## Which disciple the next obstacle needs, on a tag mission.
func _job(w, p: Dictionary) -> String:
	if p.reserve.is_empty() or w.phase != "advance":
		return ""
	var goal := _goal(w, p)
	if goal.get("smash", false):
		return "jacob"
	return goal.get("who", "")


func _goal(w, p: Dictionary) -> Dictionary:
	for other in w.players:
		if other.down:
			return {"x": other.x, "y": other.y, "use": true}
	if w.phase == "boss":
		for k in w.pylons:
			if k.kind == "projector" and k.hp > 0:
				return {"x": k.x, "y": k.y, "smash": true}
	if w.phase != "advance":
		return {"x": w.arena_x() + 150.0, "y": World.GROUND}
	var list: Array = []
	for t in w.terminals:
		if not t.on:
			list.append({"x": t.x, "y": t.y, "use": true, "who": t.who})
	for k in w.pylons:
		if k.hp > 0 and k.kind != "projector":
			list.append({"x": k.x, "y": k.y, "smash": true})
	for c in w.captives:
		if not c.freed:
			list.append({"x": c.x, "y": c.y})
	for r in w.relics:
		if not r.taken:
			list.append({"x": r.x, "y": r.y})
	if list.is_empty():
		return {"x": w.length - 40.0, "y": World.GROUND}
	list.sort_custom(func(a, b): return a.x < b.x)
	return list[0]
