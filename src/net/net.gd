class_name Net
extends Node
## The RPC surface shared by client and dedicated server. It must sit at the
## same node path (/root/Main/Net) on both ends.

signal login_result(ok: bool, message: String)
signal snapshot_received(snapshot: Dictionary)

const DEFAULT_PORT := 7777
const PROTOCOL := 15
const MAX_SNAPSHOT := 4 * 1024 * 1024  # uncompressed bytes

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

## Snapshots are repetitive, so compression cuts them about fifteenfold.
static func pack(snapshot: Dictionary) -> Array:
	var raw := var_to_bytes(snapshot)
	return [raw.compress(FileAccess.COMPRESSION_ZSTD), raw.size()]

static func unpack(data: PackedByteArray, size: int) -> Dictionary:
	if size <= 0 or size > MAX_SNAPSHOT:
		return {}
	var raw := data.decompress(size, FileAccess.COMPRESSION_ZSTD)
	# bytes_to_var never creates objects, so a hostile server can't run code.
	var value = bytes_to_var(raw) if raw.size() == size else null
	return value if value is Dictionary else {}

@rpc("authority", "call_remote", "reliable")
func s_snapshot(data: PackedByteArray, size: int) -> void:
	var snapshot := unpack(data, size)
	if not snapshot.is_empty():
		snapshot_received.emit(snapshot)
