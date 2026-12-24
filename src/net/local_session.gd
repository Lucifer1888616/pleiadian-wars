class_name LocalSession
extends Node
## Single-player: the same Sim the server runs, in this process.

signal snapshot_received(snapshot: Dictionary)

const SAVE_PATH := "user://offline_save.json"
const ME := 1

var sim := Sim.new()
var save_path := SAVE_PATH
var _clock := 0.0

func start(continue_game: bool) -> void:
	var save := Store.read(save_path) if continue_game else {}
	if continue_game and save.is_empty() and FileAccess.file_exists(save_path):
		# Unreadable: keep it aside so autosave can't destroy it.
		DirAccess.rename_absolute(save_path, save_path + ".damaged")
	sim.add_player(ME, "Cadet", save)
	_publish()

func send(cmd: Dictionary) -> void:
	sim.command(ME, cmd)

func _process(delta: float) -> void:
	_clock = minf(_clock + delta, Sim.TICK * 3)
	while _clock >= Sim.TICK:
		_clock -= Sim.TICK
		sim.tick()
		_publish()
		if sim.tick_count % 50 == 0:
			save_game()

func _publish() -> void:
	var s := sim.snapshot(ME)
	sim.clear_events()
	snapshot_received.emit(s)

func save_game() -> void:
	if sim.players.has(ME):
		Store.write(save_path, sim.save_of(ME))

func _exit_tree() -> void:
	save_game()
