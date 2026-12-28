"""Reports things that are drawn on top of one another or somewhere they should
not be. Run after build_data.py:  python3 tools/placement.py [--list]"""
import json, sys, pathlib, collections

ROOT = pathlib.Path(__file__).resolve().parent.parent / "data"
# what each building covers (src/core/map.gd) ...
FOOT = {"house": (3, 3), "tower": (2, 2), "well": (1, 1), "fence": (1, 1), "column": (1, 1), "banner_emerald": (1, 1),
        "banner_sapphire": (1, 1), "banner_black": (1, 1), "throne": (1, 1), "pylon": (2, 1), "obelisk_tall": (1, 1),
        "minhapi_statue": (3, 2), "statue_small": (1, 1), "tent": (3, 2), "ruin_house": (3, 3), "palisade": (1, 1),
        "black_cube": (3, 3), "great_gear": (3, 2), "star_arch": (1, 1), "tomb": (2, 2), "impossible_tower": (3, 3),
        "pipe_stack": (1, 1), "clockface": (5, 1), "last_gate": (5, 1), "temple": (7, 2), "monastery": (5, 3),
        "mountain": (7, 6), "hill": (5, 4), "ashhill": (5, 4), "fountain": (3, 3), "stall": (3, 2), "lamp": (1, 1),
        "great_tree": (3, 3), "volcano": (9, 8), "crystal_spire": (2, 2), "stone_ring": (5, 5)}
# these are part of a wall or a row, and may touch their neighbours
JOINED = {"fence", "palisade", "tower", "column", "banner_emerald", "banner_sapphire", "banner_black"}
CRAGS = {"mountain", "hill", "ashhill"}  # a range is allowed to run together
AFLOAT = {"pool", "shoal", "wreck", "spot"}

def cells(rects):
    return {(a, b) for x, y, w, h in rects for a in range(x, x + w) for b in range(y, y + h)}

def footprint(kind, x, y):
    w, h = FOOT[kind]
    return {(a, b) for a in range(x - (w - 1) // 2, x - (w - 1) // 2 + w) for b in range(y - (h - 1) // 2, y - (h - 1) // 2 + h)}

def audit():
    maps = json.loads((ROOT / "maps.json").read_text())
    objects = json.loads((ROOT / "objects.json").read_text())
    found = collections.defaultdict(list)
    for mid, m in maps.items():
        water, walls, paths = cells(m["water"]), cells(m["walls"]), cells(m["paths"])
        water -= paths
        built = {}
        for kind, x, y in m.get("structures", []):
            tiles = footprint(kind, x, y)
            for t in tiles:
                other = built.get(t)
                if other and not (other[0] in CRAGS and kind in CRAGS) and not (other[0] in JOINED or kind in JOINED):
                    found["two buildings overlap"].append((mid, kind, x, y, other[0]))
                    break
            for t in tiles:
                built[t] = (kind, x, y)
            if tiles & paths and kind not in JOINED | {"fountain", "lamp", "stall", "pylon", "last_gate", "clockface", "star_arch"}:
                found["a building stands on a road"].append((mid, kind, x, y))
            if tiles & water:
                found["a building stands in water"].append((mid, kind, x, y))
            if tiles & walls and kind not in JOINED:
                found["a building cuts into a wall"].append((mid, kind, x, y))
        seen = {}
        for kind, x, y in m["objects"] + m["npcs"]:
            t = (x, y)
            if t in seen:
                found["two things on one tile"].append((mid, kind, x, y, seen[t]))
            seen[t] = kind
            if t in built:
                found["a thing inside a building"].append((mid, kind, x, y, built[t][0]))
            if t in walls:
                found["a thing inside a wall"].append((mid, kind, x, y))
            model = objects[kind]["model"] if kind in objects else ""
            if model in {"pool", "spot"} and t not in water:
                found["a fishing place on dry land"].append((mid, kind, x, y))
            if t in water and model not in AFLOAT:
                found["a thing standing in water"].append((mid, kind, x, y))
            if kind in objects and t not in water and model in {"spot", "shoal", "wreck"}:
                found["a water thing on dry land"].append((mid, kind, x, y))
    return found

if __name__ == "__main__":
    found = audit()
    for what, rows in sorted(found.items()):
        print(f"{len(rows):4d}  {what}")
        if "--list" in sys.argv:
            for r in rows[:12]:
                print("        ", *r)
    print(f"{sum(map(len, found.values()))} faults")
    sys.exit(1 if found else 0)
