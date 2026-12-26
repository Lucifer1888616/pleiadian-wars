"""Two continents across the eastern sea, and the two ways that are kept there.

The Way of the Logos (Pleiadian) and the Way of the Open Current (of the Martian
amphibinoids) are named and described in the books. Everything here about the
lands, their kingdoms, people, creatures and quests is new canon, listed in
docs/CANON_REGISTRY.md. Called by build_data.py after isles.py."""
import math, random
from sea import _rows, _strip
from lands import interiors

# What stands on the ground, and the tiles it covers (as src/core/map.gd has it).
FOOT = {"house": (3, 3), "tower": (2, 2), "well": (1, 1), "tent": (3, 2), "ruin_house": (3, 3), "column": (1, 1),
        "obelisk_tall": (1, 1), "statue_small": (1, 1), "banner_emerald": (1, 1), "banner_sapphire": (1, 1),
        "mountain": (7, 6), "hill": (5, 4), "temple": (7, 2), "monastery": (5, 3), "throne": (1, 1), "tomb": (2, 2), "fence": (1, 1)}

W, H = 228, 198        # the land of each continent, before its coast wanders
CELL_W, CELL_H = 76, 66  # nine regions, three by three
AT = {"asterra": (452, 12), "thalmar": (452, 230)}
EAST = 700             # the width of the whole sea once they are in it

# region -> [how steeply the ground rolls, its texture, what grows on it]
RELIEF = {
    "ast_skyfields": [0.3, "grass", "meadow"], "ast_clearwater": [0.3, "grass", "meadow"], "ast_silverwood": [0.8, "grass", "northern"],
    "ast_thornhills": [2.1, "grass", "rubble"], "ast_caer": [0.25, "grass", "meadow"], "ast_barrows": [1.4, "grass", "meadow"],
    "ast_crown": [2.6, "snow", "frost"], "ast_mere": [0.3, "grass", "meadow"], "ast_hollow": [1.2, "dirt", "blight"],
    "thl_reedmarsh": [0.15, "grass", "blight"], "thl_undertow": [0.3, "sand", "meadow"], "thl_terraces": [1.1, "sand", "meadow"],
    "thl_redstone": [2.1, "dirt", "desert"], "thl_kharzum": [0.25, "sand", "desert"], "thl_oasis": [0.5, "sand", "desert"],
    "thl_ashen": [2.6, "rock", "blight"], "thl_drowned": [0.4, "cobble", "rubble"], "thl_throne": [1.5, "sand", "desert"],
}
def raise_continents(g):
    O, M, N, Q, I, FAITHS, HELLO, TOPICS, SHOPS, SHOP_LINE, recipes = (g[k] for k in
        ("O", "M", "N", "Q", "I", "FAITHS", "HELLO", "TOPICS", "SHOPS", "SHOP_LINE", "recipes"))
    put, folk, build, station, foe, person, drop, coins, item, task = (g[k] for k in
        ("put", "folk", "build", "station", "foe", "person", "drop", "coins", "item", "task"))
    quest, kill, bring, speak, visit, choose = (g[k] for k in ("quest", "kill", "bring", "speak", "visit", "choose"))
    inside, door = interiors(g)
    sky_and_sea_items(g)
    world = M["world"]
    rng = random.Random(4096)

    # ================================================================ the sea, widened
    old_w, height = world["size"]
    wet = set()
    for x, y, w, h in world["water"]:
        wet |= _strip(x, y, w, h)
    wet |= _strip(old_w, 0, EAST - old_w, height)
    world["size"] = [EAST, height]

    taken = set()      # tiles spoken for, with room to pass
    hostile_free = []  # spots no creature may come near
    land = {}          # continent -> its tiles
    roads = {}

    def cell(isle, col, row):
        ox, oy = AT[isle]
        return ox + col * CELL_W, oy + row * CELL_H

    def centre(isle, col, row):
        x, y = cell(isle, col, row)
        return x + CELL_W // 2, y + CELL_H // 2

    for isle, (ox, oy) in AT.items():
        wave = [rng.uniform(0, 6.28) for _ in range(4)]
        ground = set()
        for x in range(ox, ox + W):
            for y in range(oy, oy + H):
                edge = min(x - ox, y - oy, ox + W - 1 - x, oy + H - 1 - y)
                depth = 5.0 + 3.5 * math.sin((x + y) / 13.0 + wave[0]) + 2.5 * math.sin((x - y) / 6.0 + wave[1])
                if edge >= depth:
                    ground.add((x, y))
        # roads through the middle of every region, both ways
        net = set()
        for row in range(3):
            y = centre(isle, 0, row)[1]
            net |= _strip(centre(isle, 0, row)[0], y - 1, CELL_W * 2 + 1, 3)
        for col in range(3):
            x = centre(isle, col, 0)[0]
            net |= _strip(x - 1, centre(isle, col, 0)[1], 3, CELL_H * 2 + 1)
        roads[isle] = net
        land[isle] = ground

    # -------------------------------------------------------- lakes and jetties
    def lake(isle, col, row, dx, dy, rx, ry):
        cx, cy = centre(isle, col, row)
        cx, cy = cx + dx, cy + dy
        w = rng.uniform(0, 6.28)
        for x in range(cx - rx - 2, cx + rx + 3):
            for y in range(cy - ry - 2, cy + ry + 3):
                r = 1.0 + 0.14 * math.sin(math.atan2(y - cy, x - cx) * 3 + w)
                if ((x - cx) / (rx * r)) ** 2 + ((y - cy) / (ry * r)) ** 2 <= 1.0 and (x, y) not in roads[isle]:
                    land[isle].discard((x, y))
        return cx, cy, rx, ry

    pools = {"asterra": [lake("asterra", 2, 1, 14, 16, 17, 11), lake("asterra", 0, 2, -16, 14, 9, 7)],
             "thalmar": [lake("thalmar", 0, 0, 16, 16, 15, 10), lake("thalmar", 2, 1, -18, -18, 12, 9),
                         lake("thalmar", 1, 2, 18, 16, 16, 10)]}

    jetties = set()
    def jetty(isle, side, col, row):
        """A plank way from the road out past the coast, with a mooring at its end."""
        cx, cy = centre(isle, col, row)
        ox, oy = AT[isle]
        planks = set()
        if side == "west":
            planks = _strip(ox - 7, cy - 1, cx - ox + 7, 2)
            end = (ox - 7, cy - 1)
        elif side == "north":
            planks = _strip(cx - 1, oy - 7, 2, cy - oy + 7)
            end = (cx - 1, oy - 7)
        else:
            planks = _strip(cx - 1, cy, 2, oy + H + 7 - cy)
            end = (cx - 1, oy + H + 6)
        jetties.update(planks)
        world["objects"].append(["mooring", *end])
        taken.add(end)

    jetty("asterra", "west", 0, 1); jetty("asterra", "south", 1, 2)
    jetty("thalmar", "west", 0, 1); jetty("thalmar", "north", 1, 0)

    for isle in AT:
        roads[isle] = {t for t in roads[isle]}
        taken |= {(x + dx, y + dy) for x, y in roads[isle] for dx in (-1, 0, 1) for dy in (-1, 0, 1)}
    taken |= {(x + dx, y + dy) for x, y in jetties for dx in (-1, 0, 1) for dy in (-1, 0, 1)}

    # ================================================================ placing things
    def footprint(kind, x, y):
        w, h = FOOT[kind]
        return _strip(x - (w - 1) // 2, y - (h - 1) // 2, w, h)

    def spot(isle, col, row, want, shape=((0, 0),), room=1, far=0):
        """The free place nearest `want`, within the region."""
        left, top = cell(isle, col, row)
        ground = land[isle]
        for r in range(0, 60):
            ring = [(want[0] + dx, want[1] + dy) for dx in range(-r, r + 1) for dy in range(-r, r + 1) if max(abs(dx), abs(dy)) == r]
            rng.shuffle(ring)
            for x, y in ring:
                if not (left + 2 <= x < left + CELL_W - 2 and top + 2 <= y < top + CELL_H - 2):
                    continue
                tiles = [(x + a, y + b) for a, b in shape]
                if all(t in ground and t not in taken for t in tiles) and all(
                        (a + dx, b + dy) in ground for a, b in tiles for dx in range(-room, room + 1) for dy in range(-room, room + 1)):
                    if far and any(max(abs(x - a), abs(y - b)) < far for a, b in hostile_free):
                        continue
                    return x, y
        raise AssertionError(f"no room on {isle} {col},{row} near {want}")

    def claim(tiles, room=1):
        taken.update((x + dx, y + dy) for x, y in tiles for dx in range(-room, room + 1) for dy in range(-room, room + 1))

    def thing(isle, col, row, kind, dx, dy):
        cx, cy = centre(isle, col, row)
        at = spot(isle, col, row, (cx + dx, cy + dy), room=2)
        world["objects"].append([kind, *at])
        claim([at])
        return at

    def scatter(isle, col, row, kind, count, dx, dy, spread=9):
        for _ in range(count):
            thing(isle, col, row, kind, dx + rng.randint(-spread, spread), dy + rng.randint(-spread, spread))

    def raise_up(isle, col, row, kind, dx, dy):
        w, h = FOOT[kind]
        shape = [(x - (w - 1) // 2, y - (h - 1) // 2) for x in range(w) for y in range(h)]
        cx, cy = centre(isle, col, row)
        at = spot(isle, col, row, (cx + dx, cy + dy), shape, room=1)
        world["structures"].append([kind, *at])
        claim(footprint(kind, *at), 1)

    def who(isle, col, row, kind, dx, dy):
        cx, cy = centre(isle, col, row)
        hostile = N[kind]["hostile"]
        at = spot(isle, col, row, (cx + dx, cy + dy), room=2, far=15 if hostile else 0)
        world["npcs"].append([kind, *at])
        claim([at])

    def pack(isle, col, row, kind, count, dx, dy, spread=10):
        for _ in range(count):
            who(isle, col, row, kind, dx + rng.randint(-spread, spread), dy + rng.randint(-spread, spread))

    # ================================================================ creatures
    def beast(k, name, look, level, skin, weak, drops, style="melee", cloth="#4a3a30", aggro=3, **kw):
        foe(k, name, look, level, int(level * 1.6) + 8, int(level * 0.8) + 1, int(level * 0.7) + 1, level // 6 + 3, style,
            drops, aggro=aggro, respawn=30, colors={"skin": skin, "cloth": cloth}, weak=weak, **kw)

    def boss(k, name, look, level, skin, weak, drops, cloth="#6a2a3a", scale=1.5, **kw):
        kw.setdefault("slam", {"every": 10, "delay": 3, "damage": level // 5 + 3})
        foe(k, name, look, level, level * 4, int(level * 0.85) + 2, int(level * 0.75) + 2, level // 6 + 4, kw.pop("style", "melee"),
            drops, aggro=5, respawn=240, colors={"skin": skin, "cloth": cloth}, weak=weak, boss=True, scale=scale, **kw)

    def purse(level): return coins(1, level * 2, level * 7)
    bones = drop("bone", 1)

    # Asterra: under an open sky, levels 18 to 70
    beast("sky_hare_wolf", "Ridge wolf", "wolf", 20, "#c8ccd8", "slash", [bones, drop("hide", 1), purse(20)])
    beast("field_boar", "Gilt boar", "boar", 24, "#c89848", "stab", [bones, drop("raw_beef", 1), drop("hide", 0.6)], aggro=0)
    beast("glass_spider", "Glass spider", "spider", 30, "#a8e0f0", "crush", [purse(30), drop("flax", 0.6, 1, 4), drop("sigil_stone", 0.3, 5, 15)], venom=12)
    beast("hill_troll", "Down troll", "troll", 36, "#98a878", "crush", [bones, purse(36), drop("steel_ore", 0.4, 1, 3), drop("steel_body", 0.03)], cloth="#5a5a3a", aggro=0)
    beast("star_sentinel", "Broken sentinel", "sentinel", 44, "#d8e0f0", "crush", [purse(44), drop("resonance_crystal", 0.3), drop("silversteel_longsword", 0.03)], cloth="#8a9ad8", style="sorcery")
    beast("barrow_knight", "Hollow knight", "knight", 52, "#c8c8e0", "crush", [bones, purse(52), drop("mithralite_shield", 0.03), drop("mithralite_head", 0.04)],
          cloth="#3a3a6a", wears={"head": "mithralite_head", "body": "mithralite_body", "weapon": "mithralite_longsword"})
    beast("peak_wraith", "Summit wraith", "wraith", 60, "#e8f0ff", "stab", [purse(60), drop("sigil_stone", 0.8, 20, 50), drop("relic", 0.12)], cloth="#7a80c0", style="sorcery")
    beast("void_husk", "Starless husk", "husk", 68, "#cfd8ff", "slash", [purse(68), drop("adamantine_ore", 0.3), drop("adamantine_body", 0.02), drop("relic", 0.15)], cloth="#232850")
    # Thalmar: red rock and old water, levels 30 to 88
    beast("marsh_snapper", "Marsh snapper", "crocodile", 34, "#3a6a5a", "stab", [bones, drop("hide", 1, 1, 2), purse(34)], cloth="#a8c890", scale=0.8)
    beast("shore_crab", "Iron crab", "crab", 40, "#8a3a2a", "crush", [purse(40), drop("raw_tuna", 0.5), drop("iron_ore", 0.5, 1, 3)], aggro=0)
    beast("dune_adder", "Red adder", "serpent", 46, "#b8482a", "slash", [drop("hide", 1), purse(46), drop("moonwort", 0.4)], cloth="#e8b878", venom=12, scale=0.8)
    beast("deserter", "Obsidian deserter", "human", 52, "#9a7a6a", "slash", [bones, purse(52), drop("arrows", 0.6, 10, 30), drop("mithralite_longsword", 0.03)],
          cloth="#3a1a20", wears={"head": "obsidian_legion_head", "body": "obsidian_legion_body", "weapon": "steel_longsword"})
    beast("drowned", "Drowned dweller", "skeleton", 58, "#88b0a8", "crush", [bones, purse(58), drop("relic", 0.1), drop("sigil_stone", 0.4, 10, 30)], cloth="#2a4a4a")
    beast("ash_golem", "Ash golem", "troll", 66, "#6a5a58", "crush", [purse(66), drop("adamantine_ore", 0.5, 1, 2), drop("emeraldsteel_ore", 0.15)], cloth="#d8582a", scale=1.15, aggro=0)
    beast("tide_engine", "Tide engine", "automaton", 74, "#4a6a78", "crush", [purse(74), drop("emeraldsteel_ore", 0.3), drop("resonance_crystal", 0.4, 1, 3)], cloth="#50d8d0")
    beast("salt_seraph", "Salt seraph", "seraph", 84, "#f0e8e0", "slash", [purse(84), drop("sapphiresteel_ore", 0.3), drop("emeraldsteel_body", 0.02), drop("relic", 0.2)], cloth="#3ac0b0", style="sorcery")

    # the great ones
    boss("old_antler", "Vael, the Old Antler", "bear", 34, "#e8e0c8", "stab", [bones, purse(120), drop("hide", 1, 4, 8), drop("steel_shield", 0.4)], scale=2.0)
    boss("glass_queen", "The Glass Queen", "spider", 48, "#c8f0ff", "crush", [purse(150), drop("flax", 1, 6, 14), drop("silversteel_body", 0.25)], scale=2.0, venom=16,
         summon={"type": "glass_spider", "count": 2, "at": [66, 33]})
    boss("hollow_regent", "The Hollow Regent", "knight", 62, "#d0d0f0", "crush", [bones, purse(220), drop("mithralite_body", 0.3), drop("mithralite_legs", 0.3)],
         wears={"head": "mithralite_head", "body": "mithralite_body", "legs": "mithralite_legs", "weapon": "mithralite_longsword"},
         summon={"type": "barrow_knight", "count": 1, "at": [50]})
    boss("unlit_sovereign", "The Unlit Sovereign", "seraph", 78, "#2a2448", "slash", [purse(400), drop("adamantine_body", 0.4), drop("adamantine_legs", 0.4), drop("relic", 1, 2, 4)],
         cloth="#e8d870", style="sorcery", wards={"every": 14, "styles": ["sorcery", "melee", "archery"]})
    boss("mud_tyrant", "Grath, the Mud Tyrant", "crocodile", 50, "#4a5a2a", "stab", [bones, purse(160), drop("hide", 1, 5, 10), drop("silversteel_legs", 0.3)], cloth="#c8a860", scale=2.0)
    boss("forge_warden", "The Forge Warden", "guardian", 66, "#8a2a1a", "crush", [purse(240), drop("mithralite_bar", 1, 2, 5), drop("adamantine_shield", 0.25)], cloth="#f0a030",
         slam={"every": 10, "delay": 3, "damage": 15, "shape": "ring", "warn": "lifts both arms. Close in, or far off!"})
    boss("deep_mouth", "The Deep Mouth", "serpent", 80, "#1a3a4a", "slash", [bones, purse(340), drop("emeraldsteel_body", 0.3), drop("relic", 0.6)], cloth="#50d8d0", scale=2.4, venom=18,
         summon={"type": "drowned", "count": 2, "at": [60, 30]})
    boss("dry_king", "The Dry King", "pharaoh", 92, "#c8883a", "crush", [purse(500), drop("emeraldsteel_legs", 0.4), drop("sapphiresteel_body", 0.15), drop("relic", 1, 2, 5)],
         cloth="#7a1a1a", wards={"every": 14, "styles": ["melee", "archery", "sorcery"]}, summon={"type": "ash_golem", "count": 1, "at": [50]})

    # ================================================================ the two ways
    def faith(k, name, color, tenet, blessing, rite, **effects):
        FAITHS[k] = dict(name=name, tenet=tenet, blessing=blessing, rite=rite, color=color, **effects)
        O[f"shrine_of_{k}"] = dict(name=f"Shrine of {name}", model="faith_shrine", color=color, action="Kneel at", kind="station", faith=k)
        item(f"{k}_cloak", f"Cloak of {name}", "cape", color, 800, slot="cape", defence=10, accuracy=4, power=3, devotion_bonus=2, req={})

    faith("logos", "the Way of the Logos", "#c8d0ff",
          "Inquire freely, cling to nothing, and defend what cannot defend itself. No single thing is the foundation of all the rest.",
          "A tenth more experience in contemplation, discernment, dimensional studies and sorcery.", "logos_rite",
          xp={"contemplation": 1.1, "discernment": 1.1, "dimensional_studies": 1.1, "sorcery": 1.1})
    faith("current", "the Way of the Open Current", "#30c8b8",
          "All things change and arise together. No rule is for ever, and what the water gives is shared.",
          "Mining, herbs and crops come a little more often, and agility is learned a seventh faster.", "current_rite",
          gather={"mining": 0.08, "herbalism": 0.1, "farming": 0.1}, xp={"agility": 1.15})

    # ================================================================ regions
    def region(isle, col, row, rid, name, level, ground, path, sky, prop, prop_color, scatter_n, dx=0, dy=0):
        left, top = cell(isle, col, row)
        cx, cy = centre(isle, col, row)
        # the outer regions reach over the water to their jetties
        west, north, south = 8 if col == 0 else 0, 8 if row == 0 else 0, 8 if row == 2 else 0
        world["areas"][rid] = dict(name=name, at=[left - west, top - north], size=[CELL_W + west, CELL_H + north + south], spawn=[cx + dx, cy + dy], level=level,
                                   ground=ground, path=path, edge="#4a5a3a", sky=sky, prop=prop, prop_color=prop_color,
                                   scatter=scatter_n, island=True, isle=isle,
                                   relief=RELIEF.get(rid, [0.5, "grass", "meadow"]))
        hostile_free.append((cx + dx, cy + dy))

    green = ["#7ab868", "#70ac60", "#86c474"]; gold = ["#c8c060", "#bcb458", "#d4cc6a"]; pale = ["#b8c4d8", "#acb8cc", "#c4d0e4"]
    snow = ["#dce4f0", "#d0d8e8", "#e8eef8"]; dusk = ["#6a648a", "#605a80", "#767096"]; stone = ["#948c84", "#8a827a", "#a0988e"]
    red = ["#b8684a", "#aa5e42", "#c47456"]; marsh = ["#5a7a50", "#506e48", "#66865a"]; sand = ["#d8c088", "#ceb67e", "#e4cc94"]
    ash = ["#5a5458", "#524c50", "#646064"]; teal = ["#5aa89a", "#509c8e", "#66b4a6"]
    plan = {
        "asterra": [
            (0, 0, "ast_skyfields", "The Skyfields", 18, gold, "#c8b888", "#b8d8f8", "oak", "#5aa04a", 60),
            (0, 1, "ast_clearwater", "Port Clearwater", 20, green, "#d8d0b8", "#b0d8f8", "oak", "#4a9a5a", 30),
            (0, 2, "ast_silverwood", "The Silverwood", 30, ["#7aa890", "#709c84", "#86b49c"], "#c8c8b0", "#c0e0e8", "pine", "#8ac0b0", 300),
            (1, 0, "ast_thornhills", "The Thornhills", 36, green, "#b8a878", "#a8c8e8", "rock", "#8a8a70", 80),
            (1, 1, "ast_caer", "Caer Astra", 25, pale, "#e0dcd0", "#c8d8ff", "oak", "#6a9a80", 20),
            (1, 2, "ast_barrows", "Starfall Downs", 52, gold, "#b8a070", "#d0c8e8", "dead_tree", "#7a6a5a", 70),
            (2, 0, "ast_crown", "The Crown Peaks", 60, snow, "#a8b0c0", "#d8e8ff", "snow_pine", "#5a7a80", 90),
            (2, 1, "ast_mere", "The Mirror Mere", 44, green, "#c8c0a0", "#a8d0f0", "palm", "#4a9a80", 70),
            (2, 2, "ast_hollow", "The Hollow Reach", 68, dusk, "#8a84a8", "#4a4470", "dead_tree", "#3a3450", 120)],
        "thalmar": [
            (0, 0, "thl_reedmarsh", "Reedmarsh", 34, marsh, "#a89870", "#b8d0c0", "palm", "#4a7a40", 130),
            (0, 1, "thl_undertow", "Port Undertow", 30, teal, "#d8c8a0", "#a8e0e0", "palm", "#2a9a70", 30),
            (0, 2, "thl_terraces", "The Coral Terraces", 40, ["#d89a88", "#cc907e", "#e4a492"], "#e8c8a8", "#f0d0c0", "palm", "#3a9a60", 50),
            (1, 0, "thl_redstone", "The Redstone Hills", 48, red, "#d89868", "#f0c0a0", "cactus", "#6a8a4a", 80),
            (1, 1, "thl_kharzum", "Kharzum", 45, sand, "#e8d8b0", "#f0d8b0", "palm", "#4a8a4a", 16),
            (1, 2, "thl_oasis", "Deepwell", 58, sand, "#d8b880", "#e8e0b8", "palm", "#2a8a50", 60),
            (2, 0, "thl_ashen", "The Ashen Mountains", 66, ash, "#8a7a70", "#c8a898", "dead_tree", "#3a302c", 90),
            (2, 1, "thl_drowned", "The Drowned City", 72, teal, "#98b0a8", "#98c8d0", "dead_tree", "#4a6a60", 60),
            (2, 2, "thl_throne", "The Dry Throne", 84, red, "#c87848", "#e8a080", "cactus", "#7a5a3a", 40)],
    }
    for isle, rows in plan.items():
        for entry in rows:
            region(isle, *entry)

    # ================================================================ kingdoms
    def castle(isle, col, row, banner):
        """A walled court north of the crossroads, open to the south."""
        cx, cy = centre(isle, col, row)
        x, y, w, h = cx - 17, cy - 28, 35, 20
        gate = x + w // 2 - 2
        walls = [[x, y, w, 1], [x, y, 1, h], [x + w - 1, y, 1, h], [x, y + h - 1, gate - x, 1], [gate + 5, y + h - 1, x + w - gate - 5, 1]]
        world["walls"] += walls
        for r in walls:
            claim(_strip(*r), 1)
        for at in [(x - 1, y - 1), (x + w - 1, y - 1), (x - 1, y + h - 1), (x + w - 1, y + h - 1)]:
            world["structures"].append(["tower", *at])
            claim(footprint("tower", *at), 1)
        for at in [(gate - 1, y + h), (gate + 5, y + h)]:
            world["structures"].append([banner, *at])
            claim([at], 0)
        return cx, y

    for isle, col, row, banner in [("asterra", 1, 1, "banner_sapphire"), ("thalmar", 1, 1, "banner_emerald")]:
        castle(isle, col, row, banner)

    def town(isle, col, row):
        for dx, dy in [(-14, 9), (-7, 14), (9, 9), (16, 14), (-18, -9), (18, -9)]:
            raise_up(isle, col, row, "house", dx, dy)
        raise_up(isle, col, row, "well", 6, 6)
        for kind, dx, dy in [("bank", -6, 5), ("range", -11, 5), ("furnace", 9, 5), ("anvil", 13, 5),
                             ("workbench", -9, -5), ("loom", -13, -5), ("cauldron", 8, -5), ("spring", 4, -4), ("prayer_altar", 14, -5)]:
            thing(isle, col, row, kind, dx, dy)

    town("asterra", 0, 1); town("asterra", 1, 1); town("thalmar", 0, 1); town("thalmar", 1, 1)
    for kind, isle, col, row, dx, dy in [("trim_frame", "asterra", 1, 1, 17, 5), ("trim_table", "thalmar", 1, 1, 17, 5),
                                         ("trim_bench", "asterra", 0, 1, 17, 5), ("trim_frame", "thalmar", 0, 1, 17, 5)]:
        thing(isle, col, row, kind, dx, dy)
    thing("asterra", 1, 1, "shrine_of_logos", -3, -16)
    thing("thalmar", 1, 1, "shrine_of_current", -3, -16)
    # banks and hearths far from the towns
    for isle, col, row in [("asterra", 2, 0), ("asterra", 2, 2), ("thalmar", 2, 0), ("thalmar", 2, 2), ("asterra", 2, 1), ("thalmar", 1, 2)]:
        thing(isle, col, row, "bank", -6, 5); thing(isle, col, row, "spring", 5, 5); thing(isle, col, row, "range", -10, 5)

    # ================================================================ mountains and hills
    for isle, col, row, mountains, hills in [("asterra", 2, 0, 26, 8), ("asterra", 1, 0, 3, 24), ("asterra", 2, 2, 7, 6), ("asterra", 1, 2, 0, 14),
                                             ("thalmar", 2, 0, 26, 8), ("thalmar", 1, 0, 6, 22), ("thalmar", 2, 2, 8, 8), ("thalmar", 0, 2, 0, 14)]:
        for kind, n in (("mountain", mountains), ("hill", hills)):
            for _ in range(n):
                raise_up(isle, col, row, kind, rng.randint(-32, 32), rng.randint(-28, 28))

    # ================================================================ ways underground
    holes = {}
    def way(isle, col, row, mid, key, name, model, color, dx, dy, inner):
        cx, cy = centre(isle, col, row)
        at = spot(isle, col, row, (cx + dx, cy + dy), ((0, 0), (0, 1), (-1, 1), (1, 1)), room=2)
        claim([at, (at[0], at[1] + 1)], 2)
        hostile_free.append(at)
        holes[mid] = (isle, col, row)
        door("world", at, mid, inner, key, name, model, color)

    def cavern(mid, name, floor, wall, sky, prop, seed):
        return inside(mid, name, [56, 56], [(22, 44, 12, 9), (6, 28, 18, 12), (32, 26, 18, 14), (16, 4, 24, 16)],
                      [(26, 34, 4, 10), (22, 32, 12, 4), (26, 18, 4, 16)], floor, wall, sky, prop, seed, style="rock")
    def mine(mid, name, floor, wall, sky, seed):
        return inside(mid, name, [56, 56], [(22, 44, 12, 9), (6, 26, 16, 14), (34, 28, 16, 12), (8, 4, 14, 14), (30, 4, 20, 16)],
                      [(26, 34, 4, 10), (22, 32, 12, 4), (12, 18, 4, 8), (40, 20, 4, 8), (22, 8, 8, 4)], floor, wall, sky, "rock", seed, style="rock")
    def vault(mid, name, floor, wall, sky, seed):
        m = inside(mid, name, [48, 64], [(18, 52, 12, 9), (8, 36, 32, 10), (6, 20, 12, 10), (30, 20, 12, 10), (12, 3, 24, 12)],
                   [(22, 46, 4, 6), (10, 30, 4, 6), (34, 30, 4, 6), (18, 22, 12, 4), (22, 15, 4, 7)], floor, wall, sky, "bones", seed)
        build(m, "column", [(x, y) for x in (13, 20, 27, 34) for y in (38, 43)]); build(m, "tomb", [(8, 22), (40, 22), (8, 27), (40, 27)])
        return m
    def hall(mid, name, floor, wall, sky, seed, banner):
        m = inside(mid, name, [44, 40], [(8, 6, 28, 30)], [], floor, wall, sky, "crate", seed)
        build(m, "column", [(x, y) for x in (13, 30) for y in (11, 17, 23, 29)]); build(m, "throne", [(21, 8)])
        build(m, banner, [(18, 8), (25, 8), (12, 8), (31, 8)])
        put(m, "bank", [(10, 32)]); put(m, "range", [(33, 32)])
        return m

    # ---- every depth is level underfoot
    a_hall = hall("astra_hall", "The Hall of Caer Astra", ["#c8ccdc", "#bcc0d0", "#d4d8e8"], "#9aa0c0", "#141830", 601, "banner_sapphire")
    a_cave = cavern("glass_caves", "The Glass Caves", ["#4a6a7a", "#426070", "#527484"], "#5a8090", "#081820", "crystal", 602)
    a_mine = mine("crown_delving", "The Crown Delving", ["#7a7a88", "#707080", "#848492"], "#62626e", "#14141c", 603)
    a_crypt = vault("regent_barrow", "The Regent's Barrow", ["#565278", "#4c486e", "#605c82"], "#6a6690", "#0c0a18", 604)
    a_deep = vault("unlit_deep", "The Unlit Deep", ["#2e2a48", "#282440", "#343052"], "#4a4470", "#04030a", 605)
    t_hall = hall("kharzum_hall", "The Citadel of Kharzum", ["#c89868", "#bc8c5c", "#d4a474"], "#a87850", "#20100a", 611, "banner_emerald")
    t_cave = cavern("mire_caves", "The Mire Caves", ["#3a5a48", "#345240", "#426450"], "#4a6a50", "#06140c", "crystal", 612)
    t_mine = mine("ember_delving", "The Ember Delving", ["#6a4438", "#603c30", "#744c40"], "#7a4a38", "#180804", 613)
    t_crypt = vault("drowned_vaults", "The Drowned Vaults", ["#3a5a62", "#32525a", "#42646c"], "#4a7078", "#041014", 614)
    t_deep = vault("dry_catacombs", "The Dry Catacombs", ["#8a6848", "#7e5e40", "#967250"], "#8a6040", "#140c04", 615)

    for m, mid in [(a_hall, "astra_hall"), (t_hall, "kharzum_hall")]:
        m.update(relief=[0.0, "marble", ""])
    for m in (a_cave, t_cave, a_mine, t_mine):
        m.update(relief=[0.05, "rock", "glow"])
    for m in (a_crypt, a_deep, t_crypt, t_deep):
        m.update(relief=[0.0, "cobble", "rubble"])
    way("asterra", 1, 1, "astra_hall", "astra_door", "Door of the Hall of Caer Astra", "doorway", "#8aa0e8", 0, -20, (21, 35))
    way("asterra", 1, 0, "glass_caves", "glass_mouth", "The Glass Caves", "cave_mouth", "#a8e0f0", 14, -14, (28, 52))
    way("asterra", 2, 0, "crown_delving", "crown_mouth", "The Crown Delving", "cave_mouth", "#c0c8e0", -12, 10, (28, 52))
    way("asterra", 1, 2, "regent_barrow", "barrow_stair", "Stair into the Regent's Barrow", "cave_mouth", "#9a8ac8", -14, -12, (24, 60))
    way("asterra", 2, 2, "unlit_deep", "unlit_stair", "Stair into the Unlit Deep", "cave_mouth", "#6a5aa8", 14, 12, (24, 60))
    way("thalmar", 1, 1, "kharzum_hall", "kharzum_door", "Door of the Citadel of Kharzum", "doorway", "#c8884a", 0, -20, (21, 35))
    way("thalmar", 0, 0, "mire_caves", "mire_mouth", "The Mire Caves", "cave_mouth", "#7ab868", -14, -12, (28, 52))
    way("thalmar", 2, 0, "ember_delving", "ashen_mouth", "The Ember Delving", "cave_mouth", "#e86a3a", 12, 12, (28, 52))
    way("thalmar", 2, 1, "drowned_vaults", "drowned_stair", "Stair to the Drowned Vaults", "cave_mouth", "#50d8d0", -10, 10, (24, 60))
    way("thalmar", 2, 2, "dry_catacombs", "dry_stair", "Stair to the Dry Catacombs", "cave_mouth", "#e8a848", 14, -12, (24, 60))

    # what is inside
    for m, cave_foe, chief in [(a_cave, "glass_spider", "glass_queen"), (t_cave, "marsh_snapper", "mud_tyrant")]:
        folk(m, cave_foe, [(14, 32), (20, 36), (38, 34), (42, 36), (22, 14), (34, 14)])
        folk(m, chief, [(28, 9)])
        put(m, "bank", [(23, 45)]); put(m, "moonwort_patch", [(8, 30), (11, 30), (8, 37), (11, 37)]); put(m, "resonance_bloom", [(47, 28), (47, 37), (19, 6), (36, 6)])
    put(a_mine, "steel_rock", [(7, 27), (9, 27), (11, 27), (7, 38), (9, 38)]); put(a_mine, "mithralite_rock", [(36, 29), (39, 29), (42, 29), (48, 34), (48, 37)])
    put(a_mine, "adamantine_rock", [(9, 5), (12, 5), (15, 5), (9, 16)]); put(a_mine, "emeraldsteel_rock", [(32, 5), (35, 5), (38, 5)])
    put(a_mine, "celestial_rock", [(46, 5), (48, 5)])
    put(t_mine, "silversteel_rock", [(7, 27), (9, 27), (11, 27), (7, 38), (9, 38)]); put(t_mine, "adamantine_rock", [(36, 29), (39, 29), (42, 29), (48, 34), (48, 37)])
    put(t_mine, "sapphiresteel_rock", [(9, 5), (12, 5), (15, 5), (9, 16)]); put(t_mine, "celestial_rock", [(32, 5), (35, 5), (38, 5)])
    put(t_mine, "resonance_rock", [(46, 5), (48, 5)]); put(t_mine, "sevenfold_rock", [(48, 17)])
    for m, mobs, forge in [(a_mine, ["star_sentinel", "hill_troll"], None), (t_mine, ["ash_golem", "deserter"], "forge_warden")]:
        folk(m, mobs[0], [(14, 32), (18, 36), (40, 34), (44, 36), (28, 36)])
        folk(m, mobs[1], [(34, 16), (42, 14), (14, 10)])
        if forge:
            folk(m, forge, [(40, 9)])
        put(m, "bank", [(23, 45)]); put(m, "furnace", [(32, 45)])
    for m, mobs, chief in [(a_crypt, ["barrow_knight", "peak_wraith"], "hollow_regent"), (a_deep, ["void_husk", "peak_wraith"], "unlit_sovereign"),
                           (t_crypt, ["drowned", "tide_engine"], "deep_mouth"), (t_deep, ["salt_seraph", "tide_engine"], "dry_king")]:
        folk(m, mobs[0], [(12, 40), (18, 41), (30, 40), (36, 41)])
        folk(m, mobs[1], [(12, 25), (36, 25), (16, 12), (32, 12)])
        folk(m, chief, [(24, 7)])
        put(m, "locked_coffer", [(13, 4), (34, 4)])

    # ================================================================ what grows and can be worked
    def stand(isle, col, row, kind, count, dx, dy, spread=9):
        scatter(isle, col, row, kind, count, dx, dy, spread)

    # Asterra
    for kind, n, dx, dy in [("wheat_field", 10, -20, -18), ("barley_field", 8, 20, -18), ("flax_field", 8, 20, 18), ("sunfruit_vine", 5, -20, 18)]:
        stand("asterra", 0, 0, kind, n, dx, dy, 6)
    stand("asterra", 0, 2, "oak_tree", 10, -18, -18); stand("asterra", 0, 2, "yew_tree", 10, 18, -18); stand("asterra", 0, 2, "ironwood_tree", 7, 18, 16)
    stand("asterra", 0, 2, "sunwood_tree", 5, -16, -2); stand("asterra", 0, 2, "game_trail", 4, 6, 20); stand("asterra", 0, 2, "deep_trail", 4, 26, 4)
    stand("asterra", 1, 0, "iron_rock", 8, -22, 8); stand("asterra", 1, 0, "steel_rock", 7, 20, 12); stand("asterra", 1, 0, "silversteel_rock", 5, -18, -18)
    stand("asterra", 1, 2, "old_ruin", 5, 18, -14); stand("asterra", 1, 2, "barrow_dig", 6, 16, 16); stand("asterra", 1, 2, "elder_dig", 4, -20, 16)
    stand("asterra", 2, 0, "mithralite_rock", 6, 18, -16); stand("asterra", 2, 0, "adamantine_rock", 4, -20, -20); stand("asterra", 2, 0, "starbloom_patch", 4, 22, 20)
    for d in (-6, -2, 2, 6):
        thing("asterra", 2, 1, "trout_water", 14 + d, 2); thing("asterra", 2, 1, "sturgeon_water", -4 + d, 24)
    stand("asterra", 2, 1, "herb_patch", 8, -18, -18); stand("asterra", 2, 1, "moonwort_patch", 6, 18, -18)
    stand("asterra", 0, 1, "strongbox_iron", 3, -22, 20, 4); stand("asterra", 1, 1, "strongbox_gold", 3, -24, -22, 4)
    stand("asterra", 1, 0, "rope_walk", 2, 24, -20); stand("asterra", 2, 0, "high_ledge", 3, 0, 24); stand("asterra", 1, 0, "golem_tracks", 2, 8, 22)
    stand("asterra", 2, 2, "deep_rift", 3, -18, -18); stand("asterra", 2, 2, "false_oracle", 2, 20, -16); stand("asterra", 0, 2, "bear_signs", 2, -24, 18)
    stand("asterra", 1, 1, "forged_stele", 2, 24, 18, 4); stand("asterra", 2, 1, "narrow_rift", 3, -22, 10)
    # Thalmar
    for d in (-8, -4, 0, 4, 8):
        thing("thalmar", 0, 0, "trout_water", 16 + d, 4)
    stand("thalmar", 0, 0, "herb_patch", 8, -18, 14); stand("thalmar", 0, 0, "moonwort_patch", 7, 18, -18)
    for kind, n, dx, dy in [("sunfruit_vine", 9, -18, -18), ("wheat_field", 8, 18, -18), ("flax_field", 6, 18, 16), ("starbloom_patch", 4, -20, 18)]:
        stand("thalmar", 0, 2, kind, n, dx, dy, 6)
    stand("thalmar", 1, 0, "silversteel_rock", 7, -20, 12); stand("thalmar", 1, 0, "mithralite_rock", 6, 20, -14); stand("thalmar", 1, 0, "old_trail", 4, 20, 18)
    for d in (-6, -2, 2, 6):
        thing("thalmar", 1, 2, "sturgeon_water", 18 + d, 3)
    stand("thalmar", 1, 2, "sunwood_tree", 8, -20, -16); stand("thalmar", 1, 2, "ironwood_tree", 8, 20, -18); stand("thalmar", 1, 2, "deep_trail", 4, -20, 18)
    stand("thalmar", 2, 0, "adamantine_rock", 6, -18, -14); stand("thalmar", 2, 0, "emeraldsteel_rock", 4, 20, -20); stand("thalmar", 2, 0, "high_ledge", 3, 0, 22)
    stand("thalmar", 2, 1, "elder_dig", 7, 18, -16); stand("thalmar", 2, 1, "old_ruin", 5, -18, -16); stand("thalmar", 2, 1, "narrow_rift", 3, 18, 18)
    stand("thalmar", 2, 2, "sapphiresteel_rock", 4, -22, -18); stand("thalmar", 2, 2, "deep_rift", 3, 20, 18); stand("thalmar", 2, 2, "false_oracle", 2, -20, 18)
    stand("thalmar", 0, 1, "strongbox_iron", 3, -22, 20, 4); stand("thalmar", 1, 1, "strongbox_gold", 3, -24, -22, 4)
    stand("thalmar", 1, 0, "rope_walk", 2, -6, -22); stand("thalmar", 1, 0, "golem_tracks", 2, 6, 22); stand("thalmar", 0, 0, "bear_signs", 2, -24, -20)
    stand("thalmar", 1, 1, "forged_stele", 2, 24, 18, 4)

    # ================================================================ people
    def resident(k, name, isle, col, row, dx, dy, hello, **look):
        person(k, name, **look)
        who(isle, col, row, k, dx, dy)
        HELLO[k] = hello

    resident("master_ilen", "Ilen, teacher of the Logos", "asterra", 1, 1, 2, -13, "Ask well. A poor question can be answered for a thousand years.",
             skin="#d8c0b0", cloth="#c8d0ff", hair="#e8e4d0", beard="#e8e4d0", robe=True, staff="#c8d0ff")
    resident("queen_maelis", "Maelis, queen of Caer Astra", "asterra", 1, 1, -4, -9, "Caer Astra keeps its gates open. Somebody has to watch them.",
             skin="#e8c8a8", cloth="#2a4aa8", hair="#e8c060", trim="#e8d080", robe=True)
    resident("harbour_ysolt", "Ysolt, harbourmistress", "asterra", 0, 1, -3, 4, "Welcome to Asterra. Tie up properly.", cloth="#4a6a7a", hair="#7a2418")
    resident("ranger_corvin", "Corvin, ridge ranger", "asterra", 1, 0, -4, 6, "Stay on the road until you can see what's off it.",
             cloth="#3a5a3a", hair="#2a1c14", wears={"weapon": "yew_longbow"})
    resident("farmer_elsbet", "Elsbet of the Skyfields", "asterra", 0, 0, 4, 4, "Everything grows here. That includes the boar.", cloth="#a89040", hair="#c87a38", apron="#e8e0c8")
    resident("speaker_nahra", "Nahra, speaker of the Current", "thalmar", 1, 1, 2, -13, "Sit. The water was here before your errand.",
             look="amphibinoid", skin="#4a8a78", cloth="#30c8b8", eyes="#ffb020", robe=True)
    resident("regent_ormun", "Ormun, regent of Kharzum", "thalmar", 1, 1, -4, -9, "I hold the citadel until the city chooses. It is taking its time.",
             look="amphibinoid", skin="#5a7a50", cloth="#8a3a2a", eyes="#ffd040", wears={"body": "mithralite_body"})
    resident("dockmaster_quell", "Quell, dockmaster", "thalmar", 0, 1, -3, 4, "Undertow takes all comers and most cargo.",
             look="amphibinoid", skin="#3f6a5a", cloth="#2f6a78", eyes="#ffb020")
    resident("delver_brakka", "Brakka, delver", "thalmar", 1, 0, -4, 6, "Good stone under here. Bad company with it.", skin="#a06a48", cloth="#6a5a48", hair="#2a2a30", beard="#2a2a30")
    resident("diver_sennet", "Sennet, diver", "thalmar", 2, 1, -4, 6, "The city is still down there. So are its people, after a fashion.",
             look="amphibinoid", skin="#6a9a88", cloth="#24485a", eyes="#c8f0ff")

    TOPICS.setdefault("master_ilen", []).extend([
        ("What is the Way of the Logos?", "A contemplative tradition of the Pleiadians. Inquiry, nonattachment, discipline, compassionate discernment, and the duty to defend. We do not count intensity of feeling as proof."),
        ("Is it opposed to Min-Hapi?", "Why should it be? We refuse to call any one thing the foundation of all. Her own people say as much of her, on their better days.")])
    TOPICS.setdefault("speaker_nahra", []).extend([
        ("What is the Way of the Open Current?", "An old way of the amphibinoids of Mars: change, relation, and the impermanence of rulers. The Priesthood of Samael tried to drown it. It is water."),
        ("Why did the legion hate it?", "A teaching that says no authority lasts is heard very clearly by an authority.")])

    TOPICS.setdefault('queen_maelis', []).extend([
        ('What is it to rule here?', 'Mostly drains, grain and who owes whom a fence. The throne is where I sit to be shouted at.'),
        ('Do you follow the Logos?', 'I try. It is awkward for a queen: it keeps asking what I am holding on to, and the answer is a kingdom.'),
])
    TOPICS.setdefault('harbour_ysolt', []).extend([
        ('What comes into Clearwater?', 'Pilgrims, wheat going out, boar hides, and once a crate of bees nobody has admitted to.'),
        ('Where should I go?', 'Skyfields north, the wood south, the city east. Nothing dangerous lives in the harbour but me.'),
])
    TOPICS.setdefault('ranger_corvin', []).extend([
        ('What walks these hills?', 'Trolls on the low road, wolves past it, and broken sentinels out by the mere. The peaks have worse.'),
        ('Where is the good ore?', 'Iron and steel in these hills, silversteel higher. Mithralite wants the Crown Peaks and a clear head.'),
])
    TOPICS.setdefault('farmer_elsbet', []).extend([
        ('How are the fields?', 'Generous. Wheat here, sunfruit to the south-west. The vines want a patient hand.'),
        ('Do you hold to the Logos?', 'I hold to the hoe. Ilen says that is attachment. Ilen eats the bread.'),
])
    TOPICS.setdefault('regent_ormun', []).extend([
        ('Why are you only regent?', "The last ruler was the legion's. When it fell somebody had to mind the gate. I minded it, and here I am, minding."),
        ('What troubles Kharzum?', 'Deserters north, a forge that will not sleep, and under the sand something that thinks it is still king.'),
])
    TOPICS.setdefault('dockmaster_quell', []).extend([
        ('What is Undertow like?', 'Loud, wet and fair. We weigh everything twice, which offends the honest and catches the rest.'),
        ('Where should a newcomer go?', 'Reedmarsh north for herbs, terraces south for fruit, the city east. Not the throne. Not yet.'),
])
    TOPICS.setdefault('delver_brakka', []).extend([
        ('What is under these hills?', 'Seams older than any crown: silversteel, mithralite, and below the ash mountains the rare ones.'),
        ('Who else digs here?', "Deserters who think digging is taking other people's buckets."),
])
    TOPICS.setdefault('diver_sennet', []).extend([
        ('How did the city drown?', 'The priesthood shut the sluices to starve a district, then could not open them. The water did not care whose side it was on.'),
        ('Is it safe to dive?', 'The shallows are. Below the old stair the drowned are still keeping house.'),
])

    for k, name, stock, line in [
            ("harbour_ysolt", "Clearwater stores", ["bread", "cooked_tuna", "arrows", "pickaxe", "hatchet", "fishing_net"], "What do you sell?"),
            ("queen_maelis", "The armoury of Caer Astra", [f"{t}_{p}" for t in ("steel", "silversteel", "mithralite") for p in ("head", "body", "legs", "shield", "longsword")], "Show me the armoury."),
            ("dockmaster_quell", "Undertow stores", ["cooked_sturgeon", "healing_draught", "arrows", "sigil_stone", "pickaxe", "hatchet"], "What do you sell?"),
            ("regent_ormun", "The armoury of Kharzum", [f"{t}_{p}" for t in ("mithralite", "adamantine") for p in ("head", "body", "legs", "shield", "scimitar")], "Show me the armoury.")]:
        SHOPS[k] = dict(name=name, stock=stock)
        SHOP_LINE[k] = line

    for key, isle, col, row, dx, dy, name, model, color, verb, done in [
            ("sky_stone_1", "asterra", 2, 0, -20, 14, "Listening stone", "obelisk", "#c8d0ff", "Listen at", "Wind, and under it your own breathing."),
            ("sky_stone_2", "asterra", 2, 1, 20, -8, "Listening stone", "obelisk", "#c8d0ff", "Listen at", "Water, and you notice you had decided what it would say."),
            ("sky_stone_3", "asterra", 2, 2, -8, 20, "Listening stone", "obelisk", "#c8d0ff", "Listen at", "Nothing at all. You wait longer than you meant to."),
            ("well_mark_1", "thalmar", 0, 0, -8, 20, "Dry well", "lectern", "#30c8b8", "Open", "You clear the cap. Water sounds far below."),
            ("well_mark_2", "thalmar", 1, 0, 24, 6, "Dry well", "lectern", "#30c8b8", "Open", "The old seal bears a cube. You break it off."),
            ("well_mark_3", "thalmar", 1, 2, 4, -22, "Dry well", "lectern", "#30c8b8", "Open", "It runs at once, and into three channels.")]:
        task(key, name, model, color, verb, done)
        thing(isle, col, row, key, dx, dy)

    # ================================================================ creatures abroad
    for isle, col, row, kind, n, dx, dy in [
            ("asterra", 0, 0, "field_boar", 7, 20, 20), ("asterra", 0, 0, "sky_hare_wolf", 5, -22, -4), ("asterra", 0, 2, "sky_hare_wolf", 7, 0, -22),
            ("asterra", 0, 2, "glass_spider", 6, -20, 22), ("asterra", 1, 0, "hill_troll", 8, -18, 18), ("asterra", 1, 0, "sky_hare_wolf", 5, 20, -6),
            ("asterra", 2, 1, "glass_spider", 6, -22, 20), ("asterra", 2, 1, "star_sentinel", 5, 22, -22), ("asterra", 1, 2, "barrow_knight", 8, 18, 2),
            ("asterra", 2, 0, "peak_wraith", 7, 18, 18), ("asterra", 2, 0, "star_sentinel", 5, -18, -4), ("asterra", 2, 2, "void_husk", 9, 2, -18),
            ("asterra", 2, 2, "peak_wraith", 5, -22, 4),
            ("thalmar", 0, 0, "marsh_snapper", 8, -18, 0), ("thalmar", 0, 2, "shore_crab", 8, 20, 4), ("thalmar", 1, 0, "dune_adder", 7, -18, -14),
            ("thalmar", 1, 0, "deserter", 6, 18, 18), ("thalmar", 1, 2, "dune_adder", 6, -18, 4), ("thalmar", 1, 2, "deserter", 5, 20, -6),
            ("thalmar", 2, 0, "ash_golem", 8, 18, -2), ("thalmar", 2, 1, "drowned", 8, 16, 2), ("thalmar", 2, 1, "tide_engine", 5, -18, -4),
            ("thalmar", 2, 2, "salt_seraph", 7, -16, -4), ("thalmar", 2, 2, "ash_golem", 5, 18, 2)]:
        pack(isle, col, row, kind, n, dx, dy)
    who("asterra", 0, 2, "old_antler", 24, -22)

    for isle, rows in [("asterra", [(92, -8), (100, 205)]), ("thalmar", [(92, -10), (108, 207)])]:
        ox, oy = AT[isle]
        for i, (dx, dy) in enumerate(rows):
            for j, kind in enumerate(["moonray_shoal", "tuna_shoal", "shipwreck"]):
                world["objects"].append([kind, ox + dx + j * 7, oy + dy])

    # ================================================================ quests
    def tale(key, name, giver, offer, stages, xp, items, requires=""):
        quest(key, name, giver, offer, "I'll do it.", stages, dict(xp=xp, items=items, rep={}), requires=requires)
        Q[key].update(optional=True)

    # ------------------------------------------------ Asterra: the kingdom of Caer Astra
    tale("ast_landfall", "A Kingdom Under Open Sky", "harbour_ysolt",
         "You came across by boat. The queen likes to know who does. Take her my tally, and keep to the road.",
         [speak("Report to Queen Maelis at Caer Astra, east along the road.", "queen_maelis",
                "A sailor, and on time. My roads are watched by too few. Would you watch one?", "Gladly.")],
         {"agility": 800, "sailing": 800}, {"copper_coin": 400})
    tale("ast_ridge", "The Ridge Road", "queen_maelis",
         "The Thornhills have troll on the road and nobody can bring ore down. Corvin will show you.",
         [kill("Drive off 6 down trolls in the Thornhills.", "hill_troll", 6, "ranger_corvin", "North of the city. Crush them.", "Six. The carts can move. Now tell her there is worse under the hills.", "What is under them?"),
          speak("Bring Corvin's warning to the queen.", "queen_maelis", "Glass, he says. Glass that walks. Then that is next.", "I'm ready.")],
         {"attack": 3000, "strength": 3000, "defense": 2000}, {"silversteel_head": 1, "copper_coin": 600}, requires="ast_landfall")
    tale("ast_glass", "The Glass Queen", "queen_maelis",
         "Something breeds in the Glass Caves, beside the hill road. End it before it reaches the Silverwood.",
         [kill("Kill the Glass Queen in the Glass Caves.", "glass_queen", 1, "queen_maelis", "At the back of the caves. Stand clear when she rears.", "It is finished? Then I owe the hills a feast and you a sword.", "Thank you.")],
         {"attack": 6000, "defense": 5000, "vitality": 4000}, {"silversteel_longsword": 1, "copper_coin": 900}, requires="ast_ridge")
    tale("ast_regent", "The Last Regent", "queen_maelis",
         "My great-grandfather's regent refused to give back the crown, and has not stopped refusing. His barrow lies in Starfall Downs.",
         [kill("Lay the Hollow Regent to rest.", "hollow_regent", 1, "queen_maelis", "The stair is in Starfall Downs, south of the city.", "He held on so long there was nothing of him left but the holding.", "And the crown?"),
          choose("Advise the queen about the crown he kept.", "queen_maelis", "It is here. What would you do with a thing held that long?",
             ("Wear it, and name the day you will give it up.", "term", "A crown with an end written in it. My council will hate that. Good.", {}),
             ("Melt it into something useful.", "melt", "Pump fittings, perhaps. Ilen will be unbearable about nonattachment.", {}))],
         {"attack": 9000, "strength": 9000, "defense": 9000}, {"mithralite_body": 1, "copper_coin": 1500}, requires="ast_glass")
    tale("ast_unlit", "The Unlit Sovereign", "master_ilen",
         "Beneath the Hollow Reach sits a mind that decided it was the source of all things and wants no other light. We do not hate it. It cannot be left to feed.",
         [kill("Overcome the Unlit Sovereign in the Unlit Deep.", "unlit_sovereign", 1, "master_ilen", "Far south-east. It wards one way of fighting, then another.", "It was very sure. Notice that, and be a little less sure yourself.", "I'll try.")],
         {"sorcery": 15000, "attack": 12000, "vitality": 10000}, {"adamantine_body": 1, "circlet_of_the_sky": 1}, requires=["ast_regent", "logos_rite"])
    tale("logos_rite", "Three Listening Stones", "master_ilen",
         "Three stones stand high in the east. Listen at each, then come and tell me what you were sure of and no longer are.",
         [visit("Listen at the three stones: the Crown Peaks, the Mirror Mere and the Hollow Reach.", ["sky_stone_1", "sky_stone_2", "sky_stone_3"], "master_ilen",
                "North-east, east and south-east of the city.", "Well. What did you hold that you can set down?", "Let me think."),
          choose("Answer Ilen.", "master_ilen", "What do you set down?",
             ("The need to have the last word.", "word", "You will miss it. The shrine is open to you.", {}),
             ("The idea that any one thing holds up all the rest.", "ground", "Then you have the heart of it, and nothing to stand on, which is all right. The shrine is open.", {}))],
         {"contemplation": 5000, "discernment": 3000}, {"logos_cloak": 1})
    tale("ast_harvest", "Before the Boar Do", "farmer_elsbet",
         "Wheat's ready and so are the boar. Bring me twelve sheaves and they get the stubble.",
         [bring("Bring Elsbet 12 wheat.", {"wheat": 12}, "farmer_elsbet", "The fields are all round the house.", "In and dry. Eat something.", "Gladly.")],
         {"farming": 4000, "cooking": 1500}, {"loaf": 10, "copper_coin": 400})
    tale("ast_antler", "The Old Antler", "ranger_corvin",
         "Something white and very large walks the Silverwood. It has had two of my hounds. I won't ask you twice.",
         [kill("Bring down Vael, the Old Antler.", "old_antler", 1, "ranger_corvin", "South of the harbour, deep in the wood.", "I'd hoped to feel better about that. Take these; you earned them.", "I see.")],
         {"hunting": 6000, "archery": 5000}, {"yew_longbow": 1, "arrows": 200})

    # ------------------------------------------------ Thalmar: the city of Kharzum
    tale("thl_landfall", "The City That Has Not Chosen", "dockmaster_quell",
         "New boat, new face. The regent reads the manifests himself. Carry him this one.",
         [speak("Take the manifest to Regent Ormun at Kharzum, east along the road.", "regent_ormun",
                "Thank you. You are armed. Would you like to be useful?", "Yes.")],
         {"agility": 1200, "sailing": 1200}, {"copper_coin": 600})
    tale("thl_deserters", "Men Without a Legion", "regent_ormun",
         "Soldiers of the black banner took the hill road when their legion broke. They take from the delvers.",
         [kill("Defeat 8 Obsidian deserters.", "deserter", 8, "delver_brakka", "In the Redstone Hills, north of the city.", "Road's open. Tell Ormun some asked to surrender and I let them.", "I will."),
          choose("Tell the regent what should become of those who gave themselves up.", "regent_ormun", "Brakka has prisoners. What do we owe them?",
             ("A hearing, and work if they want it.", "work", "Slow, dear, and right. So be it.", {}),
             ("Passage home, and no welcome back.", "passage", "Cheaper. Their home may not want them. I will pay the fare.", {}))],
         {"attack": 6000, "defense": 5000}, {"mithralite_head": 1, "copper_coin": 900}, requires="thl_landfall")
    tale("thl_forge", "What Holds the Deep Forge", "regent_ormun",
         "The old forge under the Ashen Mountains has a warden that never heard its masters had gone.",
         [kill("Break the Forge Warden in the Ember Delving.", "forge_warden", 1, "delver_brakka", "North-east, under the mountains. Watch for the ring.", "Listen to that. Nothing. Best sound in years. Help yourself to the seam.", "I will.")],
         {"mining": 9000, "smithing": 8000, "strength": 6000}, {"adamantine_bar": 4, "mithralite_legs": 1}, requires="thl_deserters")
    tale("thl_deep", "The Drowned City", "diver_sennet",
         "My family's street is down there. Something sleeps in it and dreams that everyone should stay.",
         [kill("Kill the Deep Mouth in the Drowned Vaults.", "deep_mouth", 1, "diver_sennet", "West of the diving place. It calls the drowned.", "They have stopped calling. I can go down and close their doors.", "Go gently.")],
         {"attack": 10000, "vitality": 9000, "archaeology": 6000}, {"emeraldsteel_longsword": 1, "copper_coin": 1800}, requires="thl_forge")
    tale("thl_king", "The Dry King", "speaker_nahra",
         "He dammed every channel so that nothing would change again, and sits under the sand admiring it. A current cannot be argued with and neither can he.",
         [kill("Overthrow the Dry King in the Dry Catacombs.", "dry_king", 1, "speaker_nahra", "Far south-east. He changes what he wards against.", "It runs. Listen: through his hall, out under the door.", "I hear it."),
          choose("Say who should keep the water now.", "speaker_nahra", "Somebody will try. Who?",
             ("The city, by turns, with no one keeper.", "turns", "Messy and quarrelsome. Exactly.", {}),
             ("The regent, until the city can.", "regent", "Then write down when 'until' ends. We have seen it not end.", {}))],
         {"attack": 16000, "defense": 14000, "vitality": 12000}, {"emeraldsteel_body": 1, "trident_of_currents": 1}, requires=["thl_deep", "current_rite"])
    tale("current_rite", "Three Dry Wells", "speaker_nahra",
         "Three wells were capped by the priesthood. Open them, carry something to whoever is thirsty, and then tell me whose the water was.",
         [visit("Open the three capped wells: Reedmarsh, the Redstone Hills and Deepwell.", ["well_mark_1", "well_mark_2", "well_mark_3"], "speaker_nahra",
                "North-west, north and south of the city.", "Running. Now the sharing.", "What shall I bring?"),
          bring("Bring Nahra 6 sunfruit.", {"sunfruit": 6}, "speaker_nahra", "The Coral Terraces grow them.", "They will be gone by evening. So: whose was the water?", "Let me think."),
          choose("Answer Nahra.", "speaker_nahra", "Whose was it?",
             ("It was passing through. Nobody's.", "passing", "So are we. The shrine is open to you.", {}),
             ("Everyone's who was thirsty.", "thirsty", "Then you will be busy. The shrine is open to you.", {}))],
         {"herbalism": 5000, "farming": 4000, "agility": 3000}, {"current_cloak": 1})
    tale("thl_ore", "Stone for the Sea Wall", "dockmaster_quell",
         "The sea wall is older than the regent and leakier. Mithralite bars would do it.",
         [bring("Bring Quell 5 mithralite bars.", {"mithralite_bar": 5}, "dockmaster_quell", "Mine it in the Redstone Hills or below the mountains.", "That'll hold past me.", "Good.")],
         {"mining": 6000, "smithing": 6000}, {"copper_coin": 2500})
    tale("thl_tyrant", "The Mud Tyrant", "delver_brakka",
         "My cousin went into the Mire Caves for moonwort. Came out without the moonwort and one boot.",
         [kill("Kill Grath, the Mud Tyrant, in the Mire Caves.", "mud_tyrant", 1, "delver_brakka", "North-west, in Reedmarsh.", "She'll want the boot back. Never mind. Here.", "Thank you.")],
         {"attack": 7000, "herbalism": 3000}, {"healing_draught": 8, "copper_coin": 1200})

    # ---------------------------------------------------------- and the sea is written back
    everything = set()
    for isle in AT:
        everything |= land[isle]
    planks = jetties
    paths = set(planks)
    for isle in AT:
        paths |= roads[isle] & everything
        # where a road meets a lake, it is carried over
        paths |= roads[isle]
    world["paths"] += _rows(paths)
    wet -= everything
    wet -= planks
    world["water"] = _rows(wet)

def sky_and_sea_items(g):
    """The two things only these lands give."""
    g["item"]("circlet_of_the_sky", "Circlet of the Open Sky", "helm", "#c8d0ff", 0, slot="head", defence=26, accuracy=10, devotion_bonus=5, req={"defense": 60}, quest=True)
    g["item"]("trident_of_currents", "Trident of the Currents", "spear", "#30c8b8", 0, slot="weapon", style="melee", family="spear",
              power=62, accuracy=66, speed=4, damage="stab", two_handed=False, req={"attack": 70}, quest=True)
