extends Node
## Entry point: a dedicated server with `-- --server`, otherwise the game.

func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var parts := a.trim_prefix("--").split("=", true, 1)
		args[parts[0]] = parts[1] if parts.size() > 1 else "true"
	var net := Net.new()
	net.name = "Net"
	add_child(net)
	if args.has("server") or OS.has_feature("dedicated_server"):
		var server := GameServer.new()
		server.net = net
		server.port = int(args.get("port", Net.DEFAULT_PORT))
		server.max_players = int(args.get("max-players", 64))
		server.save_dir = args.get("save-dir", "user://server")
		add_child(server)
		var err := server.start()
		if err != OK:
			printerr("Could not start the server: ", error_string(err))
			get_tree().quit(1)
			return
	else:
		var client: Node = load("res://src/client/client.gd").new()
		client.net = net
		client.args = args
		add_child(client)
