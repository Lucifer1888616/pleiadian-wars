"""The last pass over the maps: anything left standing on something else is
moved to the nearest clear ground. Called by build_data.py before it writes;
tools/placement.py states the rules and checks the result."""
from placement import AFLOAT, CRAGS, JOINED, cells, footprint

# things built across a road on purpose
ASTRIDE = {"fountain", "lamp", "stall", "pylon", "last_gate", "clockface", "star_arch"}

def tidy(g):
    M, O, N = g["M"], g["O"], g["N"]
    for mid, m in M.items():
        water, walls, paths = cells(m["water"]), cells(m["walls"]), cells(m["paths"])
        water -= paths
        W, H = m["size"]
        things = {(x, y) for _, x, y in m["objects"] + m["npcs"]}
        built = {}
        for entry in m.get("structures", []):
            for t in footprint(*entry):
                built.setdefault(t, []).append(entry)

        def around(x, y, reach=12):
            for r in range(1, reach):
                for a in range(x - r, x + r + 1):
                    for b in range(y - r, y + r + 1):
                        if max(abs(a - x), abs(b - y)) == r and 2 <= a < W - 2 and 2 <= b < H - 2:
                            yield a, b

        def sound(entry, x, y):
            kind = entry[0]
            tiles = footprint(kind, x, y)
            if tiles & water or (kind not in JOINED and tiles & walls) or (kind not in JOINED | ASTRIDE and tiles & paths) or tiles & things:
                return False
            return all(o is entry or (o[0] in CRAGS and kind in CRAGS) or o[0] in JOINED or kind in JOINED
                       for t in tiles for o in built.get(t, []))

        # buildings first, then what stands about them
        for entry in m.get("structures", []):
            kind, x, y = entry
            if sound(entry, x, y):
                continue
            tiles = footprint(kind, x, y)
            if not (tiles & water or (kind not in JOINED and tiles & walls) or (kind not in JOINED | ASTRIDE and tiles & paths)
                    or any(o is not entry and not (o[0] in CRAGS and kind in CRAGS) and o[0] not in JOINED and kind not in JOINED
                           for t in tiles for o in built.get(t, []))):
                continue          # only a person or a thing is in the way: it moves instead
            spot = next((s for s in around(x, y) if sound(entry, *s)), None)
            for t in tiles:
                built[t] = [o for o in built.get(t, []) if o is not entry]
            if spot:
                entry[1], entry[2] = spot
                for t in footprint(*entry):
                    built.setdefault(t, []).append(entry)
            elif kind in CRAGS:
                entry[0] = None   # one crag fewer is no loss
            else:
                raise AssertionError(f"nowhere to move the {kind} at {x},{y} on {mid}")
        m["structures"] = [e for e in m.get("structures", []) if e[0] is not None]

        covered = {t for t, es in built.items() if es}
        seen = set()
        for entry in m["objects"] + m["npcs"]:
            kind, x, y = entry
            model = O[kind]["model"] if kind in O else ""
            wet = model in AFLOAT

            def clear(a, b):
                return (a, b) not in covered and (a, b) not in walls and (a, b) not in seen and (a, b) not in things \
                    and (((a, b) in water) == wet)
            bad = (x, y) in covered or (x, y) in walls or (x, y) in seen or (((x, y) in water) != wet and model not in {"pool"})
            if bad:
                spot = next((s for s in around(x, y) if clear(*s)), None)
                assert spot, f"nowhere to move {kind} at {x},{y} on {mid}"
                entry[1], entry[2] = spot
            seen.add((entry[1], entry[2]))
