class_name GameServer
extends Node
## Dedicated server: accounts, rate limits, the world tick and saving.

const LOGIN_TIMEOUT := 10.0
const COMMANDS_PER_TICK := 12
const HASH_ROUNDS := 20000
const LOGINS_PER_MINUTE := 10  # per address; each one costs a password hash
const MAX_COMMAND_BYTES := 2048  # real commands are far smaller
const FLOOD := 300  # commands beyond the budget in one tick before we hang up

var net: Net
var sim := Sim.new()
var port := Net.DEFAULT_PORT
var max_players := 64
var save_dir := "user://server"
var sessions := {}  # peer id -> {name, key, account, budget, age}
var _clock := 0.0
var _attempts := {}  # address -> [timestamps in ms]

func start() -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, max_players)
	if err != OK:
		return err
	var crypto := Crypto.new()
	var key := crypto.generate_rsa(2048)
	var cert := crypto.generate_self_signed_certificate(key, "CN=pleiadian-wars")
	err = peer.host.dtls_server_setup(TLSOptions.server(key, cert))
	if err != OK:
		return err
	_load_rules()
	multiplayer.multiplayer_peer = peer
	multiplayer.server_relay = false
	multiplayer.peer_connected.connect(_on_connected)
	multiplayer.peer_disconnected.connect(_on_disconnected)
	net.server = self
	Engine.max_fps = 30
	sim.maps.world.prepare()
	print("Server listening on UDP %d (max %d players). Saves: %s" % [port, max_players, ProjectSettings.globalize_path(save_dir)])
	return OK

## Optional save_dir/rules.json: {"pvp": false, "xp_rate": 2.0}
func _load_rules() -> void:
	var rules := Store.read(save_dir + "/rules.json")
	sim.pvp_enabled = bool(rules.get("pvp", true))
	sim.xp_rate = clampf(float(rules.get("xp_rate", 1.0)), 0.1, 50.0)
	print("Rules: player combat %s, experience x%.1f" % ["on" if sim.pvp_enabled else "off", sim.xp_rate])

func _on_connected(id: int) -> void:
	sessions[id] = {"name": "", "budget": COMMANDS_PER_TICK, "age": 0.0, "tried": false}

func _on_disconnected(id: int) -> void:
	_logout(id)
	sessions.erase(id)

static func hash_password(password: String, salt: PackedByteArray) -> String:
	var crypto := Crypto.new()
	var key := password.to_utf8_buffer()
	var block := salt
	for i in HASH_ROUNDS:
		block = crypto.hmac_digest(HashingContext.HASH_SHA256, key, block)
	return block.hex_encode()

static func valid_name(player_name: String) -> bool:
	var re := RegEx.create_from_string("^[A-Za-z0-9][A-Za-z0-9_ ]{0,10}[A-Za-z0-9]$")
	return re.search(player_name) != null

func _account_path(key: String) -> String:
	# Prefixed so names such as "con" or "nul" stay ordinary files everywhere.
	return "%s/accounts/p_%s.json" % [save_dir, key.replace(" ", "-")]

func allow_attempt(address: String, now: int) -> bool:
	for key in _attempts.keys():
		_attempts[key] = _attempts[key].filter(func(t): return now - t < 60000)
		if _attempts[key].is_empty():
			_attempts.erase(key)
	var recent: Array = _attempts.get(address, [])
	if recent.size() >= LOGINS_PER_MINUTE:
		return false
	recent.append(now)
	_attempts[address] = recent
	return true

## Read on every login, so the owner can edit it while the server runs:
## {"names": ["Troll"], "addresses": ["203.0.113.9"]}
func is_banned(player_name: String, address: String) -> bool:
	var path := save_dir + "/banned.json"
	if not FileAccess.file_exists(path):
		return false
	var list := Store.read(path)
	if list.is_empty():
		push_warning("banned.json is not valid JSON, so nobody is banned: " + ProjectSettings.globalize_path(path))
		return false
	var names = list.get("names", [])
	var addresses = list.get("addresses", [])
	if names is Array and names.any(func(n): return n is String and n.to_lower() == player_name.to_lower()):
		return true
	return addresses is Array and address in addresses

## Creates the account on first use. One attempt per connection.
func login(id: int, protocol: Variant, player_name: Variant, password: Variant) -> void:
	if not sessions.has(id) or sessions[id].tried:
		return
	sessions[id].tried = true
	if not (protocol is int and protocol == Net.PROTOCOL):
		return _refuse(id, "Your game version does not match the server.")
	if not (player_name is String and password is String and valid_name(player_name)):
		return _refuse(id, "Names are 2-12 letters, digits, spaces or underscores.")
	if password.length() < 4 or password.length() > 64:
		return _refuse(id, "Passwords are 4-64 characters.")
	var link: ENetPacketPeer = multiplayer.multiplayer_peer.get_peer(id)
	if not allow_attempt(link.get_remote_address(), Time.get_ticks_msec()):
		return _refuse(id, "Too many login attempts. Wait a minute.")
	if is_banned(player_name, link.get_remote_address()):
		return _refuse(id, "You are banned from this server.")
	var key: String = player_name.to_lower()
	for other in sessions.values():
		if other.get("key", "") == key:
			return _refuse(id, "That character is already logged in.")
	var account := Store.read_save(_account_path(key))
	if account.is_empty():
		if FileAccess.file_exists(_account_path(key)):
			return _refuse(id, "That account file is damaged. Ask the server owner.")
		var salt := Crypto.new().generate_random_bytes(16)
		account = {"name": player_name, "salt": salt.hex_encode(), "hash": hash_password(password, salt), "save": {}}
		if not Store.write(_account_path(key), account):
			return _refuse(id, "The server could not create your account.")
	elif hash_password(password, str(account.salt).hex_decode()) != account.hash:
		return _refuse(id, "Wrong password.")
	sessions[id].key = key
	sessions[id].name = account.name
	sessions[id].account = account
	var save: Dictionary = account.save
	if not save.is_empty() and int(save.get("version", 1)) < PlayerState.SAVE_VERSION:
		# Keep the old character file before converting it.
		Store.write(_account_path(key) + ".v%d" % int(save.get("version", 1)), account)
	sim.add_player(id, account.name, save)
	net.s_login.rpc_id(id, true, "")
	_send_snapshot(id)
	sim.players[id].events.clear()  # sent; not to be sent again with the next tick
	print("login: %s from %s (%d online)" % [account.name, link.get_remote_address(), sim.players.size()])

func _refuse(id: int, why: String) -> void:
	net.s_login.rpc_id(id, false, why)
	get_tree().create_timer(0.5).timeout.connect(func():
		if sessions.has(id):
			multiplayer.multiplayer_peer.disconnect_peer(id))

func command(id: int, cmd: Variant) -> void:
	if not sim.players.has(id) or not cmd is Dictionary:
		return
	if sessions[id].budget <= 0:
		sessions[id].flood = sessions[id].get("flood", 0) + 1
		if sessions[id].flood == FLOOD:
			_drop_peer(id, "flooding")
		return
	if var_to_bytes(cmd).size() > MAX_COMMAND_BYTES:
		_drop_peer(id, "an oversized command")
		return
	sessions[id].budget -= 1
	var kind = cmd.get("t")
	if kind is String and kind == "chat" and cmd.get("text") is String:
		print("chat %s: %s" % [sessions[id].name, cmd.text.left(120).strip_escapes()])
	sim.command(id, cmd)

## Hangs up on a client that no honest build could be.
func _drop_peer(id: int, why: String) -> void:
	print("dropped %s for %s" % [sessions[id].name, why])
	multiplayer.multiplayer_peer.disconnect_peer(id)

func _process(delta: float) -> void:
	for id in sessions.keys():
		if sessions[id].name == "":
			sessions[id].age += delta
			if sessions[id].age > LOGIN_TIMEOUT:
				sessions.erase(id)
				multiplayer.multiplayer_peer.disconnect_peer(id)
	_clock = minf(_clock + delta, Sim.TICK * 3)
	while _clock >= Sim.TICK:
		_clock -= Sim.TICK
		sim.tick()
		var views := {}  # shared by this tick's snapshots
		for id in sim.players:
			_send_snapshot(id, views)
			sessions[id].budget = COMMANDS_PER_TICK
			sessions[id].flood = 0
		sim.clear_events()
		if sim.needs_save or sim.tick_count % 50 == 0:
			save_all()

func _send_snapshot(id: int, views: Dictionary = {}) -> void:
	var packed := Net.pack(sim.snapshot(id, views))
	net.s_snapshot.rpc_id(id, packed[0], packed[1])

func _save(id: int, data: Dictionary) -> void:
	sessions[id].account.save = data
	Store.write(_account_path(sessions[id].key), sessions[id].account, true)

func save_all() -> void:
	sim.needs_save = false
	for id in sim.players:
		_save(id, sim.save_of(id))

func _logout(id: int) -> void:
	if sim.players.has(id):
		print("logout: %s" % sim.players[id].name)
		var data := sim.remove_player(id)
		_save(id, data)
		# Everyone else too: items may have passed between them and the leaver.
		save_all()

func _exit_tree() -> void:
	save_all()
