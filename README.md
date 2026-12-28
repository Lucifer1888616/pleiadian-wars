# The Pleiadian Wars: Kingdoms of Min-Hapi

An original medieval role-playing game in an early-2000s low-poly style, set in
Amenthara, an artificial realm within the universe of *The Pleiadian Wars*. Made
with Godot 4.7 (Compatibility renderer). Single-player or on your own server.

## What is in it

- An island continent, four smaller isles and four further continents reached by
  your own boat, with 37 indoor and underground places.
- A main story in eight acts, a second campaign as Moshe Reed, side quests,
  faction tales and contracts.
- 33 skills, armour trimming among them, three combat styles, devotion powers, and four schools of Min-Hapi, four further religions, and a knighthood for each of the eight
  to follow or not.
- Single player offline, or your own server with trading, chat, friends and
  opt-in player combat.

No person has yet reported playing it through: bots and tests have. Expect rough
edges.

## Play

**Ready-made builds:** download the file for Windows, macOS or Linux from the
[releases page](https://github.com/Lucifer1888616/pleiadian-wars/releases).
Newer, unreleased builds are under **Artifacts** on each
[build run](https://github.com/Lucifer1888616/pleiadian-wars/actions/workflows/build.yml)
(sign-in needed). The builds are not signed. On Windows choose **More
info**, then **Run anyway**. On macOS, open the app once, then allow it under
**System Settings > Privacy & Security**.

**From source:** install [Godot 4.7](https://godotengine.org/download), import
`project.godot`, press **F5**.

| Control | Action |
| --- | --- |
| Left-click | Walk, or the default action |
| Right-click | All options |
| Arrow keys / middle-drag, wheel | Turn and zoom the camera |
| M, or the globe tab | World map; click it to walk |
| Quests tab | Click a quest to be led to it (gold diamond) |
| Speaker tab | Settings: sound, detail level, quest markers |
| Compass | Face north again |
| Boot orb | Run on or off |
| A mooring | Board your boat, or go ashore; click water to sail |
| Shoals and wrecks | Click them from your boat to fish or salvage (fishing needs a net) |
| Shift-click an item | Drop it |
| Enter / Escape | Chat / close a window |
| `/w Name, message`, `/r` | Private message and reply (online) |
| Right-click a player | Trade, or follow them |
| Ctrl and click | Run there, this once |
| Talk to Garran in Aurelheim | Take a hunt, or spend hunt points |
| Special button on the combat tab | Make your next blow a special attack |
| Right-click a clue scroll | Read its riddle, or dig where you stand |
| Quest tab, Achievement diaries | Each land's tasks and reward |
| Withdraw as note, in the bank | Goods come out as one stacking slip |
| A market stall | Steal from it, for Stealth |
| Bones in your pack | Bury them for Devotion |
| A tree, with a hatchet | Chop it down for logs; better hatchets cut faster |
| Right-click in a make window | Make 1, 5, 10 or All |
| A fishing spot | Net or bait, lure or bait, cage or harpoon |
| Tinderbox on logs | Light a fire, and click it to cook |
| Settings, Look | Classic 2007, or the flatter carved look |
| Emotes and Music tabs | Gestures, and the tunes you have unlocked |
| Click the Book of the Way Home | Return to the capital, Aurelheim (recharges in ten minutes) |
| `/friend Name` | Add to your friends list, shown under Settings |

Choose a species, then talk to **Elder Maren** just north-west of where you
start. The **Quests** tab keeps your journal; click a skill to see what it
unlocks.

**The Prophet's Road:** once the main story first brings you to Moshe Reed, the
title screen lets you play his own story, set before yours, with a separate save.

## Dedicated server

```bash
GODOT=/path/to/godot tools/run_server.sh 7777
```

The downloaded Linux build can host without Godot or the source:

```bash
./pleiadian-wars.x86_64 --headless -- --server --port=7777
```

Open **UDP** port 7777. A new name and password creates a character. Back up the
save folder the server prints. Options after `--`: `--port=`, `--max-players=`,
`--save-dir=`. Server rules, bans, mods and security notes are in
[docs/MULTIPLAYER_ARCHITECTURE.md](docs/MULTIPLAYER_ARCHITECTURE.md). The
server's output records players' addresses and chat: tell them, and keep it
private. Traffic is encrypted but the server's identity is not verified, so
players should not reuse passwords.

## Development

- [Testing](docs/TESTING.md) and [roadmap](docs/DEVELOPMENT_ROADMAP.md), which
  says what is not built yet
- [Design](docs/GAME_DESIGN.md), [art](docs/ART_DIRECTION.md),
  [lore](docs/WORLD_LORE.md), [canon](docs/CANON_REGISTRY.md),
  [Min-Hapi](docs/MIN_HAPI_THEOLOGY.md),
  [Monad–Logos](docs/MONAD_LOGOS_FRAMEWORK.md),
  [divine regression](docs/ANATMANIC_DIVINE_REGRESSION.md),
  [cosmology](docs/COSMOLOGY.md), [religion](docs/RELIGIOUS_SYSTEM.md),
  [sacred texts](docs/SACRED_TEXTS.md),
  [characters](docs/CHARACTER_DATABASE.md),
  [factions](docs/KINGDOMS_AND_FACTIONS.md),
  [items](docs/ITEM_DATABASE.md), [quests](docs/QUEST_DATABASE.md)

## Licences

Code: [GNU AGPL 3 or later](LICENSE), Copyright (C) 2026 Lucifer1888616. If you
run a modified server, you must offer its players the source.

Story and setting: [CC BY-SA 4.0](LICENSE-LORE.md), adapted from *The Pleiadian
Wars*, credit: the Logos.
