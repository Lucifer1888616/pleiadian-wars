"""Turns the continent into an island: moves it into the middle of a sea, roughens
its coast, builds jetties, and raises four islands reached only by boat.
Called by world.py, after the continent is stitched."""
import math, random

MARGIN = 60  # tiles of sea on every side of the continent's old bounds

# Jetties on the continent: [strip of planking], where the mooring stands.
# In the continent's own (old) coordinates; negative or past the edge is sea.
JETTIES = [("west", [-6, 122, 10, 2], (-6, 122)), ("east", [299, 122, 11, 2], (309, 122)),
           ("north", [102, -6, 2, 10], (102, -6)), ("south", [150, 315, 2, 11], (150, 325))]
TRACKS = [[3, 122, 40, 2], [102, 3, 2, 33], [171, 122, 129, 2], [150, 280, 2, 36]]

# id: (name, centre x, centre y, radius x, radius y, side the jetty is on, look)
ISLES = {
    "tide": ("The Isle of Tides", 28, 150, 17, 15, "east",
             dict(ground=["#5aa878", "#66b482", "#d8cc98"], path="#c8b88a", edge="#2a6a7a", sky="#a8e0f0", prop="palm", prop_color="#2f9a6a", scatter=26)),
    "lantern": ("Lantern Isle", 160, 27, 17, 15, "south",
                dict(ground=["#7a78a0", "#706e96", "#8684aa"], path="#c8c4d8", edge="#4a4670", sky="#c0b8e8", prop="snow_pine", prop_color="#5a5890", scatter=24)),
    "ember": ("Emberholm", 396, 156, 16, 17, "west",
              dict(ground=["#7a4a3a", "#6e4234", "#8a5440"], path="#b08060", edge="#4a2a22", sky="#f0b890", prop="dead_tree", prop_color="#5a3028", scatter=24)),
    "oru": ("The Reading Stones", 164, 412, 18, 15, "north",
            dict(ground=["#c8b070", "#bea666", "#d2ba7a"], path="#e8d8a8", edge="#7a6a3a", sky="#e8d8b0", prop="cactus", prop_color="#6a8a4a", scatter=20)),
}

def isle_spot(key, dx, dy):
    """A tile of an island, counted from its centre."""
    _, cx, cy = ISLES[key][0], ISLES[key][1], ISLES[key][2]
    return cx + dx, cy + dy

def _strip(x, y, w, h):
    return {(a, b) for a in range(x, x + w) for b in range(y, y + h)}

def _rows(cells):
    """Tiles as a short list of one-row rectangles."""
    out, rows = [], {}
    for x, y in cells:
        rows.setdefault(y, []).append(x)
    for y in sorted(rows):
        xs = sorted(rows[y])
        start = prev = xs[0]
        for x in xs[1:] + [None]:
            if x is None or x != prev + 1:
                out.append([start, y, prev - start + 1, 1])
                start = x
            prev = x
    return out

def surround(world, areas, old):
    rng = random.Random(1909)
    m = MARGIN
    # move the whole continent into the middle
    for key in ("water", "walls", "paths", "pvp"):
        for r in world[key]:
            r[0] += m
            r[1] += m
    for key in ("structures", "objects", "npcs"):
        for e in world[key]:
            e[1] += m
            e[2] += m
    for a in areas.values():
        a["at"] = [a["at"][0] + m, a["at"][1] + m]
        a["spawn"] = [a["spawn"][0] + m, a["spawn"][1] + m]
    for p in world.get("places", []):
        p["rect"][0] += m
        p["rect"][1] += m
    world["spawn"] = areas["greenriver"]["spawn"]
    size = [old[0] + 2 * m, old[1] + 2 * m]
    world["size"] = size
    world["wild"] = [m, m, old[0], old[1]]
    world["sea"] = True

    # a coast that wanders, never biting into anything that matters
    keep = set()
    for _, x, y in world["objects"] + world["npcs"] + world["structures"]:
        keep |= _strip(x - 3, y - 3, 7, 7)
    for a in areas.values():
        keep |= _strip(a["at"][0] - 1, a["at"][1] - 1, a["size"][0] + 2, a["size"][1] + 2)
    for r in world["paths"]:
        keep |= _strip(r[0] - 1, r[1] - 1, r[2] + 2, r[3] + 2)
    land = _strip(m, m, old[0], old[1])
    waves = [rng.uniform(0, 6.28) for _ in range(4)]
    for x, y in list(land):
        ox, oy = x - m, y - m
        edge = min(ox, oy, old[0] - 1 - ox, old[1] - 1 - oy)
        along = ox + oy
        depth = 4.5 + 3.0 * math.sin(along / 11.0 + waves[0]) + 2.0 * math.sin((ox - oy) / 5.0 + waves[1])
        if edge < depth and (x, y) not in keep:
            land.discard((x, y))

    jetties = set()
    for side, (jx, jy, jw, jh), (mx, my) in JETTIES:
        jetties |= _strip(jx + m, jy + m, jw, jh)
        world["objects"].append(["mooring", mx + m, my + m])
    for x, y, w, h in TRACKS:
        world["paths"].append([x + m, y + m, w, h])

    for key, (name, cx, cy, rx, ry, side, look) in ISLES.items():
        wobble = [rng.uniform(0, 6.28) for _ in range(3)]
        ground = set()
        for x in range(cx - rx - 4, cx + rx + 5):
            for y in range(cy - ry - 4, cy + ry + 5):
                a = math.atan2(y - cy, x - cx)
                r = 1.0 + 0.10 * math.sin(a * 3 + wobble[0]) + 0.07 * math.sin(a * 5 + wobble[1])
                if ((x - cx) / (rx * r)) ** 2 + ((y - cy) / (ry * r)) ** 2 <= 1.0:
                    ground.add((x, y))
        land |= ground
        dx, dy = {"east": (1, 0), "west": (-1, 0), "south": (0, 1), "north": (0, -1)}[side]
        reach = rx if dx else ry
        jetty = set()
        for i in range(reach - 5, reach + 8):
            x, y = cx + dx * i, cy + dy * i
            jetty |= {(x, y), (x + abs(dy), y + abs(dx))}
        jetties |= jetty
        world["objects"].append(["mooring", cx + dx * (reach + 7), cy + dy * (reach + 7)])
        spawn = [cx + dx * (reach - 6), cy + dy * (reach - 6)]
        areas[key] = dict(name=name, at=[cx - rx - 9, cy - ry - 9], size=[2 * rx + 19, 2 * ry + 19], spawn=spawn,
                          level={"tide": 12, "lantern": 24, "ember": 36, "oru": 48}[key], island=True, **look)

    # every planked tile is its own path, and everything else not land is sea
    world["paths"] += _rows(jetties)
    every = _strip(0, 0, size[0], size[1])
    world["water"] += _rows(every - land - jetties)
    return size
