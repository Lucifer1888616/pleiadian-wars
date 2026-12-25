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

Optional beasts, at the point each bounty opens: the hill giant 43% plain and
98% nimble, the Seven-Eyed Serpent 41% and 41% (it has no marked ground; a
healing draught helps), the Clockwork Pharaoh 15% and 96%, the dragon 11% and
100%. `BOUNTIES=1` has the playtest bot hunt them after the story.

Measured from four characters at the levels the story leaves them. The "plain"
figures move by ten or twenty points with the gear and levels of the characters
sampled, so treat them as rough. Ordinary creatures are meant to be won every
time.
