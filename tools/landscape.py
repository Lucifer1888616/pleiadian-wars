"""Hills and crags for the older country, where the names have always promised
them. Called by build_data.py after the sea is in and before the continents."""
import math, random
from sea import _strip

FOOT = {"mountain": (7, 6), "hill": (5, 4)}
# region: (crags, hills)
HIGH = {"frostpeak": (7, 4), "downs": (4, 14), "ironvale": (3, 6), "marches": (0, 7), "blackmoor": (0, 8),
        "hermitage": (0, 4), "eastwold": (0, 4)}

def raise_hills(g):
    world = g["M"]["world"]
    rng = random.Random(880)
    used = set()
    for x, y, w, h in world["water"] + world["walls"] + world["paths"]:
        used |= _strip(x - 2, y - 2, w + 4, h + 4)
    for kind, x, y in world["objects"] + world["npcs"]:
        used |= _strip(x - 5, y - 5, 11, 11)
    for kind, x, y in world["structures"]:
        used |= _strip(x - 4, y - 4, 9, 9)
    for region, (crags, hills) in HIGH.items():
        area = world["areas"][region]
        (ox, oy), (w, h) = area["at"], area["size"]
        for kind, n in (("mountain", crags), ("hill", hills)):
            fw, fh = FOOT[kind]
            placed = 0
            for _ in range(600):
                if placed == n:
                    break
                x, y = rng.randint(ox + 1, ox + w - 2), rng.randint(oy + 1, oy + h - 2)
                # a clear ring round it, so nothing is ever walled in
                ground = _strip(x - (fw - 1) // 2 - 1, y - (fh - 1) // 2 - 1, fw + 2, fh + 2)
                if ground & used:
                    continue
                world["structures"].append([kind, x, y])
                used |= ground
                placed += 1
