# Testing

```bash
GODOT=/path/to/godot tools/test.sh
```

Runs the rule tests (`tests/test_sim.gd`), then a dedicated server with two real
clients (`tests/net_bots.gd`) on UDP 7799. GitHub runs this on every push and
then builds for Linux, Windows and macOS.

```bash
godot --headless --path . -s res://tools/playtest.gd -- 1
```

A scripted newcomer plays all fifty-seven main quests from a fresh character; the number is
the random seed. Add `reed` to play *The Prophet's Road* instead. Set `DEATHS=1` to list where it died. Run it on several seeds
after any balance change.

## Checked by hand or by script, not by the test suite

The interface has been driven with simulated mouse clicks on Linux with software
rendering.

## Not tested

Windows and macOS builds, real graphics hardware, old computers, play over the
internet, and play by a person.

## Fuzzing

```bash
godot --headless --path . -s res://tools/fuzz.gd -- 1 3000
```

Twelve players send sensible, odd and nonsense commands, and the state is
checked after every tick; then four players trade, bank, drop, wear and die
while every item is counted. The arguments are a seed and a number of ticks.
`tools/test.sh` runs a short one. Eight long seeds (over half a million
commands) found no fault, and about 1,900 completed trades made or lost
nothing.

It drives the rules directly. The network is attacked separately, at the end of
`tests/net_bots.gd`: junk logins and commands, 3,000 random datagrams, an
oversized command and a flood, after which the server must still serve.

## Load

`tools/load.gd` times a server tick: the rules, then a packed update for each
player. A tick has 600 ms. On a four-core cloud machine:

| Players | Spread over the world | All in one town |
| --- | --- | --- |
| 50 | 47 ms (worst 101) | 54 ms (worst 75) |
| 100 | 93 ms (worst 170) | not measured |
| 200 | 192 ms (worst 278) | 289 ms (worst 509) |

These leave out the network itself, and are from one run each, so take them as
rough.

## Balance

`tools/playtest.gd` keeps each character as it stands before a fight when
`SAVES` names a folder. `tools/duel.gd` then fights that enemy 60 times:

```bash
SAVES=/tmp/fights godot --headless --path . -s res://tools/playtest.gd -- 1
godot --headless --path . -s res://tools/duel.gd -- /tmp/fights
```

"plain" eats at half health and stands still; "nimble" also steps off the red
tiles at once, which a person will not always manage. Both pack 12 fish.

| Boss | Plain | Nimble |
| --- | --- | --- |
| The Black Knight | 70% | 100% |
| Siege captain Vrask | 60% | 100% |
| Obsidian High Priest | 26% | 100% |
| Warden of the Last Gate | 28% | 100% |
| Marshal of the Black Citadel | 26% | 100% |
| The Regulator | 33% | 100% |
| The Last Administrator | 20% | 100% |
| The Echo of Samael | 25% | 100% |
| The Archonic King | 15% | 100% |

`STYLE=archery` or `STYLE=sorcery` (and `SPELL=frostbind`) re-arms the same
characters. Measured this way: swords and sceptres take about as long, sceptres
somewhat safer standing still; bows range from very strong against sorcerers to
very weak against fighters, as the weapon triangle intends. All three win by
dodging. The story has been played through by the bot with a bow and with a sceptre,
two seeds each, as well as with swords (`STYLE=` on the playtest).

Optional beasts, at the point each bounty opens: the hill giant 43% plain and
98% nimble, the Seven-Eyed Serpent 41% and 41% (it has no marked ground; a
healing draught helps), the Clockwork Pharaoh 15% and 96%, the dragon 11% and
100%. `BOUNTIES=1` has the playtest bot hunt them after the story.

Measured from four characters at the levels the story leaves them. The "plain"
figures move by ten or twenty points with the gear and levels of the characters
sampled, so treat them as rough. Ordinary creatures are meant to be won every
time.

## Dangers on the way

    godot --headless --path . -s res://tools/audit.gd -- <playtest log>

Follows the route of every quest in a playtest log and lists aggressive
creatures far above the walker's level. It should report none.

## The packaged build

    GODOT=/path/to/godot tools/check_build.sh build/linux/pleiadian-wars.x86_64

Starts the exported game's title screen, then runs it as a server and joins it
with the network test's clients. The build workflow runs this after exporting.
Only the Linux build is checked: nobody has run the Windows or macOS builds.

`tools/test.sh` first loads every script (`tools/compile.gd`), since the rule
tests never touch the drawing code.

## Training rates

    godot --headless --path . -s res://tools/rates.gd

Works the best cluster of each gathering and practice spot for half an hour of
game time and prints experience an hour, flagging any spot that teaches less
than one that opens earlier. It does not measure making things, and counts no
banking.

