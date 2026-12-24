class_name Net
extends Node
## The RPC surface shared by client and dedicated server. It must sit at the
## same node path (/root/Main/Net) on both ends.

signal login_result(ok: bool, message: String)
signal snapshot_received(snapshot: Dictionary)

const DEFAULT_PORT := 7777
const PROTOCOL := 1

var server: GameServer = null

@rpc("any_peer", "call_remote", "reliable")
func c_login(protocol: Variant, player_name: Variant, password: Variant) -> void:
	if server:
		server.login(multiplayer.get_remote_sender_id(), protocol, player_name, password)

@rpc("any_peer", "call_remote", "reliable")
func c_cmd(cmd: Variant) -> void:
	if server:
		server.command(multiplayer.get_remote_sender_id(), cmd)

@rpc("authority", "call_remote", "reliable")
func s_login(ok: bool, message: String) -> void:
	login_result.emit(ok, message)

@rpc("authority", "call_remote", "reliable")
func s_snapshot(snapshot: Dictionary) -> void:
	snapshot_received.emit(snapshot)
