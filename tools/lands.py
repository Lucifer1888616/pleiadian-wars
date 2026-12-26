"""The eastern and southern lands, their castles, caves, dungeons and halls, and
what lives in them. Called by build_data.py before the regions are joined up."""
import random
from sea import _rows

def interiors(g):
    """Makers of indoor and underground maps, and of the ways into them."""
    area, put, station, M = (g[k] for k in ("area", "put", "station", "M"))

    def inside(mid, name, size, rooms, halls, floor, wall, sky, prop, seed, style="brick", **kw):
        ground = {(x, y) for rx, ry, w, h in rooms + halls for x in range(rx, rx + w) for y in range(ry, ry + h)}
        rim = {(x + dx, y + dy) for x, y in ground for dx in (-1, 0, 1) for dy in (-1, 0, 1)} - ground
        m = area(mid, name, size, [0, 0], floor, wall, wall, sky, prop, "#8a8478", seed, 0, haven=True, wall_style=style,
                 islands=_rows(ground | rim), **kw)
        m["walls"] = _rows(rim)
        return m

    def door(outer, at, mid, inner_at, key, name, model, color="#d8b13c"):
        """A way in at `at` of an outdoor region, and the way back out."""
        station(key, name, model, color, "Enter", dest=mid, arrive=[inner_at[0], inner_at[1] - 1], require={})
        put(M[outer], key, [at])
        station(key + "_out", "Way out", "doorway" if model == "doorway" else "cave_exit", color, "Leave", dest=outer, arrive=[at[0], at[1] + 1], require={})
        put(M[mid], key + "_out", [inner_at])
        M[mid]["spawn"] = [inner_at[0], inner_at[1] - 1]

    return inside, door

def open_lands(g):
    area, put, folk, build, station, foe, person, drop, coins, M, HELLO, SHOPS = (g[k] for k in
        ("area", "put", "folk", "build", "station", "foe", "person", "drop", "coins", "M", "HELLO", "SHOPS"))

    # ------------------------------------------------------------- creatures
    def beast(k, name, look, level, hp, hit, drops, aggro, skin, weak, style="melee", **kw):
        foe(k, name, look, level, hp, int(level * 0.8) + 1, int(level * 0.7) + 1, hit, style, drops, aggro=aggro,
            respawn=kw.pop("respawn", 30), colors={"skin": skin, "cloth": kw.pop("cloth", "#4a3a30")}, weak=weak, **kw)

    bones = drop("bone", 1)
    beast("giant_rat", "Giant rat", "rat", 4, 10, 2, [bones, coins(0.4, 1, 8)], 0, "#7a6a5a", "slash")
    beast("cave_bat", "Cave bat", "bat", 9, 16, 3, [coins(0.4, 3, 14), drop("feather", 0.3, 2, 6)], 3, "#4a3a5a", "stab")
    beast("wild_boar", "Wild boar", "boar", 12, 26, 4, [bones, drop("raw_beef", 1), drop("hide", 0.5)], 0, "#5a3a28", "stab")
    beast("brown_bear", "Brown bear", "bear", 24, 48, 7, [bones, drop("hide", 1, 1, 2), drop("raw_venison", 0.6)], 0, "#6a4426", "stab")
    beast("bandit", "Blackmoor bandit", "human", 18, 30, 5, [bones, coins(1, 8, 45), drop("iron_dagger", 0.06), drop("iron_head", 0.04), drop("bread", 0.2)],
          3, "#c89070", "slash", cloth="#5a3a2a", wears={"weapon": "iron_shortsword"})
    beast("bandit_archer", "Bandit archer", "human", 22, 30, 5, [bones, coins(1, 10, 50), drop("arrows", 0.6, 8, 24), drop("ash_shortbow", 0.05)],
          4, "#b88060", "crush", style="archery", cloth="#3a4a2a", wears={"weapon": "ash_shortbow"})
    beast("swamp_adder", "Fen adder", "serpent", 26, 34, 6, [drop("hide", 0.8), coins(0.4, 10, 30), drop("river_herb", 0.4)], 2, "#4a6a2a", "slash", scale=0.6, venom=12)
    beast("bog_lurker", "Bog lurker", "troll", 32, 60, 8, [bones, drop("river_herb", 0.6, 1, 3), coins(0.7, 20, 80), drop("steel_body", 0.02)],
          0, "#4a6a48", "crush", cloth="#2a3a24", scale=0.9)
    beast("cave_spider", "Cave spider", "spider", 28, 40, 6, [coins(0.6, 15, 55), drop("flax", 0.5, 1, 3)], 3, "#2a2430", "slash", venom=12)
    beast("barrow_wight", "Barrow wight", "skeleton", 40, 66, 9, [bones, coins(1, 40, 130), drop("relic", 0.06), drop("steel_head", 0.05), drop("sigil_stone", 0.4, 6, 18)],
          4, "#a8b8a0", "crush", wears={"weapon": "steel_longsword", "body": "steel_body"})
    beast("rock_golem", "Rock golem", "troll", 45, 90, 10, [drop("mithralite_ore", 0.6, 1, 2), drop("adamantine_ore", 0.15), coins(0.6, 40, 120)],
          0, "#8a8478", "crush", cloth="#5a564e", scale=1.1)
    beast("castle_sentry", "Black sentry", "knight", 55, 84, 12, [bones, coins(1, 90, 260), drop("mithralite_longsword", 0.03), drop("mithralite_shield", 0.03)],
          4, "#3a3a44", "crush", cloth="#1a1a22", wears={"head": "steel_head", "body": "steel_body", "legs": "steel_legs", "weapon": "steel_longsword", "shield": "steel_shield"})
    # three who are harder than their followers
    beast("bandit_captain", "Red Hark, bandit captain", "human", 34, 90, 8, [bones, coins(1, 150, 400), drop("steel_longsword", 0.3), drop("steel_shield", 0.2)],
          5, "#c08a68", "slash", cloth="#8a2a22", boss=True, scale=1.15, respawn=150, slam={"every": 10, "delay": 3, "damage": 11},
          wears={"weapon": "steel_longsword", "body": "iron_body"})
    beast("brood_mother", "The Brood Mother", "spider", 48, 150, 10, [coins(1, 250, 600), drop("mithralite_body", 0.12), drop("flax", 1, 5, 12)],
          5, "#4a1a2a", "slash", boss=True, scale=1.9, respawn=200, venom=16, summon={"type": "cave_spider", "count": 2, "at": [70, 35]},
          slam={"every": 11, "delay": 3, "damage": 13, "warn": "rears up. Move!"})
    beast("crypt_lord", "The Lord Under Eastwold", "skeleton", 58, 190, 11, [bones, coins(1, 400, 900), drop("adamantine_body", 0.08), drop("adamantine_shield", 0.1), drop("relic", 0.5)],
          5, "#d8d0b0", "crush", boss=True, scale=1.35, respawn=220, slam={"every": 10, "delay": 3, "damage": 15, "shape": "ring", "warn": "lifts both arms. Close in, or far off!"},
          summon={"type": "barrow_wight", "count": 2, "at": [50]}, wears={"head": "adamantine_head", "body": "adamantine_body", "weapon": "adamantine_longsword"})

    # ------------------------------------------------------------- outdoors
    def region(mid, name, size, ground, edge, sky, prop, prop_color, seed, scatter, **kw):
        m = area(mid, name, size, [size[0] // 2, size[1] // 2], ground, "#a89068", edge, sky, prop, prop_color, seed, scatter, **kw)
        m["paths"] = [[0, size[1] // 2 - 1, size[0], 3], [size[0] // 2 - 1, 0, 3, size[1]]]
        return m

    def grove(m, kind, x, y, cols, rows, step=3):
        put(m, kind, [(x + i * step, y + j * step) for i in range(cols) for j in range(rows)])

    def stronghold(m, x, y, w, h):
        """A curtain wall with a tower at each corner and a gate to the south."""
        gate = x + w // 2 - 2
        m["walls"] += [[x, y, w, 1], [x, y, 1, h], [x + w - 1, y, 1, h], [x, y + h - 1, gate - x, 1], [gate + 5, y + h - 1, x + w - gate - 5, 1]]
        build(m, "tower", [(x - 1, y - 1), (x + w - 1, y - 1), (x - 1, y + h - 1), (x + w - 1, y + h - 1)])

    ew = region("eastwold", "Eastwold Forest", [64, 68], ["#4a7a38", "#427032", "#528440"], "#2a4a24", "#a8c8d8", "pine", "#2a5a30", 401, 150)
    grove(ew, "oak_tree", 6, 6, 6, 4); grove(ew, "yew_tree", 40, 8, 4, 3, 4); grove(ew, "game_trail", 8, 46, 3, 2, 6)
    put(ew, "beast_den", [(44, 44), (52, 50)]); put(ew, "bank", [(26, 30)]); put(ew, "range", [(38, 30)])
    folk(ew, "wild_boar", [(10, 24), (16, 27), (8, 38), (22, 52), (50, 28), (56, 38)])
    folk(ew, "brown_bear", [(48, 56), (56, 62), (40, 60), (12, 62)])
    build(ew, "ruin_house", [(44, 24)])

    dd = region("downs", "The Deepdelve Hills", [64, 62], ["#8a8468", "#7e785e", "#968f72"], "#5a5440", "#c0c8d0", "rock", "#8a8478", 409, 60)
    for n, (tid, x, y) in enumerate([("bronze", 6, 6), ("iron", 6, 18), ("steel", 40, 6), ("silversteel", 40, 18), ("mithralite", 6, 46), ("adamantine", 46, 46)]):
        grove(dd, f"{tid}_rock", x, y, 4 if n < 4 else 3, 3 if n < 3 else 2, 3)
    put(dd, "furnace", [(26, 26), (28, 26)]); put(dd, "anvil", [(36, 26), (38, 26)]); put(dd, "bank", [(26, 36)])
    folk(dd, "goblin", [(22, 10), (24, 16), (20, 52), (38, 52), (56, 26)])

    mf = region("marrowfen", "Marrowfen", [64, 64], ["#5a6a40", "#505e38", "#647448"], "#34402a", "#a8b8a0", "dead_tree", "#4a4a30", 419, 70)
    mf["water"] = [[6, 6, 14, 6], [8, 12, 10, 3], [42, 8, 12, 9], [8, 46, 16, 8], [44, 48, 10, 7], [22, 18, 5, 6]]
    grove(mf, "herb_patch", 26, 40, 3, 3, 2); grove(mf, "trout_water", 7, 45, 5, 1, 3); grove(mf, "sturgeon_water", 43, 47, 3, 1, 3)
    put(mf, "cauldron", [(36, 26), (38, 26)]); put(mf, "bank", [(26, 26)])
    folk(mf, "swamp_adder", [(24, 10), (42, 30), (12, 22), (52, 22), (20, 58), (38, 56)])
    folk(mf, "bog_lurker", [(56, 40), (6, 38), (50, 60), (16, 40)])

    gm = region("goldmere", "Goldmere Fields", [80, 60], ["#8aa848", "#c8b858", "#7a9a40"], "#5a6a30", "#b8d8f0", "oak", "#4a8a3a", 421, 40)
    for y in (8, 12, 16, 20):
        put(gm, "barley_field", [(x, y) for x in range(8, 30, 2)])
        put(gm, "flax_field", [(x, y) for x in range(48, 70, 2)])
    build(gm, "house", [(10, 34), (18, 34)]); build(gm, "well", [(24, 40)]); build(gm, "fence", [(x, 45) for x in range(46, 72)])
    put(gm, "range", [(30, 34), (32, 34)]); put(gm, "loom", [(46, 34), (48, 34)]); put(gm, "bank", [(34, 24)]); put(gm, "workbench", [(46, 24)])
    folk(gm, "cow", [(50, 50), (55, 52), (60, 49), (66, 53), (70, 48)])
    folk(gm, "sheep", [(8, 50), (13, 53), (18, 49), (24, 52)])
    folk(gm, "chicken", [(12, 40), (16, 42), (20, 39), (28, 44)])

    bm = region("blackmoor", "Blackmoor", [70, 62], ["#6a6448", "#5e5840", "#767050"], "#3a3628", "#a8a8b8", "dead_tree", "#4a3a2c", 431, 90, level=16)
    stronghold(bm, 20, 6, 30, 20)
    build(bm, "tent", [(10, 40), (16, 46), (52, 40), (58, 46)]); build(bm, "banner_black", [(31, 26), (39, 26)])
    put(bm, "locked_coffer", [(24, 10), (44, 10), (24, 20)])
    folk(bm, "bandit", [(12, 44), (18, 40), (54, 44), (60, 40), (28, 14), (45, 18), (30, 22)])
    folk(bm, "bandit_archer", [(26, 24), (44, 24), (14, 52), (56, 52)])

    hc = region("highcrown", "Highcrown", [70, 62], ["#62924a", "#588642", "#6c9e52"], "#38582c", "#a8ccf0", "oak", "#3f8a3a", 433, 50)
    stronghold(hc, 18, 6, 34, 24)
    build(hc, "banner_emerald", [(31, 30), (39, 30), (28, 10), (42, 10)]); build(hc, "house", [(10, 44), (60, 44)]); build(hc, "well", [(22, 26)])
    put(hc, "bank", [(46, 24)]); put(hc, "range", [(22, 12)]); put(hc, "balance_beam", [(56, 12), (58, 16), (60, 20), (58, 24)])
    folk(hc, "emerald_knight", [(30, 33), (40, 33)])

    # -------------------------------------------------- caves, halls, depths
    inside, door = interiors(g)

    mine = inside("delve_mine", "Deepdelve Mine", [56, 56], [(22, 44, 12, 9), (6, 26, 16, 14), (34, 28, 16, 12), (8, 4, 14, 14), (30, 4, 20, 16)],
        [(26, 34, 4, 10), (22, 32, 12, 4), (12, 18, 4, 8), (40, 20, 4, 8), (22, 8, 8, 4)],
        ["#6a5e50", "#605446", "#74685a"], "#5a4e42", "#16100c", "rock", 441, style="rock")
    put(mine, "iron_rock", [(7, 27), (9, 27), (11, 27), (7, 38), (9, 38)]); put(mine, "steel_rock", [(36, 29), (39, 29), (42, 29), (48, 34), (48, 37)])
    put(mine, "silversteel_rock", [(9, 5), (12, 5), (15, 5), (9, 16)]); put(mine, "mithralite_rock", [(32, 5), (35, 5), (38, 5), (48, 10)])
    put(mine, "adamantine_rock", [(46, 5), (48, 5), (48, 17)]); put(mine, "bank", [(23, 45)]); put(mine, "furnace", [(32, 45)])
    folk(mine, "cave_bat", [(14, 32), (18, 36), (40, 34), (44, 36), (28, 36)])
    folk(mine, "rock_golem", [(34, 16), (42, 14), (14, 10)])

    glow = inside("glowcave", "Glowmoss Cavern", [56, 56], [(22, 44, 12, 9), (6, 28, 18, 12), (32, 26, 18, 14), (16, 4, 24, 16)],
        [(26, 34, 4, 10), (22, 32, 12, 4), (26, 18, 4, 16)],
        ["#3a5a58", "#345250", "#426462"], "#2e4644", "#081416", "crystal", 443, style="rock")
    put(glow, "herb_patch", [(8, 30), (11, 30), (8, 37), (11, 37), (14, 34)]); put(glow, "resonance_bloom", [(47, 28), (47, 37), (44, 33), (19, 6), (36, 6)])
    put(glow, "trout_water", [(34, 28), (37, 28), (40, 28)]); put(glow, "bank", [(23, 45)])
    folk(glow, "cave_spider", [(14, 32), (20, 36), (38, 34), (42, 36), (22, 14), (34, 14)])
    folk(glow, "brood_mother", [(28, 9)])

    crypt = inside("sunken_crypt", "The Sunken Crypt", [48, 64], [(18, 52, 12, 9), (8, 36, 32, 10), (6, 20, 12, 10), (30, 20, 12, 10), (12, 3, 24, 12)],
        [(22, 46, 4, 6), (10, 30, 4, 6), (34, 30, 4, 6), (18, 22, 12, 4), (22, 15, 4, 7)],
        ["#4a4854", "#42404c", "#54525e"], "#5a5866", "#0a0910", "bones", 449)
    build(crypt, "column", [(x, y) for x in (13, 20, 27, 34) for y in (38, 43)]); build(crypt, "tomb", [(8, 22), (40, 22), (8, 27), (40, 27)])
    put(crypt, "locked_coffer", [(13, 4), (34, 4)]); put(crypt, "old_ruin", [(16, 45), (31, 45)])
    folk(crypt, "skeleton", [(12, 40), (18, 41), (30, 40), (36, 41)])
    folk(crypt, "barrow_wight", [(12, 25), (36, 25), (16, 12), (32, 12)])
    folk(crypt, "crypt_lord", [(24, 7)])

    hold = inside("bandit_hold", "Blackmoor Keep", [44, 48], [(12, 34, 20, 11), (6, 18, 14, 12), (24, 18, 14, 12), (10, 3, 24, 11)],
        [(20, 28, 4, 6), (18, 22, 8, 4), (20, 13, 4, 9)],
        ["#6a5438", "#604c32", "#745c40"], "#6a625a", "#120e0a", "crate", 457)
    build(hold, "column", [(x, y) for x in (15, 28) for y in (36, 42)]); build(hold, "banner_black", [(14, 4), (29, 4)])
    put(hold, "locked_coffer", [(11, 5), (32, 5), (7, 19), (36, 19)]); put(hold, "range", [(8, 28)])
    folk(hold, "bandit", [(15, 37), (30, 35), (9, 23), (15, 25), (28, 23)])
    folk(hold, "bandit_archer", [(33, 26), (14, 9), (30, 9)])
    folk(hold, "bandit_captain", [(22, 6)])

    keep = inside("highcrown_keep", "Highcrown Great Hall", [44, 40], [(8, 6, 28, 30)], [],
        ["#6a4448", "#724a4e", "#623e42"], "#a8a298", "#181410", "crate", 461)
    build(keep, "column", [(x, y) for x in (13, 30) for y in (11, 17, 23, 29)]); build(keep, "throne", [(21, 8)])
    build(keep, "banner_emerald", [(18, 8), (25, 8)]); build(keep, "banner_sapphire", [(12, 8), (31, 8)])
    put(keep, "bank", [(10, 32)]); put(keep, "range", [(33, 32)])
    folk(keep, "emerald_knight", [(17, 14), (26, 14)])

    hall = inside("artificers_hall", "The Artificers' Hall", [40, 36], [(5, 5, 30, 26)], [],
        ["#8a6a44", "#7e603c", "#96744c"], "#9a8a70", "#181410", "crate", 463)
    put(hall, "furnace", [(8, 7), (11, 7), (14, 7)]); put(hall, "anvil", [(8, 11), (11, 11), (14, 11)])
    put(hall, "range", [(24, 7), (27, 7), (30, 7)]); put(hall, "cauldron", [(24, 11), (27, 11), (30, 11)])
    put(hall, "loom", [(8, 20), (11, 20)]); put(hall, "workbench", [(27, 20), (30, 20)]); put(hall, "bank", [(19, 7), (20, 7)])
    put(hall, "altar", [(8, 27)]); put(hall, "balance_beam", [(30, 27)])

    sewer = inside("undercity", "Under Aurelheim", [52, 44], [(20, 32, 12, 9), (5, 20, 14, 12), (32, 20, 14, 12), (16, 4, 20, 10)],
        [(24, 24, 4, 8), (19, 24, 13, 4), (10, 9, 4, 11), (13, 7, 3, 4), (38, 9, 4, 11), (36, 7, 3, 4)],
        ["#56584a", "#4e5042", "#606254"], "#6a6a5a", "#0c0e0a", "bones", 467)
    put(sewer, "trout_water", [(6, 22), (6, 25)]); put(sewer, "locked_coffer", [(44, 21)]); put(sewer, "bank", [(21, 33)])
    folk(sewer, "giant_rat", [(10, 24), (14, 28), (8, 29), (36, 24), (40, 28), (43, 26), (20, 8), (28, 9), (33, 7)])

    door("downs", (32, 14), "delve_mine", (28, 52), "mine_mouth", "Deepdelve Mine", "cave_mouth")
    door("marrowfen", (32, 8), "glowcave", (28, 52), "glow_mouth", "Glowmoss Cavern", "cave_mouth", "#5fd8b8")
    door("eastwold", (20, 40), "sunken_crypt", (24, 60), "crypt_stair", "Stair to the Sunken Crypt", "cave_mouth", "#9a8ac8")
    door("blackmoor", (35, 10), "bandit_hold", (22, 44), "hold_door", "Door of Blackmoor Keep", "doorway", "#8a2a22")
    door("highcrown", (35, 10), "highcrown_keep", (21, 35), "keep_door", "Door of the Great Hall", "doorway")
    door("goldmere", (40, 24), "artificers_hall", (19, 30), "hall_door", "Door of the Artificers' Hall", "doorway", "#c8884a")
    door("aurelheim", (33, 36), "undercity", (26, 40), "sewer_grate", "Grate to the undercity", "cave_mouth", "#8a9a70")

    # ------------------------------------------------------------- people
    person("armourer_hode", "Hode, castle armourer", skin="#b88a68", cloth="#4a4a52", hair="#8a8478", beard="#8a8478",
           wears={"body": "steel_body", "legs": "steel_legs"})
    person("warden_ashby", "Ashby, forest warden", cloth="#3a5a2a", hair="#3a2618", wears={"weapon": "yew_longbow"})
    person("foreman_dun", "Dun, mine foreman", skin="#a06a48", cloth="#6a5a48", hair="#2a2a30", beard="#2a2a30")
    person("farmer_tibb", "Goodwife Tibb", cloth="#8a7a3a", hair="#c87a38", apron="#e0d8c0")
    folk(keep, "armourer_hode", [(10, 10)]); folk(ew, "warden_ashby", [(29, 36)]); folk(dd, "foreman_dun", [(36, 36)]); folk(gm, "farmer_tibb", [(26, 34)])
    HELLO.update({
        "armourer_hode": "Full helm, platebody, legs and a kite to hide behind. Try it on in your head first.",
        "warden_ashby": "Boar by the paths, bear past the stream. The crypt stair I leave alone.",
        "foreman_dun": "Soft ore by the road, good ore underground, best ore where the golems sit.",
        "farmer_tibb": "Barley on the left, flax on the right, and shut the gate on your way.",
    })
    g["SHOP_LINE"].update({"armourer_hode": "Show me the armoury.", "warden_ashby": "What do you sell?", "foreman_dun": "I need supplies."})
    SHOPS["armourer_hode"] = dict(name="Highcrown armoury", stock=[f"{t}_{part}" for t in ("bronze", "iron", "steel")
        for part in ("head", "body", "legs", "shield", "longsword", "scimitar") ] + ["mithralite_head", "mithralite_shield"])
    SHOPS["warden_ashby"] = dict(name="Warden's stores", stock=["arrows", "ash_shortbow", "oak_shortbow", "hatchet", "bread"])
    SHOPS["foreman_dun"] = dict(name="Delvers' stores", stock=["pickaxe", "bread", "healing_draught"])
