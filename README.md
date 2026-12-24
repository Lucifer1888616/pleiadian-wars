# The Pleiadian Wars

An original, old-school style online RPG made with Godot 4.7 (Compatibility
renderer). All models, maps, icons, sounds and text are original; no art or audio is imported.

## Play

**Ready-made builds:** open the
[latest successful build](https://github.com/Lucifer1888616/pleiadian-wars/actions/workflows/build.yml)
and download the file for Windows, macOS or Linux under **Artifacts** (you need
to be signed in to GitHub). The builds are not signed. On Windows choose
**More info**, then **Run anyway**. On macOS, open the app once, then allow it
under **System Settings > Privacy & Security**.

**From source:**

1. Install [Godot 4.7](https://godotengine.org/download) (standard build).
2. In the project manager choose **Import**, select `project.godot`, then press **F5**.

| Control | Action |
| --- | --- |
| Left-click | Walk, or the default action |
| Right-click | All options |
| Arrow keys / middle-drag | Turn the camera |
| Mouse wheel | Zoom |
| Enter | Chat |
| Shift-click an item | Drop it |
| M, or the Map button | Map of the region; click it to walk |
| Escape | Close a window |

Start by talking to **Kaelen Astravar** north of where you arrive.

## The world

| Region | How you get there | What's there |
| --- | --- | --- |
| Valorian | Start | Training, gathering, crafting, bank and shop |
| Mars | Finish Kaelen's quest | Imperial legions, two quests and the boss Dominar |
| Pale Citadel | Navigation level 2 | Mantid ruins and wardens |
| City of a Thousand Species | Finish Kaelen's quest (north gate) | A new quest, Void Jackals, the contested zone |

East of the red posts in Orion is the **contested zone**. Players whose combat
levels are within 10 of each other can attack one another there. The loser keeps
their three most valuable items and the winner can pick up the rest. Logging out
or losing connection during a fight counts as a defeat.

**Dominar** waits in the far south-east of Mars, and Drazek sends you there. Bring
a focus crystal and food, and step off the glowing tiles before they turn red.

Click any skill in the **Skills** tab to see what each level unlocks and where to
train it.

Only one creature can fight you at a time. If something else is attacking you,
deal with it or walk away before starting another fight.

If you die, a purple cross on the minimap and region map marks your dropped
items, with the time left to collect them.

The **Combat** tab sets your stance (which skill gains experience), auto-retaliate
and wards. Appearance is under **Worn**. Music and sounds are under **Audio**.

## Dedicated server

```bash
GODOT=/path/to/godot tools/run_server.sh 7777
```

In a simulation with 64 players wandering, a tick took about 0.11 seconds at
worst, of the 0.6 available, and updates came to about 0.2 MB per second of
upload. Real play may differ.

Open **UDP** port 7777. Players enter the server's address, a name and a
password; a new name creates a character. Accounts and characters are stored in
Godot's user data folder (the server prints the path), so back that folder up.
Options after `--`: `--port=`, `--max-players=`, `--save-dir=`.

Each address may try to log in 10 times a minute. Traffic is encrypted (DTLS), but the client does not verify the server's
certificate, so someone who can intercept the connection could impersonate the
server. Players should not reuse a password from elsewhere.

### Dealing with troublemakers

The server's output shows each login with its address, and every chat message.
To ban someone, put a `banned.json` in the save folder. It is read at each login,
so no restart is needed. To remove someone who is already on, restart the server.

```json
{"names": ["SomeName"], "addresses": ["203.0.113.9"]}
```

Players can also right-click another player and choose **Ignore** to hide their chat.

## Tests

```bash
GODOT=/path/to/godot tools/test.sh
```

Runs the rule tests, then starts a server and two clients on UDP 7799.

```bash
godot --headless --path . -s res://tools/playtest.gd -- 1
```

A scripted newcomer plays every quest with a fresh character (the number is the
random seed) and reports time taken and deaths. Use it to check balance changes.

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

Signed builds and release downloads, more regions and quests, recorded-quality audio (the current
sound is synthesised in code), and balancing by real play.

## License

Copyright (C) 2026 Lucifer1888616

This program is free software: you can redistribute it and/or modify it under
the terms of the GNU Affero General Public License as published by the Free
Software Foundation, either version 3 of the License, or (at your option) any
later version. It is distributed WITHOUT ANY WARRANTY. See [LICENSE](LICENSE).

If you run a modified version of the server, you must offer its players the
source code of that version (section 13 of the license).
