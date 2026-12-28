"""Fishing is done from the bank into real water. Every pool and fishing spot
is put on a water tile with dry ground beside it to stand on; one that has no
water near is given a pond. Runs after tidy.py, before the maps are written."""
from placement import cells, footprint

NEAR = 4  # a pool moves this far to reach water rather than have a pond dug


def set_shore(g):
    for mid, m in g["M"].items():
        O = g["O"]
        W, H = m["size"]
        paths, walls = cells(m["paths"]), cells(m["walls"])
        water = cells(m["water"]) - paths
        built = set()
        for entry in m.get("structures", []):
            built |= footprint(*entry)
        land = cells(m["islands"]) | paths if "islands" in m else None
        fishing = [e for e in m["objects"] if O[e[0]]["model"] in ("pool", "spot")]
        things = {(x, y) for k, x, y in m["objects"] + m["npcs"] if O.get(k, {}).get("model") not in ("pool", "spot")}
        used = []

        def standing(t):
            x, y = t
            return 1 <= x < W - 1 and 1 <= y < H - 1 and t not in water and t not in walls and t not in built \
                and t not in things and (land is None or t in land)

        def fits(t):
            x, y = t
            return t in water and t not in things and all(max(abs(x - a), abs(y - b)) >= 2 for a, b in used) \
                and any(standing(n) for n in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))

        def around(x, y, reach):
            return sorted(((a, b) for a in range(x - reach, x + reach + 1) for b in range(y - reach, y + reach + 1)),
                          key=lambda t: (abs(t[0] - x) + abs(t[1] - y), t))

        dry = []
        for e in fishing:
            spot = next((t for t in around(e[1], e[2], NEAR) if fits(t)), None)
            if spot:
                e[1], e[2] = spot
                used.append(spot)
            else:
                dry.append(e)
        while dry:
            first = dry[0]
            group = [e for e in dry if max(abs(e[1] - first[1]), abs(e[2] - first[2])) <= 12][:6]
            wide, tall = (3, 3) if len(group) <= 4 else (5, 3)

            def clear(cx, cy):
                # the pond and a path round it, so that digging it cuts nothing off
                return all(standing(t) and t not in paths for t in
                           ((a, b) for a in range(cx - 1, cx + wide + 1) for b in range(cy - 1, cy + tall + 1)))

            corner = next((t for t in around(first[1], first[2], 16) if clear(*t)), None)
            if corner is None and len(group) > 1:
                wide, tall, group = 3, 3, group[:1]
                corner = next((t for t in around(first[1], first[2], 24) if clear(*t)), None)
            assert corner, f"no room for a pond for {first} on {mid}"
            cx, cy = corner
            m["water"].append([cx, cy, wide, tall])
            water |= {(a, b) for a in range(cx, cx + wide) for b in range(cy, cy + tall)}
            for e in group:
                spot = next((t for t in around(e[1], e[2], 24) if t[0] in range(cx, cx + wide)
                             and t[1] in range(cy, cy + tall) and fits(t)), None)
                if spot is None:
                    break  # this pond is full: the rest get another
                e[1], e[2] = spot
                used.append(spot)
                dry.remove(e)
            assert first not in dry, f"the pond would not take {first} on {mid}"
