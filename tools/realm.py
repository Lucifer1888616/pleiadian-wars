"""Lays out a column of continents east of the sea's old edge: nine regions each,
with roads, lakes, jetties, towns, castles and ways underground. Used by
continents.py and darklands.py."""
import math, random
from sea import _rows, _strip
from lands import interiors

# What stands on the ground, and the tiles it covers (as src/core/map.gd has it).
FOOT = {"house": (3, 3), "tower": (2, 2), "well": (1, 1), "tent": (3, 2), "ruin_house": (3, 3), "column": (1, 1),
        "obelisk_tall": (1, 1), "statue_small": (1, 1), "banner_emerald": (1, 1), "banner_sapphire": (1, 1), "banner_black": (1, 1),
        "mountain": (7, 6), "hill": (5, 4), "ashhill": (5, 4), "temple": (7, 2), "monastery": (5, 3), "throne": (1, 1), "tomb": (2, 2), "fence": (1, 1),
        "black_cube": (3, 3), "great_gear": (3, 2), "pipe_stack": (1, 1),
        "great_tree": (3, 3), "volcano": (9, 8), "crystal_spire": (2, 2), "stone_ring": (5, 5)}

W, H = 228, 198           # the land of each continent, before its coast wanders
CELL_W, CELL_H = 76, 66   # nine regions, three by three

class Realm:
    def __init__(self, g, at, seed, east):
        self.g, self.at = g, at
        self.O, self.M, self.N = g["O"], g["M"], g["N"]
        self.world = self.M["world"]
        self.rng = random.Random(seed)
        self.inside, self.door = interiors(g)
        old_w, height = self.world["size"]
        self.wet = set()
        for x, y, w, h in self.world["water"]:
            self.wet |= _strip(x, y, w, h)
        self.wet |= _strip(old_w, 0, east - old_w, height)
        self.world["size"] = [east, height]
        self.taken = set()      # tiles spoken for, with room to pass
        self.hostile_free = []  # spots no creature may come near
        self.land, self.roads, self.jetties = {}, {}, set()
        for isle, (ox, oy) in at.items():
            wave = [self.rng.uniform(0, 6.28) for _ in range(4)]
            ground = set()
            for x in range(ox, ox + W):
                for y in range(oy, oy + H):
                    edge = min(x - ox, y - oy, ox + W - 1 - x, oy + H - 1 - y)
                    depth = 5.0 + 3.5 * math.sin((x + y) / 13.0 + wave[0]) + 2.5 * math.sin((x - y) / 6.0 + wave[1])
                    if edge >= depth:
                        ground.add((x, y))
            net = set()     # roads through every region, winding between their hearts
            for row in range(3):
                for col in range(3):
                    if col < 2:
                        net |= self.track(isle, (col, row), (col + 1, row))
                    if row < 2:
                        net |= self.track(isle, (col, row), (col, row + 1))
            self.roads[isle] = net
            self.land[isle] = ground

    # ------------------------------------------------------------- the shape of the land
    def track(self, isle, a, b):
        """A road from one region's heart to the next, bowing as old roads do.
        Those beside a capital run straight, to meet its gates."""
        (x0, y0), (x1, y1) = self.centre(isle, *a), self.centre(isle, *b)
        bow = 0 if (1, 1) in (a, b) else self.rng.choice([-1, 1]) * self.rng.randint(5, 10)
        twist = self.rng.uniform(0.0, 0.45)
        out = set()
        steps = max(abs(x1 - x0), abs(y1 - y0))
        for n in range(steps + 1):
            t = n / steps
            off = round(bow * (math.sin(math.pi * t) + twist * math.sin(3 * math.pi * t)))
            x, y = x0 + (x1 - x0) * n // steps, y0 + (y1 - y0) * n // steps
            out |= _strip(x + off - 1, y - 1, 3, 3) if x0 == x1 else _strip(x - 1, y + off - 1, 3, 3)
        return out
    def cell(self, isle, col, row):
        ox, oy = self.at[isle]
        return ox + col * CELL_W, oy + row * CELL_H

    def centre(self, isle, col, row):
        x, y = self.cell(isle, col, row)
        return x + CELL_W // 2, y + CELL_H // 2

    def lake(self, isle, col, row, dx, dy, rx, ry):
        cx, cy = self.centre(isle, col, row)
        cx, cy = cx + dx, cy + dy
        w = self.rng.uniform(0, 6.28)
        for x in range(cx - rx - 2, cx + rx + 3):
            for y in range(cy - ry - 2, cy + ry + 3):
                r = 1.0 + 0.14 * math.sin(math.atan2(y - cy, x - cx) * 3 + w)
                if ((x - cx) / (rx * r)) ** 2 + ((y - cy) / (ry * r)) ** 2 <= 1.0 and (x, y) not in self.roads[isle]:
                    self.land[isle].discard((x, y))

    def river(self, isle, source, mouth, width=2):
        """A winding river from a spring (col, row, dx, dy) to the coast, with a
        ford every so often so no corner of the land is cut off."""
        (c0, r0, dx0, dy0), (c1, r1, dx1, dy1) = source, mouth
        x0, y0 = self.centre(isle, c0, r0)
        x1, y1 = self.centre(isle, c1, r1)
        x0, y0, x1, y1 = x0 + dx0, y0 + dy0, x1 + dx1, y1 + dy1
        length = math.hypot(x1 - x0, y1 - y0)
        ux, uy = (x1 - x0) / length, (y1 - y0) / length
        phase = self.rng.uniform(0, 6.28)
        for n in range(int(length) + 1):
            sway = 7.0 * math.sin(n / 14.0 + phase) + 3.0 * math.sin(n / 5.5 + phase * 2)
            if n % 34 in (17, 18, 19, 20):
                continue          # the ford
            px, py = x0 + ux * n - uy * sway, y0 + uy * n + ux * sway
            wide = width if n > length * 0.3 else width - 1
            for x in range(int(px) - wide, int(px) + wide + 1):
                for y in range(int(py) - wide, int(py) + wide + 1):
                    if (x - px) ** 2 + (y - py) ** 2 <= wide * wide + 0.5 and (x, y) not in self.roads[isle]:
                        self.land[isle].discard((x, y))

    def ridge(self, isle, col, row, peaks, hills, kind="hill"):
        """Mountains in a range across the region, their foothills along both sides."""
        slope = self.rng.uniform(-0.7, 0.7)
        sit = self.rng.choice([-1, 1]) * self.rng.randint(8, 18)
        wave = self.rng.uniform(0, 6.28)
        def along(n, count):
            x = -32 + 64 * n // max(count - 1, 1)
            return x, round(sit + slope * x * 0.5 + 5.0 * math.sin(x / 9.0 + wave))
        for n in range(peaks):
            x, y = along(n, peaks)
            self.raise_up(isle, col, row, "mountain", x + self.rng.randint(-3, 3), y + self.rng.randint(-4, 4))
        for n in range(hills):
            x, y = along(n, hills)
            side = 1 if n % 2 else -1
            self.raise_up(isle, col, row, kind, x + self.rng.randint(-4, 4), y + side * self.rng.randint(8, 14) if peaks else y + self.rng.randint(-14, 14))

    def landmark(self, isle, col, row, kind, dx, dy):
        self.raise_up(isle, col, row, kind, dx, dy)

    def jetty(self, isle, side, col, row):
        """A plank way from the road out past the coast, with a mooring at its end."""
        cx, cy = self.centre(isle, col, row)
        ox, oy = self.at[isle]
        if side == "west":
            planks, end = _strip(ox - 7, cy - 1, cx - ox + 7, 2), (ox - 7, cy - 1)
        elif side == "north":
            planks, end = _strip(cx - 1, oy - 7, 2, cy - oy + 7), (cx - 1, oy - 7)
        else:
            planks, end = _strip(cx - 1, cy, 2, oy + H + 7 - cy), (cx - 1, oy + H + 6)
        self.jetties.update(planks)
        self.world["objects"].append(["mooring", *end])
        self.taken.add(end)

    def keep_clear(self):
        """Call once the lakes and jetties are in, before anything is placed."""
        for isle in self.at:
            self.taken |= {(x + dx, y + dy) for x, y in self.roads[isle] for dx in (-1, 0, 1) for dy in (-1, 0, 1)}
        self.taken |= {(x + dx, y + dy) for x, y in self.jetties for dx in (-1, 0, 1) for dy in (-1, 0, 1)}

    # ------------------------------------------------------------- placing things
    def footprint(self, kind, x, y):
        w, h = FOOT[kind]
        return _strip(x - (w - 1) // 2, y - (h - 1) // 2, w, h)

    def spot(self, isle, col, row, want, shape=((0, 0),), room=1, far=0):
        """The free place nearest `want`, within the region."""
        left, top = self.cell(isle, col, row)
        ground = self.land[isle]
        for r in range(0, 60):
            ring = [(want[0] + dx, want[1] + dy) for dx in range(-r, r + 1) for dy in range(-r, r + 1) if max(abs(dx), abs(dy)) == r]
            self.rng.shuffle(ring)
            for x, y in ring:
                if not (left + 2 <= x < left + CELL_W - 2 and top + 2 <= y < top + CELL_H - 2):
                    continue
                tiles = [(x + a, y + b) for a, b in shape]
                if all(t in ground and t not in self.taken for t in tiles) and all(
                        (a + dx, b + dy) in ground for a, b in tiles for dx in range(-room, room + 1) for dy in range(-room, room + 1)):
                    if far and any(max(abs(x - a), abs(y - b)) < far for a, b in self.hostile_free):
                        continue
                    return x, y
        raise AssertionError(f"no room on {isle} {col},{row} near {want}")

    def claim(self, tiles, room=1):
        self.taken.update((x + dx, y + dy) for x, y in tiles for dx in range(-room, room + 1) for dy in range(-room, room + 1))

    def thing(self, isle, col, row, kind, dx, dy):
        cx, cy = self.centre(isle, col, row)
        at = self.spot(isle, col, row, (cx + dx, cy + dy), room=2)
        self.world["objects"].append([kind, *at])
        self.claim([at])
        return at

    def stand(self, isle, col, row, kind, count, dx, dy, spread=9):
        for _ in range(count):
            self.thing(isle, col, row, kind, dx + self.rng.randint(-spread, spread), dy + self.rng.randint(-spread, spread))

    def raise_up(self, isle, col, row, kind, dx, dy):
        w, h = FOOT[kind]
        shape = [(x - (w - 1) // 2, y - (h - 1) // 2) for x in range(w) for y in range(h)]
        cx, cy = self.centre(isle, col, row)
        try:
            at = self.spot(isle, col, row, (cx + dx, cy + dy), shape, room=1)
        except AssertionError:
            return          # no room left for another crag
        self.world["structures"].append([kind, *at])
        self.claim(self.footprint(kind, *at), 1)

    def who(self, isle, col, row, kind, dx, dy):
        cx, cy = self.centre(isle, col, row)
        at = self.spot(isle, col, row, (cx + dx, cy + dy), room=2, far=15 if self.N[kind]["hostile"] else 0)
        self.world["npcs"].append([kind, *at])
        self.claim([at])

    def pack(self, isle, col, row, kind, count, dx, dy, spread=10):
        for _ in range(count):
            self.who(isle, col, row, kind, dx + self.rng.randint(-spread, spread), dy + self.rng.randint(-spread, spread))

    # ------------------------------------------------------------- regions and buildings
    def region(self, isle, relief, col, row, rid, name, level, ground, path, sky, prop, prop_color, scatter_n, dx=0, dy=0):
        left, top = self.cell(isle, col, row)
        cx, cy = self.centre(isle, col, row)
        # the outer regions reach over the water to their jetties
        west, north, south = 8 if col == 0 else 0, 8 if row == 0 else 0, 8 if row == 2 else 0
        self.world["areas"][rid] = dict(name=name, at=[left - west, top - north], size=[CELL_W + west, CELL_H + north + south],
                                        spawn=[cx + dx, cy + dy], level=level, ground=ground, path=path, edge="#4a5a3a", sky=sky,
                                        prop=prop, prop_color=prop_color, scatter=scatter_n, island=True, isle=isle,
                                        relief=relief.get(rid, [0.5, "grass", "meadow"]))
        self.hostile_free.append((cx + dx, cy + dy))

    def castle(self, isle, col, row, banner):
        """A walled court north of the crossroads, open to the south."""
        cx, cy = self.centre(isle, col, row)
        x, y, w, h = cx - 17, cy - 28, 35, 20
        gate = x + w // 2 - 2
        walls = [[x, y, w, 1], [x, y, 1, h], [x + w - 1, y, 1, h], [x, y + h - 1, gate - x, 1], [gate + 5, y + h - 1, x + w - gate - 5, 1]]
        self.world["walls"] += walls
        for r in walls:
            self.claim(_strip(*r), 1)
        for at in [(x - 1, y - 1), (x + w - 1, y - 1), (x - 1, y + h - 1), (x + w - 1, y + h - 1)]:
            self.world["structures"].append(["tower", *at])
            self.claim(self.footprint("tower", *at), 1)
        for at in [(gate - 1, y + h), (gate + 5, y + h)]:
            self.world["structures"].append([banner, *at])
            self.claim([at], 0)

    def town(self, isle, col, row):
        for dx, dy in [(-14, 9), (-7, 14), (9, 9), (16, 14), (-18, -9), (18, -9)]:
            self.raise_up(isle, col, row, "house", dx, dy)
        self.raise_up(isle, col, row, "well", 6, 6)
        for kind, dx, dy in [("bank", -6, 5), ("range", -11, 5), ("furnace", 9, 5), ("anvil", 13, 5),
                             ("workbench", -9, -5), ("loom", -13, -5), ("cauldron", 8, -5), ("spring", 4, -4), ("prayer_altar", 14, -5)]:
            self.thing(isle, col, row, kind, dx, dy)

    def way(self, isle, col, row, mid, key, name, model, color, dx, dy, inner):
        cx, cy = self.centre(isle, col, row)
        at = self.spot(isle, col, row, (cx + dx, cy + dy), ((0, 0), (0, 1), (-1, 1), (1, 1)), room=2)
        self.claim([at, (at[0], at[1] + 1)], 2)
        self.hostile_free.append(at)
        self.door("world", at, mid, inner, key, name, model, color)

    def cavern(self, mid, name, floor, wall, sky, prop, seed):
        return self.inside(mid, name, [56, 56], [(22, 44, 12, 9), (6, 28, 18, 12), (32, 26, 18, 14), (16, 4, 24, 16)],
                           [(26, 34, 4, 10), (22, 32, 12, 4), (26, 18, 4, 16)], floor, wall, sky, prop, seed, style="rock")

    def mine(self, mid, name, floor, wall, sky, seed):
        return self.inside(mid, name, [56, 56], [(22, 44, 12, 9), (6, 26, 16, 14), (34, 28, 16, 12), (8, 4, 14, 14), (30, 4, 20, 16)],
                           [(26, 34, 4, 10), (22, 32, 12, 4), (12, 18, 4, 8), (40, 20, 4, 8), (22, 8, 8, 4)], floor, wall, sky, "rock", seed, style="rock")

    def vault(self, mid, name, floor, wall, sky, seed):
        m = self.inside(mid, name, [48, 64], [(18, 52, 12, 9), (8, 36, 32, 10), (6, 20, 12, 10), (30, 20, 12, 10), (12, 3, 24, 12)],
                        [(22, 46, 4, 6), (10, 30, 4, 6), (34, 30, 4, 6), (18, 22, 12, 4), (22, 15, 4, 7)], floor, wall, sky, "bones", seed)
        self.g["build"](m, "column", [(x, y) for x in (13, 20, 27, 34) for y in (38, 43)])
        self.g["build"](m, "tomb", [(8, 22), (40, 22), (8, 27), (40, 27)])
        return m

    def hall(self, mid, name, floor, wall, sky, seed, banner):
        m = self.inside(mid, name, [44, 40], [(8, 6, 28, 30)], [], floor, wall, sky, "crate", seed)
        self.g["build"](m, "column", [(x, y) for x in (13, 30) for y in (11, 17, 23, 29)])
        self.g["build"](m, "throne", [(21, 8)])
        self.g["build"](m, banner, [(18, 8), (25, 8), (12, 8), (31, 8)])
        self.g["put"](m, "bank", [(10, 32)]); self.g["put"](m, "range", [(33, 32)])
        return m

    def close(self):
        """Writes the sea back round the new land, and its roads and planks."""
        everything, paths = set(), set(self.jetties)
        for isle in self.at:
            everything |= self.land[isle]
            paths |= self.roads[isle]     # where a road meets a lake it is carried over
        self.world["paths"] += _rows(paths)
        self.wet -= everything
        self.wet -= self.jetties
        self.world["water"] = _rows(self.wet)
