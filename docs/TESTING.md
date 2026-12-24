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

A scripted newcomer plays all forty-eight main quests from a fresh character; the number is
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
| The Black Knight | 48% | 100% |
| Siege captain Vrask | 46% | 100% |
| Obsidian High Priest | 33% | 100% |
| Warden of the Last Gate | 20% | 100% |
| The Regulator | 15% | 100% |
| The Last Administrator | 8% | 100% |
| The Echo of Samael | 8% | 100% |
| The Archonic King | 8% | 100% |

Measured from three characters at the levels the story leaves them. Ordinary
creatures are meant to be won every time, at a cost of up to about three fish.

