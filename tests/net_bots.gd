extends SceneTree
## Two real clients against a running dedicated server (see tools/test.sh).

var port := 7799
var failures := 0

class Bot:
	var net: Net
	var session: RemoteSession
	var last := {}
	var seen: Array = []
	var failed := ""
	var branch: Node

func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

func make(tag: String, player_name: String, password: String) -> Bot:
	var bot := Bot.new()
	bot.branch = Node.new()
	bot.branch.name = tag
	root.add_child(bot.branch)
	set_multiplayer(SceneMultiplayer.new(), bot.branch.get_path())
	var main := Node.new()
	main.name = "Main"
	bot.branch.add_child(main)
	bot.net = Net.new()
	bot.net.name = "Net"
	main.add_child(bot.net)
	bot.session = RemoteSession.new()
	bot.session.net = bot.net
	main.add_child(bot.session)
	bot.session.snapshot_received.connect(func(s):
		bot.last = s
		bot.seen.append_array(s.events))
	bot.session.failed.connect(func(why): bot.failed = why)
	bot.session.start("127.0.0.1", port, player_name, password)
	return bot

func drop(bot: Bot) -> void:
	root.remove_child(bot.branch)
	bot.branch.free()

func wait(until: Callable, seconds: float = 15.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < end:
		if until.call():
			return true
		await process_frame
	return false

func slot_of(bot: Bot, item: String) -> int:
	for i in bot.last.you.inv.size():
		var s = bot.last.you.inv[i]
		if s != null and s[0] == item:
			return i
	return -1

func total(bot: Bot, item: String) -> int:
	var n := 0
	for s in bot.last.you.inv:
		if s != null and s[0] == item:
			n += s[1]
	return n

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var a := make("A", "Alpha", "secret-a")
	check(await wait(func(): return not a.last.is_empty()), "first client logs in")
	var b := make("B", "Bravo", "secret-b")
	check(await wait(func(): return not b.last.is_empty() and a.last.players.size() == 2), "both see each other")

	a.session.send({"t": "chat", "text": "hello from Alpha"})
	check(await wait(func(): return b.seen.any(func(e): return e.t == "chat" and e.text == "hello from Alpha")), "chat arrives")

	var thief := make("C", "Alpha", "guess")
	check(await wait(func(): return thief.failed != ""), "second login to a live character refused: " + thief.failed)
	drop(thief)

	var from: Vector2i = a.last.players.filter(func(p): return p.id == a.last.you.id)[0].pos
	a.session.send({"t": "walk", "x": from.x + 3, "y": from.y})
	check(await wait(func(): return a.last.players.filter(func(p): return p.id == a.last.you.id)[0].pos == from + Vector2i(3, 0)), "walking is server-driven")

	a.session.send({"t": "interact", "kind": "player", "id": b.last.you.id})
	check(await wait(func(): return b.seen.any(func(e): return e.t == "msg" and "wishes to trade" in e.text)), "trade request delivered")
	b.session.send({"t": "interact", "kind": "player", "id": a.last.you.id})
	check(await wait(func(): return a.last.you.ui.type == "trade" and b.last.you.ui.type == "trade"), "trade window opens")
	a.session.send({"t": "trade", "op": "offer", "slot": slot_of(a, "stellar_mark"), "qty": 75})
	check(await wait(func(): return b.last.you.ui.get("theirs", {}).get("stellar_mark", 0) == 75), "offer visible to the other side")
	for stage in [1, 2]:
		a.session.send({"t": "trade", "op": "accept", "stage": stage})
		b.session.send({"t": "trade", "op": "accept", "stage": stage})
		if stage == 1:
			check(await wait(func(): return a.last.you.ui.get("stage") == 2 and b.last.you.ui.get("stage") == 2), "confirm screen")
	check(await wait(func(): return total(a, "stellar_mark") == 25 and total(b, "stellar_mark") == 175), "trade completes")

	drop(b)
	check(await wait(func(): return a.last.players.size() == 1), "logout removes the player")
	var bad := make("D", "Bravo", "wrong-password")
	check(await wait(func(): return bad.failed != ""), "wrong password refused: " + bad.failed)
	drop(bad)
	var again := make("E", "Bravo", "secret-b")
	check(await wait(func(): return not again.last.is_empty()), "logs back in")
	check(not again.last.is_empty() and total(again, "stellar_mark") == 175, "character was saved on the server")
	drop(again)
	drop(a)
	print("network failures: %d" % failures)
	quit(1 if failures else 0)
