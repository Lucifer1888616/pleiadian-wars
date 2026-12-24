class_name RemoteSession
extends Node
## Online play: sends intents to a server and draws what it says happened.

signal snapshot_received(snapshot: Dictionary)
signal failed(reason: String)
signal joined

var net: Net
var _name := ""
var _password := ""
var _active := false

func start(address: String, port: int, player_name: String, password: String) -> void:
	_name = player_name
	_password = password
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(address, port) != OK:
		failed.emit.call_deferred("Could not start a connection to %s." % address)
		return
	# Encrypted, but the server's self-signed certificate is not verified.
	peer.host.dtls_client_setup(address, TLSOptions.client_unsafe())
	multiplayer.multiplayer_peer = peer
	_active = true
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_fail.bind("Could not reach the server."))
	multiplayer.server_disconnected.connect(_fail.bind("Disconnected from the server."))
	net.login_result.connect(_on_login)
	net.snapshot_received.connect(_on_snapshot)

func send(cmd: Dictionary) -> void:
	if _active and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		net.c_cmd.rpc_id(1, cmd)

func _on_connected() -> void:
	net.c_login.rpc_id(1, Net.PROTOCOL, _name, _password)
	_password = ""

func _on_login(ok: bool, message: String) -> void:
	if ok:
		joined.emit()
	else:
		_fail(message)

func _on_snapshot(s: Dictionary) -> void:
	snapshot_received.emit(s)

func _fail(reason: String) -> void:
	if _active:
		_active = false
		failed.emit(reason)

func _exit_tree() -> void:
	_active = false
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
