# The Pleiadian Wars

An original, old-school style online RPG made with Godot 4.7 (Compatibility
renderer). All models, maps, icons and text are original; no art is imported.

## Play

1. Install [Godot 4.7](https://godotengine.org/download) (standard build).
2. In the project manager choose **Import**, select `project.godot`, then press **F5**.

| Control | Action |
| --- | --- |
| Left-click | Walk, or the default action |
| Right-click | All options |
| Arrow keys / middle-drag | Turn the camera |
| Mouse wheel | Zoom |
| Enter | Chat |
| Escape | Close a window |

Start by talking to **Kaelen Astravar** north of where you arrive.

## Dedicated server

```bash
GODOT=/path/to/godot tools/run_server.sh 7777
```

Open **UDP** port 7777. Players enter the server's address, a name and a
password; a new name creates a character. Accounts and characters are stored in
Godot's user data folder (the server prints the path), so back that folder up.
Options after `--`: `--port=`, `--max-players=`, `--save-dir=`.

Traffic is encrypted (DTLS), but the client does not verify the server's
certificate, so someone who can intercept the connection could impersonate the
server. Players should not reuse a password from elsewhere.

## Tests

```bash
GODOT=/path/to/godot tools/test.sh
```

Runs the rule tests, then starts a server and two clients on UDP 7799.

## Layout

| Path | Contents |
| --- | --- |
| `data/` | Items, creatures, maps, resources, recipes, shops, quests, dialogue |
| `src/core/` | The game rules: the only code that changes the world |
| `src/net/` | Offline session, online session, dedicated server |
| `src/client/` | 3D view, models and interface |

Offline play runs the same rules as the server, in-process. Online, clients
send intents and the server decides every outcome. One tick is 0.6 seconds.

Add content by editing `data/`; run the tests afterwards, which check item
references, dialogue links and that everything on a map can be reached.

## Not there yet

Sound and music, character customisation, player-versus-player combat, more
than three regions and three quests, packaged builds, and balancing by real play.

## License

Copyright (C) 2026 Lucifer1888616

This program is free software: you can redistribute it and/or modify it under
the terms of the GNU Affero General Public License as published by the Free
Software Foundation, either version 3 of the License, or (at your option) any
later version. It is distributed WITHOUT ANY WARRANTY. See [LICENSE](LICENSE).

If you run a modified version of the server, you must offer its players the
source code of that version (section 13 of the license).
