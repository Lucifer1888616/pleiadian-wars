"""Stitches the outdoor regions into one continent. Called by build_data.py.

Each region is still authored on its own small grid; here it is moved to its
place, joined to its neighbours by road, and the country between is filled."""
import random
from sea import surround, MARGIN

SIZE = [214, 210]
AT = {"aurelheim": (40, 10), "ironvale": (0, 14), "marches": (108, 4), "sanctuary": (42, 78),
      "greenriver": (106, 78), "hermitage": (174, 62), "nefershal": (40, 142), "pale": (146, 142), "frostpeak": (173, 4),
      # the lands beyond the old east and south coasts
      "eastwold": (228, 14), "downs": (228, 94), "marrowfen": (228, 170),
      "goldmere": (12, 222), "blackmoor": (112, 220), "highcrown": (206, 246)}
LAND = [304, 320]  # the whole island; SIZE is the older heart of it
# Roads through the wild, [x, y, width, height], meeting each region's own.
ROADS = [
    [95, 111, 8, 3], [101, 106, 3, 8], [101, 106, 12, 3],        # Sanctuary to Greenriver
    [44, 45, 3, 69],                                             # Sanctuary north to Aurelheim
    [69, 130, 3, 8], [69, 136, 4, 3], [70, 136, 3, 41],          # Sanctuary south to Nefershal
    [97, 35, 3, 11], [97, 35, 15, 3],                            # Aurelheim east to the Marches
    [19, 52, 3, 8], [19, 57, 28, 3],                             # Ironvale to Aurelheim
    [133, 103, 60, 3], [191, 96, 3, 10],                         # Greenriver to the Hermitage
    [169, 105, 3, 38],                                           # south into the Pale Wilderness
    [210, 47, 20, 3], [208, 124, 20, 3], [204, 201, 25, 3],      # east to the new lands
    [50, 202, 3, 22], [146, 200, 3, 22], [181, 276, 27, 3], [91, 251, 23, 3],  # south to them
]
LAKES = [[8, 92, 14, 9], [176, 128, 16, 10], [124, 160, 12, 12], [14, 176, 11, 8]]
# Where the great beasts keep, clear of everything else.
LAIRS = [("hill_giant", 18, 104), ("seven_eyed_serpent", 118, 166), ("clockwork_pharaoh", 20, 160),
         # the war camp on the river road, well away from where anyone lives
         ("archon_soldier", 110, 186), ("archon_soldier", 116, 189), ("archon_soldier", 112, 194),
         ("archon_soldier", 120, 184), ("archon_soldier", 118, 196), ("archon_soldier", 108, 199)]

def inside(x, y, rect, grow=0):
    return rect[0] - grow <= x < rect[0] + rect[2] + grow and rect[1] - grow <= y < rect[1] + rect[3] + grow

def compose(M, O):
    areas, world = {}, dict(name="Amenthara", size=SIZE, ground=["#5f8a48", "#587f42", "#68954e"], path="#a08a64",
                            edge="#4a5a3a", sky="#9cc4e8", prop="oak", prop_color="#3f7a42", seed=2007, scatter=0,
                            water=[], walls=[], paths=[list(r) for r in ROADS], structures=[], objects=[], npcs=[], pvp=[])
    # Roads between two outdoor regions are simply walked now.
    for rid in AT:
        for entry in list(M[rid]["objects"]):
            kind = entry[0]
            if O[kind].get("dest") in AT:
                M[rid]["objects"].remove(entry)
                O.pop(kind, None)
    for o in O.values():
        dest = o.get("dest")
        if dest in AT:
            o["arrive"] = [o["arrive"][0] + AT[dest][0], o["arrive"][1] + AT[dest][1]]
            o["dest"] = "world"
    for rid, (ox, oy) in AT.items():
        m = M.pop(rid)
        areas[rid] = dict(name=m["name"], at=[ox, oy], size=m["size"], spawn=[m["spawn"][0] + ox, m["spawn"][1] + oy],
                          ground=m["ground"], path=m["path"], edge=m["edge"], sky=m["sky"], prop=m["prop"],
                          prop_color=m["prop_color"], scatter=m["scatter"], level=m.get("level", 0))
        for key in ("water", "walls", "paths"):
            world[key] += [[x + ox, y + oy, w, h] for x, y, w, h in m[key]]
        for key in ("structures", "objects", "npcs"):
            world[key] += [[kind, x + ox, y + oy] for kind, x, y in m[key]]
        for place in m.get("places", []):
            px, py, pw, ph = place["rect"]
            world.setdefault("places", []).append(dict(name=place["name"], rect=[px + ox, py + oy, pw, ph], clear=place["clear"]))
        if "pvp" in m:
            x, y, w, h = m["pvp"]
            world["pvp"].append([x + ox, y + oy, w, h])
    world["areas"] = areas
    world["spawn"] = areas["greenriver"]["spawn"]
    wilderness(world, areas)
    # Ways in from elsewhere arrive on the moved continent.
    for o in O.values():
        if o.get("dest") == "world":
            o["arrive"] = [o["arrive"][0] + MARGIN, o["arrive"][1] + MARGIN]
    surround(world, areas, LAND)
    M["world"] = world

def wilderness(world, areas):
    """Lakes, hamlets, things to gather and things to meet between the regions."""
    rng = random.Random(7)
    taken = set()
    for kind, x, y in world["objects"] + world["npcs"] + world["structures"]:
        taken.update((x + dx, y + dy) for dx in range(-3, 4) for dy in range(-3, 4))
    for beast, x, y in LAIRS:
        world["npcs"].append([beast, x, y])
        taken.update((x + dx, y + dy) for dx in range(-9, 10) for dy in range(-9, 10))
    for lake in LAKES:
        x, y, w, h = lake
        for i in range(h):  # ragged shores rather than a box
            trim = rng.randint(0, 2) + abs(i - h // 2) // 2
            world["water"].append([x + trim, y + i, max(2, w - trim * 2 + rng.randint(-1, 1)), 1])

    def free(x, y, clearance=3):
        if not (4 <= x < SIZE[0] - 4 and 4 <= y < SIZE[1] - 4) or (x, y) in taken:
            return False
        if any(inside(x, y, [*a["at"], *a["size"]], 1) for a in areas.values()):
            return False
        return not any(inside(x, y, r, clearance) for r in world["paths"] + world["water"])

    def spot(cx, cy, spread, clearance=3):
        for _ in range(60):
            x, y = cx + rng.randint(-spread, spread), cy + rng.randint(-spread, spread)
            if free(x, y, clearance):
                taken.update((x + dx, y + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1))
                return x, y
        return None

    def cluster(key, kind, cx, cy, count, spread=7, clearance=3):
        for _ in range(count):
            p = spot(cx, cy, spread, clearance)
            if p:
                world[key].append([kind, *p])

    # farmland and pasture around the Sanctuary road and Greenriver
    cluster("npcs", "cow", 108, 128, 8, 9)
    cluster("npcs", "sheep", 140, 142, 9, 9)
    cluster("npcs", "chicken", 118, 72, 7, 6)
    cluster("structures", "house", 112, 140, 2, 7, 5)
    for fx, fy, length in [(104, 118, 7), (113, 118, 5), (103, 133, 6), (134, 137, 8), (144, 147, 6), (116, 150, 9)]:
        run = [(fx + i, fy) for i in range(length)]
        if all(free(x, y, 1) for x, y in run):
            world["structures"] += [["fence", x, y] for x, y in run]
            taken.update(run)
    cluster("objects", "barley_field", 122, 144, 6, 6)
    cluster("objects", "herb_patch", 96, 92, 4, 8)
    # woods
    for cx, cy, kind, n in [(16, 130, "oak_tree", 14), (100, 176, "oak_tree", 12), (20, 80, "yew_tree", 7),
                            (196, 140, "yew_tree", 6), (100, 66, "oak_tree", 8), (104, 196, "oak_tree", 10)]:
        cluster("objects", kind, cx, cy, n, 10)
    cluster("npcs", "goblin", 128, 182, 8, 12, 5)
    cluster("npcs", "dire_wolf", 22, 116, 6, 12, 8)
    cluster("npcs", "goblin", 24, 150, 6, 10, 5)
    cluster("npcs", "cultist_scout", 196, 44, 5, 10, 8)
    cluster("npcs", "scarab", 128, 196, 6, 12, 8)
    cluster("objects", "game_trail", 26, 110, 4, 9)
    cluster("objects", "game_trail", 112, 170, 4, 9)
    # hills with ore
    cluster("objects", "bronze_rock", 90, 72, 4, 7)
    cluster("objects", "iron_rock", 14, 62, 6, 8)
    cluster("objects", "steel_rock", 200, 112, 5, 8)
    cluster("objects", "silversteel_rock", 200, 12, 4, 7)
    # water to fish, away from the towns
    for x, y, w, h in LAKES[:4]:
        world["objects"] += [["trout_water", x + w // 2 + d, y - 1] for d in (-3, 0, 3) if free(x + w // 2 + d, y - 1, 0)]
    # places worth walking to
    cluster("structures", "ruin_house", 62, 188, 4, 12, 4)
    cluster("objects", "old_ruin", 66, 190, 3, 12)
    cluster("structures", "ruin_house", 108, 190, 3, 10, 4)
    cluster("objects", "locked_coffer", 110, 192, 2, 8)
    for x, y in [(50, 118), (106, 101), (64, 134), (101, 40)]:  # wayside images of the Lady
        p = spot(x, y, 4, 1)
        if p:
            world["structures"].append(["statue_small", *p])
    for x, y in [(12, 40), (100, 136), (170, 96)]:
        p = spot(x, y, 6, 5)
        if p:
            world["structures"].append(["tower", *p])
