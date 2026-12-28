"""Market stalls a quick hand can take from, training Stealth as picking
coffers does. A failed reach may be noticed, which ends the attempt. Called by
build_data.py after skilling.py."""
from placement import cells, footprint

# id, name, colour of the goods, Stealth level, experience, what is taken,
# ticks before it is restocked, chance of success, chance of being noticed
STALLS = [("stall_bread", "Baker's stall", "#d8a860", 1, 18, "bread", 8, 0.6, 0.15),
          ("stall_fish", "Fishmonger's stall", "#d88878", 20, 48, "cooked_trout", 12, 0.5, 0.18),
          ("stall_cloth", "Draper's stall", "#8a6ac8", 35, 75, "linen", 18, 0.45, 0.2),
          ("stall_gems", "Jeweller's stall", "#4f8fe8", 55, 140, "uncut_sapphire", 90, 0.35, 0.25)]


def set_thieving(g):
    res, world = g["res"], g["M"]["world"]
    for key, name, color, level, xp, gives, respawn, chance, watched in STALLS:
        res(key, name, "goods_stall", color, "stealth", level, xp, gives, "Steal from", respawn, chance, watched=watched)

    water, walls, paths = cells(world["water"]), cells(world["walls"]), cells(world["paths"])
    taken = {(e[1], e[2]) for e in world["objects"] + world["npcs"]}
    for entry in world["structures"]:
        taken |= footprint(*entry)
    bad = water | walls | paths | taken
    W, H = world["size"]
    for region in ("aurelheim", "greenriver"):
        sx, sy = world["areas"][region]["spawn"]
        spots = sorted(((x, y) for x in range(max(sx - 30, 3), min(sx + 31, W - 3)) for y in range(max(sy - 30, 3), min(sy + 31, H - 3))),
                       key=lambda t: (abs(t[0] - sx) + abs(t[1] - sy), t))
        # not underfoot where travellers arrive
        spots = [(x, y) for x, y in spots if max(abs(x - sx), abs(y - sy)) >= 8]
        stalls = STALLS if region == "aurelheim" else STALLS[:1]
        placed = []
        for stall in stalls:
            for x, y in spots:
                clear = all((x + i, y + j) not in bad for i in (-1, 0, 1) for j in (-1, 0, 1))
                if clear and all(abs(x - a) + abs(y - b) >= 3 for a, b in placed):
                    world["objects"].append([stall[0], x, y])
                    bad.add((x, y))
                    placed.append((x, y))
                    break
            else:
                raise AssertionError(f"nowhere for the {stall[1]} in {region}")
