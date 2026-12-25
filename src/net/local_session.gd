class_name LocalSession
extends Node
## Single-player: the same Sim the server runs, in this process.

signal snapshot_received(snapshot: Dictionary)

const SAVE_PATH := "user://offline_save.json"
const REED_PATH := "user://reed_save.json"
## Written when the main story first brings you to Moshe Reed.
const UNLOCKS := "user://unlocks.json"
const ME := 1

var sim: Sim
var save_path := SAVE_PATH
var _clock := 0.0

func start(continue_game: bool, story: String = "main") -> void:
	sim = Sim.new(0, story)
	sim.maps.world.prepare()
	if story == "reed":
		save_path = REED_PATH
	var damaged := continue_game and Store.read(save_path).is_empty() and FileAccess.file_exists(save_path)
	var save := Store.read_save(save_path) if continue_game else {}
	if continue_game and save.is_empty() and FileAccess.file_exists(save_path):
		# Unreadable: keep it aside so autosave can't destroy it.
		DirAccess.rename_absolute(save_path, save_path + ".damaged")
	elif not save.is_empty() and int(save.get("version", 1)) < PlayerState.SAVE_VERSION:
		# Keep the old game before converting it.
		DirAccess.copy_absolute(save_path, save_path + ".v1")
	sim.offline = true
	sim.add_player(ME, str(save.get("name", "Traveller")), save)
	if damaged and not save.is_empty():
		sim.players[ME].message("Your save could not be read, so the one before it was used.")
	_publish()

func send(cmd: Dictionary) -> void:
	sim.command(ME, cmd)

func _process(delta: float) -> void:
	if sim == null:
		return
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
	if sim.campaign == "main" and s.you.quests.get("journey", {}).get("done", false) and not FileAccess.file_exists(UNLOCKS):
		Store.write(UNLOCKS, {"reed": true})
		s.events.append({"t": "msg", "text": "A new story is open from the title screen: The Prophet's Road."})
	snapshot_received.emit(s)

func save_game() -> void:
	if sim != null and sim.players.has(ME):
		var data := sim.save_of(ME)
		data.name = sim.players[ME].name
		Store.write(save_path, data, true)

func _exit_tree() -> void:
	save_game()
