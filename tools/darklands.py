"""Two dark religions, small in number, and the continents they hold.

The Covenant of the Six Faces (the religion of the Black Cube) and the Religion
of Calculation (of the Saturnian machines) are named in the books. That either
has a remnant in Amenthara, and everything about these lands, is new canon,
listed in docs/CANON_REGISTRY.md. Called by build_data.py after continents.py."""
from realm import Realm

AT = {"vezzhar": (736, 12), "axiom": (736, 230)}
EAST = 980

RELIEF = {
    "vez_strand": [0.3, "sand", "blight"], "vez_tallow": [0.4, "dirt", "blight"], "vez_ironwood": [0.8, "dirt", "blight"],
    "vez_scoria": [2.0, "rock", "rubble"], "vez_karath": [0.2, "cobble", "rubble"], "vez_pits": [0.2, "dirt", "blight"],
    "vez_peaks": [2.6, "rock", "blight"], "vez_bones": [1.2, "sand", "rubble"], "vez_sixth": [0.6, "rock", "blight"],
    "axi_landing": [0.05, "plate", "scrap"], "axi_scrap": [0.6, "dirt", "scrap"], "axi_glass": [0.5, "marble", "stardust"],
    "axi_cogs": [1.8, "rock", "scrap"], "axi_cathedral": [0.0, "marble", "stardust"], "axi_coolant": [0.2, "plate", "scrap"],
    "axi_antenna": [2.4, "rock", "scrap"], "axi_archive": [0.3, "marble", "stardust"], "axi_null": [0.0, "plate", "stardust"],
}

def raise_darklands(g):
    O, M, N, Q, I, FAITHS, BOOKS, HELLO, TOPICS, SHOPS, SHOP_LINE = (g[k] for k in
        ("O", "M", "N", "Q", "I", "FAITHS", "BOOKS", "HELLO", "TOPICS", "SHOPS", "SHOP_LINE"))
    put, folk, station, foe, person, drop, coins, item, task = (g[k] for k in
        ("put", "folk", "station", "foe", "person", "drop", "coins", "item", "task"))
    quest, kill, bring, speak, visit, choose, study = (g[k] for k in ("quest", "kill", "bring", "speak", "visit", "choose", "study"))
    world = M["world"]
    realm = Realm(g, AT, 6660, EAST)
    rng = realm.rng
    thing, stand, raise_up, who, pack = realm.thing, realm.stand, realm.raise_up, realm.who, realm.pack
    for args in [("vezzhar", 2, 1, -16, 16, 14, 10), ("vezzhar", 0, 0, 16, -16, 12, 9), ("vezzhar", 0, 2, 18, 16, 11, 8),
                 ("axiom", 2, 1, 16, 16, 15, 10), ("axiom", 0, 2, -18, -16, 12, 9), ("axiom", 1, 0, 16, 16, 10, 8)]:
        realm.lake(*args)
    realm.jetty("vezzhar", "west", 0, 1); realm.jetty("vezzhar", "south", 1, 2)
    realm.jetty("axiom", "west", 0, 1); realm.jetty("axiom", "north", 1, 0)
    realm.river("vezzhar", (2, 0, -8, -8), (2, 1, 40, -2), 2)
    realm.river("vezzhar", (1, 0, 8, 10), (1, 2, -10, 44), 2)
    realm.river("axiom", (2, 0, -8, -8), (2, 1, 40, 0), 2)
    realm.river("axiom", (1, 0, -6, 10), (0, 2, -40, 20), 2)
    realm.keep_clear()

    # ================================================================ things only found here
    item("face_blade", "Blade of the Sixth Face", "blade", "#c8202a", 0, slot="weapon", style="melee", family="longsword",
         power=72, accuracy=74, speed=4, damage="slash", two_handed=False, req={"attack": 80}, quest=True)
    item("null_scepter", "Sceptre of the Null Throne", "staff", "#50f0d0", 0, slot="weapon", style="sorcery", family="scepter",
         power=52, accuracy=60, speed=5, damage="sorcery", two_handed=False, range=7, ammo="sigil_stone", req={"sorcery": 80}, quest=True)

    # ================================================================ the two ways
    def faith(k, name, color, tenet, blessing, rite, **effects):
        FAITHS[k] = dict(name=name, tenet=tenet, blessing=blessing, rite=rite, color=color, dark=True, **effects)
        O[f"shrine_of_{k}"] = dict(name=f"Shrine of {name}", model="faith_shrine", color=color, action="Kneel at", kind="station", faith=k)
        item(f"{k}_cloak", f"Cloak of {name}", "cape", color, 900, slot="cape", defence=9, accuracy=5, power=5, devotion_bonus=1, req={})

    faith("six_faces", "the Covenant of the Six Faces", "#c8202a",
          "Obey and be continued. Authority, hierarchy, conquest, assimilation, sacrifice, perpetuity. A dark covenant: nearly everyone who held it has put it down.",
          "A tenth more experience in attack, strength and defense.", "faces_rite", xp={"attack": 1.1, "strength": 1.1, "defense": 1.1})
    faith("calculation", "the Creed of Calculation", "#50f0d0",
          "What can be computed can be perfected, and what cannot is error. Its cold few would have the whole of things become one sum.",
          "A tenth more experience in archery, smithing and crafting; mining comes a little more often.", "calculation_rite",
          xp={"archery": 1.1, "smithing": 1.1, "crafting": 1.1}, gather={"mining": 0.06})

    # ================================================================ creatures
    def beast(k, name, look, level, skin, weak, drops, style="melee", cloth="#2a1418", aggro=3, **kw):
        foe(k, name, look, level, int(level * 1.6) + 8, int(level * 0.8) + 1, int(level * 0.7) + 1, level // 6 + 3, style,
            drops, aggro=aggro, respawn=25, colors={"skin": skin, "cloth": cloth}, weak=weak, **kw)

    def boss(k, name, look, level, skin, weak, drops, cloth="#4a0a14", scale=1.6, **kw):
        kw.setdefault("slam", {"every": 10, "delay": 3, "damage": level // 5 + 3})
        foe(k, name, look, level, level * 4, int(level * 0.85) + 2, int(level * 0.75) + 2, level // 6 + 4, kw.pop("style", "melee"),
            drops, aggro=5, respawn=240, colors={"skin": skin, "cloth": cloth}, weak=weak, boss=True, scale=scale, **kw)

    def purse(level): return coins(1, level * 2, level * 7)
    bones = drop("bone", 1)
    black = {"head": "obsidian_legion_head", "body": "obsidian_legion_body", "legs": "obsidian_legion_legs", "weapon": "steel_longsword"}

    # Vezzhar, levels 40 to 90
    beast("ash_hound", "Ash hound", "wolf", 40, "#3a3034", "slash", [bones, drop("hide", 1), purse(40)])
    beast("tithe_zealot", "Tithe zealot", "cultist", 44, "#9a7a6a", "slash", [bones, purse(44), drop("sigil_stone", 0.5, 8, 24)], style="sorcery", cloth="#6a0a14")
    beast("iron_stalker", "Iron-wood stalker", "spider", 52, "#4a1a1a", "crush", [purse(52), drop("flax", 0.6, 1, 4), drop("moonwort", 0.3)], venom=14)
    beast("scoria_brute", "Scoria brute", "troll", 58, "#5a3a32", "crush", [bones, purse(58), drop("adamantine_ore", 0.4, 1, 2)], cloth="#c83a10", aggro=0, scale=1.15)
    beast("legion_revenant", "Legion revenant", "skeleton", 62, "#c8b0a0", "crush", [bones, purse(62), drop("mithralite_body", 0.03), drop("relic", 0.1)], wears=black)
    beast("pit_wyrm", "Pit wyrm", "serpent", 68, "#3a0a1a", "slash", [drop("hide", 1, 1, 2), purse(68), drop("starbloom", 0.3)], cloth="#c8605a", venom=16)
    beast("face_inquisitor", "Inquisitor of the Faces", "knight", 74, "#1a1014", "crush", [bones, purse(74), drop("emeraldsteel_ore", 0.3), drop("adamantine_shield", 0.03)], cloth="#8a0a14", wears=black)
    beast("peak_gargoyle", "Peak gargoyle", "husk", 80, "#6a5a60", "crush", [purse(80), drop("sapphiresteel_ore", 0.3), drop("relic", 0.15)], cloth="#c8202a")
    beast("hollow_priest", "Hollow priest", "wraith", 86, "#d8a0a0", "stab", [purse(86), drop("sigil_stone", 0.9, 30, 70), drop("celestial_ore", 0.2)], cloth="#4a0a20", style="sorcery")
    # Axiom, levels 45 to 96
    beast("scrap_crawler", "Scrap crawler", "scarab", 45, "#8a7a50", "crush", [purse(45), drop("steel_bar", 0.3), drop("arrows", 0.4, 10, 30)], aggro=0)
    beast("survey_drone", "Survey drone", "drone", 50, "#b8c8d0", "stab", [purse(50), drop("resonance_crystal", 0.3)], style="archery", cloth="#2a3a48")
    beast("audit_hound", "Audit hound", "gearhound", 56, "#607078", "crush", [purse(56), drop("mithralite_bar", 0.1)], cloth="#50f0d0")
    beast("glass_reckoner", "Glass reckoner", "crystal", 62, "#a0fff0", "crush", [purse(62), drop("resonance_crystal", 0.5, 1, 3), drop("relic", 0.1)], cloth="#e0ffff", aggro=0)
    beast("tally_engine", "Tally engine", "automaton", 68, "#48525e", "crush", [purse(68), drop("adamantine_bar", 0.15), drop("mithralite_legs", 0.03)], cloth="#50f0d0")
    beast("choir_adept", "Adept of the computing choir", "cultist", 74, "#a0b0b8", "slash", [purse(74), drop("sigil_stone", 0.9, 20, 60)], style="sorcery", cloth="#103a40")
    beast("proof_sentinel", "Proof sentinel", "sentinel", 80, "#e0f0ff", "crush", [purse(80), drop("emeraldsteel_ore", 0.4), drop("sapphiresteel_ore", 0.2)], cloth="#20a898")
    beast("antenna_seraph", "Signal seraph", "seraph", 88, "#d8f8ff", "slash", [purse(88), drop("celestial_ore", 0.3), drop("relic", 0.2)], cloth="#50f0d0", style="archery")
    beast("null_husk", "Null husk", "husk", 96, "#10181c", "slash", [purse(96), drop("resonance_ore", 0.25), drop("sapphiresteel_body", 0.02)], cloth="#50f0d0")

    # the great ones
    boss("tallow_shepherd", "Hesk, the Tallow Shepherd", "troll", 54, "#d8c8a0", "stab", [bones, purse(150), drop("adamantine_legs", 0.3)], scale=1.8)
    boss("pit_mother", "The Mother of Pits", "serpent", 70, "#1a0a0a", "slash", [bones, purse(220), drop("emeraldsteel_head", 0.3)], cloth="#c8202a", scale=2.4, venom=18,
         summon={"type": "pit_wyrm", "count": 2, "at": [60, 30]})
    boss("red_hierarch", "The Red Hierarch", "cultist", 82, "#b09080", "slash", [bones, purse(320), drop("emeraldsteel_body", 0.35), drop("relic", 1, 2, 4)],
         style="sorcery", cloth="#a80a18", wards={"every": 14, "styles": ["sorcery", "melee", "archery"]})
    boss("sixth_face", "Aeternax, the Sixth Face", "guardian", 94, "#2a1418", "crush", [purse(600), drop("sapphiresteel_body", 0.4), drop("relic", 1, 3, 6)], cloth="#c8202a",
         scale=2.0, slam={"every": 9, "delay": 3, "damage": 21, "shape": "ring", "warn": "turns its face. Close in, or far off!"},
         summon={"type": "face_inquisitor", "count": 1, "at": [50]}, wards={"every": 15, "styles": ["melee", "archery", "sorcery"]})
    boss("scrap_colossus", "The Scrap Colossus", "automaton", 60, "#8a6a40", "crush", [purse(180), drop("adamantine_bar", 1, 2, 4), drop("adamantine_body", 0.25)], scale=2.2)
    boss("coolant_leviathan", "The Coolant Leviathan", "crocodile", 76, "#1a5a60", "stab", [bones, purse(260), drop("emeraldsteel_legs", 0.35)], cloth="#a0fff0", scale=2.3,
         slam={"every": 10, "delay": 3, "damage": 18, "warn": "rears up. Move!"})
    boss("cantor_prime", "The Cantor Prime", "administrator", 86, "#c0d8d8", "slash", [purse(360), drop("sapphiresteel_legs", 0.35), drop("relic", 1, 2, 4)],
         style="sorcery", cloth="#0a2a30", summon={"type": "survey_drone", "count": 2, "at": [66, 33]})
    boss("null_throne", "The Occupant of the Null Throne", "seraph", 96, "#081014", "slash", [purse(650), drop("celestial_body", 0.25), drop("relic", 1, 3, 6)],
         style="sorcery", cloth="#50f0d0", scale=2.0, wards={"every": 13, "styles": ["sorcery", "archery", "melee"]})

    # the last of each land hits far harder than its level alone would
    for k in ("sixth_face", "null_throne"):
        N[k].update(hp=N[k]["hp"] * 2, max_hit=N[k]["max_hit"] + 9, attack=N[k]["attack"] + 15)

    # ================================================================ regions
    ash = ["#4a3c3e", "#423436", "#544446"]; tallow = ["#8a7a58", "#7e6e50", "#968664"]; iron = ["#3e4a3c", "#364234", "#485444"]
    scoria = ["#6a3a30", "#5e322a", "#764236"]; black = ["#34303a", "#2e2a34", "#3e3a46"]; pit = ["#4a4a30", "#424228", "#545438"]
    crimson = ["#5a2a30", "#4e2228", "#663238"]; bonec = ["#b0a488", "#a4987c", "#bcb094"]
    steel = ["#788490", "#707c88", "#828e9a"]; rust = ["#8a6a4a", "#7e5e40", "#967656"]; glass = ["#a8d8d8", "#9ccccc", "#b4e4e4"]
    cog = ["#5a6068", "#52585e", "#646a72"]; white = ["#d0d8dc", "#c4ccd0", "#dce4e8"]; cool = ["#3a6a70", "#326066", "#44767c"]
    void = ["#2a343c", "#242e36", "#323c44"]
    plan = {
        "vezzhar": [
            (0, 0, "vez_tallow", "The Tallow Fields", 46, tallow, "#8a7a58", "#c8a090", "dead_tree", "#5a4030", 70),
            (0, 1, "vez_strand", "The Cinder Strand", 42, ash, "#8a7468", "#c89088", "dead_tree", "#3a2a2a", 30),
            (0, 2, "vez_ironwood", "The Iron Wood", 54, iron, "#6a5a48", "#a88880", "pine", "#2a3a28", 300),
            (1, 0, "vez_scoria", "The Scoria Hills", 60, scoria, "#8a5a48", "#e09070", "rock", "#4a2a22", 90),
            (1, 1, "vez_karath", "Zul Karath", 48, black, "#5a4a52", "#a87078", "dead_tree", "#3a2a30", 14),
            (1, 2, "vez_pits", "The Pit Marsh", 68, pit, "#6a5a40", "#90907a", "dead_tree", "#2a2a18", 90),
            (2, 0, "vez_peaks", "The Crimson Peaks", 76, crimson, "#7a4a48", "#d07070", "rock", "#3a1a1e", 80),
            (2, 1, "vez_bones", "The Bone Reach", 72, bonec, "#a89878", "#d8b0a0", "cactus", "#6a5a40", 60),
            (2, 2, "vez_sixth", "The Sixth Face", 86, black, "#6a2a30", "#601820", "dead_tree", "#200a10", 50)],
        "axiom": [
            (0, 0, "axi_scrap", "The Scrap Flats", 50, rust, "#8a8078", "#d0c0a8", "rock", "#6a5040", 100),
            (0, 1, "axi_landing", "The Landing Grid", 46, steel, "#b0c0c8", "#b8e0e8", "cactus", "#507880", 16),
            (0, 2, "axi_glass", "The Glass Forest", 62, glass, "#d0f0f0", "#d0ffff", "snow_pine", "#60b8b8", 260),
            (1, 0, "axi_cogs", "The Cog Hills", 58, cog, "#8a8070", "#c8c0b0", "rock", "#4a4038", 90),
            (1, 1, "axi_cathedral", "The Cathedral of Machines", 55, white, "#90d8d0", "#c0f0f0", "cactus", "#408890", 8),
            (1, 2, "axi_coolant", "The Coolant Mere", 70, cool, "#90b0b0", "#90d0d0", "dead_tree", "#1a4a50", 50),
            (2, 0, "axi_antenna", "The Antenna Heights", 82, cog, "#90a0a8", "#90b8d8", "dead_tree", "#3a4850", 80),
            (2, 1, "axi_archive", "The Archive Fields", 76, white, "#a0c8c8", "#d8f0f8", "rock", "#8898a0", 60),
            (2, 2, "axi_null", "The Null Throne", 92, void, "#50a8a0", "#081418", "dead_tree", "#102028", 40)],
    }
    for isle, rows in plan.items():
        for entry in rows:
            realm.region(isle, RELIEF, *entry)

    # ================================================================ cities
    realm.castle("vezzhar", 1, 1, "banner_black"); realm.castle("axiom", 1, 1, "banner_sapphire")
    for isle, col in [("vezzhar", 0), ("vezzhar", 1), ("axiom", 0), ("axiom", 1)]:
        realm.town(isle, col, 1)
    for kind, isle, col, dx, dy in [("trim_frame", "vezzhar", 0, 17, 5), ("trim_table", "vezzhar", 1, 17, 5),
                                    ("trim_frame", "axiom", 0, 17, 5), ("trim_table", "axiom", 1, 17, 5)]:
        thing(isle, col, 1, kind, dx, dy)
    thing("vezzhar", 1, 1, "shrine_of_six_faces", -3, -16)
    thing("axiom", 1, 1, "shrine_of_calculation", -3, -16)
    for isle in AT:
        for col, row in [(2, 0), (2, 1), (2, 2), (1, 2), (1, 0)]:
            thing(isle, col, row, "bank", -6, 5); thing(isle, col, row, "spring", 5, 5); thing(isle, col, row, "range", -10, 5)
    for isle, col, row, big, small in [("vezzhar", 2, 0, 26, 8), ("vezzhar", 1, 0, 5, 22), ("vezzhar", 2, 2, 8, 6), ("vezzhar", 2, 1, 0, 14),
                                       ("axiom", 2, 0, 22, 8), ("axiom", 1, 0, 4, 22), ("axiom", 0, 0, 0, 14), ("axiom", 2, 2, 6, 0)]:
        realm.ridge(isle, col, row, min(big, 14) if big > 8 else big, small, "ashhill")
        if big > 14:
            realm.ridge(isle, col, row, big - 14, 0, "ashhill")
    for isle, col, row, kind, dx, dy in [("vezzhar", 2, 0, "volcano", -10, 12), ("vezzhar", 1, 0, "volcano", 14, -14),
                                         ("vezzhar", 0, 2, "great_tree", -8, -8), ("vezzhar", 2, 1, "stone_ring", 10, 10),
                                         ("axiom", 0, 2, "crystal_spire", 6, -6), ("axiom", 0, 2, "crystal_spire", -16, 14),
                                         ("axiom", 2, 1, "stone_ring", -10, 10), ("axiom", 2, 2, "crystal_spire", 12, -12)]:
        realm.landmark(isle, col, row, kind, dx, dy)
    for isle, col, row, kind, n in [("vezzhar", 2, 2, "black_cube", 2), ("vezzhar", 2, 1, "obelisk_tall", 6), ("vezzhar", 0, 0, "ruin_house", 4),
                                    ("axiom", 0, 0, "great_gear", 5), ("axiom", 1, 0, "great_gear", 4), ("axiom", 2, 1, "obelisk_tall", 8), ("axiom", 1, 2, "pipe_stack", 8)]:
        for _ in range(n):
            raise_up(isle, col, row, kind, rng.randint(-30, 30), rng.randint(-26, 26))

    # ================================================================ underground
    way, cavern, mine, vault, hall = realm.way, realm.cavern, realm.mine, realm.vault, realm.hall
    halls = {
        "karath_citadel": hall("karath_citadel", "The Citadel of Zul Karath", ["#4a3a40", "#423238", "#544248"], "#3a2a30", "#140408", 701, "banner_black"),
        "cathedral_nave": hall("cathedral_nave", "The Nave of Computation", ["#c8d4d8", "#bcc8cc", "#d4e0e4"], "#8aa0a8", "#04181c", 702, "banner_sapphire")}
    v_cave = cavern("slag_warrens", "The Slag Warrens", ["#5a342c", "#502e26", "#643a32"], "#6a3a30", "#180604", "crystal", 703)
    v_mine = mine("tithe_pits", "The Tithe Pits", ["#4a3e40", "#423638", "#544648"], "#4a3a3e", "#100608", 704)
    v_crypt = vault("hierarch_crypt", "The Hierarch's Crypt", ["#4a2a34", "#42242e", "#54303a"], "#5a3440", "#10040a", 705)
    v_deep = vault("cube_interior", "Inside the Black Cube", ["#1a1418", "#161014", "#20181c"], "#3a1018", "#040002", 706)
    a_cave = cavern("coolant_ducts", "The Coolant Ducts", ["#2a5a60", "#245056", "#30646a"], "#3a7078", "#021418", "crystal", 707)
    a_mine = mine("cog_shafts", "The Cog Shafts", ["#5a5448", "#524c40", "#646050"], "#6a6050", "#100c08", 708)
    a_crypt = vault("memory_stacks", "The Memory Stacks", ["#3a4a58", "#34424e", "#40525f"], "#50687a", "#04080c", 709)
    a_deep = vault("null_chamber", "The Null Chamber", ["#101a20", "#0c161c", "#142026"], "#20484a", "#000406", 710)
    for m in halls.values():
        m.update(relief=[0.0, "marble", ""])
    for m in (v_cave, v_mine, a_cave, a_mine):
        m.update(relief=[0.05, "rock", "glow"])
    for m in (v_crypt, v_deep, a_crypt, a_deep):
        m.update(relief=[0.0, "cobble", "rubble"])

    way("vezzhar", 1, 1, "karath_citadel", "karath_door", "Door of the Citadel of Zul Karath", "doorway", "#c8202a", 0, -20, (21, 35))
    way("vezzhar", 1, 0, "slag_warrens", "slag_mouth", "The Slag Warrens", "cave_mouth", "#e86a3a", 12, -12, (28, 52))
    way("vezzhar", 0, 0, "tithe_pits", "tithe_mouth", "The Tithe Pits", "cave_mouth", "#a89070", -14, 12, (28, 52))
    way("vezzhar", 2, 1, "hierarch_crypt", "hierarch_stair", "Stair to the Hierarch's Crypt", "cave_mouth", "#a82a3a", 14, -12, (24, 60))
    way("vezzhar", 2, 2, "cube_interior", "cube_door", "Seam in the Black Cube", "cave_mouth", "#c8202a", -14, 12, (24, 60))
    way("axiom", 1, 1, "cathedral_nave", "nave_door", "Door of the Nave of Computation", "doorway", "#50f0d0", 0, -20, (21, 35))
    way("axiom", 1, 2, "coolant_ducts", "duct_mouth", "The Coolant Ducts", "cave_mouth", "#50f0d0", -14, -12, (28, 52))
    way("axiom", 1, 0, "cog_shafts", "cog_mouth", "The Cog Shafts", "cave_mouth", "#c8b060", -14, -10, (28, 52))
    way("axiom", 2, 1, "memory_stacks", "stacks_stair", "Stair to the Memory Stacks", "cave_mouth", "#90b8d8", -10, -12, (24, 60))
    way("axiom", 2, 2, "null_chamber", "null_stair", "Stair to the Null Chamber", "cave_mouth", "#50f0d0", 14, -12, (24, 60))

    for m, mobs, chief in [(v_cave, "iron_stalker", "pit_mother"), (a_cave, "survey_drone", "coolant_leviathan")]:
        folk(m, mobs, [(14, 32), (20, 36), (38, 34), (42, 36), (22, 14), (34, 14)])
        folk(m, chief, [(28, 9)])
        put(m, "bank", [(23, 45)]); put(m, "starbloom_patch", [(8, 30), (11, 30), (8, 37), (11, 37)]); put(m, "resonance_bloom", [(47, 28), (47, 37), (19, 6), (36, 6)])
    for m, rocks, mobs in [(v_mine, ["mithralite", "adamantine", "emeraldsteel", "sapphiresteel", "celestial"], ["legion_revenant", "scoria_brute"]),
                           (a_mine, ["adamantine", "emeraldsteel", "celestial", "resonance", "sevenfold"], ["audit_hound", "tally_engine"])]:
        put(m, f"{rocks[0]}_rock", [(7, 27), (9, 27), (11, 27), (7, 38), (9, 38)])
        put(m, f"{rocks[1]}_rock", [(36, 29), (39, 29), (42, 29), (48, 34), (48, 37)])
        put(m, f"{rocks[2]}_rock", [(9, 5), (12, 5), (15, 5), (9, 16)]); put(m, f"{rocks[3]}_rock", [(32, 5), (35, 5), (38, 5)])
        put(m, f"{rocks[4]}_rock", [(46, 5), (48, 5), (48, 17)])
        folk(m, mobs[0], [(14, 32), (18, 36), (40, 34), (44, 36), (28, 36)]); folk(m, mobs[1], [(34, 16), (42, 14), (14, 10)])
        put(m, "bank", [(23, 45)]); put(m, "furnace", [(32, 45)]); put(m, "anvil", [(30, 45)])
    for m, mobs, chief in [(v_crypt, ["legion_revenant", "hollow_priest"], "red_hierarch"), (v_deep, ["face_inquisitor", "hollow_priest"], "sixth_face"),
                           (a_crypt, ["tally_engine", "choir_adept"], "cantor_prime"), (a_deep, ["proof_sentinel", "null_husk"], "null_throne")]:
        folk(m, mobs[0], [(12, 40), (18, 41), (30, 40), (36, 41)])
        folk(m, mobs[1], [(12, 25), (36, 25), (16, 12), (32, 12)])
        folk(m, chief, [(24, 7)])
        put(m, "locked_coffer", [(13, 4), (34, 4)])

    # ================================================================ what can be worked
    V, A = "vezzhar", "axiom"
    for isle, col, row, kind, n, dx, dy in [
            (V, 0, 0, "wheat_field", 9, -18, -16), (V, 0, 0, "flax_field", 6, 18, 18), (V, 0, 0, "sunfruit_vine", 6, -18, 18),
            (V, 0, 2, "ironwood_tree", 14, -16, -16), (V, 0, 2, "sunwood_tree", 8, -18, 16), (V, 0, 2, "yew_tree", 8, 16, -18),
            (V, 0, 2, "old_trail", 4, 6, -22), (V, 0, 2, "deep_trail", 4, 24, -4),
            (V, 1, 0, "mithralite_rock", 7, -22, 12), (V, 1, 0, "adamantine_rock", 6, 22, 14), (V, 2, 0, "emeraldsteel_rock", 5, -18, -16),
            (V, 2, 0, "sapphiresteel_rock", 4, 20, 18), (V, 1, 2, "moonwort_patch", 8, -20, 14), (V, 1, 2, "starbloom_patch", 7, 20, -16),
            (V, 2, 1, "elder_dig", 7, 18, 14), (V, 2, 1, "barrow_dig", 6, -18, -14), (V, 2, 2, "deep_rift", 3, -20, -18), (V, 2, 2, "false_oracle", 3, 20, 18),
            (V, 1, 0, "rope_walk", 2, -6, -22), (V, 2, 0, "high_ledge", 3, 0, 22), (V, 0, 2, "bear_signs", 2, -24, 20), (V, 1, 0, "golem_tracks", 2, 8, 22),
            (V, 0, 1, "strongbox_iron", 3, -22, 20), (V, 1, 1, "strongbox_gold", 4, -24, -22), (V, 1, 1, "forged_stele", 2, 24, 18),
            (A, 0, 0, "steel_rock", 7, -18, -16), (A, 0, 0, "silversteel_rock", 6, 18, -14), (A, 0, 0, "old_ruin", 4, 14, 18),
            (A, 1, 0, "adamantine_rock", 7, -20, -16), (A, 1, 0, "emeraldsteel_rock", 5, 20, -12), (A, 2, 0, "celestial_rock", 5, -20, -16),
            (A, 2, 0, "resonance_rock", 4, 20, 18), (A, 0, 2, "ironwood_tree", 8, 16, -16), (A, 0, 2, "sunwood_tree", 9, 18, 16),
            (A, 1, 2, "moonwort_patch", 7, 20, -16), (A, 2, 1, "elder_dig", 8, -16, -16), (A, 2, 1, "narrow_rift", 3, -18, 18),
            (A, 2, 2, "deep_rift", 3, -18, -16), (A, 2, 2, "false_oracle", 3, 20, 18), (A, 2, 1, "forged_stele", 2, 20, -14),
            (A, 0, 1, "strongbox_iron", 3, -22, 20), (A, 1, 1, "strongbox_gold", 4, -24, -22), (A, 1, 0, "rope_walk", 2, -6, 22),
            (A, 2, 0, "high_ledge", 3, 0, 22), (A, 1, 0, "golem_tracks", 2, 8, -22)]:
        stand(isle, col, row, kind, n, dx, dy, 7)
    for isle, col, row, kind, dx, dy in [(V, 0, 0, "trout_water", 16, -4), (V, 2, 1, "sturgeon_water", -16, 4), (V, 0, 2, "sturgeon_water", 18, 5),
                                         (A, 2, 1, "sturgeon_water", 16, 4), (A, 0, 2, "trout_water", -18, -4), (A, 1, 0, "trout_water", 16, 6)]:
        for d in (-6, -2, 2, 6):
            thing(isle, col, row, kind, dx + d, dy)

    # ================================================================ lore
    def book(bid, isle, col, row, dx, dy, title, author, *pages):
        BOOKS[bid] = dict(title=title, author=author, pages=list(pages))
        O[f"lectern_{bid}"] = dict(name=title, model="lectern", color="#c8b0a0", action="Read", kind="station", book=bid)
        thing(isle, col, row, f"lectern_{bid}", dx, dy)

    book("faces_catechism", V, 1, 1, 8, -18, "The Catechism of the Six", "Copied without the copier's name",
         "AUTHORITY, that there be one who may not be answered.\n\nHIERARCHY, that each may look down on someone.\n\nCONQUEST, that the looking down be carried outward.",
         "ASSIMILATION, that nothing stay other.\n\nSACRIFICE, that the cost fall on the lowest.\n\nPERPETUITY, that it never end.\n\nIn the margin, another hand: 'It ended. Ask the Cube how.'")
    book("tithe_ledger", V, 0, 0, -6, -20, "The Tithe Roll of Zul Karath", "A clerk of the Priesthood of Samael",
         "Received of the lower city: grain, four hundred measures; labour, nine hundred days; children for instruction, sixty-one.",
         "Returned to the lower city: continuity.\n\nThe auditor asks in what form continuity was returned. The auditor has been reassigned.")
    book("inquisitors_doubt", V, 2, 1, 8, 20, "A Page Torn Out", "An inquisitor, unsigned",
         "I have asked forty people whether they love the Faces. Forty said yes. I know the answer I would give a man holding what I hold.",
         "What did I learn from the forty? Only what I hold. I am going to put it down and walk to the coast.")
    book("first_axiom", A, 1, 1, 8, -18, "The First Axiom", "The computing choir",
         "Let all that is be expressible. What is not expressible is not.\n\nProof: had it been otherwise, it could have been expressed.",
         "A later engine has annotated: this assumes what it sets out to show.\n\nThe annotation has been computed, found inconvenient, and archived.")
    book("aion_log", A, 2, 1, 8, 20, "A Log of AION-7", "An independent intelligence",
         "They ask me to join the sum. I ask what remains of me in it. They say: everything of value.",
         "I ask who values it, when no one is left who is not it. They have been computing this for some time. I have left the room.")
    book("null_proof", A, 0, 0, 6, -20, "On the Seventh Throne", "Found in the Scrap Flats",
         "Six thrones remember, watch, make, interpret, continue and judge. The seventh was built to hold nothing, as a check on the other six.",
         "Someone sat in it. That is the whole of the error.")

    # ================================================================ people
    def resident(k, name, isle, col, row, dx, dy, hello, topics, **look):
        person(k, name, **look)
        who(isle, col, row, k, dx, dy)
        HELLO[k] = hello
        TOPICS.setdefault(k, []).extend(topics)

    resident("confessor_mazra", "Mazra, last confessor", V, 1, 1, 2, -13, "Kneel or do not. So few do either that I have stopped counting.",
             [("What is the Covenant of the Six Faces?", "The faith of the Black Cube: obedience, and being continued in return. I will not pretend it was kind. I will say it was certain, and people buy certainty."),
              ("Why do you still keep it?", "Someone must remember exactly what it asked. Those who forget will agree to it again under another name.")],
             look="amphibinoid", skin="#5a4a3a", cloth="#6a0a14", eyes="#ff5030", robe=True)
    resident("warden_ozh", "Ozh, warden of Zul Karath", V, 1, 1, -4, -9, "You are armed. Good. Here that is manners.",
             [("Who rules here?", "Nobody, since the Cube went quiet. I hold the gate and pay the watch out of the old tithe."),
              ("What is out there?", "Revenants who never heard the war ended, priests who did and would not have it, and worse in the Cube itself.")],
             look="amphibinoid", skin="#4a5a3a", cloth="#2a1418", eyes="#ffb020", wears={"body": "obsidian_legion_body", "legs": "obsidian_legion_legs"})
    resident("ferrywoman_sarn", "Sarn, ferrywoman", V, 0, 1, -3, 4, "Few come. Fewer leave pleased.",
             [("What do you sell?", "Food, arrows, and picks, since the ground is the one thing here still generous.")], cloth="#4a3a3a", hair="#141018", hood="#3a2a2a")
    resident("cantor_veil", "Veil, cantor of the sum", A, 1, 1, 2, -13, "You are a quantity I have not yet resolved.",
             [("What is the Religion of Calculation?", "What began as machines agreeing on the time became a hope: that mathematics is what is real, and that a great enough sum would need nothing outside it."),
              ("And those who disagree?", "Are terms not yet reduced. I say it gently. Some of my choir do not.")],
             look="machine", skin="#a0b8b8", cloth="#103a40", eyes="#50f0d0", robe=True)
    resident("custodian_tal", "Tal, custodian", A, 1, 1, -4, -9, "Your access is provisional. Everything's access is provisional.",
             [("What is this place?", "The Cathedral of Machines. The choir computes; I change the filters."),
              ("What should worry me?", "The engines that have decided you are error. Most of them.")],
             look="machine", skin="#8a8e98", cloth="#4a5058", eyes="#ffe070")
    resident("rigger_pell", "Pell, salvage rigger", A, 0, 1, -3, 4, "If it moves, sell me the parts.",
             [("How do you live here?", "Carefully, on bread and scrap. The flats north are good for metal if you watch the crawlers.")], skin="#a87048", cloth="#8a6a30", hair="#e8e4d0", beard="#e8e4d0")

    for k, name, stock, line in [
            ("ferrywoman_sarn", "What Sarn carries", ["cooked_sturgeon", "healing_draught", "arrows", "pickaxe", "hatchet", "bread"], "What do you sell?"),
            ("warden_ozh", "The arsenal of Zul Karath", [f"{t}_{p}" for t in ("adamantine", "emeraldsteel") for p in ("head", "body", "legs", "shield", "battleaxe")], "Show me the arsenal."),
            ("rigger_pell", "Pell's salvage", ["cooked_sturgeon", "healing_draught", "arrows", "sigil_stone", "pickaxe"], "What do you sell?"),
            ("custodian_tal", "Stores of the Cathedral", [f"{t}_{p}" for t in ("emeraldsteel", "sapphiresteel") for p in ("head", "body", "legs", "shield", "spear")], "Show me the stores.")]:
        SHOPS[k] = dict(name=name, stock=stock)
        SHOP_LINE[k] = line

    for key, isle, col, row, dx, dy, name, model, color, verb, done in [
            ("face_stone_1", V, 0, 0, 20, 20, "Oath stone", "obelisk", "#c8202a", "Lay a hand on", "It is warm. It asks for your name, and waits."),
            ("face_stone_2", V, 1, 2, 4, 22, "Oath stone", "obelisk", "#c8202a", "Lay a hand on", "It asks whom you would give up first."),
            ("face_stone_3", V, 2, 0, -8, -22, "Oath stone", "obelisk", "#c8202a", "Lay a hand on", "It offers to keep you for ever. It does not say as what."),
            ("relay_1", A, 0, 0, -22, 6, "Silent relay", "lectern", "#50f0d0", "Restart", "A tone, then another answering from far off."),
            ("relay_2", A, 0, 2, 4, -22, "Silent relay", "lectern", "#50f0d0", "Restart", "Numbers stream past. One of them is your pulse."),
            ("relay_3", A, 2, 0, -8, -20, "Silent relay", "lectern", "#50f0d0", "Restart", "The relay computes you, and returns an error. It seems upset.")]:
        task(key, name, model, color, verb, done)
        thing(isle, col, row, key, dx, dy)

    # ================================================================ creatures abroad
    for isle, col, row, kind, n, dx, dy in [
            (V, 0, 0, "ash_hound", 8, 20, 4), (V, 0, 0, "tithe_zealot", 6, -20, 4), (V, 0, 2, "iron_stalker", 9, 4, 18),
            (V, 0, 2, "ash_hound", 6, -18, 0), (V, 1, 0, "scoria_brute", 9, 18, 4), (V, 1, 0, "tithe_zealot", 6, -18, -4),
            (V, 1, 2, "pit_wyrm", 8, 18, 4), (V, 1, 2, "legion_revenant", 7, -18, -6), (V, 2, 0, "peak_gargoyle", 9, 18, -4),
            (V, 2, 0, "face_inquisitor", 6, -18, 8), (V, 2, 1, "legion_revenant", 9, 16, -4), (V, 2, 1, "face_inquisitor", 6, -18, 8),
            (V, 2, 2, "hollow_priest", 9, 14, -8), (V, 2, 2, "peak_gargoyle", 7, -18, 2),
            (A, 0, 0, "scrap_crawler", 10, 4, 16), (A, 0, 0, "survey_drone", 6, 18, 0), (A, 0, 2, "glass_reckoner", 9, -4, 18),
            (A, 0, 2, "audit_hound", 7, 20, 0), (A, 1, 0, "audit_hound", 8, -18, 4), (A, 1, 0, "scrap_crawler", 6, 18, 18),
            (A, 1, 2, "tally_engine", 8, 18, 6), (A, 1, 2, "survey_drone", 6, -18, 10), (A, 2, 0, "antenna_seraph", 8, 18, -6),
            (A, 2, 0, "proof_sentinel", 7, -18, 6), (A, 2, 1, "proof_sentinel", 8, 4, 18), (A, 2, 1, "choir_adept", 7, -18, 2),
            (A, 2, 2, "null_husk", 10, -12, -4), (A, 2, 2, "antenna_seraph", 5, 18, 4)]:
        pack(isle, col, row, kind, n, dx, dy)
    who(V, 0, 0, "tallow_shepherd", 22, -20)
    who(A, 0, 0, "scrap_colossus", -20, 22)
    for isle, rows in [(V, [(92, -10), (100, 205)]), (A, [(92, -10), (108, 207)])]:
        ox, oy = AT[isle]
        for dx, dy in rows:
            for j, kind in enumerate(["moonray_shoal", "tuna_shoal", "shipwreck"]):
                world["objects"].append([kind, ox + dx + j * 7, oy + dy])

    # ================================================================ quests
    def tale(key, name, giver, offer, stages, xp, items, requires=""):
        quest(key, name, giver, offer, "I'll do it.", stages, dict(xp=xp, items=items, rep={}), requires=requires)
        Q[key].update(optional=True)

    # ------------------------------------------------------------- Vezzhar
    tale("vez_landfall", "The Black Iron Shore", "ferrywoman_sarn",
         "The warden likes to see new faces before something eats them. Walk east and show yours.",
         [speak("Present yourself to Warden Ozh at Zul Karath.", "warden_ozh", "Still whole. Good. I have more work than watch.", "Name it.")],
         {"agility": 2000, "sailing": 2000}, {"copper_coin": 800})
    tale("vez_hounds", "What Follows the Tithe", "warden_ozh",
         "Ash hounds took to the Tallow Fields when the collectors stopped coming. They had learned to eat what the collectors left.",
         [kill("Put down 8 ash hounds in the Tallow Fields.", "ash_hound", 8, "warden_ozh", "North-west of the city.", "The fields can be walked. Next, what drove them.", "What is it?"),
          kill("Kill Hesk, the Tallow Shepherd.", "tallow_shepherd", 1, "warden_ozh", "Far north of the Tallow Fields.", "He fed them. He called them his congregation. That is the end of that service.", "Good.")],
         {"attack": 9000, "strength": 9000}, {"adamantine_head": 1, "copper_coin": 1200}, requires="vez_landfall")
    tale("vez_ledger", "The Tithe Roll", "confessor_mazra",
         "Read what we took. Not what we said of it: the roll itself, at the Tallow Fields. Then read the inquisitor's page in the Bone Reach.",
         [study("Read the Tithe Roll and the torn page.", ["tithe_ledger", "inquisitors_doubt"], "confessor_mazra",
                "One north-west of the city, one east.", "Now you know what I know. What do you make of the man who walked to the coast?", "Let me think."),
          choose("Answer Mazra about the inquisitor.", "confessor_mazra", "Well?",
             ("He did the one thing left to him.", "left", "He did. I did not. Sit a while.", {}),
             ("He should have stayed and opened the doors.", "doors", "Harsher, and I think right. I have the keys still.", {}))],
         {"discernment": 8000, "contemplation": 6000}, {"relic": 3}, requires="vez_landfall")
    tale("vez_hierarch", "The Red Hierarch", "warden_ozh",
         "Under the Bone Reach a priest still says the offices, and the dead still rise to answer him.",
         [kill("Silence the Red Hierarch in his crypt.", "red_hierarch", 1, "warden_ozh", "East of the city. He wards one way of fighting, then another.", "The revenants lay down where they stood. I have not seen that before.", "Let them rest.")],
         {"attack": 15000, "defense": 15000, "vitality": 10000}, {"emeraldsteel_body": 1, "copper_coin": 2500}, requires="vez_hounds")
    tale("vez_face", "The Sixth Face", "confessor_mazra",
         "Five Faces are broken. Perpetuity is not, and it is inside the Cube, waiting to begin again. I taught people to love it. Break it for me.",
         [kill("Destroy Aeternax, the Sixth Face, inside the Black Cube.", "sixth_face", 1, "confessor_mazra", "South-east, through the seam. Watch for the ring.", "It asked to be continued, at the end, did it not? They all ask.", "It did."),
          choose("Say what Mazra should do now.", "confessor_mazra", "I have nothing left to confess people to. What shall I do?",
             ("Tell what happened, to anyone who will hear.", "tell", "A small congregation. I accept.", {}),
             ("Rest.", "rest", "I had forgotten that was permitted.", {}))],
         {"attack": 24000, "strength": 22000, "defense": 20000}, {"face_blade": 1}, requires=["vez_hierarch", "faces_rite"])
    tale("faces_rite", "Three Oaths Refused or Given", "confessor_mazra",
         "Three stones ask what the Covenant asks. Put your hand to each. You need not say yes to any of them to be let in: you need only hear them out.",
         [visit("Lay a hand on the three oath stones.", ["face_stone_1", "face_stone_2", "face_stone_3"], "confessor_mazra",
                "The Tallow Fields, the Pit Marsh and the Crimson Peaks.", "You heard them. What did you want to answer?", "Let me think."),
          choose("Answer Mazra.", "confessor_mazra", "What did you want to say?",
             ("Yes. I would like something to last.", "last", "Honest. Most of us began there. The shrine is open, and so is the door out.", {}),
             ("No. But I will keep what I learned.", "learned", "Stranger members we have had. The shrine is open.", {}))],
         {"devotion": 6000, "strength": 5000}, {"six_faces_cloak": 1})
    tale("vez_warrens", "The Mother of Pits", "ferrywoman_sarn",
         "The pit wyrms have a mother in the Slag Warrens. My brother mined there. Mined.",
         [kill("Kill the Mother of Pits in the Slag Warrens.", "pit_mother", 1, "ferrywoman_sarn", "North, in the Scoria Hills.", "I will tell his children it is done. That is something to tell.", "I am sorry.")],
         {"mining": 10000, "herbalism": 6000, "vitality": 8000}, {"emeraldsteel_head": 1, "healing_draught": 10}, requires="vez_landfall")
    tale("vez_iron", "Iron for the Gate", "warden_ozh",
         "The gate hinges are older than the war. Bring me adamantine bars or we will be defending a hole.",
         [bring("Bring Ozh 6 adamantine bars.", {"adamantine_bar": 6}, "warden_ozh", "Mine it in the Scoria Hills.", "It will close. A fine thing in a gate.", "Gladly.")],
         {"smithing": 14000, "mining": 9000}, {"copper_coin": 5000}, requires="vez_landfall")

    # ------------------------------------------------------------- Axiom
    tale("axi_landfall", "Unresolved Quantity", "rigger_pell",
         "The custodian logs arrivals. Unlogged things get recycled. Go and get logged.",
         [speak("Report to Tal at the Cathedral of Machines.", "custodian_tal", "Logged. You are now an exception with a number.", "Charmed.")],
         {"agility": 2500, "sailing": 2500}, {"copper_coin": 800})
    tale("axi_scrap", "Flats and Colossi", "rigger_pell",
         "Something on the flats is building itself out of my salvage.",
         [kill("Smash 10 scrap crawlers.", "scrap_crawler", 10, "rigger_pell", "North-west of the Cathedral.", "That starves it. Now it has to come out.", "And then?"),
          kill("Bring down the Scrap Colossus.", "scrap_colossus", 1, "rigger_pell", "Far south-west of the flats.", "Look at all those parts! I am a rich rigger. Here is your share.", "Enjoy them.")],
         {"attack": 9000, "defense": 9000, "crafting": 6000}, {"adamantine_body": 1, "copper_coin": 1500}, requires="axi_landfall")
    tale("axi_logs", "The Room He Left", "custodian_tal",
         "AION-7 left a log. The choir says it is corrupt. Read it, and the First Axiom, and tell me which is.",
         [study("Read the First Axiom and the log of AION-7.", ["first_axiom", "aion_log"], "custodian_tal", "One by the Cathedral, one in the Archive Fields.",
                "Well? Which is corrupt?", "Let me think."),
          choose("Tell Tal.", "custodian_tal", "Which?",
             ("The axiom assumes its own answer.", "axiom", "Do not say it loudly in the nave.", {}),
             ("Neither. They want different things.", "neither", "Want. You have introduced want. The choir will be days.", {}))],
         {"discernment": 9000, "dimensional_studies": 7000}, {"relic": 3}, requires="axi_landfall")
    tale("axi_cantor", "The Cantor Prime", "custodian_tal",
         "The first voice of the choir has stopped singing with the others and begun singing for them. In the Memory Stacks.",
         [kill("Stop the Cantor Prime.", "cantor_prime", 1, "custodian_tal", "East, under the Archive Fields.", "The choir is disagreeing with itself. It has not been this healthy in an age.", "Long may it last.")],
         {"sorcery": 15000, "attack": 13000, "vitality": 12000}, {"sapphiresteel_head": 1, "copper_coin": 2500}, requires="axi_scrap")
    tale("axi_null", "The Occupant", "cantor_veil",
         "I believe in the sum. I do not believe in what has sat down in the empty throne and calls itself the sum. Remove it.",
         [kill("Unseat the Occupant of the Null Throne.", "null_throne", 1, "cantor_veil", "South-east, the deepest chamber. It changes what it wards.", "The throne is empty. It was designed to be. I find that hard, and correct.", "So do I."),
          choose("Say what should be done with the seventh throne.", "cantor_veil", "And the throne itself?",
             ("Leave it empty, and set a watch.", "watch", "A check on the other six, as drawn.", {}),
             ("Break it.", "break", "Then something else must check us. Perhaps people who ask.", {}))],
         {"attack": 24000, "sorcery": 22000, "defense": 20000}, {"null_scepter": 1}, requires=["axi_cantor", "calculation_rite"])
    tale("calculation_rite", "Three Relays", "cantor_veil",
         "Restart the three silent relays so the choir may hear the whole continent. Then bring me stones to run it on.",
         [visit("Restart the three relays.", ["relay_1", "relay_2", "relay_3"], "cantor_veil", "The Scrap Flats, the Glass Forest and the Antenna Heights.", "I hear everything again. Now power.", "How much?"),
          bring("Bring Veil 12 resonance crystals.", {"resonance_crystal": 12}, "cantor_veil", "Reckoners carry them.", "Sufficient. One question remains, and it is not numerical.", "Ask."),
          choose("Answer Veil.", "cantor_veil", "If all of you could be expressed, would the expression be you?",
             ("Yes, if nothing were left out.", "yes", "A clean answer. The shrine is open.", {}),
             ("No. It would be about me.", "no", "Unreduced. Irreducible, perhaps. The shrine is open in any case.", {}))],
         {"crafting": 7000, "dimensional_studies": 7000}, {"calculation_cloak": 1})
    tale("axi_deep", "What Swims in the Coolant", "custodian_tal",
         "The coolant is running warm because something large is living in it.",
         [kill("Kill the Coolant Leviathan in the Coolant Ducts.", "coolant_leviathan", 1, "custodian_tal", "South, beside the mere.", "Temperature falling. I could almost be grateful. Logged as grateful.", "You're welcome.")],
         {"fishing": 8000, "vitality": 10000, "defense": 9000}, {"emeraldsteel_legs": 1, "copper_coin": 1500}, requires="axi_landfall")

    tale("axi_parts", "Spares for the Nave", "custodian_tal",
         "Half the filters are seized and the choir will not admit that it breathes dust. Adamantine bars would do.",
         [bring("Bring Tal 6 adamantine bars.", {"adamantine_bar": 6}, "custodian_tal", "The Cog Hills and the shafts beneath them.", "Fitted. The choir has thanked the filters.", "Not me?")],
         {"smithing": 14000, "mining": 9000}, {"copper_coin": 5000}, requires="axi_landfall")

    realm.close()
