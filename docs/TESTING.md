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

A scripted newcomer plays all twenty-six quests from a fresh character; the number is
the random seed. Add `reed` to play *The Prophet's Road* instead. Set `DEATHS=1` to list where it died. Run it on several seeds
after any balance change.

## Checked by hand or by script, not by the test suite

The interface has been driven with simulated mouse clicks on Linux with software
rendering.

## Not tested

Windows and macOS builds, real graphics hardware, old computers, play over the
internet, and play by a person.
