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

## `silent` connects without ever logging in.
func make(tag: String, player_name: String, password: String, silent: bool = false) -> Bot:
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
	if silent:
		bot.session.multiplayer.connected_to_server.disconnect(bot.session._on_connected)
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
	await wait(func(): return false, 1.5)
	check(a.seen.filter(func(e): return e.t == "msg" and e.text.begins_with("Welcome to The")).size() == 1, "welcomed once")
	var b := make("B", "Bravo", "secret-b")
	check(await wait(func(): return not b.last.is_empty() and a.last.players.size() == 2), "both see each other")

	a.session.send({"t": "chat", "text": "hello from Alpha"})
	check(await wait(func(): return b.seen.any(func(e): return e.t == "chat" and e.text == "hello from Alpha")), "chat arrives")

	a.session.send({"t": "friend", "op": "add", "name": "bravo"})
	check(await wait(func(): return a.last.you.friends.size() == 1 and a.last.you.friends[0].online), "a friend shows as here")
	await wait(func(): return false, 1.5)  # past the chat cooldown
	a.session.send({"t": "whisper", "to": "Bravo", "text": "just us"})
	check(await wait(func(): return b.seen.any(func(e): return e.t == "whisper" and e.text == "just us" and e.from == "Alpha")), "a private message arrives")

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
	a.session.send({"t": "trade", "op": "offer", "slot": slot_of(a, "copper_coin"), "qty": 75})
	check(await wait(func(): return b.last.you.ui.get("theirs", {}).get("copper_coin", 0) == 75), "offer visible to the other side")
	for stage in [1, 2]:
		a.session.send({"t": "trade", "op": "accept", "stage": stage})
		b.session.send({"t": "trade", "op": "accept", "stage": stage})
		if stage == 1:
			check(await wait(func(): return a.last.you.ui.get("stage") == 2 and b.last.you.ui.get("stage") == 2), "confirm screen")
	check(await wait(func(): return total(a, "copper_coin") == 25 and total(b, "copper_coin") == 175), "trade completes")

	drop(b)
	check(await wait(func(): return a.last.players.size() == 1), "logout removes the player")
	check(await wait(func(): return not a.last.you.friends[0].online), "a friend who leaves shows as away")
	var bad := make("D", "Bravo", "wrong-password")
	check(await wait(func(): return bad.failed != ""), "wrong password refused: " + bad.failed)
	drop(bad)
	var again := make("E", "Bravo", "secret-b")
	check(await wait(func(): return not again.last.is_empty()), "logs back in")
	check(not again.last.is_empty() and total(again, "copper_coin") == 175, "character was saved on the server")
	drop(again)
	drop(a)
	await _attack()
	print("network failures: %d" % failures)
	quit(1 if failures else 0)

## A hostile client: nonsense before and after logging in, raw datagrams, floods.
## Afterwards the server must still be serving.
func _attack() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var junk: Array = [null, 7, -9223372036854775807, NAN, "", "A".repeat(5000), [], [[1, [2]]], {}, {"t": null},
		{"t": "walk", "x": "far"}, {"t": []}, Vector2i(3, 4), true, PackedByteArray([1, 2, 3])]
	# Speaking before being asked who you are.
	for i in 6:
		var raw := make("R%d" % i, "Raider", "raider-pass", true)
		check(await wait(func(): return raw.session.multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED), "raider %d connects" % i)
		for value in junk:
			raw.net.c_login.rpc_id(1, value, value, value)
			raw.net.c_cmd.rpc_id(1, value)
		await wait(func(): return raw.failed != "", 2.0)
		check(raw.last.is_empty(), "nonsense lets nobody in")
		drop(raw)
	# Datagrams that are not the protocol at all.
	var udp := PacketPeerUDP.new()
	udp.connect_to_host("127.0.0.1", port)
	for i in 3000:
		var bytes := PackedByteArray()
		bytes.resize(rng.randi_range(1, 600))
		for k in bytes.size():
			bytes[k] = rng.randi() % 256
		udp.put_packet(bytes)
	udp.close()
	# A real account that then misbehaves.
	var rogue := make("X", "Rogue", "secret-x")
	check(await wait(func(): return not rogue.last.is_empty()), "a client logs in after the junk")
	for value in junk:
		if value != null and not (value is String and value.length() > 2000):
			rogue.net.c_cmd.rpc_id(1, value)
	await wait(func(): return false, 1.5)
	check(rogue.failed == "", "odd but small commands are only ignored")
	rogue.net.c_cmd.rpc_id(1, {"t": "chat", "text": "A".repeat(200000)})
	check(await wait(func(): return rogue.failed != ""), "an oversized command ends the connection")
	drop(rogue)
	var spam := make("Y", "Spammer", "secret-y")
	check(await wait(func(): return not spam.last.is_empty()), "another logs in")
	for i in 2000:
		spam.net.c_cmd.rpc_id(1, {"t": "close"})
	check(await wait(func(): return spam.failed != ""), "a flood ends the connection")
	drop(spam)
	var honest := make("Z", "Honest", "secret-z")
	check(await wait(func(): return not honest.last.is_empty()), "the server still serves")
	honest.session.send({"t": "chat", "text": "still here"})
	check(await wait(func(): return honest.seen.any(func(e): return e.t == "chat" and e.text == "still here")), "and still answers")
	drop(honest)
