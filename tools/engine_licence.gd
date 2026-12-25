extends SceneTree
## Writes the licences of the engine that exported builds carry inside them.
##
##   godot --headless --path . -s res://tools/engine_licence.gd -- <file>

func _init() -> void:
	var out := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	out.store_line("The game's builds include the Godot Engine, under these terms.\n")
	out.store_line(Engine.get_license_text())
	out.store_line("\n---- Third-party software within the engine ----\n")
	for part in Engine.get_copyright_info():
		out.store_line(part.name)
		for piece in part.parts:
			for line in piece.copyright:
				out.store_line("  Copyright (c) " + line)
			out.store_line("  Licence: " + piece.license)
	out.store_line("\n---- Licence texts ----\n")
	var texts := Engine.get_license_info()
	for name in texts:
		out.store_line("== %s ==\n%s\n" % [name, texts[name]])
	quit()
