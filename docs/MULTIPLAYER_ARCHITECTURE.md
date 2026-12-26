# Multiplayer

`Sim` (`src/core/sim.gd`) is the only code that changes the world. Offline play
runs one in-process; the dedicated server runs one for everyone. Clients send
commands and draw snapshots.

- Transport: ENet over UDP with DTLS. The certificate is self-signed and not
  verified by clients.
- Protocol version 42. Snapshots are zstd-compressed, one per player per tick,
  and hold only what is within `Sim.VIEW` (32) tiles of that player, and at most
  the `Sim.CROWD` (60) nearest other players.
- Creatures farther than `Sim.AWAKE` (40) tiles from every player do not move.
- Every command field is treated as untrusted; a test sends thousands of junk ones.
- Accounts: name and password, salted iterated HMAC-SHA256, 10 attempts per
  address per minute.
- Characters are versioned. Version 1 (science-fiction) saves are copied to
  `.v1` and converted: experience moves to the matching skill; items, bank and
  quests of the old world are not carried over.

## Server files (in the save folder)

| File | Purpose |
| --- | --- |
| `rules.json` | `{"pvp": false, "xp_rate": 2.0}`, read at start |
| `banned.json` | `{"names": [], "addresses": []}`, read at each login |

Each account file has a `.bak` beside it, the copy from the save before. If an
account cannot be read at login it is restored from that copy, and the damaged
file is kept as `.damaged`. It is no substitute for backing up the folder.

## LAN and direct connection

Players enter the server's address and UDP port. There is no server browser.

## Mods

A mod is `user://mods/<name>/data/<table>.json` (or `res://mods/...`). Entries
add to or replace the base table by id. The server and every player need the
same mods.

## Not built

Guilds, friends list, private messages, auction house, group quests and co-op
dungeons, faction warfare.

## Private messages and friends

Private messages are delivered only to their recipient and are not written to
the server log (ordinary chat is). Anyone who adds a name can see whether that
player is online.

A command larger than 2 KB, or 300 beyond the per-tick budget in one tick, ends
the connection. Packets are decoded before they can be measured, so a very large
one still costs memory once; there is no defence yet against many addresses
doing this at once.

