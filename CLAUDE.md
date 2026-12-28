# The Pleiadian Wars: Kingdoms of Min-Hapi

Godot 4.7, GDScript, Compatibility renderer.

- Content lives in `tools/build_data.py` (with `lore.py`, `world.py`, `stories.py`, `places.py`, `arms.py`, `guardians.py`, `isles.py`, `sea.py`, `lands.py`, `deeds.py`, `training.py`, `trimming.py`, `continents.py`, `realm.py`, `darklands.py`, `knighthoods.py`, `hub.py`, `landscape.py`, `grind.py`, `clues.py`, `diaries.py`, `skilling.py`, `thieving.py`, `tidy.py`, `shore.py`, `notes.py`, `examine.py`, `talk.py`). Run `python3 tools/build_data.py`
  after editing it; never edit `data/*.json` by hand.
- `src/core/wayfinder.gd` says where each quest step is; a test checks every step
  of every quest can be pointed to and reached from any map.
- Only `src/core/sim.gd` changes game state. Treat every command field as
  untrusted.
- All art and audio is generated in code. Do not add third-party assets without
  a row in `docs/ASSET_LICENSES.md`.
- Keep book canon and new canon apart (`docs/CANON_REGISTRY.md`). Story text is
  CC BY-SA 4.0; code is AGPL.
- Min-Hapi has exactly seven arms and is not a creator of all.
- Before committing: `tools/test.sh`; after balance changes also
  `tools/playtest.gd` on several seeds.
- `tools/voyage.gd` (part of `tools/test.sh`) plays every quest by following
  the marker; a new quest must finish there.
- Bump `Net.PROTOCOL` when the wire format or content tables change, and
  `PlayerState.SAVE_VERSION` (with a migration) when saves change.
- Do not call a feature done until it has been run.
