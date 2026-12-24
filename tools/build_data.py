#!/usr/bin/env python3
"""Writes data/*.json, the game's content. Edit this file, then run:

    python3 tools/build_data.py

Tiered equipment and quest dialogue are generated here so they stay consistent.
"""
import json, pathlib

OUT = pathlib.Path(__file__).resolve().parent.parent / "data"

# ------------------------------------------------------------------- skills
SKILLS = {
    "Combat": ["attack", "strength", "defense", "vitality", "archery", "sorcery", "devotion", "resonance"],
    "Gathering": ["mining", "woodcutting", "fishing", "hunting", "farming", "herbalism", "archaeology"],
    "Production": ["smithing", "crafting", "cooking", "alchemy", "fletching", "enchanting", "construction", "tailoring"],
    "Exploration": ["agility", "stealth", "navigation", "contemplation", "discernment", "beast_lore", "dimensional_studies"],
}
ALL_SKILLS = [s for group in SKILLS.values() for s in group]
def title(s): return s.replace("_", " ").title()

# -------------------------------------------------------------------- items
I = {}
def item(k, name, icon, color, value=1, **kw):
    I[k] = dict(name=name, icon=icon, color=color, value=value, **kw)

item("copper_coin", "Copper coin", "coin", "#c8884a", 1, stack=True)
item("arrows", "Ash arrows", "arrow", "#c9b48a", 2, stack=True)
item("sigil_stone", "Sigil stone", "shard", "#9df2d0", 3, stack=True)

# tools
item("pickaxe", "Bronze pickaxe", "pickaxe", "#c08a50", 12, tool=True)
item("hatchet", "Bronze hatchet", "axe", "#c08a50", 12, tool=True)
item("fishing_net", "Fishing net", "net", "#b9a77c", 6, tool=True)

# weapon families: power, accuracy, ticks per swing, damage type, two-handed
FAMILIES = {
    "dagger":      ("Dagger",      0.55, 0.9, 3, "stab",  False, 1),
    "shortsword":  ("Shortsword",  0.75, 1.0, 4, "stab",  False, 1),
    "longsword":   ("Longsword",   1.0,  1.0, 4, "slash", False, 2),
    "bastard":     ("Bastard sword", 1.2, 0.95, 5, "slash", False, 2),
    "greatsword":  ("Greatsword",  1.6,  0.9, 6, "slash", True, 3),
    "battleaxe":   ("Battleaxe",   1.45, 0.8, 5, "slash", True, 3),
    "warhammer":   ("Warhammer",   1.6,  0.75, 6, "crush", True, 3),
    "mace":        ("Mace",        0.9,  0.95, 4, "crush", False, 2),
    "spear":       ("Spear",       0.95, 1.1, 4, "stab",  False, 2),
    "halberd":     ("Halberd",     1.5,  0.95, 6, "slash", True, 3),
    "glaive":      ("Glaive",      1.3,  0.95, 5, "slash", True, 3),
    "scimitar":    ("Scimitar",    0.95, 1.1, 4, "slash", False, 2),
    "khopesh":     ("Khopesh",     1.05, 1.0, 4, "slash", False, 2),
}
# tier: id, metal, smithing level, colour, power, defence
TIERS = [
    ("bronze", "Bronze", 1, "#b9824a", 5, 3),
    ("iron", "Iron", 10, "#8a8f96", 9, 6),
    ("steel", "Steel", 20, "#b8c0c8", 14, 9),
    ("silversteel", "Silversteel", 30, "#dfe6ee", 19, 12),
    ("mithralite", "Mithralite", 40, "#7f9ff0", 25, 15),
    ("adamantine", "Adamantine", 50, "#5d8a70", 31, 19),
    ("emeraldsteel", "Emeraldsteel", 60, "#2fbf7a", 38, 23),
    ("sapphiresteel", "Sapphiresteel", 70, "#2f6fd8", 45, 27),
    ("celestial", "Celestial", 80, "#e8e2ff", 53, 32),
    ("resonance", "Divine Resonance", 90, "#7fe8ff", 62, 37),
    ("sevenfold", "Sevenfold Sacred", 99, "#ffe27a", 72, 44),
]
# slot: name, bars, defence share, icon
ARMOUR = {
    "head": ("Helm", 2, 1.0, "helm"), "body": ("Platebody", 5, 2.2, "body"),
    "legs": ("Platelegs", 3, 1.5, "legs"), "hands": ("Gauntlets", 1, 0.5, "gloves"),
    "feet": ("Sabatons", 1, 0.5, "boots"), "shield": ("Shield", 3, 1.6, "shield"),
}
ICON_FOR = {"dagger": "dagger", "shortsword": "blade", "longsword": "blade", "bastard": "blade", "greatsword": "blade",
    "battleaxe": "axe", "warhammer": "hammer", "mace": "hammer", "spear": "spear", "halberd": "spear", "glaive": "spear",
    "scimitar": "curve", "khopesh": "curve"}

recipes = {"furnace": [], "anvil": [], "range": [], "workbench": [], "loom": [], "cauldron": [], "altar": [], "site": []}
def recipe(station, name, skill, level, xp, inputs, output, qty=1, burn=False):
    recipes[station].append(dict(name=name, skill=skill, level=level, xp=xp, inputs=inputs, output=output, qty=qty, burn=burn))

for n, (tid, metal, lvl, color, power, defence) in enumerate(TIERS):
    value = int(10 * 1.75 ** n)
    item(f"{tid}_ore", f"{metal} ore", "ore", color, value // 2 + 2)
    item(f"{tid}_bar", f"{metal} bar", "bar", color, value + 4)
    recipe("furnace", f"{metal} bar", "smithing", lvl, 12 + n * 14, {f"{tid}_ore": 2}, f"{tid}_bar")
    for fid, (fname, pm, am, speed, dtype, two, bars) in FAMILIES.items():
        k = f"{tid}_{fid}"
        item(k, f"{metal} {fname.lower()}", ICON_FOR[fid], color, value * bars + 8, slot="weapon", style="melee",
             family=fid, power=round(power * pm) + 1, accuracy=round((power + 4) * am), speed=speed, damage=dtype,
             two_handed=two, req={"attack": min(lvl, 99)})
        recipe("anvil", I[k]["name"], "smithing", lvl, (25 + n * 30) * bars, {f"{tid}_bar": bars}, k)
    for slot, (aname, bars, share, icon) in ARMOUR.items():
        k = f"{tid}_{slot}"
        item(k, f"{metal} {aname.lower()}", icon, color, value * bars + 8, slot=slot, kind="plate",
             defence=round(defence * share), req={"defense": lvl})
        recipe("anvil", I[k]["name"], "smithing", lvl, (25 + n * 30) * bars, {f"{tid}_bar": bars}, k)

# bows and ranged
for tid, name, lvl, color, power, speed, fam in [("ash_shortbow", "Ash shortbow", 1, "#a8855a", 5, 3, "shortbow"),
        ("yew_longbow", "Yew longbow", 20, "#8a5a32", 17, 5, "longbow"), ("crossbow", "Watch crossbow", 30, "#6b5a48", 24, 5, "crossbow")]:
    item(tid, name, "bow", color, 30 + lvl * 8, slot="weapon", style="archery", family=fam, power=power, accuracy=power + 6,
         speed=speed, damage="pierce", two_handed=fam != "crossbow", range=7 if fam != "shortbow" else 5, ammo="arrows", req={"archery": lvl})
# staves and sceptres
item("ash_quarterstaff", "Ash quarterstaff", "staff", "#a8855a", 20, slot="weapon", style="melee", family="quarterstaff",
     power=5, accuracy=8, speed=4, damage="crush", two_handed=True, req={})
item("pilgrim_scepter", "Pilgrim's sceptre", "staff", "#9df2d0", 40, slot="weapon", style="sorcery", family="scepter",
     power=6, accuracy=10, speed=5, damage="sorcery", two_handed=False, range=6, ammo="sigil_stone", req={})

LEGENDARY = [
    ("emerald_judgment", "Emerald Judgment", "longsword", "#35d18a", 64, 99, "attack", 80),
    ("sapphire_wisdom", "Sapphire Wisdom", "khopesh", "#3f7fe8", 62, 99, "attack", 80),
    ("staff_seven_mysteries", "Staff of the Seven Mysteries", "scepter", "#7fe8b0", 60, 99, "sorcery", 80),
    ("blade_open_path", "Blade of the Open Path", "bastard", "#dff6ff", 40, 66, "attack", 40),
    ("river_khopesh", "Khopesh of the Sacred River", "khopesh", "#40c0c8", 34, 50, "attack", 35),
    ("radiant_hammer", "Hammer of the Radiant Guardian", "warhammer", "#ffe9a0", 66, 70, "attack", 60),
    ("bow_seven_stars", "Bow of the Seven Stars", "longbow", "#cfe0ff", 55, 90, "archery", 75),
    ("obsidian_dominion", "Obsidian Dominion", "greatsword", "#4a2440", 28, 30, "attack", 15),
    ("architect_spear", "Spear of the Forgotten Architect", "spear", "#d8d0b0", 48, 80, "attack", 65),
    ("regeneration_scepter", "Scepter of Divine Regeneration", "scepter", "#8dffb0", 45, 70, "sorcery", 60),
]
for k, name, fam, color, power, acc, skill, lvl in LEGENDARY:
    base = dict(slot="weapon", family=fam, power=power, accuracy=acc, req={skill: lvl}, legendary=True)
    if fam == "scepter":
        item(k, name, "staff", color, 9000, style="sorcery", speed=5, damage="sorcery", two_handed=False, range=7, ammo="sigil_stone", **base)
    elif fam == "longbow":
        item(k, name, "bow", color, 9000, style="archery", speed=5, damage="pierce", two_handed=True, range=8, ammo="arrows", **base)
    else:
        f = FAMILIES[fam]
        item(k, name, ICON_FOR[fam], color, 9000, style="melee", speed=f[3], damage=f[4], two_handed=f[5], **base)

# specialised armour sets: colour, trim, defence per piece base, level
SETS = [
    ("emerald_knight", "Emerald Knight", "#1f9a62", "#d8b13c", 14, 30),
    ("sapphire_guard", "Sapphire Royal Guard", "#2257b8", "#e0b83a", 14, 30),
    ("temple_guardian", "Temple Guardian", "#e9e4cf", "#1f9a62", 18, 45),
    ("prophetic", "Prophetic", "#1f8a5e", "#f0e8d0", 6, 20),
    ("radiant_path", "Radiant Path", "#eef2fa", "#59b8ff", 22, 55),
    ("obsidian_legion", "Obsidian Legion", "#1d171f", "#c8283a", 12, 25),
    ("mantid_chitin", "Mantid Chitin", "#cfd8b0", "#6fae8a", 16, 40),
    ("saturnian", "Saturnian Clockwork", "#3a3f4a", "#d8a83a", 24, 65),
    ("sevenfold_divine", "Sevenfold Divine", "#1fae74", "#ffe27a", 40, 90),
]
for sid, name, color, trim, base, lvl in SETS:
    cloth = sid == "prophetic"
    for slot, part, share in [("head", "hood" if cloth else "helm", 1.0), ("body", "vestments" if cloth else "cuirass", 2.2),
                              ("legs", "robe skirt" if cloth else "greaves", 1.5)]:
        extra = {"devotion_bonus": 4} if sid in ("prophetic", "temple_guardian", "sevenfold_divine") else {}
        item(f"{sid}_{slot}", f"{name} {part}", ARMOUR[slot][3], color, int(base * share * 30), slot=slot,
             kind="cloth" if cloth else "plate", trim=trim, defence=round(base * share), req={"defense": lvl}, **extra)

item("traveller_tunic", "Traveller's tunic", "body", "#8a6a48", 8, slot="body", kind="cloth", defence=2, req={})
item("traveller_hose", "Traveller's hose", "legs", "#5a4a38", 6, slot="legs", kind="cloth", defence=1, req={})
item("leather_gloves", "Leather gloves", "gloves", "#8a5a32", 14, slot="hands", kind="cloth", defence=1, req={})
item("leather_boots", "Leather boots", "boots", "#6b4428", 14, slot="feet", kind="cloth", defence=1, req={})
item("wool_cape", "Green wool cape", "cape", "#2f7a52", 30, slot="cape", defence=2, req={})
item("emerald_cape", "Cape of the Emerald Crown", "cape", "#14955c", 400, slot="cape", defence=5, req={})
item("sapphire_cape", "Cape of the Sapphire Crown", "cape", "#2257c8", 400, slot="cape", defence=5, req={})
item("seven_amulet", "Amulet of the Seven Arms", "amulet", "#f2c84a", 300, slot="neck", defence=2, accuracy=4, devotion_bonus=3, req={})
item("copper_ring", "Copper ring", "ring", "#c8884a", 25, slot="ring", defence=1, req={})
item("river_ring", "Ring of the Sacred River", "ring", "#40c0c8", 500, slot="ring", power=2, accuracy=3, req={})
for s in ALL_SKILLS:
    item(f"cape_{s}", f"{title(s)} mastery cape", "cape", "#%02x%02x%02x" % (80 + (ALL_SKILLS.index(s) * 53) % 170,
         60 + (ALL_SKILLS.index(s) * 97) % 180, 90 + (ALL_SKILLS.index(s) * 31) % 160), 9900, slot="cape", defence=9,
         devotion_bonus=2, req={s: 99}, mastery=s)

# materials, food and potions
item("oak_log", "Oak logs", "log", "#9a7444", 6)
item("yew_log", "Yew logs", "log", "#7a4a2a", 30)
item("raw_trout", "Raw river trout", "fish", "#8fb8c8", 6)
item("cooked_trout", "Cooked river trout", "fish", "#d99a5b", 12, heal=7)
item("raw_sturgeon", "Raw sturgeon", "fish", "#7f93a8", 30)
item("cooked_sturgeon", "Cooked sturgeon", "fish", "#c9784a", 55, heal=15)
item("burnt_food", "Charred remains", "food", "#3b332e", 0)
item("bread", "Barley bread", "food", "#d8b071", 8, heal=4)
item("barley", "Barley", "herb", "#e0c868", 3)
item("river_herb", "Rivermint", "herb", "#5fbf78", 7)
item("healing_draught", "Healing draught", "potion", "#e0506a", 40, heal=12)
item("hide", "Deer hide", "hide", "#b08a60", 10)
item("raw_venison", "Raw venison", "food", "#a8404a", 8)
item("venison", "Roast venison", "food", "#8a4a30", 16, heal=9)
item("flax", "Flax", "herb", "#b8c8e8", 3)
item("linen", "Linen", "hide", "#efe8d8", 9)
item("relic", "Old relic", "coin", "#b9f0e0", 90)
item("resonance_crystal", "Resonance crystal", "shard", "#7fd8ff", 18)
item("glyph_rubbing", "Glyph rubbing", "scroll", "#e8d8b0", 12)
item("bone", "Old bones", "bone", "#e0d8c0", 2)
item("emerald_seal", "Emerald royal seal", "scroll", "#35d18a", 1, quest=True)
item("sapphire_seal", "Sapphire royal seal", "scroll", "#3f7fe8", 1, quest=True)
item("knight_crest", "Black Knight's crest", "amulet", "#c8283a", 120)

recipe("range", "Cooked river trout", "cooking", 1, 30, {"raw_trout": 1}, "cooked_trout", burn=True)
recipe("range", "Barley bread", "cooking", 1, 20, {"barley": 2}, "bread")
recipe("range", "Roast venison", "cooking", 10, 55, {"raw_venison": 1}, "venison", burn=True)
recipe("range", "Cooked sturgeon", "cooking", 30, 110, {"raw_sturgeon": 1}, "cooked_sturgeon", burn=True)
recipe("workbench", "Ash arrows x20", "fletching", 1, 30, {"oak_log": 1}, "arrows", 20)
recipe("workbench", "Ash shortbow", "fletching", 5, 45, {"oak_log": 2}, "ash_shortbow")
recipe("workbench", "Yew longbow", "fletching", 25, 180, {"yew_log": 3}, "yew_longbow")
recipe("workbench", "Copper ring", "crafting", 1, 25, {"bronze_bar": 1}, "copper_ring")
recipe("workbench", "Leather gloves", "crafting", 3, 30, {"hide": 1}, "leather_gloves")
recipe("workbench", "Leather boots", "crafting", 6, 45, {"hide": 2}, "leather_boots")
recipe("workbench", "Ring of the Sacred River", "crafting", 35, 250, {"silversteel_bar": 2, "resonance_crystal": 2}, "river_ring")
recipe("loom", "Linen", "tailoring", 1, 18, {"flax": 2}, "linen")
recipe("loom", "Traveller's tunic", "tailoring", 5, 40, {"linen": 3}, "traveller_tunic")
recipe("loom", "Green wool cape", "tailoring", 10, 70, {"linen": 4, "river_herb": 1}, "wool_cape")
recipe("loom", "Prophetic hood", "tailoring", 20, 120, {"linen": 4, "river_herb": 3}, "prophetic_head")
recipe("cauldron", "Healing draught", "alchemy", 1, 35, {"river_herb": 2}, "healing_draught")
recipe("altar", "Sigil stones x15", "enchanting", 1, 30, {"resonance_crystal": 1}, "sigil_stone", 15)
recipe("altar", "Amulet of the Seven Arms", "enchanting", 20, 150, {"copper_ring": 1, "resonance_crystal": 3}, "seven_amulet")
recipe("site", "Raise a shrine stone", "construction", 1, 45, {"oak_log": 2, "bronze_bar": 1}, "glyph_rubbing")

# ---------------------------------------------------------------- resources
O = {}
def res(k, name, model, color, skill, level, xp, gives, verb, respawn=10, chance=0.55, tool="", **kw):
    O[k] = dict(name=name, model=model, color=color, skill=skill, level=level, xp=xp, gives=gives, action=verb,
                respawn=respawn, chance=chance, tool=tool, kind="resource", **kw)
for n, (tid, metal, lvl, color, *_) in enumerate(TIERS):
    res(f"{tid}_rock", f"{metal} vein", "rock", color, "mining", lvl, 22 + n * 24, f"{tid}_ore", "Mine", 8 + n * 3, max(0.25, 0.7 - n * 0.05), "pickaxe")
res("oak_tree", "Oak", "oak", "#3f8a42", "woodcutting", 1, 25, "oak_log", "Chop", 12, 0.6, "hatchet")
res("yew_tree", "Old yew", "yew", "#2c5a3a", "woodcutting", 20, 90, "yew_log", "Chop", 25, 0.35, "hatchet")
res("trout_water", "River pool", "pool", "#bff3ff", "fishing", 1, 24, "raw_trout", "Net", 0, 0.45, "fishing_net")
res("sturgeon_water", "Deep river pool", "pool", "#8fa6ff", "fishing", 30, 90, "raw_sturgeon", "Net", 0, 0.3, "fishing_net")
res("game_trail", "Game trail", "deer", "#a8805a", "hunting", 1, 30, "raw_venison", "Track", 15, 0.45, bonus="hide")
res("barley_field", "Barley", "crop", "#e0c868", "farming", 1, 18, "barley", "Harvest", 9, 0.8)
res("flax_field", "Flax", "crop", "#8fa6e8", "farming", 5, 24, "flax", "Harvest", 9, 0.75)
res("herb_patch", "Rivermint", "herb", "#5fbf78", "herbalism", 1, 24, "river_herb", "Pick", 12, 0.6)
res("old_ruin", "Buried stones", "ruin", "#d8cfae", "archaeology", 1, 28, "relic", "Excavate", 20, 0.3)
res("resonance_bloom", "Resonance crystal", "crystal", "#7fd8ff", "resonance", 1, 35, "resonance_crystal", "Attune", 18, 0.4)
res("lore_stone", "Carved inscription", "obelisk", "#c8b888", "discernment", 1, 26, "glyph_rubbing", "Study", 14, 0.45)
res("locked_coffer", "Forgotten coffer", "chest", "#6a4a28", "stealth", 1, 32, "copper_coin", "Pick", 25, 0.35, amount=[8, 40])
def practice(k, name, model, color, skill, xp, verb, level=1):
    O[k] = dict(name=name, model=model, color=color, skill=skill, level=level, xp=xp, action=verb, kind="practice")
practice("balance_beam", "Balance beam", "beam", "#8a6a48", "agility", 22, "Cross")
practice("beast_den", "Creature tracks", "den", "#7a6a5a", "beast_lore", 22, "Observe")
practice("veil_rift", "Thinning of the veil", "rift", "#c49cff", "dimensional_studies", 24, "Study")

def station(k, name, model, color, verb, **kw): O[k] = dict(name=name, model=model, color=color, action=verb, kind="station", **kw)
station("furnace", "Furnace", "furnace", "#ff9a3c", "Smelt")
station("anvil", "Anvil", "anvil", "#59606c", "Smith")
station("range", "Cooking range", "range", "#c96f4a", "Cook")
station("workbench", "Workbench", "bench", "#8a6a48", "Craft")
station("loom", "Loom", "loom", "#b8986a", "Weave")
station("cauldron", "Cauldron", "cauldron", "#4a5a52", "Brew")
station("altar", "Enchanting altar", "altar", "#7fe8b0", "Enchant")
station("site", "Fallen shrine stones", "site", "#b8b0a0", "Build")
station("bank", "Pilgrims' strongbox", "vault", "#d8b13c", "Bank")
station("prayer_altar", "Altar of Min-Hapi", "prayer", "#35d18a", "Pray")
station("spring", "Healing spring", "spring", "#7fe8d0", "Bathe")
ARMS = ["Wisdom", "Sovereignty", "Compassion", "Discernment", "Courage", "Regeneration", "Liberation"]
for arm in ARMS:
    station(f"shrine_{arm.lower()}", f"Shrine of {arm}", "shrine", "#8dffc0", "Meditate", principle=arm)

# --------------------------------------------------------------------- maps
M = {}
def area(mid, name, size, spawn, ground, path, edge, sky, prop, prop_color, seed, scatter, **kw):
    M[mid] = dict(name=name, size=size, spawn=spawn, ground=ground, path=path, edge=edge, sky=sky, prop=prop,
                  prop_color=prop_color, seed=seed, scatter=scatter, water=[], walls=[], paths=[], structures=[], objects=[], npcs=[], **kw)
    return M[mid]
def put(m, kind, spots): m["objects"] += [[kind, x, y] for x, y in spots]
def folk(m, kind, spots): m["npcs"] += [[kind, x, y] for x, y in spots]
def build(m, kind, spots): m["structures"] += [[kind, x, y] for x, y in spots]
def road(mid, key, name, dest, arrive, require, x, y):
    station(key, name, "waypost", "#d8b13c", "Travel to", dest=dest, arrive=arrive, require=require)
    M[mid]["objects"].append([key, x, y])

# Greenriver Village
g = area("greenriver", "Greenriver Village", [56, 56], [28, 30], ["#5f9a45", "#579040", "#68a24c"], "#a89068", "#4a6a3a", "#9cc4e8", "pine", "#2f6a3c", 11, 150)
g["water"] = [[40, 1, 4, 54]]
g["paths"] = [[6, 28, 49, 3], [27, 6, 3, 44]]
build(g, "house", [(19, 21), (33, 21), (19, 34), (33, 35), (14, 27 - 6)])
build(g, "well", [(31, 26)])
build(g, "fence", [(x, 42) for x in range(8, 20)])
put(g, "bank", [(24, 26)]); put(g, "range", [(23, 34)]); put(g, "furnace", [(32, 26)]); put(g, "anvil", [(34, 26)])
put(g, "workbench", [(35, 32)]); put(g, "loom", [(21, 32)]); put(g, "cauldron", [(17, 32)])
put(g, "bronze_rock", [(8, 12), (10, 11), (12, 13), (9, 15), (13, 10)]); put(g, "iron_rock", [(6, 8), (7, 6)])
put(g, "oak_tree", [(12, 20), (10, 23), (8, 19), (14, 17), (11, 16), (7, 24), (16, 24)])
put(g, "trout_water", [(39, 20), (39, 23), (39, 36), (39, 40)])
put(g, "game_trail", [(50, 12), (52, 16), (48, 18)])
put(g, "barley_field", [(x, 44) for x in (10, 12, 14, 16)]); put(g, "flax_field", [(x, 46) for x in (10, 12, 14, 16)])
put(g, "herb_patch", [(36, 12), (37, 15), (35, 17)])
put(g, "beast_den", [(52, 22)]); put(g, "balance_beam", [(36, 44)])
put(g, "site", [(27, 9)])
folk(g, "elder_maren", [(26, 27)]); folk(g, "pilgrim_anwe", [(30, 12)]); folk(g, "smith_bram", [(33, 25)]); folk(g, "merchant_tilda", [(24, 33)])
folk(g, "goblin", [(46, 34), (50, 38), (47, 42), (52, 44), (49, 48)])
folk(g, "cultist_scout", [(14, 50), (20, 52), (32, 52)])

# The Emerald Sanctuary
s = area("sanctuary", "The Emerald Sanctuary", [56, 56], [28, 46], ["#6fae62", "#66a45a", "#78b86a"], "#d8d0b8", "#2f7a52", "#bfe6dc", "oak", "#3f9a55", 23, 80)
s["water"] = [[8, 26, 6, 5], [42, 26, 6, 5]]
s["paths"] = [[27, 16, 3, 38], [2, 33, 52, 3]]
s["walls"] = [[18, 6, 20, 1], [18, 6, 1, 12], [37, 6, 1, 12]]
build(s, "minhapi_statue", [(27, 9)])
build(s, "column", [(x, y) for x in (22, 33) for y in (10, 14, 18, 22)])
build(s, "banner_emerald", [(24, 8), (32, 8)])
build(s, "house", [(40, 40)]); build(s, "banner_emerald", [(26, 44), (30, 44)])
put(s, "prayer_altar", [(28, 15)]); put(s, "bank", [(22, 38)]); put(s, "altar", [(34, 38)]); put(s, "spring", [(11, 33 - 8)])
for n, arm in enumerate(ARMS):
    put(s, f"shrine_{arm.lower()}", [[(14, 14), (14, 20), (16, 39), (42, 14), (42, 20), (40, 48), (16, 48)][n]])
put(s, "herb_patch", [(46, 44), (48, 46)]); put(s, "lore_stone", [(20, 12), (35, 12)]); put(s, "veil_rift", [(50, 8)])
folk(s, "moshe_reed", [(30, 17)]); folk(s, "keeper_ysolde", [(25, 38)])

# Aurelheim
a = area("aurelheim", "Kingdom of Aurelheim", [60, 60], [8, 34], ["#6a8a5a", "#627f52", "#739462"], "#9a9a94", "#8a96a8", "#a8bcd8", "pine", "#2a5a48", 37, 190, pvp=[1, 1, 26, 16])
a["paths"] = [[2, 33, 40, 3], [39, 14, 3, 22]]
a["walls"] = [[30, 8, 22, 1], [30, 8, 1, 14], [51, 8, 1, 14], [30, 21, 9, 1], [42, 21, 10, 1]]
build(a, "tower", [(29, 7), (51, 7), (29, 21), (51, 21)])
build(a, "throne", [(40, 10)]); build(a, "banner_emerald", [(37, 10), (43, 10), (37, 18), (43, 18)])
build(a, "house", [(14, 40), (20, 40), (14, 27)])
put(a, "bank", [(20, 30)]); put(a, "furnace", [(46, 40)]); put(a, "anvil", [(48, 40)]); put(a, "range", [(12, 30)])
for n, (tid, *_) in enumerate(TIERS[1:]):
    put(a, f"{tid}_rock", [(44 + (n % 5) * 3, 46 + (n // 5) * 3), (45 + (n % 5) * 3, 47 + (n // 5) * 3)])
put(a, "yew_tree", [(6, 46), (9, 49), (12, 46)]); put(a, "resonance_bloom", [(4, 24), (6, 22)]); put(a, "locked_coffer", [(49, 11)])
put(a, "old_ruin", [(22, 8), (18, 10)])
folk(a, "sir_jacob", [(40, 12)]); folk(a, "captain_aldric", [(36, 24)])
folk(a, "emerald_knight", [(38, 19), (42, 19), (33, 30)]); folk(a, "dire_wolf", [(10, 10), (14, 6), (8, 14), (20, 14)])

# Nefershal
n_ = area("nefershal", "Kingdom of Nefershal", [60, 60], [50, 34], ["#d8bc78", "#cfb26e", "#e0c684"], "#b89a68", "#a8804a", "#f0d8a8", "palm", "#3f8a3a", 53, 90)
n_["water"] = [[1, 42, 58, 5]]
n_["paths"] = [[14, 33, 44, 3], [18, 14, 3, 40]]
n_["walls"] = [[8, 8, 22, 1], [8, 8, 1, 14], [29, 8, 1, 14], [8, 21, 9, 1], [22, 21, 8, 1]]
build(n_, "pylon", [(7, 21), (29, 21)]); build(n_, "obelisk_tall", [(16, 26), (23, 26)])
build(n_, "throne", [(19, 10)]); build(n_, "banner_sapphire", [(16, 10), (22, 10)])
build(n_, "column", [(x, y) for x in (13, 25) for y in (11, 14, 17)])
build(n_, "house", [(36, 26), (43, 26)])
put(n_, "bank", [(34, 30)]); put(n_, "range", [(38, 38)]); put(n_, "altar", [(26, 12)])
put(n_, "sturgeon_water", [(10, 41), (26, 41), (34, 41)]); put(n_, "trout_water", [(44, 41), (48, 41)])
put(n_, "lore_stone", [(11, 11), (11, 15)]); put(n_, "old_ruin", [(48, 10), (52, 14), (44, 8)]); put(n_, "resonance_bloom", [(52, 52), (54, 50)])
folk(n_, "master_sean", [(19, 12)]); folk(n_, "scholar_nefret", [(24, 17)])
folk(n_, "sapphire_guard", [(17, 23), (22, 23)]); folk(n_, "scarab", [(40, 12), (44, 16), (50, 18), (38, 8)])

# Beneath the Ruined Abbey (dungeon)
d = area("abbey", "Beneath the Ruined Abbey", [44, 56], [22, 50], ["#5a544e", "#524c48", "#625c54"], "#736a60", "#2e2a30", "#0e0c12", "bones", "#d8d0b8", 71, 45)
d["paths"] = [[21, 8, 3, 45]]
d["walls"] = [[10, 40, 11, 1], [24, 40, 11, 1], [10, 28, 11, 1], [24, 28, 11, 1], [8, 16, 13, 1], [24, 16, 13, 1], [8, 2, 1, 15], [36, 2, 1, 15]]
build(d, "column", [(x, y) for x in (17, 27) for y in (6, 12, 34, 46)])
put(d, "old_ruin", [(12, 34), (32, 34)]); put(d, "locked_coffer", [(33, 44)])
folk(d, "skeleton", [(16, 36), (28, 36), (18, 32), (15, 22), (29, 24)])
folk(d, "obsidian_cultist", [(26, 20), (17, 19)])
folk(d, "black_knight", [(22, 7)])

open_to = lambda q: {"quest": q}
road("greenriver", "road_sanctuary", "Road to the Emerald Sanctuary", "sanctuary", [28, 50], open_to("summons"), 3, 29)
road("sanctuary", "road_greenriver", "Road to Greenriver", "greenriver", [5, 29], {}, 28, 53)
road("sanctuary", "road_aurelheim", "North road to Aurelheim", "aurelheim", [5, 34], open_to("journey"), 2, 34)
road("sanctuary", "road_nefershal", "South road to Nefershal", "nefershal", [52, 34], open_to("journey"), 53, 34)
road("aurelheim", "road_from_aurelheim", "Road to the Sanctuary", "sanctuary", [4, 34], {}, 2, 34)
road("nefershal", "road_from_nefershal", "Road to the Sanctuary", "sanctuary", [51, 34], {}, 56, 34)
road("greenriver", "abbey_stair", "Stair beneath the ruined abbey", "abbey", [22, 50], open_to("covenant"), 28, 3)
road("abbey", "abbey_exit", "Stair to Greenriver", "greenriver", [28, 5], {}, 22, 53)

# --------------------------------------------------------------- creatures
N = {}
def drop(i, c, a=1, b=1): return dict(item=i, chance=c, min=a, max=b)
def foe(k, name, look, level, hp, attack, defence, hit, style, drops, aggro=0, respawn=25, colors=None, **kw):
    N[k] = dict(name=name, look=look, level=level, hp=hp, attack=attack, defence=defence, max_hit=hit, style=style, drops=drops,
                aggro=aggro, respawn=respawn, wander=3, hostile=True, range=1 if style == "melee" else 5, colors=colors or {}, **kw)
coins = lambda c, a, b: drop("copper_coin", c, a, b)
foe("goblin", "Goblin", "goblin", 3, 9, 2, 1, 2, "melee", [coins(1, 3, 14), drop("bone", 1), drop("bronze_dagger", 0.06), drop("arrows", 0.2, 4, 10)], colors={"skin": "#6fa04a", "cloth": "#6a4a30"})
foe("cultist_scout", "Obsidian scout", "cultist", 7, 16, 6, 4, 2, "melee", [coins(1, 8, 25), drop("sigil_stone", 0.4, 3, 8), drop("iron_dagger", 0.05)], colors={"skin": "#8a7a6a", "cloth": "#2a1c26"})
foe("dire_wolf", "Dire wolf", "wolf", 14, 30, 13, 10, 4, "melee", [drop("hide", 1), drop("bone", 0.6), drop("raw_venison", 0.4)], aggro=3, colors={"skin": "#6a6a72"})
foe("scarab", "Giant scarab", "scarab", 16, 26, 14, 24, 4, "melee", [coins(0.8, 10, 40), drop("resonance_crystal", 0.25), drop("relic", 0.08)], aggro=3, colors={"skin": "#1f6a6a"}, weak="crush")
foe("skeleton", "Restless skeleton", "skeleton", 12, 22, 11, 8, 3, "melee", [coins(1, 5, 30), drop("bone", 1), drop("iron_mace", 0.04), drop("arrows", 0.3, 6, 16)], aggro=3, respawn=40, colors={"skin": "#e0d8c0", "cloth": "#4a4440"}, weak="crush")
foe("obsidian_cultist", "Obsidian cultist", "cultist", 18, 32, 17, 12, 4, "sorcery", [coins(1, 20, 60), drop("sigil_stone", 0.7, 6, 20), drop("obsidian_legion_head", 0.03)], aggro=3, respawn=45, colors={"skin": "#7a6a60", "cloth": "#3a1020"}, weak="slash")
foe("black_knight", "The Black Knight of the Marches", "knight", 28, 95, 24, 20, 6, "melee",
    [drop("knight_crest", 1), drop("obsidian_dominion", 1), coins(1, 200, 400), drop("cooked_sturgeon", 1, 2, 4)],
    aggro=4, respawn=120, colors={"skin": "#2a2028", "cloth": "#1a1218"}, scale=1.55, boss=True, weak="crush",
    slam={"every": 10, "delay": 3, "damage": 11}, wears={"head": "obsidian_legion_head", "body": "obsidian_legion_body", "legs": "obsidian_legion_legs", "weapon": "obsidian_dominion", "cape": "sapphire_cape"})

def person(k, name, look="human", skin="#d8ad88", cloth="#6a5a48", hair="#4a3426", wears=None, eyes="#4a2f1e", **kw):
    N[k] = dict(name=name, look=look, hostile=False, colors=dict(skin=skin, cloth=cloth, hair=hair, eyes=eyes), wears=wears or {}, wander=0, level=0, hp=1, **kw)
person("elder_maren", "Elder Maren", cloth="#6a7a4a", hair="#c8c4bc")
person("pilgrim_anwe", "Anwe, a stranger", cloth="#8a7a5a", hair="#2a1c14", hood="#8a7a5a")
person("smith_bram", "Bram the smith", skin="#b88a68", cloth="#4a3a30", wears={"hands": "leather_gloves"})
person("merchant_tilda", "Tilda the merchant", cloth="#8a3a4a", hair="#c87a38")
person("moshe_reed", "Moshe Reed, Prophet of Min-Hapi", skin="#d0a078", cloth="#1f8a5e", hair="#5a3a22",
       wears={"neck": "seven_amulet"}, hood="#146a46", trim="#f0e8d0", staff="#d8b13c", robe=True)
person("sir_jacob", "Sir Jacob, King of the Emerald Crown", cloth="#1f9a62", hair="#6a4426",
       wears={"body": "emerald_knight_body", "legs": "emerald_knight_legs", "hands": "silversteel_hands", "feet": "silversteel_feet",
              "cape": "emerald_cape", "shield": "silversteel_shield", "weapon": "emerald_judgment"}, crown="#f2c84a")
person("master_sean", "Master Sean, King of the Sapphire Crown", skin="#c89870", cloth="#2257b8", hair="#141018",
       wears={"body": "sapphire_guard_body", "legs": "sapphire_guard_legs", "hands": "river_ring", "cape": "sapphire_cape", "weapon": "sapphire_wisdom"}, crown="#3f7fe8", trim="#e0b83a")
person("captain_aldric", "Captain Aldric", cloth="#1f7a52", wears={"head": "emerald_knight_head", "body": "emerald_knight_body", "legs": "emerald_knight_legs", "weapon": "steel_longsword", "shield": "steel_shield"})
person("scholar_nefret", "Scholar Nefret", skin="#b88058", cloth="#e9e0c8", hair="#141018", trim="#2257b8", robe=True)
person("emerald_knight", "Emerald Knight", wears={"head": "emerald_knight_head", "body": "emerald_knight_body", "legs": "emerald_knight_legs", "weapon": "steel_halberd"})
person("sapphire_guard", "Sapphire Guardian", skin="#b88058", wears={"head": "sapphire_guard_head", "body": "sapphire_guard_body", "legs": "sapphire_guard_legs", "weapon": "steel_spear"})
person("keeper_ysolde", "Keeper Ysolde", cloth="#e9e4cf", hair="#e8e4d0", trim="#1f9a62", robe=True)

# ------------------------------------------------------------------- shops
SHOPS = {
    "merchant_tilda": dict(name="Tilda's stall", stock=["pickaxe", "hatchet", "fishing_net", "bread", "arrows", "sigil_stone", "bronze_shortsword",
        "bronze_shield", "ash_shortbow", "pilgrim_scepter", "ash_quarterstaff", "traveller_tunic", "traveller_hose", "leather_gloves", "leather_boots"]),
    "captain_aldric": dict(name="Emerald Crown armoury", stock=["iron_longsword", "iron_mace", "iron_shield", "iron_head", "iron_body", "iron_legs", "steel_longsword",
        dict(item="emerald_knight_head", faction="emerald_crown", rep=100), dict(item="emerald_knight_body", faction="emerald_crown", rep=100),
        dict(item="emerald_knight_legs", faction="emerald_crown", rep=100), dict(item="emerald_cape", faction="emerald_crown", rep=60)]),
    "scholar_nefret": dict(name="Library stores", stock=["sigil_stone", "healing_draught", "pilgrim_scepter", "iron_khopesh", "steel_khopesh",
        dict(item="sapphire_guard_head", faction="sapphire_crown", rep=100), dict(item="sapphire_guard_body", faction="sapphire_crown", rep=100),
        dict(item="sapphire_guard_legs", faction="sapphire_crown", rep=100), dict(item="sapphire_cape", faction="sapphire_crown", rep=60)]),
    "keeper_ysolde": dict(name="Mastery capes", stock=[f"cape_{s}" for s in ALL_SKILLS]),
}
SHOP_LINE = {"merchant_tilda": "Show me your goods.", "captain_aldric": "Show me the armoury.", "scholar_nefret": "What can the library spare?", "keeper_ysolde": "Show me the mastery capes."}

# ---------------------------------------------------------------- factions
FACTIONS = {k: dict(name=n) for k, n in [("covenant", "Covenant of Min-Hapi"), ("emerald_crown", "Emerald Crown"),
            ("sapphire_crown", "Sapphire Crown"), ("free_merchants", "Free Merchants of Amenthara")]}
for f in FACTIONS.values():
    f["ranks"] = [[0, "Stranger"], [50, "Friend"], [150, "Trusted"], [400, "Sworn"], [900, "Champion"]]

# ------------------------------------------------------------------ devotion
ABILITIES = {
    "emerald_protection": dict(name="Emerald Protection", level=1, kind="ward", style="melee", text="Blunts melee blows."),
    "compassionate_restoration": dict(name="Compassionate Restoration", level=5, kind="instant", cost=7, text="Restores a quarter of your health."),
    "shield_of_sovereignty": dict(name="Shield of Sovereignty", level=8, kind="ward", style="archery", text="Blunts arrows."),
    "sacred_discernment": dict(name="Sacred Discernment", level=14, kind="ward", style="sorcery", text="Blunts sorcery."),
    "blessing_of_abundance": dict(name="Blessing of Abundance", level=20, kind="aura", text="Gathering succeeds more often."),
    "light_of_regeneration": dict(name="Light of Regeneration", level=30, kind="aura", text="Health returns quickly."),
    "radiance": dict(name="Radiance of the Divine Lady", level=45, kind="aura", text="Your blows strike harder."),
    "sevenfold_liberation": dict(name="Sevenfold Liberation", level=70, kind="instant", cost=40, text="Restores all health and run energy."),
}

# ------------------------------------------------------------------- quests
Q = {}
D = {}
def quest(k, name, giver, offer, accept, stages, reward, requires=""):
    Q[k] = dict(name=name, giver=giver, requires=requires, offer=offer, accept=accept, stages=stages, reward=reward)
def kill(journal, npc, count, to, working, done, reply):
    return dict(journal=journal, kill=dict(npc=npc, count=count), to=to, working=working, done=done, reply=reply)
def bring(journal, items, to, working, done, reply):
    return dict(journal=journal, bring=items, to=to, working=working, done=done, reply=reply)
def speak(journal, to, done, reply, give=None):
    return dict(journal=journal, to=to, done=done, reply=reply, working=done, give=give or {})

quest("stranger", "The Stranger at Greenriver", "elder_maren",
  "Goblins have grown bold since the lights appeared over the hills. And a stranger came with them, asking after shrines. Will you help us?",
  "I'll help Greenriver.",
  [kill("Drive off 3 goblins across the eastern river.", "goblin", 3, "elder_maren", "The goblins are across the river, south of the bridge road.",
        "Quieter already. The stranger waits by the old stones to the north. Speak with her.", "I'll find her."),
   speak("Find the stranger by the fallen stones, north of the village.", "pilgrim_anwe",
        "You came. I am Anwe. Those stones were a shrine. Your village has forgotten whose.", "Whose was it?")],
  dict(xp={"attack": 250, "strength": 250, "vitality": 2500}, items={"copper_coin": 120, "bronze_head": 1}, rep={"free_merchants": 40}))
quest("broken_shrine", "The Broken Shrine", "pilgrim_anwe",
  "Help me raise it. We need seasoned oak and a bronze bar for the clamps. Bram will lend his anvil.",
  "I'll gather what you need.",
  [bring("Bring Anwe 3 oak logs and 1 bronze bar. Chop oaks to the west; mine bronze ore and smelt it at the furnace.", {"oak_log": 3, "bronze_bar": 1},
        "pilgrim_anwe", "Oaks to the west, ore in the north-west hills, the furnace by the smithy.",
        "There. Look at the carving on the base: a lady with seven arms.", "Who is she?")],
  dict(xp={"woodcutting": 400, "mining": 400, "smithing": 500, "construction": 300}, items={"bronze_body": 1}, rep={"covenant": 50}), requires="stranger")
quest("seven_armed", "The Seven-Armed Goddess", "pilgrim_anwe",
  "Min-Hapi. She does not ask to be feared. More pilgrims are on the road, and they are hungry. Feeding them is the first rite.",
  "I'll feed them.",
  [bring("Net 3 river trout, cook them at a range, and bring them to Anwe.", {"cooked_trout": 3}, "pilgrim_anwe",
        "The river is east, and there is a range in the village. Tilda sells nets.",
        "Given freely, asking nothing. You understand more than you think. Take this to Elder Maren: I must answer to someone.", "What must she know?"),
   speak("Tell Elder Maren what you have learned.", "elder_maren",
        "Seven arms... my grandmother sang of her. We stopped singing when the lords of the black stone came.", "Then let us remember.")],
  dict(xp={"fishing": 400, "cooking": 400, "devotion": 600}, items={"leather_boots": 1, "leather_gloves": 1}, rep={"covenant": 50}), requires="broken_shrine")
quest("summons", "The Prophet's Summons", "elder_maren",
  "A rider came at dawn. The Prophet of the Sanctuary has dreamed of you. But black-robed scouts watch the south road.",
  "I'll clear the road.",
  [kill("Defeat 3 Obsidian scouts south of the village.", "cultist_scout", 3, "elder_maren", "They camp south of the fields. Take food.",
        "The road is open. Go west to the Sanctuary. And eat something first.", "I'll go west.")],
  dict(xp={"attack": 500, "defense": 500, "strength": 500, "vitality": 2500}, items={"iron_shortsword": 1, "seven_amulet": 1}, rep={"covenant": 60}), requires="seven_armed")
quest("journey", "Journey to the Emerald Sanctuary", "elder_maren",
  "Take the west road. Ask for Moshe Reed, and do not expect him to have all the answers. He says so himself.",
  "I'm on my way.",
  [speak("Travel west to the Emerald Sanctuary and speak with Moshe Reed.", "moshe_reed",
        "I saw a traveller in a vision. I did not see your face, and I will not pretend I did. Visions show conditions, not certainties.", "Why did you send for me?")],
  dict(xp={"navigation": 500, "contemplation": 300}, items={"wool_cape": 1}, rep={"covenant": 60}), requires="summons")
quest("emerald_king", "Audience with the Emerald King", "moshe_reed",
  "Two crowns guard this land, and neither bows to the other, nor to me. The black banner returns. Carry my warning north to Sir Jacob.",
  "I'll go to Aurelheim.",
  [speak("Take the north road to Aurelheim and speak with Sir Jacob.", "sir_jacob",
        "Reed's warning, and in good time. My knights hold the north, but wolves and worse press us. Prove you can stand a watch.", "Name the task."),
   kill("Cull 4 dire wolves in the Northern Pinewood.", "dire_wolf", 4, "sir_jacob", "The pinewood lies north-west. Beware: travellers duel there.",
        "A clean watch. Here is my seal: the Emerald Crown will stand with the Sapphire.", "I'll carry it back.")],
  dict(xp={"defense": 1800, "attack": 900, "strength": 900}, items={"emerald_seal": 1, "steel_shield": 1}, rep={"emerald_crown": 120}), requires="journey")
quest("sapphire_throne", "The Sapphire Throne", "moshe_reed",
  "Now south, to Master Sean. He will want to understand before he commits. That is not reluctance; it is his gift.",
  "I'll go to Nefershal.",
  [speak("Take the south road to Nefershal and speak with Master Sean.", "master_sean",
        "Before I lend an army I want evidence. Rubbings from the old inscriptions will tell us whether the black stone has stirred before.", "I'll study them."),
   bring("Bring Master Sean 3 glyph rubbings. Study carved inscriptions.", {"glyph_rubbing": 3}, "master_sean",
        "The library courtyard has inscriptions. Read them slowly.",
        "The same seal, broken and remade three times. It will not be broken once and for all. We prepare anyway. My seal.", "Thank you.")],
  dict(xp={"discernment": 1500, "archaeology": 600, "sorcery": 900}, items={"sapphire_seal": 1, "river_khopesh": 1}, rep={"sapphire_crown": 120}), requires="journey")
quest("covenant", "The Royal Covenant", "moshe_reed",
  "Bring me both seals, and we will set them side by side. Not one upon the other.",
  "I have them in hand.",
  [bring("Bring Moshe Reed the Emerald and Sapphire seals.", {"emerald_seal": 1, "sapphire_seal": 1}, "moshe_reed",
        "Both seals, traveller. Neither alone.",
        "Two crowns, one road, and no master over either. Unity without assimilation. Now, something moves beneath the old abbey.", "Tell me.")],
  dict(xp={"devotion": 1500, "contemplation": 900, "vitality": 2500}, items={"prophetic_head": 1, "prophetic_body": 1}, rep={"covenant": 120, "emerald_crown": 40, "sapphire_crown": 40}), requires="sapphire_throne")
quest("beneath_abbey", "Beneath the Ruined Abbey", "moshe_reed",
  "A knight of the black stone holds the crypt under the abbey north of Greenriver. Go armed, go fed, and do not stand where the floor darkens.",
  "I'll face him.",
  [kill("Defeat the Black Knight in the crypt beneath the abbey north of Greenriver.", "black_knight", 1, "moshe_reed",
        "Maces and hammers answer his armour. Step off the glowing stones.",
        "He is fallen. But ask yourself what in you wished to take his sword. A ruler outside is easier to defeat than one within.", "I'll think on it.")],
  dict(xp={"attack": 4000, "strength": 4000, "defense": 4000, "devotion": 2000}, items={"blade_open_path": 1}, rep={"covenant": 200}), requires="covenant")

HELLO = {
 "elder_maren": "Greenriver is small, and it is ours.", "pilgrim_anwe": "Walk gently. The stones remember.",
 "smith_bram": "Ore to the furnace, bar to the anvil. That's the whole of my philosophy.", "merchant_tilda": "Copper's copper. What'll it be?",
 "moshe_reed": "Sit, if you like. What I see is partial. What you see is partial. Let us compare.",
 "sir_jacob": "Courage without restraint is only noise.", "master_sean": "A kingdom is what it chooses to remember.",
 "captain_aldric": "The Crown arms those who stand for it.", "scholar_nefret": "Mind the scrolls.",
 "emerald_knight": "The King's peace be on you.", "sapphire_guard": "The river watches.", "keeper_ysolde": "A mastery cape is given to those who reach the ninety-ninth level of a craft.",
}
TOPICS = {
 "moshe_reed": [("Who is Min-Hapi?", "Call her a goddess, or the Logos showing a face, or a presence no thought exhausts. I serve her. I do not claim to contain her. She did not make all that is."),
                ("What are the seven arms?", "Wisdom, Sovereignty, Compassion, Discernment, Courage, Regeneration, Liberation. Their shrines ring this garden. Keep what helps you; no one must kneel."),
                ("Is this world all there is?", "I have dreamed of a sky behind the sky. I do not yet know what to make of it, and I distrust anyone who says they do.")],
 "sir_jacob": [("Tell me of Aurelheim.", "Castles, fields, forges, and knights who answer to law before they answer to me.")],
 "master_sean": [("Tell me of Nefershal.", "Libraries, temples, the river, and smiths who read. Alliance with the north is partnership, not surrender.")],
 "elder_maren": [("Where can I find things here?", "Oaks and ore to the west and north-west, trout in the river, fields to the south. The strongbox keeps what you leave in it.")],
}

def o(text, goto=None, cond=None, do=None):
    r = {"text": text}
    if goto: r["goto"] = goto
    if cond: r["if"] = cond
    if do: r["do"] = do
    return r

for npc in [k for k, v in N.items() if not v["hostile"]]:
    nodes, entry, offers = {}, [], []
    bye = o("Farewell.")
    for qid, q in Q.items():
        for i, st in enumerate(q["stages"]):
            if st["to"] != npc:
                continue
            here = {"quest": qid, "stage": i}
            do = [["advance", qid]]
            nodes[f"{qid}_{i}"] = dict(text=st["done"], options=[o(st["reply"], do=do), o("Not yet.")])
            entry.append({"if": dict(here, ready=True), "node": f"{qid}_{i}"})
            if "kill" in st or "bring" in st:
                nodes[f"{qid}_{i}_wait"] = dict(text=st["working"], options=[bye])
                entry.append({"if": here, "node": f"{qid}_{i}_wait"})
        if q["giver"] == npc:
            conds = [{"quest": qid, "stage": "new"}] + ([{"quest": q["requires"], "stage": "done"}] if q["requires"] else [])
            nodes[f"offer_{qid}"] = dict(text=q["offer"], options=[o(q["accept"], do=[["start_quest", qid]]), o("Not now.")])
            offers.append(o(f"About: {q['name']}", f"offer_{qid}", {"all": conds}))
    options = list(offers)
    for n, (ask, answer) in enumerate(TOPICS.get(npc, [])):
        nodes[f"topic_{n}"] = dict(text=answer, options=[o("Something else.", "hello"), bye])
        options.append(o(ask, f"topic_{n}"))
    if npc in SHOPS:
        options.append(o(SHOP_LINE[npc], do=[["shop", npc]]))
    nodes["hello"] = dict(text=HELLO[npc], options=options + [bye])
    entry.append({"node": "hello"})
    D[npc] = dict(entry=entry, nodes=nodes)

def dump(name, data):
    (OUT / f"{name}.json").write_text(json.dumps(data, indent=1) + "\n")

for name, data in [("skills", SKILLS), ("items", I), ("objects", O), ("recipes", recipes), ("maps", M), ("npcs", N),
                   ("shops", SHOPS), ("factions", FACTIONS), ("abilities", ABILITIES), ("quests", Q), ("dialogues", D)]:
    dump(name, data)
print(f"{len(I)} items, {sum(map(len, recipes.values()))} recipes, {len(M)} regions, {len(Q)} quests, {len(ALL_SKILLS)} skills")

# ----------------------------------------------- databases written as documents
DOCS = OUT.parent / "docs"
HEAD = "<!-- Generated by tools/build_data.py. Edit that file, not this one. -->\n\n"

def how_to_get(k):
    ways = []
    ways += [f"made ({r['skill']} {r['level']})" for st in recipes.values() for r in st if r["output"] == k]
    ways += [f"gathered from {o['name'].lower()}" for o in O.values() if o.get("gives") == k or o.get("bonus") == k]
    ways += [f"dropped by {n['name']}" for n in N.values() for d in n.get("drops", []) if d["item"] == k]
    ways += [f"sold: {s['name']}" for s in SHOPS.values() for e in s["stock"] if (e["item"] if isinstance(e, dict) else e) == k]
    ways += [f"quest: {q['name']}" for q in Q.values() if k in q["reward"].get("items", {})]
    if k in ("pickaxe", "hatchet", "fishing_net", "bread", "copper_coin", "bronze_shortsword", "traveller_tunic", "traveller_hose"):
        ways.append("starting kit")
    return "; ".join(dict.fromkeys(ways)) or "**not yet obtainable**"

rows = ["| Item | Slot | Numbers | Requires | How to get it |", "| --- | --- | --- | --- | --- |"]
for k, v in I.items():
    nums = ", ".join(f"{n} {v[n]}" for n in ("power", "accuracy", "defence", "speed", "heal") if n in v)
    req = ", ".join(f"{title(a)} {b}" for a, b in v.get("req", {}).items())
    rows.append(f"| {v['name']} | {v.get('slot', '')} | {nums} | {req} | {how_to_get(k)} |")
(DOCS / "ITEM_DATABASE.md").write_text(HEAD + "# Item database\n\n" + "\n".join(rows) + "\n")

out = [HEAD + "# Quest database\n"]
for k, q in Q.items():
    out.append(f"## {q['name']}\n\n- Given by: {N[q['giver']]['name']}\n- After: {Q[q['requires']]['name'] if q['requires'] else 'nothing'}")
    out += [f"- Step {i + 1}: {st['journal']}" for i, st in enumerate(q["stages"])]
    r = q["reward"]
    out.append("- Reward: " + "; ".join([f"{title(a)} {b} xp" for a, b in r["xp"].items()] + [f"{I[a]['name']} x{b}" for a, b in r["items"].items()]
               + [f"{FACTIONS[a]['name']} +{b}" for a, b in r.get("rep", {}).items()]) + "\n")
(DOCS / "QUEST_DATABASE.md").write_text("\n".join(out))
