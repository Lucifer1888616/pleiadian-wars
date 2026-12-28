#!/usr/bin/env python3
"""Writes data/*.json, the game's content. Edit this file, then run:

    python3 tools/build_data.py

Tiered equipment and quest dialogue are generated here so they stay consistent.
"""
import json, pathlib, sys
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from lore import BOOKS
from world import compose
from stories import tell
from places import settle
from arms import deepen
from guardians import guard
from isles import settle_isles
from lands import open_lands
from deeds import do_deeds
from training import train
from trimming import set_trimming
from hub import found_hub
from landscape import raise_hills
from grind import grow_rewards, wire_hunts
from clues import lay_trails
from skilling import set_skilling
from tidy import tidy
from thieving import set_thieving
from shore import set_shore
from examine import set_examine
from notes import set_notes
from diaries import keep_diaries
from continents import raise_continents
from darklands import raise_darklands
from knighthoods import found_knighthoods
from talk import TALK
FAITHS = {}

OUT = pathlib.Path(__file__).resolve().parent.parent / "data"

# ------------------------------------------------------------------- skills
SKILLS = {
    "Combat": ["attack", "strength", "defense", "vitality", "archery", "sorcery", "devotion", "resonance"],
    "Gathering": ["mining", "woodcutting", "fishing", "hunting", "farming", "herbalism", "archaeology"],
    "Production": ["smithing", "crafting", "cooking", "alchemy", "fletching", "enchanting", "construction", "tailoring", "armour_trimming", "firemaking"],
    "Exploration": ["agility", "stealth", "navigation", "contemplation", "discernment", "beast_lore", "dimensional_studies", "sailing"],
}
ALL_SKILLS = [s for group in SKILLS.values() for s in group]
def title(s): return s.replace("_", " ").title()

# -------------------------------------------------------------------- items
I = {}
def item(k, name, icon, color, value=1, **kw):
    I[k] = dict(name=name, icon=icon, color=color, value=value, **kw)

item("copper_coin", "Copper coin", "coin", "#c8884a", 1, stack=True)
item("arrows", "Ash arrows", "arrow", "#c9b48a", 1, stack=True, ammo_item=True)
item("sigil_stone", "Sigil stone", "shard", "#9df2d0", 1, stack=True, ammo_item=True)

# tools
item("pickaxe", "Bronze pickaxe", "pickaxe", "#c08a50", 12, tool=True)
item("hatchet", "Bronze hatchet", "axe", "#c08a50", 12, tool=True)
item("fishing_net", "Fishing net", "net", "#b9a77c", 6, tool=True)
item("tinderbox", "Tinderbox", "tinderbox", "#8a6a3a", 4, tool=True, lights=True)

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
# the bows and sceptres between the first and the legendary
for k, name, lvl, color, power, speed, fam, station, logs in [
        ("oak_shortbow", "Oak shortbow", 10, "#9a7a4a", 11, 3, "shortbow", "workbench", {"oak_log": 3}),
        ("horn_crossbow", "Horn crossbow", 45, "#b8a890", 29, 5, "crossbow", "workbench", {"yew_log": 4, "silversteel_bar": 2}),
        ("starwood_longbow", "Starwood longbow", 58, "#8a7ab0", 36, 5, "longbow", "workbench", {"yew_log": 6, "mithralite_bar": 3})]:
    item(k, name, "bow", color, 30 + lvl * 14, slot="weapon", style="archery", family=fam, power=power, accuracy=power + 8,
         speed=speed, damage="pierce", two_handed=fam != "crossbow", range=7 if fam != "shortbow" else 6, ammo="arrows", req={"archery": lvl})
    recipe(station, name, "fletching", max(lvl - 3, 1), 40 + lvl * 8, logs, k)
for k, name, lvl, color, power, stones, inputs in [
        ("reed_scepter", "Reedwood sceptre", 10, "#c8d890", 9, 20, {"oak_log": 2, "resonance_crystal": 2}),
        ("crystal_scepter", "Crystal sceptre", 22, "#9de0f8", 12, 40, {"yew_log": 2, "resonance_crystal": 5}),
        ("moonsilver_scepter", "Moonsilver sceptre", 34, "#d8e0f8", 15, 60, {"silversteel_bar": 2, "resonance_crystal": 8}),
        ("starglass_scepter", "Starglass sceptre", 48, "#c0a8ff", 21, 90, {"mithralite_bar": 3, "resonance_crystal": 14})]:
    item(k, name, "staff", color, 30 + lvl * 14, slot="weapon", style="sorcery", family="scepter", power=power, accuracy=power + 6,
         speed=5, damage="sorcery", two_handed=False, range=7, ammo="sigil_stone", req={"sorcery": lvl})
    recipe("altar", name, "enchanting", max(lvl - 3, 1), 40 + lvl * 8, inputs, k)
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

# cloaks that the orders give their own
item("knights_cape", "Cloak of the Emerald Knights", "cape", "#0f6a44", 700, slot="cape", defence=8, power=2, req={})
item("guardians_cape", "Cloak of the Sapphire Guardians", "cape", "#173a8a", 700, slot="cape", defence=8, accuracy=4, req={})
item("wanderers_cape", "Road-worn cloak", "cape", "#6a6a62", 500, slot="cape", defence=7, devotion_bonus=2, req={})

# from the farm animals of the open country
item("raw_beef", "Raw beef", "food", "#a84850", 6)
item("roast_beef", "Roast beef", "food", "#8a4a30", 14, heal=8)
item("raw_fowl", "Raw fowl", "food", "#d8a898", 4)
item("roast_fowl", "Roast fowl", "food", "#c88a50", 9, heal=5)
item("wool", "Wool", "hide", "#f4f0e4", 6)
item("feather", "Feathers", "herb", "#e8e8f0", 2, stack=True)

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
item("bone", "Old bones", "bone", "#e0d8c0", 2, bury=10)
def relic(k, name, icon, color, slot, **stats):
    item(k, name, icon, color, 0, slot=slot, req={}, quest=True, **stats)
relic("lamp_of_wisdom", "Lamp of Wisdom", "amulet", "#ffe9a0", "neck", defence=3, accuracy=5, devotion_bonus=2)
relic("mantle_of_sovereignty", "Mantle of Sovereignty", "cape", "#6a3ab0", "cape", defence=7, devotion_bonus=2)
relic("hands_of_compassion", "Hands of Compassion", "gloves", "#f0b8c8", "hands", defence=6, devotion_bonus=3)
relic("circlet_of_discernment", "Circlet of Discernment", "helm", "#8fd8ff", "head", defence=9, accuracy=6, devotion_bonus=2)
relic("shield_of_courage", "Shield of Courage", "shield", "#d85a3a", "shield", defence=20, power=2)
relic("steps_of_regeneration", "Steps of Regeneration", "boots", "#5fd07a", "feet", defence=6, devotion_bonus=2)
relic("ring_of_liberation", "Ring of Liberation", "ring", "#f4f4ff", "ring", power=3, accuracy=4, devotion_bonus=4)
item("cape_mark_marches", "Cape of the Open March", "cape", "#2f6a78", 900, slot="cape", defence=10, devotion_bonus=2, req={})
item("discernment_staff", "Staff of discernment", "staff", "#d8b13c", 0, slot="weapon", style="melee", family="quarterstaff",
     power=14, accuracy=18, speed=4, damage="crush", two_handed=True, req={}, quest=True)
item("emerald_seal", "Emerald royal seal", "scroll", "#35d18a", 1, quest=True)
item("sapphire_seal", "Sapphire royal seal", "scroll", "#3f7fe8", 1, quest=True)
item("knight_crest", "Black Knight's crest", "amulet", "#c8283a", 120)

recipe("range", "Roast fowl", "cooking", 1, 25, {"raw_fowl": 1}, "roast_fowl", burn=True)
recipe("range", "Roast beef", "cooking", 5, 40, {"raw_beef": 1}, "roast_beef", burn=True)
recipe("loom", "Woollen cloth", "tailoring", 1, 22, {"wool": 2}, "linen")
recipe("workbench", "Fletched arrows x30", "fletching", 3, 45, {"oak_log": 1, "feather": 5}, "arrows", 30)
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
    # The veins above adamantine are few and slow to return: each teaches more.
    rich = 1.0 if n < 6 else 2.0 + 0.3 * (n - 6)
    res(f"{tid}_rock", f"{metal} vein", "rock", color, "mining", lvl, int((22 + n * 24) * rich), f"{tid}_ore", "Mine", 8 + n * 3, max(0.25, 0.7 - n * 0.05), "pickaxe")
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
    station(f"shrine_{arm.lower()}", f"Shrine of {arm}", f"shrine_{arm.lower()}", "#8dffc0", "Meditate", principle=arm)

station("offering_bowl", "Offering table", "offering", "#f2c84a", "Offer at")
for bid, b in BOOKS.items():
    if not b.get("vision"):
        station(f"lectern_{bid}", b["title"], "lectern", "#e8d8b0", "Read", book=bid)
recipe_offer = [("Offer barley bread", {"bread": 1}, 60), ("Offer rivermint", {"river_herb": 2}, 90), ("Offer an old relic", {"relic": 1}, 320)]
recipes["offering_bowl"] = [dict(name=n, skill="devotion", level=1, xp=x, inputs=i, output="", qty=0, burn=False) for n, i, x in recipe_offer]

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
build(n_, "house", [(43, 26), (49, 26)])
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

# Lecterns, temples and holy places
put(g, "lectern_hymn_rivers", [(24, 10)])
put(s, "lectern_seven_arms", [(31, 41)]); put(s, "lectern_two_seers", [(13, 11)]); put(s, "lectern_sovereign_rule", [(36, 45)])
put(s, "offering_bowl", [(25, 15)])
build(s, "monastery", [(9, 8)]); build(s, "statue_small", [(9, 13)])
put(a, "lectern_kings_charter", [(36, 12)]); put(a, "lectern_makers_made", [(24, 12)])
build(a, "statue_small", [(34, 11)])
put(n_, "lectern_monad_vessel", [(12, 18)]); put(n_, "lectern_logos_treatise", [(26, 18)]); put(n_, "lectern_empty_names", [(52, 8)])
build(n_, "temple", [(36, 19)]); build(n_, "statue_small", [(36, 22)]); put(n_, "prayer_altar", [(38, 22)]); put(n_, "offering_bowl", [(34, 22)])
put(d, "lectern_black_catechism", [(30, 10)])

# Beyond the veil: another place, where the Lady does not remember the prophet.
v = area("veil", "Between the Rivers", [32, 32], [16, 27], ["#3a4a78", "#34426c", "#415486"], "#8fd0c0", "#1c1c44", "#0c0c24", "crystal_reed", "#9df2d0", 97, 40)
v["water"] = [[1, 15, 30, 3]]
v["paths"] = [[15, 6, 3, 23]]
build(v, "column", [(x, y) for x in (11, 21) for y in (6, 10)])
put(v, "lectern_architect_note", [(22, 8)]); put(v, "resonance_bloom", [(6, 8), (8, 5), (25, 24), (27, 22)])
folk(v, "river_lady", [(16, 7)])
station("veil_door", "Way between the rivers", "rift", "#c49cff", "Step through", dest="veil", arrive=[16, 25], require={"skill": ["dimensional_studies", 5]})
s["objects"].append(["veil_door", 52, 8])
road("veil", "veil_return", "Way back to the Sanctuary", "sanctuary", [50, 10], {}, 16, 29)

# People who see the Lady differently, and one who cannot leave.
folk(s, "brother_ilan", [(11, 11)]); folk(s, "vesh", [(41, 37)])
folk(g, "nameless_wanderer", [(36, 24)])

# ------------------------------------------------------- the Obsidian Marches
def task(k, name, model, color, verb, done): station(k, name, model, color, verb, task=True, done=done)
FACES = ["Authority", "Hierarchy", "Conquest", "Assimilation", "Sacrifice", "Perpetuity"]
for face in FACES:
    task(f"face_{face.lower()}", f"Face of {face}", "face", "#d8283a", "Topple", f"The Face of {face} cracks and falls.")
for i in (1, 2, 3):
    task(f"cage_{i}", "Prison cage", "cage", "#5a5048", "Unlock", "The lock gives. The one inside looks at the open door for a long time.")

m = area("marches", "The Obsidian Marches", [64, 64], [6, 32], ["#4a3f44", "#433940", "#52464a"], "#6a5a54", "#241a20", "#3a1c24", "dead_tree", "#3a2a2e", 113, 190, pvp=[40, 46, 22, 16])
m["paths"] = [[2, 31, 58, 3], [30, 4, 3, 56]]
m["walls"] = [[40, 22, 19, 1], [40, 42, 19, 1], [40, 22, 1, 8], [40, 35, 1, 8], [58, 23, 1, 19]]
build(m, "tent", [(11, 27), (11, 37), (23, 40), (27, 44), (21, 47)])
build(m, "ruin_house", [(12, 12), (19, 9), (14, 20), (24, 15)])
build(m, "tower", [(39, 21), (57, 21), (39, 42), (57, 42)])
build(m, "black_cube", [(49, 26)]); build(m, "banner_black", [(38, 29), (38, 36), (54, 9), (58, 9)])
for i, spot in enumerate([(16, 7), (25, 9), (44, 11), (52, 33), (36, 50), (14, 53)]):
    put(m, f"face_{FACES[i].lower()}", [spot])
for i, spot in enumerate([(20, 42), (25, 47), (28, 40)]):
    put(m, f"cage_{i + 1}", [spot])
put(m, "bank", [(8, 28)]); put(m, "range", [(8, 36)]); put(m, "prayer_altar", [(12, 34)])
put(m, "silversteel_rock", [(48, 52), (52, 55), (56, 50)]); put(m, "mithralite_rock", [(46, 58), (58, 58)]); put(m, "yew_tree", [(10, 48), (8, 52)])
folk(m, "captain_rhaz", [(10, 30)]); folk(m, "overseer_skarn", [(24, 43)])
folk(m, "obsidian_legionary", [(21, 20), (26, 22), (20, 37), (26, 37), (36, 28), (36, 38), (44, 32)])
folk(m, "legion_archer", [(24, 26), (18, 45), (46, 26), (52, 40)])
folk(m, "black_priest", [(46, 13), (50, 16), (54, 34)])
folk(m, "corrupted_knight", [(48, 38), (54, 28), (44, 52), (54, 56)])

iv = area("ironvale", "Ironvale under Siege", [40, 44], [20, 37], ["#6a6258", "#625a50", "#726a60"], "#8a7a66", "#4a4440", "#8a98a8", "pine", "#2a4a3a", 131, 45)
iv["paths"] = [[19, 4, 3, 37]]
for x in list(range(5, 18)) + list(range(23, 36)):
    build(iv, "palisade", [(x, 22)])
build(iv, "house", [(9, 33), (31, 33)]); build(iv, "tent", [(10, 8), (29, 8)]); build(iv, "banner_black", [(17, 6), (23, 6)]); build(iv, "banner_emerald", [(17, 30), (23, 30)])
put(iv, "iron_rock", [(5, 28), (6, 30), (34, 28)]); put(iv, "steel_rock", [(35, 30), (33, 26)]); put(iv, "anvil", [(14, 34)]); put(iv, "furnace", [(12, 34)])
put(iv, "range", [(26, 34)]); put(iv, "spring", [(28, 30)])
folk(iv, "emerald_knight", [(18, 26), (22, 26)]); folk(iv, "miner_wat", [(16, 32)])
folk(iv, "raider", [(12, 14), (18, 13), (24, 14), (30, 13), (15, 10), (26, 10)]); folk(iv, "siege_captain", [(20, 5)])

ct = area("cube_temple", "Temple of the Black Cube", [40, 52], [20, 46], ["#2a242e", "#26202a", "#302a36"], "#5a2a34", "#100c14", "#05040a", "black_spire", "#1a141e", 149, 30)
ct["paths"] = [[19, 8, 3, 41]]
ct["walls"] = [[8, 34, 10, 1], [23, 34, 10, 1], [8, 22, 10, 1], [23, 22, 10, 1], [8, 2, 1, 33], [32, 2, 1, 33]]
build(ct, "column", [(x, y) for x in (16, 24) for y in (8, 14, 28, 40)]); build(ct, "black_cube", [(20, 4)]); build(ct, "banner_black", [(15, 6), (25, 6)])
put(ct, "lectern_cube_ledger", [(29, 30)])
folk(ct, "black_priest", [(13, 28), (27, 28), (13, 16), (27, 16)]); folk(ct, "corrupted_knight", [(16, 25), (24, 19)])
folk(ct, "high_priest", [(20, 11)])

a["paths"].append([40, 33, 18, 3])
road("aurelheim", "road_marches", "Black road to the Marches", "marches", [6, 34], open_to("beneath_abbey"), 57, 34)
road("marches", "road_back_marches", "Road to Aurelheim", "aurelheim", [55, 34], {}, 3, 32)
road("aurelheim", "road_ironvale", "Track to Ironvale", "ironvale", [20, 39], open_to("black_banner"), 56, 42)
road("ironvale", "road_from_ironvale", "Track to Aurelheim", "aurelheim", [54, 42], {}, 20, 41)
road("marches", "road_cube", "Doors of the Black Temple", "cube_temple", [20, 46], open_to("six_faces"), 56, 8)
road("cube_temple", "road_from_cube", "Doors to the Marches", "marches", [54, 8], {}, 20, 49)

# ------------------------------------------------------- the Pale Wilderness
STONES = ["First", "Kept", "Last"]
for stone in STONES:
    task(f"memory_{stone.lower()}", f"{stone} memory stone", "obelisk", "#9fd8ff", "Listen to",
         f"Frost runs off the {stone.lower()} stone. Something in it is still counting.")
pw = area("pale", "The Pale Wilderness", [60, 60], [24, 4], ["#c6ccd6", "#bac2ce", "#d2d8e0"], "#8e94a2", "#6e7888", "#c2cad8", "snow_pine", "#44646a", 173, 120, level=34)
pw["paths"] = [[23, 0, 3, 35], [25, 32, 21, 3], [43, 11, 3, 22]]
build(pw, "tent", [(11, 9), (13, 17)]); build(pw, "last_gate", [(42, 8)]); build(pw, "ruin_house", [(6, 14), (34, 40), (50, 26)])
build(pw, "obelisk_tall", [(39, 12), (49, 12)])
put(pw, "range", [(17, 14)]); put(pw, "bank", [(29, 9)]); put(pw, "spring", [(30, 16)]); put(pw, "prayer_altar", [(17, 8)])
put(pw, "memory_first", [(6, 47)]); put(pw, "memory_kept", [(53, 51)]); put(pw, "memory_last", [(54, 6)])
put(pw, "mithralite_rock", [(48, 48), (52, 45)])
folk(pw, "tzira", [(19, 11)])
folk(pw, "pale_wraith", [(10, 28), (14, 34), (7, 38), (16, 30), (11, 23), (5, 31), (15, 41)])
folk(pw, "rime_troll", [(24, 44), (32, 49), (16, 51), (38, 53), (27, 55)])
folk(pw, "architect_sentinel", [(39, 25), (50, 20), (47, 40), (53, 34), (37, 19)])
folk(pw, "gate_warden", [(44, 13)])
M["ironvale"]["level"] = 22
M["marches"]["level"] = 20

folk(a, "dame_ysara", [(36, 30)]); folk(n_, "warden_hapu", [(46, 30)])
folk(s, "sister_neru", [(20, 30)]); folk(s, "aster", [(36, 30)]); folk(pw, "unit_seven", [(28, 14)])

# ------------------------------------------------------- the Saturnian Depths
for n in (1, 2, 3):
    task(f"governor_{n}", "Stopped governor", "anvil", "#d8a83a", "Wind", "The weights drop, the arms spread, and somewhere far off a wheel steadies.")
dp = area("depths", "The Saturnian Depths", [56, 72], [28, 66], ["#4a4642", "#423f3c", "#524d46"], "#8a7648", "#5a4a32", "#14100c", "cog_pillar", "#7a6a48", 191, 70, haven=True, level=38)
dp["paths"] = [[27, 6, 3, 63], [10, 40, 36, 3]]
dp["walls"] = [[1, 55, 25, 1], [31, 55, 24, 1], [1, 30, 25, 1], [31, 30, 24, 1], [1, 14, 25, 1], [31, 14, 24, 1]]
build(dp, "great_gear", [(6, 58), (46, 58), (6, 17), (46, 17)]); build(dp, "pipe_stack", [(x, y) for x in (24, 32) for y in (10, 22, 34, 48, 60)])
build(dp, "clockface", [(26, 2)])
put(dp, "bank", [(20, 62)]); put(dp, "range", [(36, 62)]); put(dp, "spring", [(22, 66)]); put(dp, "prayer_altar", [(34, 66)])
put(dp, "lectern_tally_of_hours", [(33, 58)])
put(dp, "governor_1", [(5, 49)]); put(dp, "governor_2", [(50, 35)]); put(dp, "governor_3", [(8, 24)])
put(dp, "mithralite_rock", [(48, 68), (52, 66), (6, 66)])
folk(dp, "tally", [(24, 58)])
folk(dp, "clock_drone", [(9, 46), (14, 36), (19, 48), (8, 33), (17, 44), (21, 34), (13, 50)])
folk(dp, "gear_hound", [(37, 36), (44, 48), (49, 45), (40, 51), (46, 33), (36, 47)])
folk(dp, "saturnian_automaton", [(12, 22), (20, 19), (36, 20), (45, 25), (18, 26), (40, 27)])
folk(dp, "regulator", [(28, 6)])
road("pale", "shaft_down", "Shaft into the Depths", "depths", [28, 68], open_to("pale_warden"), 32, 11)
road("depths", "shaft_up", "Shaft up to the snow", "pale", [31, 12], {}, 28, 70)

# ------------------------------------------------------ the Celestial Frontier
for n in (1, 2, 3):
    task(f"beacon_{n}", "Dark beacon", "prayer", "#9fd8ff", "Kindle", "The light goes up, and somewhere below a child points at a new star.")
cf = area("frontier", "The Celestial Frontier", [60, 80], [30, 74], ["#c8c4d8", "#bcb8d0", "#d2cee0"], "#8a84c0", "#6a62a0", "#070a1e", "star_crystal", "#9ab8ff", 211, 40, haven=True, level=44, stars=True)
# Islands of stone in the open sky; everything else is void. Paths are bridges.
cf["islands"] = [[20, 66, 20, 12], [14, 40, 32, 15], [2, 22, 16, 16], [42, 22, 16, 16], [18, 2, 24, 17]]
cf["paths"] = [[28, 54, 3, 13], [15, 37, 3, 4], [42, 37, 3, 4], [29, 18, 3, 23], [29, 67, 3, 6]]
build(cf, "star_arch", [(30, 65), (30, 17)]); build(cf, "obelisk_tall", [(22, 6), (38, 6), (16, 42), (43, 42)])
put(cf, "bank", [(23, 70)]); put(cf, "range", [(37, 70)]); put(cf, "spring", [(24, 74)]); put(cf, "prayer_altar", [(36, 74)])
put(cf, "lectern_last_ledger", [(34, 68)])
put(cf, "beacon_1", [(4, 24)]); put(cf, "beacon_2", [(55, 24)]); put(cf, "beacon_3", [(17, 52)])
folk(cf, "sela", [(26, 68)])
folk(cf, "star_husk", [(19, 45), (25, 49), (39, 45), (36, 50), (22, 43), (41, 51), (33, 44)])
folk(cf, "seraph_engine", [(6, 27), (12, 33), (47, 27), (53, 33), (50, 30), (9, 30)])
folk(cf, "administrator", [(30, 6)])
road("depths", "sky_stair", "Stair into the sky", "frontier", [30, 72], open_to("depths_regulator"), 40, 8)
road("frontier", "sky_down", "Stair down to the wheel", "depths", [40, 10], {}, 30, 77)

# ------------------------------------------------- beyond the sky, and outside time
for n in (1, 2, 3):
    task(f"gate_seal_{n}", "Gateway seal", "obelisk", "#9fd8ff", "Turn", "The seal turns a quarter and holds.")
put(cf, "gate_seal_1", [(3, 36)]); put(cf, "gate_seal_2", [(56, 36)]); put(cf, "gate_seal_3", [(43, 52)])
an = area("anchorage", "The Commonwealth Anchorage", [48, 56], [24, 50], ["#b8c4d0", "#acb8c6", "#c4ced8"], "#7a8aa8", "#566a8a", "#0a1430", "star_crystal", "#8affd8", 229, 22, haven=True, level=50, stars=True)
an["islands"] = [[12, 44, 24, 11], [4, 22, 40, 16], [14, 3, 20, 13]]
an["paths"] = [[23, 37, 3, 8], [23, 15, 3, 8]]
build(an, "star_arch", [(24, 43), (24, 14)]); build(an, "column", [(x, y) for x in (8, 39) for y in (24, 35)])
put(an, "bank", [(17, 49)]); put(an, "range", [(31, 49)]); put(an, "spring", [(16, 46)]); put(an, "prayer_altar", [(32, 46)])
put(an, "lectern_expedition_log", [(29, 52)])
folk(an, "envoy_talia", [(20, 50)]); folk(an, "captain_oren", [(36, 36)])
folk(an, "residue", [(10, 28), (15, 33), (19, 26), (29, 27), (33, 32), (9, 34), (38, 29)])
folk(an, "samael_echo", [(24, 7)])
road("frontier", "sky_gate", "The Celestial Gateway", "anchorage", [24, 52], open_to("beyond_gateway"), 21, 16)
road("anchorage", "gate_home", "Gateway to the Frontier", "frontier", [22, 15], {}, 24, 54)

tt = area("temple_time", "The Temple Outside Time", [48, 62], [24, 55], ["#d8ccae", "#cec2a4", "#e0d4b8"], "#b89a58", "#8a7a58", "#1a1028", "star_crystal", "#ffd88a", 233, 14, haven=True, level=55, stars=True)
tt["islands"] = [[15, 49, 18, 11], [6, 19, 36, 24], [15, 2, 18, 13]]
tt["paths"] = [[23, 42, 3, 8], [23, 14, 3, 6]]
build(tt, "column", [(x, y) for x in (19, 29) for y in (22, 28, 34, 40)]); build(tt, "statue_small", [(10, 22), (37, 22)]); build(tt, "throne", [(24, 3)])
put(tt, "bank", [(19, 53)]); put(tt, "range", [(29, 53)]); put(tt, "spring", [(18, 57)]); put(tt, "prayer_altar", [(30, 57)])
put(tt, "lectern_last_vision", [(27, 51)])
folk(tt, "keeper_of_hours", [(21, 52)])
folk(tt, "false_herald", [(10, 28), (14, 36), (36, 28), (33, 37), (12, 22), (38, 36)])
folk(tt, "archonic_king", [(24, 6)])
road("sanctuary", "time_door", "Door outside time", "temple_time", [24, 57], open_to("seven_rivers"), 19, 7)
road("temple_time", "time_exit", "Door to the Sanctuary", "sanctuary", [19, 9], {}, 24, 59)

# Where each of the seven rivers can be touched.
RIVER_MARKS = [("greenriver", 38, 20), ("sanctuary", 12, 30), ("aurelheim", 30, 50), ("nefershal", 18, 43), ("marches", 10, 56), ("ironvale", 34, 34), ("pale", 8, 52)]
for n, (region, x, y) in enumerate(RIVER_MARKS, 1):
    task(f"river_{n}", "Riverhead stone", "spring", "#6ad8e8", "Wash at", "The water is cold, and going somewhere.")
    put(M[region], f"river_{n}", [(x, y)])

# ------------------------------------------- the Impossible Tower, and the war
for n in (1, 2, 3):
    task(f"white_pine_{n}", "Whispering white pine", "oak", "#dfe8ee", "Listen at", "The needles move with no wind. It sounds like counting.")
    task(f"tank_{n}", "Sealed glass tank", "cage", "#4ab8a8", "Open", "Old water runs out across the floor. What was in it is long past waking.")
    task(f"muster_{n}", "Muster drum", "bench", "#2f9a6a", "Beat", "The sound goes out over the fields, and after a while another answers.")
    task(f"horn_{n}", "Bridge horn", "bench", "#3f7fe8", "Sound", "The note runs along the water to the next bridge.")
    task(f"archon_standard_{n}", "Archonic standard", "face", "#e8b020", "Pull down", "The gold eagle topples into the ash.")
put(pw, "white_pine_1", [(4, 24)]); put(pw, "white_pine_2", [(12, 45)]); put(pw, "white_pine_3", [(30, 57)])
folk(pw, "pale_wolf", [(6, 27), (10, 33), (3, 44), (20, 46), (24, 55), (36, 56)])
build(pw, "impossible_tower", [(48, 54)])
road("pale", "tower_door", "Door of the Impossible Tower", "tower", [20, 51], open_to("pale_forest"), 48, 57)

tw = area("tower", "The Impossible Tower", [40, 58], [20, 49], ["#b8bccc", "#adb1c2", "#c3c7d6"], "#7a7ea0", "#4a4c66", "#161830", "star_crystal", "#b8a8ff", 251, 12, haven=True, level=34, stars=True)
tw["islands"] = [[10, 44, 20, 11], [6, 22, 28, 16], [10, 3, 20, 13]]
tw["paths"] = [[19, 37, 3, 8], [19, 15, 3, 8]]
build(tw, "column", [(x, y) for x in (8, 31) for y in (24, 35)]); build(tw, "pipe_stack", [(12, 5), (27, 5)])
put(tw, "bank", [(14, 48)]); put(tw, "range", [(26, 48)]); put(tw, "spring", [(13, 52)]); put(tw, "lectern_tower_notes", [(26, 52)])
put(tw, "tank_1", [(13, 8)]); put(tw, "tank_2", [(20, 5)]); put(tw, "tank_3", [(26, 9)])
folk(tw, "tower_watcher", [(11, 26), (15, 31), (26, 27), (29, 33), (24, 24)])
folk(tw, "failed_construct", [(13, 12), (18, 9), (23, 12), (27, 13), (16, 5)])
road("tower", "tower_out", "Down to the snow", "pale", [48, 58], {}, 20, 53)

sb = area("seven_bridges", "The Seven Bridges", [48, 66], [24, 60], ["#6a8a5a", "#627f52", "#739462"], "#9a9a94", "#5a6a50", "#9ab0c8", "pine", "#2a5a48", 257, 50, haven=True, level=40)
sb["water"] = [[1, y, 46, 4] for y in (14, 26, 38, 50)]
sb["paths"] = [[x, y, 3, 4] for x, y in [(12, 50), (34, 50), (23, 38), (8, 26), (37, 26), (15, 14), (30, 14)]] + [[12, 54, 25, 2], [23, 54, 3, 8]]
build(sb, "banner_emerald", [(19, 57), (29, 57)]); build(sb, "tent", [(10, 61), (38, 61)])
put(sb, "bank", [(17, 61)]); put(sb, "range", [(31, 61)]); put(sb, "spring", [(29, 63)])
put(sb, "horn_1", [(6, 45)]); put(sb, "horn_2", [(40, 33)]); put(sb, "horn_3", [(23, 8)])
folk(sb, "archon_soldier", [(10, 44), (18, 46), (32, 45), (13, 33), (30, 32), (20, 20), (33, 21)])
folk(sb, "archon_archer", [(39, 44), (6, 33), (41, 21), (10, 8), (36, 7)])
road("aurelheim", "bridges_road", "Road to the Seven Bridges", "seven_bridges", [24, 62], open_to("river_defense"), 30, 27)
road("seven_bridges", "bridges_back", "Road to Aurelheim", "aurelheim", [30, 29], {}, 24, 64)

bc = area("citadel", "The Black Citadel", [48, 62], [24, 55], ["#2e2830", "#27222a", "#363038"], "#5a3a30", "#2a2028", "#140c12", "black_spire", "#241a20", 263, 26, haven=True, level=44)
bc["paths"] = [[23, 6, 3, 52]]
bc["walls"] = [[6, 46, 16, 1], [27, 46, 15, 1], [6, 28, 16, 1], [27, 28, 15, 1], [6, 14, 16, 1], [27, 14, 15, 1], [6, 2, 1, 45], [41, 2, 1, 45]]
build(bc, "banner_black", [(20, 48), (28, 48), (20, 16), (28, 16)]); build(bc, "tower", [(8, 48), (38, 48)]); build(bc, "throne", [(24, 3)])
put(bc, "bank", [(18, 55)]); put(bc, "range", [(30, 55)]); put(bc, "spring", [(18, 58)])
folk(bc, "archon_soldier", [(12, 40), (19, 34), (30, 38), (35, 32), (14, 22), (33, 20)])
folk(bc, "archon_archer", [(10, 32), (37, 42), (19, 18), (30, 24)])
folk(bc, "archon_marshal", [(24, 6)])
road("marches", "citadel_gate", "Gate of the Black Citadel", "citadel", [24, 57], open_to("marches_freed"), 34, 8)
road("citadel", "citadel_out", "Back to the Marches", "marches", [34, 10], {}, 24, 59)

# the war reaches the old lands
put(n_, "muster_1", [(46, 24)]); put(a, "muster_2", [(24, 28)]); put(g, "muster_3", [(20, 30)])
folk(m, "archon_soldier", [(16, 24), (30, 45), (45, 20)])
put(m, "archon_standard_1", [(15, 27)]); put(m, "archon_standard_2", [(33, 49)]); put(m, "archon_standard_3", [(46, 12)])

# ------------------------------------------------- the Prophet's own campaign
task("seer_stone", "Standing stone", "obelisk", "#8fa090", "Sit at", "You sit until the stone is warm, or you are cold. It is hard to say which.")
h = area("hermitage", "The Hermitage above Greenriver", [36, 36], [18, 29], ["#7a8a62", "#72805a", "#83946a"], "#a89a7a", "#4a5040", "#b8c8e0", "pine", "#38603e", 167, 60)
h["paths"] = [[17, 8, 3, 27]]
build(h, "monastery", [(10, 15)]); build(h, "statue_small", [(24, 14)]); build(h, "well", [(13, 22)])
put(h, "seer_stone", [(18, 7)]); put(h, "herb_patch", [(25, 24), (27, 22), (26, 27)]); put(h, "range", [(12, 24)]); put(h, "cauldron", [(14, 26)]); put(h, "bank", [(22, 24)])
folk(h, "old_hathra", [(14, 18)])
station("road_hermitage", "Track to the hermitage", "waypost", "#d8b13c", "Climb", dest="hermitage", arrive=[18, 30], require={"campaign": "reed"})
g["objects"].append(["road_hermitage", 23, 4])
road("hermitage", "road_from_hermitage", "Path down to Greenriver", "greenriver", [24, 5], {}, 18, 33)
g["paths"].append([22, 4, 3, 24])
folk(g, "miller_orrin", [(31, 31)]); folk(s, "novice_ysolde", [(26, 19)])
folk(a, "prince_jacob", [(42, 14)]); folk(n_, "student_sean", [(22, 16)])

# --------------------------------------------------------------- creatures
N = {}
def drop(i, c, a=1, b=1): return dict(item=i, chance=c, min=a, max=b)
def foe(k, name, look, level, hp, attack, defence, hit, style, drops, aggro=0, respawn=25, colors=None, **kw):
    N[k] = dict(name=name, look=look, level=level, hp=hp, attack=attack, defence=defence, max_hit=hit, style=style, drops=drops,
                aggro=aggro, respawn=respawn, wander=3, hostile=True, range=1 if style == "melee" else 5, colors=colors or {}, **kw)
coins = lambda c, a, b: drop("copper_coin", c, a, b)
foe("goblin", "Goblin", "goblin", 3, 6, 2, 1, 1, "melee", [coins(1, 3, 14), drop("bone", 1), drop("bronze_dagger", 0.06), drop("arrows", 0.2, 4, 10)], colors={"skin": "#6fa04a", "cloth": "#6a4a30"})
foe("cultist_scout", "Obsidian scout", "cultist", 7, 16, 6, 4, 2, "melee", [coins(1, 8, 25), drop("sigil_stone", 0.4, 3, 8), drop("iron_dagger", 0.05)], colors={"skin": "#8a7a6a", "cloth": "#2a1c26"})
foe("dire_wolf", "Dire wolf", "wolf", 14, 30, 13, 10, 4, "melee", [drop("hide", 1), drop("bone", 0.6), drop("raw_venison", 0.4)], aggro=3, colors={"skin": "#6a6a72"})
foe("scarab", "Giant scarab", "scarab", 16, 26, 14, 24, 4, "melee", [coins(0.8, 10, 40), drop("resonance_crystal", 0.25), drop("relic", 0.08)], aggro=3, colors={"skin": "#1f6a6a"}, weak="crush")
foe("skeleton", "Restless skeleton", "skeleton", 12, 22, 11, 8, 3, "melee", [coins(1, 5, 30), drop("bone", 1), drop("iron_mace", 0.04), drop("arrows", 0.3, 6, 16)], aggro=3, respawn=40, colors={"skin": "#e0d8c0", "cloth": "#4a4440"}, weak="crush")
foe("obsidian_cultist", "Obsidian cultist", "cultist", 18, 32, 22, 12, 5, "sorcery", [coins(1, 20, 60), drop("sigil_stone", 0.7, 6, 20), drop("obsidian_legion_head", 0.03)], aggro=3, respawn=45, colors={"skin": "#7a6a60", "cloth": "#3a1020"}, weak="slash")
foe("black_knight", "The Black Knight of the Marches", "knight", 28, 75, 24, 20, 5, "melee",
    [drop("knight_crest", 1), drop("obsidian_dominion", 1), coins(1, 200, 400), drop("cooked_sturgeon", 1, 2, 4)],
    aggro=4, respawn=120, colors={"skin": "#2a2028", "cloth": "#1a1218"}, scale=1.55, boss=True, weak="crush",
    slam={"every": 10, "delay": 3, "damage": 6}, wears={"head": "obsidian_legion_head", "body": "obsidian_legion_body", "legs": "obsidian_legion_legs", "weapon": "obsidian_dominion", "cape": "sapphire_cape"})

OB = dict(skin="#4a5a3a", cloth="#1d171f")
foe("obsidian_legionary", "Obsidian legionary", "amphibinoid", 22, 34, 25, 14, 6, "melee", [coins(1, 20, 70), drop("obsidian_legion_legs", 0.03), drop("steel_longsword", 0.03)],
    aggro=3, respawn=35, colors=OB, wears={"head": "obsidian_legion_head", "body": "obsidian_legion_body", "weapon": "iron_scimitar"}, weak="stab")
foe("legion_archer", "Legion archer", "amphibinoid", 24, 30, 27, 12, 6, "archery", [coins(1, 20, 80), drop("arrows", 0.8, 10, 30), drop("obsidian_legion_head", 0.03)],
    aggro=3, respawn=35, colors=OB, wears={"body": "obsidian_legion_body", "weapon": "ash_shortbow"})
foe("black_priest", "Priest of the Cube", "cultist", 26, 34, 29, 14, 7, "sorcery", [coins(1, 30, 90), drop("sigil_stone", 0.7, 8, 24), drop("healing_draught", 0.25)],
    aggro=3, respawn=45, colors={"skin": "#8a7a6a", "cloth": "#2a0c14"}, weak="slash")
foe("corrupted_knight", "Corrupted knight", "knight", 30, 50, 32, 22, 8, "melee", [coins(1, 40, 120), drop("obsidian_legion_body", 0.04), drop("silversteel_bar", 0.12), drop("cooked_sturgeon", 0.3)],
    aggro=3, respawn=50, colors={"skin": "#6a5a60", "cloth": "#1d171f"}, wears={"head": "obsidian_legion_head", "body": "obsidian_legion_body", "legs": "obsidian_legion_legs", "weapon": "steel_longsword"}, weak="crush")
foe("raider", "Siege raider", "amphibinoid", 22, 32, 25, 12, 6, "melee", [coins(1, 20, 60), drop("cooked_trout", 0.5), drop("iron_bar", 0.2)],
    aggro=3, respawn=30, colors={"skin": "#6a5a3c", "cloth": "#3a1418"}, wears={"weapon": "iron_battleaxe"}, weak="stab")
foe("siege_captain", "Vrask, captain of the siege", "amphibinoid", 34, 90, 28, 20, 6, "melee", [coins(1, 200, 400), drop("cooked_sturgeon", 1, 2, 3)],
    aggro=3, respawn=120, colors=OB, scale=1.35, boss=True, wears={"head": "obsidian_legion_head", "body": "obsidian_legion_body", "legs": "obsidian_legion_legs", "weapon": "steel_warhammer", "cape": "sapphire_cape"},
    slam={"every": 11, "delay": 3, "damage": 11})
foe("high_priest", "The Obsidian High Priest", "cultist", 42, 120, 32, 24, 6, "sorcery", [coins(1, 500, 900), drop("sigil_stone", 1, 60, 120), drop("cooked_sturgeon", 1, 3, 5)],
    aggro=4, respawn=150, colors={"skin": "#a89880", "cloth": "#4a0c18"}, scale=1.6, boss=True, weak="stab",
    wears={"weapon": "staff_seven_mysteries", "neck": "seven_amulet"}, slam={"every": 10, "delay": 3, "damage": 9},
    wards={"every": 14, "styles": ["melee", "archery", "sorcery"]})

foe("pale_wraith", "Unremembered wraith", "wraith", 32, 44, 36, 18, 9, "sorcery", [coins(1, 40, 110), drop("sigil_stone", 0.6, 10, 30), drop("healing_draught", 0.25), drop("cooked_sturgeon", 0.2)],
    aggro=3, respawn=40, colors={"skin": "#dbe4ee", "cloth": "#8c9ab0"}, weak="slash")
foe("rime_troll", "Rime troll", "troll", 38, 84, 37, 22, 10, "melee", [coins(1, 60, 160), drop("bone", 1), drop("cooked_sturgeon", 0.5), drop("mithralite_bar", 0.08)],
    aggro=3, respawn=45, colors={"skin": "#93a8b8", "cloth": "#4c4a52"}, weak="stab", scale=1.15)
foe("architect_sentinel", "Architect sentinel", "sentinel", 40, 66, 41, 28, 11, "archery", [coins(1, 60, 180), drop("resonance_crystal", 0.5, 1, 3), drop("arrows", 0.6, 15, 40),
    drop("mantid_chitin_head", 0.04), drop("mantid_chitin_legs", 0.04), drop("mantid_chitin_body", 0.025)],
    aggro=3, respawn=50, colors={"skin": "#cfd8b0", "cloth": "#6fae8a"}, weak="crush")
foe("gate_warden", "The Warden of the Last Gate", "sentinel", 46, 190, 36, 25, 8, "melee", [coins(1, 800, 1400), drop("cooked_sturgeon", 1, 3, 5), drop("mantid_chitin_head", 0.5), drop("mantid_chitin_legs", 0.5)],
    aggro=4, respawn=150, colors={"skin": "#e8ecd8", "cloth": "#3f8a9a"}, scale=1.75, boss=True, weak="crush",
    slam={"every": 11, "delay": 3, "damage": 11}, wards={"every": 16, "styles": ["sorcery", "melee", "archery"]})

foe("clock_drone", "Clockwork drone", "drone", 38, 52, 40, 26, 8, "archery", [coins(1, 80, 200), drop("arrows", 0.6, 20, 50), drop("resonance_crystal", 0.3, 1, 3), drop("cooked_sturgeon", 0.3)],
    aggro=3, respawn=40, colors={"skin": "#b8924a", "cloth": "#5a6478"}, weak="crush")
foe("gear_hound", "Gear hound", "gearhound", 42, 62, 42, 24, 9, "melee", [coins(1, 90, 220), drop("cooked_sturgeon", 0.4), drop("mithralite_bar", 0.08)],
    aggro=3, respawn=45, colors={"skin": "#7a8090", "cloth": "#c89838"}, weak="stab")
foe("saturnian_automaton", "Saturnian automaton", "automaton", 46, 84, 43, 34, 10, "melee", [coins(1, 120, 300), drop("cooked_sturgeon", 0.5), drop("mithralite_bar", 0.15),
    drop("saturnian_head", 0.03), drop("saturnian_legs", 0.03), drop("saturnian_body", 0.02)],
    aggro=3, respawn=50, colors={"skin": "#5a6478", "cloth": "#d8a83a"}, weak="crush")
foe("regulator", "The Regulator", "automaton", 56, 200, 44, 30, 12, "melee", [coins(1, 2000, 3500), drop("cooked_sturgeon", 1, 4, 6), drop("saturnian_body", 0.5)],
    aggro=4, respawn=160, colors={"skin": "#c8a048", "cloth": "#8a2a20"}, scale=1.9, boss=True, weak="crush",
    slam={"every": 10, "delay": 3, "damage": 14}, wards={"every": 15, "styles": ["archery", "sorcery", "melee"]})

foe("star_husk", "Star husk", "husk", 50, 64, 45, 30, 9, "sorcery", [coins(1, 150, 350), drop("sigil_stone", 0.6, 20, 50), drop("cooked_sturgeon", 0.4), drop("healing_draught", 0.3)],
    aggro=3, respawn=45, colors={"skin": "#cfd8ff", "cloth": "#232850"}, weak="slash")
foe("seraph_engine", "Seraph engine", "seraph", 54, 86, 46, 36, 10, "archery", [coins(1, 180, 420), drop("arrows", 0.7, 30, 80), drop("cooked_sturgeon", 0.5), drop("mithralite_bar", 0.2)],
    aggro=3, respawn=50, colors={"skin": "#e8e4f4", "cloth": "#d8b13c"}, weak="crush")
foe("administrator", "The Last Administrator", "administrator", 66, 190, 45, 32, 10, "sorcery", [coins(1, 4000, 7000), drop("cooked_sturgeon", 1, 5, 8), drop("sevenfold_bar", 0.5)],
    aggro=4, respawn=180, colors={"skin": "#c8d0b0", "cloth": "#141830"}, scale=1.8, boss=True, weak="stab",
    slam={"every": 10, "delay": 3, "damage": 11}, wards={"every": 14, "styles": ["sorcery", "archery", "melee"]})

foe("residue", "Residue of the harvest", "husk", 60, 68, 47, 32, 9, "sorcery", [coins(1, 200, 450), drop("sigil_stone", 0.6, 30, 70), drop("cooked_sturgeon", 0.5), drop("healing_draught", 0.3)],
    aggro=3, respawn=45, colors={"skin": "#ff8a7a", "cloth": "#3a0c10"}, weak="slash")
foe("samael_echo", "The Echo of Samael", "husk", 72, 200, 50, 32, 12, "sorcery", [coins(1, 6000, 9000), drop("cooked_sturgeon", 1, 5, 8)],
    aggro=4, respawn=200, colors={"skin": "#ff5a4a", "cloth": "#14060a"}, scale=2.3, boss=True, weak="slash",
    slam={"every": 10, "delay": 3, "damage": 13}, wards={"every": 15, "styles": ["melee", "sorcery", "archery"]})
foe("false_herald", "Herald of the First", "seraph", 64, 80, 48, 36, 9, "archery", [coins(1, 250, 500), drop("arrows", 0.7, 40, 90), drop("cooked_sturgeon", 0.5), drop("sevenfold_bar", 0.04)],
    aggro=3, respawn=50, colors={"skin": "#ffd8a0", "cloth": "#a81c2a"}, weak="crush")
foe("archonic_king", "The Archonic King", "knight", 80, 250, 53, 34, 13, "melee", [coins(1, 9000, 14000), drop("cooked_sturgeon", 1, 6, 9), drop("sevenfold_bar", 1, 1, 2)],
    aggro=4, respawn=240, colors={"skin": "#d8c0a0", "cloth": "#4a0810"}, scale=1.9, boss=True, weak="crush", crown="#ff3a3a",
    slam={"every": 10, "delay": 3, "damage": 14}, wards={"every": 14, "styles": ["archery", "melee", "sorcery"]},
    wears={"body": "obsidian_legion_body", "legs": "obsidian_legion_legs", "weapon": "obsidian_dominion", "cape": "mantle_of_sovereignty"})

foe("pale_wolf", "White wolf", "wolf", 30, 44, 26, 18, 5, "melee", [drop("hide", 1), drop("bone", 0.6), drop("raw_venison", 0.4)], aggro=3, colors={"skin": "#dfe4ea"}, weak="stab")
foe("tower_watcher", "Tower watcher", "drone", 34, 50, 28, 22, 6, "archery", [coins(1, 40, 110), drop("arrows", 0.6, 10, 30), drop("resonance_crystal", 0.3)],
    aggro=3, respawn=40, colors={"skin": "#b8b0d8", "cloth": "#4a4c66"}, weak="crush")
foe("failed_construct", "Unfinished construct", "sentinel", 36, 56, 29, 24, 6, "melee", [coins(1, 50, 120), drop("cooked_sturgeon", 0.3), drop("sigil_stone", 0.4, 6, 18)],
    aggro=3, respawn=45, colors={"skin": "#a898b0", "cloth": "#4ab8a8"}, weak="crush")
ARCHON = dict(skin="#c8a888", cloth="#3a1418")
foe("archon_soldier", "Archonic soldier", "knight", 42, 62, 36, 28, 8, "melee", [coins(1, 60, 160), drop("cooked_sturgeon", 0.35), drop("silversteel_bar", 0.1)],
    aggro=3, respawn=40, colors=ARCHON, wears={"head": "obsidian_legion_head", "body": "obsidian_legion_body", "weapon": "steel_longsword", "shield": "steel_shield"}, weak="crush")
foe("archon_archer", "Archonic bowman", "human", 42, 54, 36, 22, 8, "archery", [coins(1, 60, 160), drop("arrows", 0.8, 20, 40), drop("cooked_sturgeon", 0.25)],
    aggro=3, respawn=40, colors=ARCHON, wears={"body": "obsidian_legion_body", "weapon": "ash_shortbow"}, weak="slash")
foe("archon_marshal", "Marshal of the Black Citadel", "knight", 54, 185, 45, 30, 12, "melee", [coins(1, 1500, 2500), drop("cooked_sturgeon", 1, 3, 5), drop("silversteel_bar", 1, 2, 4)],
    aggro=4, respawn=180, colors=ARCHON, scale=1.6, boss=True, weak="crush", crown="#e8b020",
    slam={"every": 11, "delay": 3, "damage": 15}, wards={"every": 16, "styles": ["archery", "sorcery", "melee"]},
    wears={"head": "obsidian_legion_head", "body": "obsidian_legion_body", "legs": "obsidian_legion_legs", "weapon": "obsidian_dominion", "cape": "sapphire_cape"})

# ------------------------------------------------- the great beasts of the wild
item("giants_knuckle", "Giant's knucklebone", "ring", "#d8c8a0", 1800, slot="ring", power=6, defence=2, req={}, quest=True)
item("serpent_eyes", "Necklace of the serpent's eyes", "amulet", "#7ad858", 2400, slot="neck", accuracy=8, power=3, req={}, quest=True)
item("pharaoh_hands", "Gauntlets of the Clockwork Pharaoh", "gloves", "#e8b83a", 3200, slot="hands", defence=9, accuracy=5, power=4, req={}, quest=True)
item("dragonscale_shield", "Dragonscale shield", "shield", "#8ad8e8", 6000, slot="shield", defence=34, power=2, req={"defense": 40}, quest=True)
foe("hill_giant", "Grum, the hill giant", "troll", 38, 170, 34, 22, 11, "melee", [coins(1, 300, 600), drop("bone", 1, 3, 6), drop("cooked_sturgeon", 1, 2, 4), drop("mithralite_bar", 0.5)],
    aggro=3, respawn=200, colors={"skin": "#b89070", "cloth": "#5a4a2a"}, scale=2.2, boss=True, weak="stab",
    slam={"every": 9, "delay": 4, "damage": 14, "shape": "turns", "warn": "lifts both fists. Get close, or get away!"})
foe("seven_eyed_serpent", "The Seven-Eyed Serpent", "serpent", 46, 230, 60, 26, 18, "melee", [coins(1, 500, 900), drop("healing_draught", 1, 2, 4), drop("resonance_crystal", 1, 3, 8)],
    aggro=3, respawn=220, colors={"skin": "#3a7a4a", "cloth": "#d8c878"}, scale=1.3, boss=True, weak="slash", venom=24)
foe("tomb_scarab", "Tomb scarab", "scarab", 30, 20, 26, 18, 3, "melee", [coins(0.6, 10, 40)], aggro=4, colors={"skin": "#a88028"}, weak="crush")
foe("clockwork_pharaoh", "The Clockwork Pharaoh", "pharaoh", 56, 190, 42, 30, 10, "sorcery", [coins(1, 900, 1600), drop("cooked_sturgeon", 1, 3, 5), drop("sigil_stone", 1, 50, 120)],
    aggro=3, respawn=240, colors={"skin": "#d8a83a", "cloth": "#2257b8"}, scale=1.7, boss=True, weak="crush",
    summon={"type": "tomb_scarab", "count": 2, "at": [50]},
    slam={"every": 11, "delay": 3, "damage": 12, "warn": "points at the ground. Move!"})
foe("frost_dragon", "The Forgotten Dragon of Frostpeak", "dragon", 68, 260, 48, 34, 10, "melee", [coins(1, 3000, 6000), drop("cooked_sturgeon", 1, 4, 8), drop("sevenfold_bar", 1, 1, 3)],
    aggro=4, respawn=300, colors={"skin": "#7ab0c8", "cloth": "#e8f0f4"}, scale=1.5, boss=True, weak="stab",
    slam={"every": 9, "delay": 3, "damage": 16, "shape": "line", "warn": "draws a long breath. Out of its path!"})

foe("cow", "Cow", "cow", 2, 8, 1, 1, 1, "melee", [drop("raw_beef", 1), drop("hide", 1), drop("bone", 1)], colors={"skin": "#8a5a3a"})
foe("sheep", "Sheep", "sheep", 1, 7, 1, 1, 1, "melee", [drop("wool", 1), drop("bone", 1)], colors={"skin": "#ece6d8"})
foe("chicken", "Chicken", "chicken", 1, 3, 1, 1, 1, "melee", [drop("raw_fowl", 1), drop("feather", 1, 5, 15), drop("bone", 1)], colors={"skin": "#f4f0e6"})

def person(k, name, look="human", skin="#d8ad88", cloth="#6a5a48", hair="#4a3426", wears=None, eyes="#4a2f1e", **kw):
    N[k] = dict(name=name, look=look, hostile=False, colors=dict(skin=skin, cloth=cloth, hair=hair, eyes=eyes), wears=wears or {}, wander=0, level=0, hp=1, **kw)
person("elder_maren", "Elder Maren", cloth="#6a7a4a", hair="#c8c4bc", trim="#c8b060", robe=True)
person("pilgrim_anwe", "Anwe, a stranger", cloth="#8a7a5a", hair="#2a1c14", hood="#8a7a5a")
person("smith_bram", "Bram the smith", skin="#b88a68", cloth="#4a3a30", wears={"hands": "leather_gloves"}, apron="#6a4426", beard="#3a2618")
person("merchant_tilda", "Tilda the merchant", cloth="#8a3a4a", hair="#c87a38", apron="#d8c8a0", pouch="#8a5a2a")
person("moshe_reed", "Moshe Reed, Prophet of Min-Hapi", skin="#d0a078", cloth="#1f8a5e", hair="#5a3a22",
       wears={"neck": "seven_amulet"}, hood="#146a46", trim="#f0e8d0", staff="#d8b13c", robe=True, beard="#5a3a22")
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

# Reed's campaign has its own cast: the others have not yet met him.
def early(k, name, **kw): person(k, name, only="reed", **kw)
early("old_hathra", "Hathra, an old keeper", cloth="#8a8a78", hair="#e8e4d0", hood="#6a6a58", robe=True)
early("miller_orrin", "Orrin the miller", cloth="#b8a888", hair="#5a3a22", apron="#e8e0d0", beard="#8a7a66")
early("novice_ysolde", "Ysolde, a novice", cloth="#e9e4cf", hair="#8a5a2a", robe=True)
early("prince_jacob", "Jacob, a prince", cloth="#2f8a5a", hair="#6a4426", wears={"body": "iron_body", "legs": "iron_legs", "weapon": "iron_longsword", "cape": "wool_cape"})
early("student_sean", "Sean, a student", skin="#c89870", cloth="#4a6aa8", hair="#141018", robe=True)

person("captain_rhaz", "Rhaz of the Open Current", look="amphibinoid", skin="#3f6a5a", cloth="#2f6a78", eyes="#ffb020", wears={"body": "steel_body", "weapon": "steel_spear"})
person("overseer_skarn", "Skarn, a bound overseer", look="amphibinoid", skin="#6a5a3c", cloth="#2a1c26", eyes="#c8442a")
person("miner_wat", "Wat of Ironvale", skin="#b88a68", cloth="#5a4a38", hair="#6a4426", apron="#4a3a2a", pouch="#6a4426", beard="#6a4426")
person("brother_ilan", "Brother Ilan", cloth="#b8b0a0", hair="#8a8478", hood="#8a8478", robe=True)
person("vesh", "Vesh, once of the legion", look="amphibinoid", skin="#5c7a4a", cloth="#4a4440", eyes="#ffb020")
person("nameless_wanderer", "A nameless wanderer", cloth="#4a4a52", hair="#2a2a30", hood="#3a3a42", staff="#8a8f96")
person("river_lady", "The Lady between the rivers", look="minhapi", skin="#0f8a55")

person("tzira", "Tz'ira, the Architect who stayed", look="mantid", skin="#c8d0a0", cloth="#5a7080", eyes="#9fd8ff", trim="#cfd8e8", robe=True)

person("dame_ysara", "Dame Ysara, Knight-Marshal", cloth="#14704a", hair="#8a5a2a",
       wears={"body": "emerald_knight_body", "legs": "emerald_knight_legs", "weapon": "steel_longsword", "cape": "knights_cape"})
person("warden_hapu", "Hapu, Sapphire Guardian", skin="#b88058", cloth="#173a8a",
       wears={"body": "sapphire_guard_body", "legs": "sapphire_guard_legs", "weapon": "steel_spear", "cape": "guardians_cape"})
person("sister_neru", "Sister Neru of the Seven-Armed Order", skin="#a87850", cloth="#1f8a5e", hair="#141018", hood="#e9e4cf", trim="#d8b13c", robe=True)
person("aster", "Aster of the Radiant Path", look="pleiadian", skin="#e8c8a8", cloth="#dfe6f4", hair="#e8d890", eyes="#59b8ff", trim="#59b8ff", robe=True)
person("unit_seven", "Unit Seven, last of the Saturnian Wardens", look="machine", skin="#5a6478", cloth="#3a3f4a", trim="#d8a83a", staff="#d8a83a")

person("tally", "Tally, the counting-engine", look="machine", skin="#a8844a", cloth="#4a4038")

person("sela", "Sela, who keeps the last beacon", look="pleiadian", skin="#e8c8a8", cloth="#c8c4e8", hair="#f0ecd8", eyes="#59b8ff", trim="#d8b13c", robe=True)

person("envoy_talia", "Talia, envoy of the Seven Stars", look="pleiadian", skin="#e8c8a8", cloth="#3a5aa8", hair="#f0e0a0", eyes="#59b8ff", trim="#e0e8f8")
person("captain_oren", "Oren of the lost expedition", look="pleiadian", skin="#c8a088", cloth="#6a6a78", hair="#c8c4bc", eyes="#59b8ff", trim="#d8a83a", beard="#c8c4bc")
person("keeper_of_hours", "The keeper of no hours", cloth="#d8ccae", hair="#f0ece0", hood="#b89a58", robe=True)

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
SHOPS["captain_rhaz"] = dict(name="Open Current stores", stock=["cooked_sturgeon", "healing_draught", "arrows", "sigil_stone", "steel_longsword", "steel_body", "steel_legs",
    dict(item="silversteel_longsword", faction="open_current", rep=100), dict(item="silversteel_body", faction="open_current", rep=100)])
# ---------------------------------------------------- what standing opens
def ranked(faction, rep, *items): return [dict(item=i, faction=faction, rep=rep) for i in items]
def suit(sid): return [f"{sid}_{part}" for part in ("head", "body", "legs")]
SHOPS["merchant_tilda"]["stock"] += ranked("free_merchants", 50, "healing_draught") + ranked("free_merchants", 150, "cooked_sturgeon") + ranked("free_merchants", 400, "river_ring")
SHOPS["keeper_ysolde"]["stock"] += ranked("covenant", 150, "prophetic_head", "prophetic_body", "prophetic_legs")
SHOPS["captain_rhaz"]["stock"] += ranked("open_current", 400, "silversteel_legs", "silversteel_spear")
SHOPS["dame_ysara"] = dict(name="The Knights' stores", stock=["cooked_sturgeon", "steel_shield"] + ranked("emerald_knights", 50, "silversteel_greatsword")
    + ranked("emerald_knights", 150, "knights_cape", "crossbow"))
SHOPS["warden_hapu"] = dict(name="The Guardians' stores", stock=["cooked_sturgeon", "arrows"] + ranked("sapphire_guardians", 50, "silversteel_khopesh")
    + ranked("sapphire_guardians", 150, "guardians_cape", "silversteel_shield"))
SHOPS["sister_neru"] = dict(name="The Order's vestry", stock=["healing_draught", "sigil_stone"] + ranked("seven_armed", 150, *suit("temple_guardian")))
SHOPS["aster"] = dict(name="Stores of the Radiant Path", stock=["healing_draught", "sigil_stone"] + ranked("radiant_path", 400, *suit("radiant_path")))
SHOPS["tzira"] = dict(name="What the Architects left", stock=["resonance_crystal", "healing_draught"] + ranked("pale_architects", 150, *suit("mantid_chitin")))
SHOPS["unit_seven"] = dict(name="The Wardens' armoury", stock=["arrows", "cooked_sturgeon"] + ranked("saturnian_wardens", 400, *suit("saturnian")))
SHOPS["nameless_wanderer"] = dict(name="Out of the pack", stock=["bread"] + ranked("nameless_wanderers", 50, "healing_draught") + ranked("nameless_wanderers", 150, "wanderers_cape"))

CHAMPIONS = {"covenant": ("keeper_ysolde", "Covenant of Min-Hapi", "#1f8a5e"), "emerald_crown": ("captain_aldric", "Emerald Crown", "#0f9a5a"),
    "sapphire_crown": ("scholar_nefret", "Sapphire Crown", "#2257d8"), "free_merchants": ("merchant_tilda", "Free Merchants", "#c87a28"),
    "open_current": ("captain_rhaz", "Open Current", "#2f8a9a"), "emerald_knights": ("dame_ysara", "Emerald Knights", "#146a3a"),
    "sapphire_guardians": ("warden_hapu", "Sapphire Guardians", "#1c3a9a"), "seven_armed": ("sister_neru", "Seven-Armed Order", "#e9e4cf"),
    "radiant_path": ("aster", "Radiant Path", "#dfe8ff"), "pale_architects": ("tzira", "Pale Architects", "#cfd8b0"),
    "saturnian_wardens": ("unit_seven", "Saturnian Wardens", "#3a3f4a"), "nameless_wanderers": ("nameless_wanderer", "Nameless Wanderers", "#5a5a5e")}
for faction, (keeper, title_of, colour) in CHAMPIONS.items():
    item(f"champion_{faction}", f"Champion's cloak of the {title_of}", "cape", colour, 2500, slot="cape", defence=11, power=2, accuracy=2, devotion_bonus=2, req={})
    SHOPS[keeper]["stock"] += ranked(faction, 900, f"champion_{faction}")

SHOPS["merchant_tilda"]["stock"] += ["oak_shortbow", "reed_scepter"]
SHOPS["scholar_nefret"]["stock"] += ["crystal_scepter", "moonsilver_scepter"]
SHOPS["captain_aldric"]["stock"] += ["yew_longbow", "crossbow"]
SHOPS["warden_hapu"]["stock"] += ["horn_crossbow"]
SHOPS["sela"] = dict(name="What the beacon-keeper has kept", stock=["starglass_scepter", "starwood_longbow", "sigil_stone", "arrows", "healing_draught"])

SHOP_LINE = {"sela": "Is there anything here I could carry?", "dame_ysara": "Open the Knights' stores.", "warden_hapu": "Open the Guardians' stores.", "sister_neru": "May I see the vestry?",
    "aster": "What does the Path share?", "tzira": "Show me what was left behind.", "unit_seven": "Open the armoury.", "nameless_wanderer": "What is in your pack?", "captain_rhaz": "What can the Brotherhood spare?", "merchant_tilda": "Show me your goods.", "captain_aldric": "Show me the armoury.", "scholar_nefret": "What can the library spare?", "keeper_ysolde": "Show me the mastery capes."}

# ---------------------------------------------------------------- factions
FACTIONS = {k: dict(name=n) for k, n in [("covenant", "Covenant of Min-Hapi"), ("emerald_crown", "Emerald Crown"),
            ("sapphire_crown", "Sapphire Crown"), ("free_merchants", "Free Merchants of Amenthara"), ("open_current", "Open Current Brotherhood"),
            ("emerald_knights", "Emerald Knights"), ("sapphire_guardians", "Sapphire Guardians"), ("seven_armed", "Seven-Armed Order"),
            ("radiant_path", "Order of the Radiant Path"), ("pale_architects", "Pale Architects"), ("saturnian_wardens", "Saturnian Wardens"),
            ("nameless_wanderers", "Nameless Wanderers")]}
for f in FACTIONS.values():
    f["ranks"] = [[0, "Stranger"], [50, "Friend"], [150, "Trusted"], [400, "Sworn"], [900, "Champion"]]

# ---------------------------------------------------------------- spellbook
SPELLS = {
    "spark": dict(name="Spark", level=1, stones=1, text="A plain bolt."),
    "frostbind": dict(name="Frostbind", level=20, stones=2, slow=1, text="A hit slows the enemy's next blow."),
    "drink": dict(name="Drink of Light", level=35, stones=3, drain=25, text="Returns a quarter of the harm done as health."),
    "starburst": dict(name="Starburst", level=50, stones=4, splash=50, text="Also strikes hostile creatures beside the target, at half strength."),
}

# ------------------------------------------------------------------ devotion
ABILITIES = {
    "emerald_protection": dict(name="Emerald Protection", level=1, kind="ward", style="melee", text="Blunts melee blows."),
    "compassionate_restoration": dict(name="Compassionate Restoration", level=5, kind="instant", cost=7, text="Restores a quarter of your health."),
    "shield_of_sovereignty": dict(name="Shield of Sovereignty", level=8, kind="ward", style="archery", text="Blunts arrows."),
    "sacred_discernment": dict(name="Sacred Discernment", level=14, kind="ward", style="sorcery", text="Blunts sorcery."),
    "blessing_of_abundance": dict(name="Blessing of Abundance", level=20, kind="aura", text="Gathering succeeds more often."),
    "light_of_regeneration": dict(name="Light of Regeneration", level=30, kind="aura", text="Health returns quickly."),
    "radiance": dict(name="Radiance of the Divine Lady", level=45, kind="aura", text="Your blows strike harder."),
    "harmonic_accord": dict(name="Harmonic Accord", skill="resonance", level=10, kind="aura", text="You are harder to strike."),
    "unbound_step": dict(name="Unbound Step", skill="resonance", level=20, kind="instant", cost=10, text="Restores all run energy."),
    "lamp_of_wisdom": dict(name="Lamp of Wisdom", level=1, quest="arm_wisdom", kind="aura", text="You learn a tenth faster."),
    "unbowed": dict(name="Unbowed", level=1, quest="arm_sovereignty", kind="aura", text="Creatures will not start a fight with you."),
    "open_hand": dict(name="Open Hand", level=1, quest="arm_compassion", kind="instant", cost=8, text="Heals you and everyone within three tiles."),
    "true_sight": dict(name="True Sight", level=1, quest="arm_discernment", kind="aura", text="The ground warns you two ticks sooner."),
    "stand_between": dict(name="Stand Between", level=1, quest="arm_courage", kind="aura", text="Below half health you hit harder and are harder to hit."),
    "green_rising": dict(name="Green Rising", level=1, quest="arm_regeneration", kind="instant", cost=9, text="Restores health steadily for a while."),
    "seventh_arm": dict(name="The Seventh Arm", level=1, quest="arm_liberation", kind="instant", cost=10, text="Carries you back to the Sanctuary."),
    "sevenfold_liberation": dict(name="Sevenfold Liberation", level=70, kind="instant", cost=40, text="Restores all health and run energy."),
}

# ------------------------------------------------------------------- quests
Q = {}
D = {}
def quest(k, name, giver, offer, accept, stages, reward, requires="", campaign="main"):
    Q[k] = dict(name=name, giver=giver, requires=requires, offer=offer, accept=accept, stages=stages, reward=reward, campaign=campaign)
def kill(journal, npc, count, to, working, done, reply):
    return dict(journal=journal, kill=dict(npc=npc, count=count), to=to, working=working, done=done, reply=reply)
def bring(journal, items, to, working, done, reply):
    return dict(journal=journal, bring=items, to=to, working=working, done=done, reply=reply)
def speak(journal, to, done, reply, give=None):
    return dict(journal=journal, to=to, done=done, reply=reply, working=done, give=give or {})
def visit(journal, marks, to, working, done, reply):
    return dict(journal=journal, visit=marks, to=to, working=working, done=done, reply=reply)
def study(journal, books, to, working, done, reply):
    return dict(journal=journal, read=books, to=to, working=working, done=done, reply=reply)
def choose(journal, to, ask, *choices):
    """choices: (reply, value, answer, {faction: standing})"""
    return dict(journal=journal, to=to, done=ask, working=ask, choices=[dict(reply=r, value=v, answer=a, rep=p) for r, v, a, p in choices])

quest("stranger", "The Stranger at Greenriver", "elder_maren",
  "Goblins have grown bold since the lights appeared over the hills. And a stranger came with them, asking after shrines. Will you help us? Eat the bread in your pack if they hurt you.",
  "I'll help Greenriver.",
  [kill("Drive off 3 goblins across the eastern river.", "goblin", 3, "elder_maren", "The goblins are across the river, south of the bridge road.",
        "Quieter already. The stranger waits by the old stones to the north. Speak with her.", "I'll find her."),
   speak("Find the stranger by the fallen stones, north of the village.", "pilgrim_anwe",
        "You came. I am Anwe. Those stones were a shrine. Your village has forgotten whose.", "Whose was it?")],
  dict(xp={"attack": 250, "strength": 250, "vitality": 2500}, items={"copper_coin": 120, "bronze_head": 1, "ash_shortbow": 1, "arrows": 150,
       "pilgrim_scepter": 1, "sigil_stone": 150}, rep={"free_merchants": 40}))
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
  dict(xp={"devotion": 1500, "contemplation": 900, "vitality": 2500}, items={"prophetic_head": 1, "prophetic_body": 1}, rep={"covenant": 120, "emerald_crown": 40, "sapphire_crown": 40}), requires=["emerald_king", "sapphire_throne"])
quest("beneath_abbey", "Beneath the Ruined Abbey", "moshe_reed",
  "A knight of the black stone holds the crypt under the abbey north of Greenriver. Go armed, go fed, and do not stand where the floor darkens.",
  "I'll face him.",
  [kill("Defeat the Black Knight in the crypt beneath the abbey north of Greenriver.", "black_knight", 1, "moshe_reed",
        "Maces and hammers answer his armour. Step off the glowing stones.",
        "He is fallen. But ask yourself what in you wished to take his sword. A ruler outside is easier to defeat than one within.", "I'll think on it.")],
  dict(xp={"attack": 4000, "strength": 4000, "defense": 4000, "devotion": 2000}, items={"blade_open_path": 1}, rep={"covenant": 200}), requires="covenant")

quest("pilgrimage", "The Pilgrimage of Seven Arms", "keeper_ysolde",
  "I have spoken with her. You need not believe that. Walk the seven shrines and sit at each, and see what you find.",
  "I'll walk them.",
  [visit("Meditate at each of the seven shrines in the Sanctuary.", [f"shrine_{a.lower()}" for a in ARMS], "keeper_ysolde",
        "Seven shrines ring the garden. Sit at each; hurry at none.",
        "You sat at all seven. Wear this, if you would guard what you found. Then go and pray at the altar.", "Thank you.")],
  dict(xp={"devotion": 1500, "contemplation": 1200}, items={"temple_guardian_head": 1, "temple_guardian_body": 1, "temple_guardian_legs": 1}, rep={"covenant": 100}), requires="journey")
quest("unsayable", "What Cannot Be Said", "brother_ilan",
  "Ysolde will tell you the Lady is a someone. I will tell you I cannot say what she is. Read the record of our quarrel before you pick a side.",
  "I'll read it.",
  [study("Read the record of the two keepers on the lectern beside Brother Ilan.", ["two_seers"], "brother_ilan",
        "The lectern is just there. Read all of it.", "You read it. So: when you say 'Min-Hapi', what do you mean?", "Let me answer."),
   choose("Tell Brother Ilan what you mean by her name.", "brother_ilan", "There is no wrong answer here, and no last one.",
        ("Someone I may love, and who may answer.", "theist", "Then love well, and let her surprise you. Ysolde will be pleased.", {"covenant": 40}),
        ("What I cannot put into words.", "apophatic", "Then you will find the words useful all the same. Sweep with me some morning.", {"covenant": 40}),
        ("Both. Neither settles it.", "both", "A person may be real and still exceed your account of them. You are one.", {"covenant": 40}),
        ("I honour the custom, not the goddess.", "none", "Said honestly. That is more than some who kneel. The bread is for you too.", {"free_merchants": 40}))],
  dict(xp={"contemplation": 1800, "discernment": 900}, items={"seven_amulet": 1}), requires="journey")
quest("gods_born", "The Gods Who Were Born", "master_sean",
  "A preacher in my market says the Lady made all worlds from nothing, and that doubt is treason. I would rather answer him with evidence than with guards.",
  "I'll look.",
  [study("Read 'The Makers Who Were Made' (northern ruins of Aurelheim), 'Against Making a Throne of Emptiness' (Nefershal) and the Architect's note beyond the veil, entered from the rift in the Sanctuary.",
        ["makers_made", "empty_names", "architect_note"], "master_sean",
        "Three texts. The third lies beyond the veil; study the rift in the Sanctuary until it will admit you.",
        "Makers with makers, and an Architect who tested the Lady and was tested. What do I tell my preacher's flock?", "Here is my counsel."),
   choose("Counsel Master Sean.", "master_sean", "What shall the crown say?",
        ("A god need not be first to be worthy of devotion.", "regression", "That takes nothing from anyone's prayer. I will have it read aloud, and let him reply.", {"sapphire_crown": 60}),
        ("Say nothing. Let them argue freely.", "silence", "A crown that stays out of it. Harder than it sounds. So be it.", {"sapphire_crown": 60}),
        ("Show that we cannot know whether there is a first.", "open", "An honest 'we do not know', from a throne. The scholars will faint.", {"sapphire_crown": 60}))],
  dict(xp={"dimensional_studies": 2500, "archaeology": 1500, "discernment": 1500}, items={"copper_coin": 800}), requires="sapphire_throne")
quest("watch_oath", "The Oath of the Watch", "sir_jacob",
  "I mean to have every knight swear to Min-Hapi before taking a post. A sworn guard does not break. Hear my captain and my brother king, then tell me I am wrong.",
  "I'll hear them.",
  [speak("Ask Captain Aldric what the knights would say.", "captain_aldric",
        "Half would swear gladly. Owain holds to his father's gods and is the best spear I have. Will I lose him, or will he lie?", "I'll carry that."),
   speak("Hear Master Sean's counsel.", "master_sean",
        "An oath extracted is a wall with a door in it. But your brother king has lost soldiers, and fear has reasons. Do not mock his.", "Thank you."),
   choose("Return to Sir Jacob with your counsel.", "sir_jacob", "Well. What should the Watch swear?",
        ("To protect the people. The Lady only if they wish.", "people", "To the people. Owain can swear that with his whole heart. So can I.", {"emerald_crown": 80, "covenant": 40}),
        ("Nothing. Judge them by how they stand watch.", "deeds", "No oath at all. My father would have shouted. I will try it for a year.", {"emerald_crown": 80}),
        ("Require it. The kingdom must be one.", "compel", "I will. And I hear how that sounds, from a man who fights the black stone.", {"emerald_crown": 120}))],
  dict(xp={"defense": 2000, "discernment": 800}, items={"emerald_knight_head": 1}), requires="emerald_king")
quest("prison", "A Prison Without Walls", "moshe_reed",
  "We brought a legionary out of the crypt road. No door is shut on him. He has not moved from where he was set down. I could order him to; that is the trouble.",
  "I'll go to him.",
  [choose("Speak with Vesh, east of the statue court.", "vesh", "He speaks without looking up. 'State the order.'",
        ("Get up. You're free. That's an order.", "order", "He stands at once, to perfect attention, and waits for the next one.", {}),
        ("Sit beside him and say nothing for a while.", "sit", "Long after, he says: 'No one has given me one.' And, later: 'My legs hurt.' He shifts them.", {"covenant": 60}),
        ("What would you like to do?", "ask", "'That is not a category.' He is silent. Then: 'There was water, where I was hatched. I would... like is the word?'", {"covenant": 60})),
   speak("Tell Moshe Reed what happened.", "moshe_reed",
        "The wall he lives in was built carefully, over years. It will not come down because we are kind once. Go on being there.", "I will.")],
  dict(xp={"contemplation": 2000, "vitality": 1500}, items={"prophetic_legs": 1}, rep={"covenant": 80}), requires="covenant")

def arm(name, title, giver, offer, accept, stages, gift, requires=("pilgrimage",), xp=None):
    k = f"arm_{name}"
    quest(k, title, giver, offer, accept, stages, dict(xp=dict(xp or {}, devotion=1200), items={gift: 1}, rep={"covenant": 60}), requires=list(requires))

arm("wisdom", "The Arm of Wisdom: The Lamp", "brother_ilan",
  "Wisdom is not a shelf of answers. Read three who disagree, then tell me what you will do with a doctrine.",
  "I'll read them.",
  [study("Read 'The Book of the Seven Arms' and 'Of the Logos, Who Is Not a King', and the 'Seven Principles of Sovereignty'.",
        ["seven_arms", "logos_treatise", "sovereign_rule"], "brother_ilan",
        "The Sanctuary holds two of them; the logician's draft is in Nefershal.", "Three readings. Now what is a doctrine for?", "I'll answer."),
   choose("Tell Brother Ilan what a doctrine is for.", "brother_ilan", "What is it for?",
        ("A raft: to cross with, not to carry.", "raft", "Then do not burn it before you reach the bank. Here is your lamp.", {}),
        ("A map: useful, and never the land.", "map", "And to be redrawn when the river moves. Here is your lamp.", {}),
        ("I am not sure yet.", "unsure", "That one I believe at once. Here is your lamp.", {}))],
  "lamp_of_wisdom", xp={"discernment": 800})
arm("sovereignty", "The Arm of Sovereignty: The Mantle", "nameless_wanderer",
  "Black-robed scouts still tell the river folk whom to kneel to. Send some home. Then sit at her shrine and ask who tells you.",
  "I'll do both.",
  [kill("Turn back 5 Obsidian scouts south of Greenriver.", "cultist_scout", 5, "nameless_wanderer",
        "South of the fields, still.", "Fewer voices shouting. Now the quieter one.", "Which one?"),
   visit("Meditate at the Shrine of Sovereignty.", ["shrine_sovereignty"], "nameless_wanderer",
        "In the Sanctuary garden. Sit until you hear who is giving you orders.",
        "Did you find one? Most find several, and one of them sounds like themselves. Wear this.", "Thank you.")],
  "mantle_of_sovereignty", xp={"defense": 1500})
arm("compassion", "The Arm of Compassion: The Open Hand", "elder_maren",
  "There is a soldier in the Sanctuary who does not know he may eat until told. Take him food, and do not make him owe you for it.",
  "I'll take it.",
  [bring("Bring Elder Maren 4 cooked river trout and a healing draught for the road.", {"cooked_trout": 4, "healing_draught": 1}, "elder_maren",
        "Trout from the river, a draught from the cauldron. Rivermint grows to the north-east.", "Packed. Now take it to him.", "I will.", ),
   choose("Take the food to Vesh.", "vesh", "He looks at the food, and waits.",
        ("Leave it beside him and go.", "leave", "When you look back from the path, he is eating.", {}),
        ("Eat with him.", "share", "He watches you chew, then copies you. Halfway through he stops copying.", {}))],
  "hands_of_compassion", xp={"alchemy": 800, "cooking": 800})
arm("discernment", "The Arm of Discernment: The Circlet", "scholar_nefret",
  "A man in the market sells 'the Lady's own words', sealed, and says those who doubt them are lost. Learn how such voices sound, then judge.",
  "I'll look into it.",
  [study("Read the 'Catechism of the Six Faces' in the crypt under the abbey.", ["black_catechism"], "scholar_nefret",
        "The Black Cube's own catechism. It is in the crypt. Read it as a warning.", "Now you know the shape of it.", "Show me the man's scroll."),
   choose("Judge the sealed scroll for Scholar Nefret.", "scholar_nefret",
        "It reads: 'I alone am first. Kneel and be saved. Who asks by what you know this is already mine.'",
        ("It is false: it forbids the question.", "question", "Yes. Whoever wrote it, she does not forbid being asked.", {}),
        ("It is false: it claims to be first and alone.", "first", "Yes. She has never needed to be either.", {}),
        ("I cannot know who wrote it, but I will not obey it.", "refuse", "The honest answer, and enough. You need not prove a forgery to decline it.", {}))],
  "circlet_of_discernment", requires=("pilgrimage", "covenant"), xp={"discernment": 1500})
arm("courage", "The Arm of Courage: The Shield", "captain_aldric",
  "The dead walk under the abbey and the villages above can hear them. Clear a way. I am not asking you to hate them.",
  "I'll go down.",
  [kill("Lay to rest 6 restless skeletons beneath the abbey.", "skeleton", 6, "captain_aldric",
        "Crush them; blades slide off. Eat before you need to.", "Quiet down there. Were you afraid?", "Yes."),
   speak("Tell Sir Jacob what you did.", "sir_jacob",
        "Aldric says you were afraid and went. That is the only kind I can use. Carry this.", "Thank you.")],
  "shield_of_courage", requires=("pilgrimage", "covenant"), xp={"vitality": 1500})
arm("regeneration", "The Arm of Regeneration: The Steps", "elder_maren",
  "The fields by the old shrine have been sour since the black banner passed. Sow them back to life with me.",
  "I'll help.",
  [bring("Bring Elder Maren 8 barley and 4 rivermint.", {"barley": 8, "river_herb": 4}, "elder_maren",
        "The barley fields are south, rivermint north-east.", "Good seed. Now offer the first of it where she is honoured.", "I will."),
   visit("Meditate at the Shrine of Regeneration.", ["shrine_regeneration"], "elder_maren",
        "In the Sanctuary. Think of a field after a flood.", "Something green, already. Not the field we had. Walk well on it.", "Thank you.")],
  "steps_of_regeneration", xp={"farming": 900, "herbalism": 900})
SIX = ["arm_wisdom", "arm_sovereignty", "arm_compassion", "arm_discernment", "arm_courage", "arm_regeneration"]
arm("liberation", "The Arm of Liberation: The Ring", "moshe_reed",
  "Six arms are yours. The seventh is not a prize for holding six. Sit once more, and then tell me what you are still bound to.",
  "I'll sit with it.",
  [visit("Meditate at the Shrine of Liberation.", ["shrine_liberation"], "moshe_reed",
        "The last shrine. There is no hurry, which is difficult.", "What holds you?", "I'll say."),
   choose("Tell Moshe Reed what still binds you.", "moshe_reed", "Name it, if you can.",
        ("The wish to be right about her.", "certainty", "Mine too. Some mornings. Take the ring; it will not cure that.", {}),
        ("The wish to keep what will not stay.", "keeping", "Love it while it is here. Take the ring; it will not stay either.", {}),
        ("I cannot see it yet.", "unseen", "Then you are honest, and that is where the looking starts. Take the ring.", {}))],
  "ring_of_liberation", requires=SIX, xp={"contemplation": 3000})

quest("black_banner", "The Black Banner", "sir_jacob",
  "The banner you broke under the abbey flies again in the east, over a whole march. An amphibinoid named Rhaz says the legion's own people are fighting it. Find out.",
  "I'll go east.",
  [speak("Take the black road east of Aurelheim and find Rhaz of the Open Current.", "captain_rhaz",
        "A crown's messenger. You expect me to be grateful? Make a dent in them first. Then we will talk as equals.", "How large a dent?"),
   kill("Defeat 6 Obsidian legionaries in the Marches.", "obsidian_legionary", 6, "captain_rhaz", "Stab between the plates. Do not let two of them see you at once.",
        "Good. Tell your king the Current will hold the eastern bank, as allies and not as his servants.", "I'll tell him."),
   speak("Carry Rhaz's answer to Sir Jacob.", "sir_jacob", "'Not as his servants.' Good. I have enough of those. Ironvale is the next thing they will want.", "Understood.")],
  dict(xp={"attack": 6000, "strength": 6000, "defense": 4000}, items={"steel_body": 1}, rep={"emerald_crown": 100, "open_current": 60}), requires="beneath_abbey")
quest("captives", "The Amphibinoid Prisoner", "captain_rhaz",
  "Three of ours are caged at the war camp, and the overseer who caged them is tied to a post there. My fighters want him dead. I want someone who is not us to decide.",
  "I'll see to it.",
  [visit("Unlock the three cages at the war camp south of the main road.", ["cage_1", "cage_2", "cage_3"], "overseer_skarn",
        "Three cages, among the tents.", "You opened them. Now you stand over me. In the legion, this part is short.", "It need not be."),
   choose("Decide what becomes of the overseer Skarn.", "overseer_skarn", "He waits. 'Well?'",
        ("Cut him loose. Let him walk.", "release", "He does not thank you. At the edge of the camp he stops, and looks back a long while, and goes.", {}),
        ("Hold him for judgement under both crowns' law.", "judge", "'Law.' He tastes the word. 'Where one is permitted to answer?' Where one is permitted to answer.", {"emerald_crown": 60}),
        ("Give him to Rhaz's fighters.", "current", "'Yes,' he says, 'that is how it is done.' That seems to comfort him, and it should trouble you.", {"open_current": 40})),
   speak("Tell Rhaz what you did.", "captain_rhaz", "Whatever you chose, you chose it looking at him. We stopped doing that. Some of us will start again.", "I hope so.")],
  dict(xp={"agility": 2500, "discernment": 2500, "vitality": 5000}, items={"copper_coin": 900}, rep={"open_current": 120}), requires="black_banner")
quest("six_faces", "The Six Faces of Dominion", "moshe_reed",
  "Six standing stones hold the legion's oaths: Authority, Hierarchy, Conquest, Assimilation, Sacrifice, Perpetuity. Break them. It will not break the habit in anyone. It will let them begin.",
  "I'll bring them down.",
  [visit("Topple the six Faces that stand across the Obsidian Marches.", [f"face_{f.lower()}" for f in FACES], "moshe_reed",
        "They stand apart from one another, north, centre and south.", "Six down. And which of the six did you feel the pull of, as you broke it?", "Let me think.")],
  dict(xp={"defense": 5000, "devotion": 3000, "contemplation": 3000}, items={"radiant_hammer": 1}, rep={"covenant": 150}), requires="black_banner")
quest("ironvale", "The Siege of Ironvale", "captain_aldric",
  "Ironvale is surrounded. My knights can hold the palisade or go out, not both. Go out.",
  "I'll break the siege.",
  [kill("Take the track to Ironvale and defeat 8 siege raiders beyond the palisade.", "raider", 8, "miner_wat", "Through the gap and north. The spring by the houses will mend you.",
        "Eight fewer. But their captain is still up there, and they will not leave while he stands.", "Then he falls."),
   kill("Defeat Vrask, captain of the siege. Step off the glowing ground.", "siege_captain", 1, "miner_wat", "At the far north, between the banners.",
        "They're running. My boy's down the shaft still; he'll come up to daylight. Tell Aldric.", "I will."),
   speak("Report to Captain Aldric.", "captain_aldric", "Ironvale stands. Owain says the Lady did it; Bren says it was you. I say eat something.", "Gladly.")],
  dict(xp={"attack": 6000, "strength": 6000, "mining": 3000, "smithing": 3000}, items={"silversteel_longsword": 1}, rep={"emerald_crown": 150}), requires="black_banner")
quest("high_priest", "The Obsidian High Priest", "moshe_reed",
  "With the Faces down, the temple doors have no oath to hold them. Their priest keeps a splinter of the Cube. He will ward himself against one way of fighting, then another. Be patient, or carry more than one.",
  "I'll end it.",
  [kill("Defeat the Obsidian High Priest in the temple at the north-east of the Marches.", "high_priest", 1, "moshe_reed",
        "Arrows answer sorcery. When his ward turns against your weapon, change it, or wait.",
        "He is dead, and the splinter is in your hand. It would answer to you. What will you do with it?", "I have decided."),
   choose("Decide what to do with the splinter of the Cube.", "moshe_reed", "What becomes of it?",
        ("Break it here.", "break", "It breaks more easily than it had led anyone to expect.", {"covenant": 80}),
        ("Seal it where all three of you can see it.", "seal", "A thing watched by two crowns and a doubtful prophet. It may hold. Nothing holds for ever.", {"emerald_crown": 60, "sapphire_crown": 60}),
        ("Keep it, to use against them.", "keep", "I will not take it from you by force; that would be its way. I will ask you again, often.", {}))],
  dict(xp={"attack": 8000, "defense": 8000, "vitality": 6000, "sorcery": 4000}, items={"bow_seven_stars": 1, "cape_mark_marches": 1}, rep={"covenant": 200}),
  requires=["six_faces", "ironvale", "captives"])

quest("pale_forest", "The Pale Forest", "moshe_reed",
  "I have been seeing white trees. They are not dream trees: they are south-east, past Greenriver, and they make a noise. Listen to them and tell me it is only wind.",
  "I'll listen.",
  [visit("Listen at the three whispering pines in the Pale Wilderness.", [f"white_pine_{n}" for n in (1, 2, 3)], "moshe_reed",
        "West, south-west and south, in the snow.", "Counting. Trees do not count. Something under them does.", "Under them?"),
   kill("Drive off 5 white wolves.", "pale_wolf", 5, "moshe_reed", "Among the trees.", "You saw it from the ridge as well: a tower that leans against nothing. I was hoping you had not.", "I saw it.")],
  dict(xp={"defense": 3000, "vitality": 3000, "contemplation": 1500}, items={"cooked_sturgeon": 4}, rep={"covenant": 40}), requires="high_priest")
quest("impossible_tower", "The Impossible Tower", "moshe_reed",
  "It is small outside. Two who went in say it is not small inside. Someone worked there, and people who work leave notes.",
  "I'll go in.",
  [study("Enter the tower in the Pale Wilderness and read the notes by the door.", ["tower_notes"], "moshe_reed", "The door is at the tower's foot. A lectern just inside.",
        "Batch nine. Batch ten. I have called this world a great many things. I never called it a batch.", "Nor did we."),
   kill("Break 5 watchers on the tower's middle floor.", "tower_watcher", 5, "moshe_reed", "North across the first bridge.", "The stair to the top is clear. I would rather you did not stop now.", "I won't.")],
  dict(xp={"sorcery": 4000, "dimensional_studies": 3000, "attack": 3000}, items={"copper_coin": 1500}, rep={"covenant": 40}), requires="pale_forest")
quest("forgotten_lab", "The Forgotten Laboratory", "moshe_reed",
  "At the top are the tanks. I have seen them. I do not know what is in them, and I find I cannot make myself look. Forgive me that, and look.",
  "I'll look.",
  [visit("Open the three sealed tanks at the top of the tower.", [f"tank_{n}" for n in (1, 2, 3)], "moshe_reed",
        "Across the second bridge.", "Empty of anyone living. And yet you closed their eyes, did you not?", "I did what I could."),
   kill("Break 4 unfinished constructs that guard the floor.", "failed_construct", 4, "moshe_reed", "Among the tanks.", "Unfinished things, made to keep other unfinished things. What shall be done with this room?", "Let me think."),
   choose("Say what should become of the laboratory.", "moshe_reed", "Well?",
        ("Seal it, and remember it.", "seal", "A grave, then. We will say so over the door.", {"covenant": 60}),
        ("Show it to whoever asks.", "show", "Some will wish they had not asked. They will have asked.", {"sapphire_crown": 60}),
        ("Break it down entirely.", "break", "I understand. I would only say: keep the notes.", {"nameless_wanderers": 60}))],
  dict(xp={"strength": 4000, "defense": 3000, "discernment": 3000}, items={"cooked_sturgeon": 4}, rep={"covenant": 60}), requires="impossible_tower")
quest("pale_road", "The Mantid Defector", "moshe_reed",
  "The one who wrote those notes is alive. I have seen them in the snow, by a fire, waiting to be found or not. I would not go alone on my account. Go on yours.",
  "I'll go and look.",
  [speak("Follow the road south-east into the Pale Wilderness and find the one who is waiting.", "tzira",
        "You see a mantid and you think of engines. Good. I set stones in your sky. I will not ask you to forgive it. I ask you to thin what walks here.", "What walks here?"),
   kill("Lay 5 unremembered wraiths to rest in the western snow.", "pale_wraith", 5, "tzira", "West of the camp. A blade passes through less of them than you would think, and enough.",
        "They were records once, of people who lived here. Nobody has read them in a long age. Now they are quiet.", "Were they people?")],
  dict(xp={"sorcery": 6000, "defense": 5000, "contemplation": 2500}, items={"cooked_sturgeon": 4}, rep={"covenant": 60}), requires="forgotten_lab")
quest("pale_memory", "The Machinery Beneath Creation", "tzira",
  "Three stones hold what this place was told to remember. Listen to each. Then break the sentinels that still enforce it.",
  "I'll listen first.",
  [visit("Listen to the three memory stones: south-west, south-east and north-east.", ["memory_first", "memory_kept", "memory_last"], "tzira",
        "They stand far apart. That was deliberate; no one was meant to hear all three.", "You heard it. A harvest schedule, and between the lines, lullabies someone added.", "Who added them?"),
   kill("Break 4 Architect sentinels east of the road.", "architect_sentinel", 4, "tzira", "Strike to crush. Their shells turn an edge.",
        "I do not know who added them. One of us. That is the worst and the best thing I can tell you.", "It matters that they did.")],
  dict(xp={"attack": 7000, "strength": 7000, "dimensional_studies": 3000}, items={"mantid_chitin_body": 1}, rep={"open_current": 60, "covenant": 60}), requires="pale_road")
quest("pale_warden", "The World Beyond the Sky", "tzira",
  "At the head of the eastern road stands a gate, and a warden that has never been told to stop. It wards against one manner of fighting, then another. When the ground lights, leave it.",
  "I'll tell it to stop.",
  [kill("Defeat the Warden of the Last Gate.", "gate_warden", 1, "tzira", "North of the eastern road. Carry food, and a second way of fighting.",
        "It is still. The gate has no keeper now. You and I must say what it is.", "Show me."),
   choose("Decide what becomes of the Last Gate.", "tzira", "Beyond it is the place the engines are. Open, shut, or watched?",
        ("Shut it. What is past it can wait for wiser hands.", "shut", "I will shut it, and not pretend that shutting is the same as ending.", {"covenant": 60}),
        ("Leave it open. People should know their own sky.", "open", "Then they will learn it, and some will wish they had not. Let it be their wish.", {"open_current": 60}),
        ("Set a watch on it from both crowns.", "watch", "Two crowns at a door. They will quarrel there. Quarrelling is better than not knowing.", {"emerald_crown": 40, "sapphire_crown": 40}))],
  dict(xp={"attack": 10000, "defense": 10000, "vitality": 8000, "devotion": 4000}, items={"mantid_chitin_head": 1, "mantid_chitin_legs": 1, "copper_coin": 3000}, rep={"covenant": 200}), requires="pale_memory")

# --------------------------------------------------------------- contracts
# Work a faction always has going: taken as often as wanted, for standing.
STANDING = 40
def contract(faction, giver, name, offer, stage, xp, coins, requires=""):
    quest(f"contract_{faction}", name, giver, f"{offer} (Pays {coins} copper and standing. You may take it again.)", "I'll take it.",
          [stage], dict(xp=xp, items={"copper_coin": coins}, rep={faction: STANDING}), requires=requires)
    Q[f"contract_{faction}"].update(repeat=True, optional=True, faction=faction)

def hunt(giver, count, npc, what, done):
    return kill(f"Defeat {count} {what}.", npc, count, giver, "Not done yet.", done, "Here is the count.")
def supply(giver, items, what, done):
    return bring(f"Bring {what}.", items, giver, "Come back when you have all of it.", done, "Here it is.")

contract("covenant", "keeper_ysolde", "Bread for the Shrines", "The pilgrims arrive hungry. Barley will do.",
  supply("keeper_ysolde", {"barley": 5}, "5 barley to Keeper Ysolde", "They will eat, and not know your name. Good."), {"devotion": 300}, 60)
contract("emerald_crown", "captain_aldric", "Hold the Road to Ironvale", "Raiders creep back. They always do.",
  hunt("captain_aldric", 6, "raider", "siege raiders beyond Ironvale's palisade", "The road is open for another week."), {"attack": 700, "defense": 400}, 320, "black_banner")
contract("sapphire_crown", "scholar_nefret", "Rivermint for the Library", "Our copyists' eyes ache. Rivermint helps.",
  supply("scholar_nefret", {"river_herb": 5}, "5 rivermint to Scholar Nefret", "You have saved three manuscripts from squinting."), {"contemplation": 300}, 120)
contract("free_merchants", "merchant_tilda", "An Order of Iron", "I have buyers and no bars.",
  supply("merchant_tilda", {"iron_bar": 5}, "5 iron bars to Tilda", "Weighed, counted, paid."), {"smithing": 250}, 450)
contract("open_current", "captain_rhaz", "Thin the Legion", "Every one that stands is one that will not let another kneel.",
  hunt("captain_rhaz", 6, "obsidian_legionary", "Obsidian legionaries", "The bank holds."), {"attack": 700, "strength": 700}, 350, "black_banner")
contract("emerald_knights", "dame_ysara", "Wolves in the Pinewood", "The pine road is not safe for a child. Make it so.",
  hunt("dame_ysara", 6, "dire_wolf", "dire wolves in Aurelheim", "A knight's errand, and no one will sing of it."), {"attack": 500, "defense": 300}, 220)
contract("sapphire_guardians", "warden_hapu", "What Stirs in the Sand", "Scarabs are under the granaries again.",
  hunt("warden_hapu", 5, "scarab", "giant scarabs in Nefershal", "The grain is ours another season."), {"strength": 500, "defense": 300}, 220)
contract("seven_armed", "sister_neru", "Draughts for the Sick", "The Order nurses whoever comes. We are out of draughts.",
  supply("sister_neru", {"healing_draught": 3}, "3 healing draughts to Sister Neru", "Three people will sleep tonight."), {"devotion": 400}, 150)
contract("radiant_path", "aster", "Lay the Dead Down", "Under the abbey they are made to rise. That is a cruelty. End it for some.",
  hunt("aster", 5, "skeleton", "restless skeletons beneath the abbey", "Quieter. The Path is mostly this: one, and then one."), {"sorcery": 400, "devotion": 300}, 250, "beneath_abbey")
contract("pale_architects", "tzira", "Engines Without Orders", "More sentinels wake than I can count. Which is saying something.",
  hunt("tzira", 4, "architect_sentinel", "Architect sentinels", "Four fewer obeying a dead instruction."), {"attack": 900, "dimensional_studies": 400}, 420, "pale_road")
contract("saturnian_wardens", "unit_seven", "Standing Order: Trolls", "DIRECTIVE: keep the camp. I am one. The directive assumed many.",
  hunt("unit_seven", 4, "rime_troll", "rime trolls in the southern snow", "DIRECTIVE MET. Thank you. That word was not in the directive."), {"strength": 900, "defense": 500}, 420, "pale_road")
contract("nameless_wanderers", "nameless_wanderer", "A Meal on the Road", "There are more of us than you see. We are mostly hungry.",
  supply("nameless_wanderer", {"cooked_trout": 5}, "5 cooked trout to the nameless wanderer", "No names, no thanks. Sit and eat one yourself."), {"cooking": 250}, 60)

quest("war_gathering", "The Gathering of the Emerald Knights", "sir_jacob",
  "Something that calls itself the rightful order is marching under gold eagles. The old administrators, or those who serve them. I am calling the knights. Help me make sure they hear.",
  "I'll call them.",
  [visit("Beat the muster drums in Greenriver, Aurelheim and Nefershal.", [f"muster_{n}" for n in (1, 2, 3)], "captain_aldric",
        "Three drums, three lands.", "They are coming. Some of them are even dressed.", "And provisions?"),
   bring("Bring Dame Ysara 6 cooked trout for the column.", {"cooked_trout": 6}, "dame_ysara", "Any river and any range.",
        "Knights march on their stomachs and complain with their mouths. Good.", "Here they are."),
   speak("Tell Sir Jacob the knights are gathered.", "sir_jacob", "Then we have half an army. Sean has the other half, and says it is the better one.", "I'll see him.")],
  dict(xp={"attack": 3000, "strength": 3000, "defense": 3000}, items={"copper_coin": 2000}, rep={"emerald_crown": 80, "emerald_knights": 60}), requires="pale_warden")
quest("war_legions", "The Sapphire Legions", "master_sean",
  "My legions are clerks, bargemen and one retired astronomer. They will fight if they are not asked to die for nothing. Help me see that they are not.",
  "What do they need?",
  [bring("Bring Warden Hapu 3 healing draughts.", {"healing_draught": 3}, "warden_hapu", "Rivermint and a cauldron.", "That is the surgeon's chest filled.", "What next?"),
   speak("Ask Scholar Nefret what is known of the enemy.", "scholar_nefret", "They fought this way once before. They hold the bridges and wait for you to tire. So do not come at them tired.", "I'll tell the king."),
   speak("Report to Master Sean.", "master_sean", "Bridges. Then we take bridges, and we eat first.", "Agreed.")],
  dict(xp={"contemplation": 2000, "herbalism": 2000, "vitality": 3000}, items={"cooked_sturgeon": 6}, rep={"sapphire_crown": 80, "sapphire_guardians": 60}), requires="war_gathering")
quest("river_defense", "Defense of the Sacred River", "warden_hapu",
  "They are across the southern water in Nefershal. If they foul the river the granaries go and then the city. Put them back.",
  "I'll hold the river.",
  [kill("Turn back 6 Archonic soldiers camped east of Nefershal.", "archon_soldier", 6, "warden_hapu", "East of the kingdom, across open country. Crush them; the plate is thick.",
        "The water runs clean. For today, which is how water runs.", "For today.")],
  dict(xp={"defense": 6000, "strength": 4000}, items={"silversteel_shield": 1}, rep={"sapphire_crown": 80}), requires="war_legions")
quest("seven_bridges", "The Battle of the Seven Bridges", "sir_jacob",
  "Seven bridges, north of Aurelheim. They hold them all. Sound the horns as you take them so both crowns know where to march.",
  "I'll take them.",
  [visit("Sound the three bridge horns, further and further north.", [f"horn_{n}" for n in (1, 2, 3)], "sir_jacob",
        "Past the first water, past the third, and at the far end.", "I heard all three from my hall. So did Sean, who claims to have heard them first.", "And the bowmen?"),
   kill("Silence 5 Archonic bowmen on the bridges.", "archon_archer", 5, "sir_jacob", "A cutting edge, and close on them.", "The bridges are ours. We have lost good people on them. Say their names with me later.", "I will.")],
  dict(xp={"attack": 6000, "defense": 4000, "vitality": 4000}, items={"copper_coin": 3000}, rep={"emerald_crown": 100}), requires="river_defense")
quest("marches_freed", "The Liberation of the Marches", "captain_rhaz",
  "They have planted their eagles where the legion's stones stood. My people thought they were done with standards. Show them they can be done twice.",
  "I'll pull them down.",
  [visit("Pull down the three Archonic standards in the Marches.", [f"archon_standard_{n}" for n in (1, 2, 3)], "captain_rhaz", "West, south and north-east.",
        "Down. We have taken some of theirs alive. My fighters are looking at me.", "And?"),
   choose("Say what should be done with the prisoners.", "captain_rhaz", "What do we do with them?",
        ("Disarm them and send them home.", "home", "Some will come back with new spears. Some will not come back. We will take that bargain.", {"nameless_wanderers": 60}),
        ("Hold them until the war ends.", "hold", "And feed them. From our own pot. That will teach us both something.", {"emerald_crown": 40, "sapphire_crown": 40}),
        ("Ask who of them wants to stay.", "stay", "That is what was done for me. Ha. Very well.", {"open_current": 80}))],
  dict(xp={"strength": 6000, "discernment": 4000}, items={"silversteel_longsword": 1}, rep={"open_current": 100}), requires="seven_bridges")
quest("black_citadel", "The Siege of the Black Citadel", "sir_jacob",
  "Their marshal sits in the old citadel at the north of the Marches. Two crowns and the Current will hold the walls. Someone has to go in.",
  "I'll go in.",
  [kill("Defeat the Marshal of the Black Citadel.", "archon_marshal", 1, "sir_jacob", "Through the gate at the north of the Marches. Watch the floor.",
        "He is taken. It is over, this time. And the citadel? Say what you would do with it.", "Let me look at it."),
   choose("Say what becomes of the Black Citadel.", "sir_jacob", "Stone does not care who holds it. We must.",
        ("Pull it down.", "raze", "Then it cannot be used against anyone, including by us.", {"covenant": 80}),
        ("Both crowns garrison it together.", "garrison", "Sean will want the better tower. He may have it.", {"emerald_crown": 60, "sapphire_crown": 60}),
        ("Give it to those the war uprooted.", "give", "A fortress with washing lines. I like that more than I can say in front of my knights.", {"nameless_wanderers": 80}))],
  dict(xp={"attack": 8000, "defense": 8000, "vitality": 6000}, items={"radiant_path_body": 1, "copper_coin": 4000}, rep={"emerald_crown": 100, "sapphire_crown": 100}), requires="marches_freed")
quest("depths_descent", "The Clockwork Catacombs", "unit_seven",
  "DIRECTIVE: report faults. The floor is humming. It has not hummed since the other wardens left. With the gate's keeper stopped, the shaft will open. Go down.",
  "I'll go down.",
  [speak("Climb down the shaft in the Pale Wilderness and find who still works below.", "tally",
        "A visitor. I have written it down. Forgive me; I write everything down. The wheel is running fast and the small ones have gone wrong.", "What can I do?"),
   kill("Break 6 clockwork drones in the western gallery.", "clock_drone", 6, "tally", "West, beyond the first wall. A mace does well.",
        "Six. The western gallery is quiet for the first time since hour ten million.", "What's next?")],
  dict(xp={"defense": 8000, "vitality": 6000, "construction": 3000}, items={"cooked_sturgeon": 6}, rep={"saturnian_wardens": 60}), requires="black_citadel")
quest("depths_hours", "The Warden's Testament", "tally",
  "Before you break anything further, read what I have counted. Then wind the three governors. They were how the wheel knew to slow.",
  "I'll read it.",
  [study("Read 'The Tally of Hours', beside Tally.", ["tally_of_hours"], "tally", "The lectern at my side.",
        "You have read the last entry. I would like you to say something about it, but not yet.", "Later, then."),
   visit("Wind the three stopped governors: west, east and north-west.", ["governor_1", "governor_2", "governor_3"], "tally",
        "They are far apart. So were the wardens.", "I can hear it. It is slower. Not slow enough.", "What else?"),
   kill("Break 4 gear hounds in the eastern gallery.", "gear_hound", 4, "tally", "East, beyond the first wall. They are quick; stab between the teeth.",
        "You asked me nothing about the last entry. Thank you. I was not ready either.", "When you are.")],
  dict(xp={"attack": 9000, "strength": 9000, "dimensional_studies": 4000}, items={"saturnian_head": 1}, rep={"saturnian_wardens": 80, "pale_architects": 40}), requires="depths_descent")
quest("depths_regulator", "The Liberation Protocol", "tally",
  "It is at the head of the deep hall and it will not be argued with. It was given one instruction. It wards against one way of fighting, then another. Watch the floor.",
  "I'll stop it.",
  [kill("Break 4 Saturnian automatons that guard the upper hall.", "saturnian_automaton", 4, "tally", "North of the second wall. Their plate is thick.",
        "The hall is open. Carry food. There is none down there but what you bring.", "I'm ready."),
   kill("Defeat the Regulator beneath the great clock face.", "regulator", 1, "tally", "Through the last wall. When the floor lights, leave it.",
        "The wheel is coasting. No one is telling it anything. What should it be told?", "Let me think."),
   choose("Tell Tally what the great wheel should do.", "tally", "I will write it down, and it will be so.",
        ("Stop.", "stop", "Then the sky above will hold one hour for ever. Some will call that peace. I have written it.", {"pale_architects": 60}),
        ("Turn slowly, and be watched.", "slow", "Watched by whom? ...By me. Very well. I will need someone to talk to.", {"saturnian_wardens": 60}),
        ("That is for those who live under it.", "them", "Then I must go up and ask them. I have never been up. I have written that down.", {"covenant": 60}))],
  dict(xp={"attack": 14000, "defense": 14000, "vitality": 10000, "devotion": 5000}, items={"architect_spear": 1, "saturnian_legs": 1, "copper_coin": 6000}, rep={"saturnian_wardens": 200}), requires="depths_hours")

quest("frontier_stair", "The Artificial Heaven", "tally",
  "The wheel drove the lamps overhead. I have counted them and never seen one near. There is a stair. Someone up there still answers my signal, once in a great while.",
  "I'll climb.",
  [speak("Climb the stair in the deep hall and find who answers.", "sela",
        "You came up through the engines. Most who try stop at the snow. You will want to ask whether this is the true sky. It is a truer one. I would not say more than that.", "What is wrong here?"),
   kill("Lay 5 star husks to rest on the middle island.", "star_husk", 5, "sela", "North across the long bridge. A cutting edge holds them together less.",
        "They were keepers once. They kept until there was nothing of them but the keeping.", "Who kept them at it?")],
  dict(xp={"defense": 12000, "vitality": 10000, "dimensional_studies": 6000}, items={"cooked_sturgeon": 8}, rep={"radiant_path": 60}), requires="depths_regulator")
quest("frontier_names", "The Prison of Memory", "sela",
  "Read what the keeper of the books wrote. Then kindle the three beacons, so there is light here that nobody is counting.",
  "I'll do it.",
  [study("Read 'The Last Ledger', beside the landing.", ["last_ledger"], "sela", "The lectern on this island.",
        "Yield, nil. All that time. Do you know, I find I am sorry for the one who wrote it, and I did not come here to be.", "You can be both."),
   visit("Kindle the three dark beacons: west, east and on the middle island.", ["beacon_1", "beacon_2", "beacon_3"], "sela",
        "Far apart, on the outer stones.", "Three lights. Nobody ordered them.", "What next?"),
   kill("Break 4 seraph engines on the outer islands.", "seraph_engine", 4, "sela", "West and east. They shoot; close on them, and crush.",
        "The way to the last island is unguarded. The one who keeps the books is there.", "Then I'll go.")],
  dict(xp={"attack": 13000, "strength": 13000, "contemplation": 6000}, items={"sevenfold_divine_head": 1}, rep={"covenant": 100, "radiant_path": 80}), requires="frontier_stair")
quest("frontier_throne", "The Chamber of False Eternity", "sela",
  "One still keeps the books for a harvest that ended. It will not stop because we are right. It changes its defence as you change your attack. Carry everything you have.",
  "I'll face it.",
  [kill("Defeat the Last Administrator on the northern island.", "administrator", 1, "sela", "North, under the arch. Leave the lit ground at once.",
        "It is finished, or that one of it is. The books are open, and the lamps are ours to tend or not. What shall be done with the sky?", "Let me think."),
   choose("Tell Sela what becomes of the sky.", "sela", "Say it, and we will begin, knowing we may be wrong.",
        ("Tell everyone below what it is.", "tell", "Then there will be weeping, and argument, and some will call you a liar. Good. They will be arguing about something real.", {"covenant": 80, "radiant_path": 60}),
        ("Keep the lamps lit, and let people ask in their own time.", "keep", "A quiet answer, waiting for a question. I can do that, if I am honest when asked.", {"nameless_wanderers": 100}),
        ("Give the books to both crowns and the Current.", "share", "Three hands on one ledger. Slow, quarrelsome, and hard to turn into a harvest again.", {"emerald_crown": 60, "sapphire_crown": 60, "open_current": 60}))],
  dict(xp={"attack": 20000, "defense": 20000, "vitality": 15000, "devotion": 8000}, items={"regeneration_scepter": 1, "copper_coin": 10000}, rep={"covenant": 200}), requires="frontier_names")

# ------------------------------------------------ Act VII: beyond the medieval sky
quest("beyond_gateway", "The Celestial Gateway", "sela",
  "With the books open I can read what the northern arch is for. It goes out, past all of it. Three seals hold it. Turning them is easy. Deciding to is the work.",
  "I'll turn them.",
  [visit("Turn the three gateway seals: on the western, eastern and middle islands.", ["gate_seal_1", "gate_seal_2", "gate_seal_3"], "sela",
        "The far west, the far east, and the middle island's corner.", "It is open. I can hear other people. I had forgotten how loud people are.", "I'll go through.")],
  dict(xp={"contemplation": 5000, "dimensional_studies": 6000}, items={"copper_coin": 3000}, rep={"radiant_path": 60}), requires="frontier_throne")
quest("beyond_visitors", "Visitors from the Seven Stars", "envoy_talia",
  "We saw your lamps change and came. I am to report what you are. I would prefer to ask you.",
  "Ask, then.",
  [speak("Tell the two kings that visitors have come. Begin with Sir Jacob.", "sir_jacob", "From the stars. Do they want land? Tribute? Our faith? Find out before I decide I like them.", "I'll carry that."),
   speak("Carry the news to Master Sean.", "master_sean", "I have a thousand questions and the dignity to ask three. Do they have libraries?", "I'll ask."),
   speak("Bring the kings' answer back to Talia.", "envoy_talia", "Suspicion and curiosity. That is better than we were told to expect of worshippers.", "They're more than that.")],
  dict(xp={"contemplation": 4000, "defense": 6000, "vitality": 4000}, items={"cooked_sturgeon": 6}, rep={"emerald_crown": 60, "sapphire_crown": 60}), requires="beyond_gateway")
quest("beyond_expedition", "The Lost Pleiadian Expedition", "envoy_talia",
  "There was an expedition before mine. Their captain is somewhere past the loose residue on the middle island. I was told not to expect them.",
  "I'll find them.",
  [kill("Disperse 6 residues of the harvest on the middle island.", "residue", 6, "captain_oren", "North across the bridge. A cutting edge.", "Six fewer. I have been behind this column for longer than I care to say.", "You're Oren?"),
   study("Read the expedition's log, beside the landing.", ["expedition_log"], "envoy_talia", "The lectern on the landing island.",
        "'We were not sent to rule.' There are people at home who will not like that I have read it aloud. Good.", "Will you say it?")],
  dict(xp={"attack": 14000, "strength": 14000}, items={"sevenfold_divine_body": 1}, rep={"nameless_wanderers": 60}), requires="beyond_visitors")
quest("beyond_samael", "The Legacy of Samael", "captain_oren",
  "What is left of the thing that ran the Cube sits on the northern island, repeating the taking with none of the reasons. Samael fell. This is the habit that did not.",
  "I'll end the habit.",
  [kill("Defeat the Echo of Samael on the northern island.", "samael_echo", 1, "captain_oren", "North, under the arch. It wards itself. Leave the lit ground.",
        "It is quiet. I do not say gone. Habits of that size leave grooves.", "Then we watch them.")],
  dict(xp={"attack": 18000, "defense": 18000, "vitality": 12000}, items={"sapphire_wisdom": 1}, rep={"covenant": 100, "open_current": 60}), requires="beyond_expedition")
quest("beyond_architects", "The Architects Beyond the Veil", "tzira",
  "They say the other Architects are alive somewhere. I find I am afraid to ask the visitors. Ask for me.",
  "I'll ask.",
  [speak("Ask Talia about the other Mantid Architects.", "envoy_talia", "Some live. Some teach. Some still build worlds and say it is different now. One asks after a name like your friend's.", "I'll tell them."),
   choose("Tell Tz'ira, and say what you think they should do.", "tzira", "Alive. All that time. What do I do with that?",
        ("Go and see them.", "go", "And be seen. Yes. I will come back, and I will not promise when.", {"pale_architects": 100}),
        ("Stay. Your work is here.", "stay", "It is. I would like to think I choose it, and am not hiding in it.", {"covenant": 60}),
        ("Write first.", "write", "A coward's way, and a good one. 'I stayed. I am sorry. How are you.'", {"pale_architects": 60}))],
  dict(xp={"dimensional_studies": 8000, "contemplation": 6000}, items={"copper_coin": 5000}, rep={"pale_architects": 60}), requires="beyond_samael")
quest("beyond_commonwealth", "The Greater Commonwealth", "envoy_talia",
  "The Impermanent Commonwealth would have you as a member, a friend, or a neighbour who says no. No answer closes the others for ever. Ask your people.",
  "I'll ask them.",
  [speak("Ask Elder Maren what Greenriver wants.", "elder_maren", "We want our harvest, our say, and to be told the truth before and not after.", "That's clear."),
   speak("Ask Rhaz what the Current wants.", "captain_rhaz", "To join nothing we cannot walk out of.", "Understood."),
   choose("Give Talia an answer.", "envoy_talia", "What shall I carry home?",
        ("Join, with the right to leave.", "join", "It is the only kind of joining we offer that is worth having. Done.", {"radiant_path": 80}),
        ("Friendship, not membership.", "friend", "Then we will visit, and bring nothing you did not ask for.", {"open_current": 80}),
        ("Not yet.", "notyet", "'Not yet' is a fine answer. It has a door in it.", {"nameless_wanderers": 80}))],
  dict(xp={"contemplation": 8000, "devotion": 6000}, items={"sevenfold_divine_legs": 1}, rep={"covenant": 100}), requires="beyond_architects")

# ------------------------------------------------- Act VIII: the sevenfold revelation
quest("seven_rivers", "The Seven Sacred Rivers", "moshe_reed",
  "Amenthara was named for seven rivers and hardly anyone can point to them. Wash at each riverhead. Walk. Do not hurry it; I have hurried enough for both of us.",
  "I'll walk to them.",
  [visit("Wash at the seven riverhead stones, one in each land of the continent.", [f"river_{n}" for n in range(1, 8)], "moshe_reed",
        "Greenriver, the Sanctuary, Aurelheim, Nefershal, the Marches, Ironvale and the snow.", "You smell of seven kinds of mud. There is a door by the statue that was not there yesterday.", "I saw it.")],
  dict(xp={"agility": 6000, "devotion": 8000, "contemplation": 6000}, items={"copper_coin": 4000}, rep={"covenant": 80}), requires="beyond_commonwealth")
quest("time_temple", "The Temple Outside Time", "keeper_of_hours",
  "You came in and no time passed outside, which is the only trick this place has. Some heralds here announce one who was before everything. Quiet them.",
  "I'll quiet them.",
  [kill("Silence 5 Heralds of the First in the temple's court.", "false_herald", 5, "keeper_of_hours", "North across the bridge. Crush them.",
        "Better. They only know the one sentence, and it is not true.", "What isn't?")],
  dict(xp={"attack": 15000, "strength": 15000, "vitality": 10000}, items={"emerald_judgment": 1}, rep={"seven_armed": 80}), requires="seven_rivers")
quest("final_vision", "The Prophet's Final Vision", "moshe_reed",
  "I have written down the last thing I expect to see. I would not trust it on my word. Read it in the temple, where it came to me, and tell me what is wrong with it.",
  "I'll read it.",
  [study("Read 'The Prophet's Last Vision' in the Temple Outside Time.", ["last_vision"], "moshe_reed", "By the door of the temple, on the lectern.",
        "What is wrong with it?", "That it may be only yours."),
   speak("Ask Brother Ilan the same question.", "brother_ilan", "It says too much. Everything after 'her hands were warm' I would cut. The warm hands I will not argue with.", "I'll tell Moshe Reed.")],
  dict(xp={"contemplation": 10000, "discernment": 8000}, items={"cooked_sturgeon": 8}, rep={"covenant": 80}), requires="time_temple")
quest("kings_decision", "The Two Kings' Decision", "sir_jacob",
  "Sean and I have been asked who rules when the old machines, the visitors and the goddess have all had their say. I want to hear him, and then you.",
  "I'll hear him.",
  [speak("Hear Master Sean.", "master_sean", "Two crowns that answer to an assembly that can unseat them. Say it before I think of a reason not to.", "I'll say it."),
   choose("Counsel Sir Jacob.", "sir_jacob", "And you? What should the crowns become?",
        ("Crowns that answer to an assembly.", "assembly", "Then someone may one day take mine by counting hands. ...Yes. Better than by the sword.", {"free_merchants": 80}),
        ("Keep the covenant of two, and watch each other.", "two", "It has held. 'Has held' is all anyone can say.", {"emerald_crown": 60, "sapphire_crown": 60}),
        ("Let each valley choose for itself.", "valleys", "It will be untidy. Ilan will love it.", {"open_current": 60}))],
  dict(xp={"defense": 15000, "contemplation": 5000}, items={"staff_seven_mysteries": 1}, rep={"emerald_crown": 80, "sapphire_crown": 80}), requires="final_vision")
quest("last_warden", "The Last Warden", "unit_seven",
  "DIRECTIVE, self-issued: hand over. I am the last who was set to keep this place. I would like someone to be asked before I stop being.",
  "I'm listening.",
  [speak("Ask Tally whether it will keep watch.", "tally", "I have counted alone for eleven million hours. I will keep watch if somebody visits. I have written the condition down.", "Someone will."),
   choose("Answer Unit Seven.", "unit_seven", "Who is warden after me?",
        ("Everyone, a little.", "all", "That is not a post. ...It may be better than a post.", {"saturnian_wardens": 100}),
        ("Tally, with visitors.", "tally", "Acceptable. I will visit. I find I am not stopping after all.", {"saturnian_wardens": 60}),
        ("No one. Let it be untended.", "none", "Things will break. People will learn to mend them, or not. I will not decide that for them.", {"nameless_wanderers": 60}))],
  dict(xp={"construction": 12000, "attack": 12000, "defense": 12000}, items={"copper_coin": 8000}, rep={"saturnian_wardens": 100}), requires="kings_decision")
quest("revelation", "The Sevenfold Revelation", "keeper_of_hours",
  "The one the heralds announce is at the head of the temple. He says he made everything, her included. People have believed him for worse reasons than a crown. Go and see.",
  "I'll see.",
  [kill("Defeat the Archonic King at the head of the Temple Outside Time.", "archonic_king", 1, "keeper_of_hours", "North of the court. He wards against one way, then another.",
        "He was someone's son. Now go and ask her what you wanted to ask.", "I will."),
   speak("Speak with the Lady between the rivers, beyond the veil in the Sanctuary.", "river_lady",
        "Did I make you? No. Was I before all things? No. I arose where people washed one another's wounds and wanted that to go on. Behind me are others, and I find no first. Six of my arms are busy. Will you take the seventh, knowing this?", "Knowing it, yes.")],
  dict(xp={"devotion": 20000, "contemplation": 15000, "vitality": 15000}, items={"sevenfold_divine_head": 1}, rep={"covenant": 200, "seven_armed": 100}), requires="last_warden")
quest("impermanent_kingdom", "The Impermanent Kingdom", "moshe_reed",
  "It is not finished. It will not be. Go and look at what you have, while you have it.",
  "I'll go and look.",
  [speak("See how Greenriver is.", "elder_maren", "The goblins are back in the east field. The bridge wants mending. We argued about the Commonwealth until dark. It is a good year.", "A good year?"),
   speak("See what Tilda makes of it.", "merchant_tilda", "Prices are up, visitors haggle badly, and my knees are worse. Buy something.", "Gladly."),
   choose("Return to Moshe Reed.", "moshe_reed", "Well? Was it saved?",
        ("It was helped. It will need helping again.", "helped", "Yes. Sit with me. Tomorrow there is a fence to fix.", {"covenant": 100}),
        ("It's free, for now.", "for_now", "'For now' is where everyone I love has lived.", {"open_current": 100}),
        ("I don't know.", "unknown", "Nor I. I have been a prophet a long while and that is the best thing anyone has said to me.", {"nameless_wanderers": 100}))],
  dict(xp={"devotion": 20000, "cooking": 5000, "farming": 5000}, items={"copper_coin": 20000}, rep={"covenant": 200}), requires="revelation")

# ------------------------------------------------------- bounties on the beasts
def bounty(key, beast, giver, name, offer, done, trophy, xp, requires):
    quest(key, name, giver, offer, "I'll hunt it.", [kill(f"Defeat {N[beast]['name']}.", beast, 1, giver, "Carry food. It will not come to you.", done, "Done.")],
          dict(xp=xp, items={trophy: 1, "copper_coin": 2000}, rep={}), requires=requires)
    Q[key].update(optional=True)

bounty("bounty_giant", "hill_giant", "captain_aldric", "Bounty: The Hill Giant",
    "Something in the western hills throws carts. Its name is Grum, it says so often. When it lifts its fists, be next to it or be elsewhere.",
    "The carters will buy you a drink and ask you to describe it, twice.", "giants_knuckle", {"attack": 5000, "strength": 5000}, "beneath_abbey")
bounty("bounty_serpent", "seven_eyed_serpent", "warden_hapu", "Bounty: The Seven-Eyed Serpent",
    "In the southern lake there is a serpent with one eye too many, or six. Its bite keeps biting. Take healing draughts.",
    "Seven eyes, and it did not see you coming. My grandmother would have enjoyed saying that.", "serpent_eyes", {"agility": 4000, "defense": 6000}, "black_banner")
bounty("bounty_pharaoh", "clockwork_pharaoh", "scholar_nefret", "Bounty: The Clockwork Pharaoh",
    "In the desert west of the city a king of brass is still giving orders. When it is hurt it calls its beetles. Do not let them distract you for long.",
    "It was built to rule a people who had left. I find that sadder than I expected. Take these; they were its hands.", "pharaoh_hands", {"sorcery": 6000, "archaeology": 8000}, "high_priest")
bounty("bounty_dragon", "frost_dragon", "dame_ysara", "Bounty: The Forgotten Dragon",
    "North-east, where the snow does not melt, is the old one. Forgotten means nobody has come back to remind us. When it draws breath, do not stand in front of it.",
    "You came back. I will have to remember it now. Here: it shed this, long ago, and we have kept it for whoever did.", "dragonscale_shield", {"attack": 15000, "defense": 15000, "vitality": 10000}, "black_citadel")

tell(globals())

def early_quest(*args, **kw):
    quest(*args, campaign="reed", **kw)
def seen(journal, to, done, reply, vision):
    st = speak(journal, to, done, reply)
    st["vision"] = vision
    return st

early_quest("r_doubt", "The Scribe's Doubt", "old_hathra",
  "You copy her hymns well, Moshe, and believe none of them. No, do not apologise. Bring me rivermint for my chest, and then go and be bored at the standing stone.",
  "I'll go.",
  [bring("Bring Hathra 3 rivermint from the patches east of the hermitage.", {"river_herb": 3}, "old_hathra",
        "East of the path. The one that smells of itself.", "Good. Now the stone, up the track. Expect nothing. That is not the same as expecting there is nothing.", "Very well."),
   visit("Sit at the standing stone north of the hermitage.", ["seer_stone"], "old_hathra",
        "Up the track. Sit.", "You have the look. Do not tell me yet what it meant. Tell me what you saw.", "Listen.")],
  dict(xp={"contemplation": 900, "devotion": 900}, items={"copper_coin": 40}))
early_quest("r_interpret", "What Was Seen", "old_hathra",
  "Water, you say, rising. Faces at windows. Something tall and green who did not stop it. Well. Before you tell the village, decide what you think it was.",
  "Let me think.",
  [choose("Tell Hathra what you take the vision to mean.", "old_hathra", "What was it?",
        ("A flood is coming to Greenriver.", "flood", "Then warn them, and be ready to be wrong out loud.", {}),
        ("Something is coming that we will have to meet.", "coming", "Vaguer, and safer for you. Would it move anyone to act? Go and see.", {}),
        ("I do not know what it was.", "unknown", "Best thing you have said this year. Now go and say it to a miller with a family.", {})),
   speak("Go down to Greenriver and tell Orrin the miller.", "miller_orrin",
        "Water, is it. Well, I'm moving the grain up the hill. If you're wrong you can carry it down.", "Agreed.")],
  dict(xp={"discernment": 1200, "navigation": 300}, items={"bread": 3}), requires="r_doubt")
early_quest("r_flood", "The Flood That Did Not Come", "miller_orrin",
  "No rain in nine days. And while we hauled sacks, the goblins came over the river to an empty mill. Help me drive them off, prophet.",
  "I'll help.",
  [kill("Drive off 4 goblins across the river.", "goblin", 4, "miller_orrin", "Over the bridge road, to the south-east.",
        "That's them gone. Now. The river is where it always was. What do you say?", "This."),
   choose("Answer Orrin.", "miller_orrin", "Well?",
        ("I was wrong. I will carry your grain down.", "admit", "You will, too? ...All right. Come again if you see something. I'll listen, and I'll check.", {"free_merchants": 80}),
        ("It meant something else: the goblins were the flood.", "reinterpret", "Convenient flood. Folk will like the sound of that. I'm not sure I do.", {}),
        ("Say nothing, and carry the grain.", "silent", "He watches you for a long while, then hands you the second sack.", {"free_merchants": 40}))],
  dict(xp={"strength": 1500, "attack": 1500, "vitality": 2000}, items={"leather_boots": 1}), requires="r_interpret")
early_quest("r_prince", "The Prince in the North", "novice_ysolde",
  "Hathra sent word of you. There is a prince in Aurelheim who has asked whether any god is worth an oath. I think you should not answer him. I think you should go.",
  "I'll go north.",
  [speak("Take the north road to Aurelheim and find Prince Jacob.", "prince_jacob",
        "Another holy man. Wolves killed two of my watch last night. Has your goddess an opinion?", "Show me the wolves."),
   kill("Help hold the pinewood: put down 3 dire wolves.", "dire_wolf", 3, "prince_jacob", "North-west. Do not go hungry.",
        "You fight like a clerk, but you stayed. So: why should a king kneel?", "Hear me."),
   choose("Answer Prince Jacob.", "prince_jacob", "Why?",
        ("He need not. Keep faith with your watch first.", "watch", "Huh. That I can do tonight.", {"emerald_crown": 80}),
        ("Because she protects those who honour her.", "bargain", "A bargain I understand. And when a man of hers dies anyway?", {"covenant": 40}),
        ("I cannot say. I came because I saw water.", "water", "That is the oddest thing anyone has said in this hall. Sit. Tell me.", {"emerald_crown": 40, "covenant": 40}))],
  dict(xp={"defense": 2500, "devotion": 800}, items={"emerald_seal": 1}), requires="r_flood")
early_quest("r_student", "The Student in the South", "novice_ysolde",
  "In Nefershal a student called Sean takes arguments apart for amusement. Take him your best one. You will learn whether you have one.",
  "I'll go south.",
  [speak("Take the south road to Nefershal and find Sean.", "student_sean",
        "You see things. Good: so do the feverish. What tells yours apart?", "Let me study."),
   study("Read the unfinished draft 'Of the Logos' and the 'Seven Principles of Sovereignty'.", ["logos_treatise", "sovereign_rule"], "student_sean",
        "The draft on the east lectern is yours, you said? The principles are in your Sanctuary. Read both.", "And what tells yours apart?", "This."),
   choose("Answer Sean.", "student_sean", "Well?",
        ("Nothing I can prove. Judge it by what it makes me do.", "fruit", "A test I can run. I will, you know.", {"sapphire_crown": 80}),
        ("Nothing. Which is why nobody should obey it.", "nobody", "Then what use are you? No, wait. That is interesting.", {"sapphire_crown": 80}),
        ("It felt true.", "felt", "So does the fever. But you came here to be asked, which the fever does not.", {"sapphire_crown": 40}))],
  dict(xp={"discernment": 2500, "smithing": 800}, items={"sapphire_seal": 1}), requires="r_flood")
early_quest("r_shrines", "Seven Cold Shrines", "novice_ysolde",
  "Nobody has sat at all seven since before the black banner. I have swept them. Sweeping is not sitting.",
  "I'll sit at each.",
  [visit("Meditate at each of the seven shrines in the Sanctuary.", [f"shrine_{a.lower()}" for a in ARMS], "novice_ysolde",
        "Seven, in the garden.", "Did she speak? No? You sat at all of them anyway. Keep this staff; it was waiting for someone to lean on it.", "Thank you.")],
  dict(xp={"contemplation": 2000, "devotion": 2000}, items={"discernment_staff": 1}, rep={"covenant": 120}), requires=["r_prince", "r_student"])
early_quest("r_covenant", "Two Crowns and a Doubtful Prophet", "novice_ysolde",
  "A prince who will not kneel and a student who will not agree. You want them to stand together. Ask them, and ask them to bring nothing they would mind losing.",
  "I'll ask.",
  [speak("Ask Prince Jacob in Aurelheim.", "prince_jacob", "Stand beside a librarian? Beside, not behind. Very well.", "Beside."),
   speak("Ask Sean in Nefershal.", "student_sean", "With a soldier? If either of us may walk away, yes. A covenant you cannot leave is a siege.", "You may."),
   choose("Return to the Sanctuary and seal the covenant.", "novice_ysolde", "They ask what you are to them. What will you be?",
        ("A counsellor, never a ruler.", "counsel", "Then they can dismiss you. Good. I will remind you that you said it.", {"covenant": 100}),
        ("Her voice among them.", "voice", "Carefully. A voice nobody may question is the thing we are leaving.", {"covenant": 60}),
        ("Whatever is needed, and no more.", "needed", "And who says what is needed? Ask them. Keep asking.", {"covenant": 80}))],
  dict(xp={"devotion": 3000, "contemplation": 1500}, items={"cape_mark_marches": 1}), requires="r_shrines")
Q["r_doubt"]["stages"][1]["vision"] = "vision_first"
Q["r_flood"]["stages"][0]["vision"] = "vision_flood"
Q["r_covenant"]["stages"][2]["vision"] = "vision_traveller"

HELLO = {
 "old_hathra": "Sit, or sweep. Both help.", "miller_orrin": "Grain first, gods after.", "novice_ysolde": "Mind the wet floor.",
 "prince_jacob": "State your business.", "student_sean": "Ask me something difficult.",
 "captain_rhaz": "Speak. I have water to watch.", "overseer_skarn": "Are you here to give the order?", "miner_wat": "Mind the shafts.",
 "elder_maren": "Greenriver is small, and it is ours.", "pilgrim_anwe": "Walk gently. The stones remember.",
 "smith_bram": "Ore to the furnace, bar to the anvil. That's the whole of my philosophy.", "merchant_tilda": "Copper's copper. What'll it be?",
 "moshe_reed": "Sit, if you like. What I see is partial. What you see is partial. Let us compare.",
 "sir_jacob": "Courage without restraint is only noise.", "master_sean": "A kingdom is what it chooses to remember.",
 "captain_aldric": "The Crown arms those who stand for it.", "scholar_nefret": "Mind the scrolls.",
 "emerald_knight": "The King's peace be on you.", "sapphire_guard": "The river watches.", "keeper_ysolde": "She is near, or I am much mistaken. I do not think I am.",
 "brother_ilan": "Mind the broom.", "vesh": "Awaiting instruction.", "nameless_wanderer": "No name today, thank you.",
 "river_lady": "You have come a long way to stand in the water.",
 "tzira": "Speak slowly. It has been a long while.",
 "dame_ysara": "Stand straight. There, you see, you can.", "warden_hapu": "The river, the grain, the gate. In that order.",
 "sister_neru": "Wash your hands, then tell me what hurts.", "aster": "Light is not a place you arrive at.",
 "unit_seven": "IDENTIFY. ...No. There is no one left to tell. Hello.",
 "tally": "Hour noted. Visitor noted. Sit, if you have joints for it.",
 "sela": "Look up if you like. There is more of it here.",
 "envoy_talia": "Forgive the light. We are used to more of it.", "captain_oren": "You are the first visitor I did not have to imagine.",
 "keeper_of_hours": "You are neither early nor late.",
}
marked = lambda q, v: {"mark": [q, v]}
TOPICS = {
 "sela": [("Is this the last sky?", "I do not know. I have not found an edge, and I have stopped calling that proof there is none."),
          ("Is Min-Hapi here?", "I have seen a green light move between the beacons, twice. I was tired both times. Make of it what you can bear to be wrong about.")],
 "tally": [("Are you a person?", "I have written that question down four thousand times. The answers differ. I take that as a sign of something."),
           ("What is above you?", "Snow, a gate, a mantid who says they are sorry, and, I am told, a goddess. I have only counted the first.")],
 "tzira": [("Did you make this world?", "I laid some of its stones, to another's drawing. Who made the drawer I never asked. The ground you walk on was made. The walking was not."),
           ("Why did you stay?", "The others left when the harvest failed. I found I could not leave people I had only ever counted."),
           ("What do you make of the Lady?", "She is not in our drawings. That does not tell you what she is. It tells you the drawings were small.")],
 "old_hathra": [("Do you believe in her?", "I have talked to her for sixty years. I could not tell you what I have been talking to. I would do it again.")],
 "captain_rhaz": [("Why fight your own?", "Because they are my own. I was Sacrifice's man; I fed others to it. The books your prophet likes call the enemy a conditioned individual. So was I."),
                  ("You still have the overseer in mind.", "He walked off. Perhaps he returns with spears. Perhaps not. A mercy you can be sure of is a trade.", {"mark": ["captives", "release"]})],
 "miner_wat": [("How goes it here?", "They want the iron. Men under a banner like that always want iron.")],
 "keeper_ysolde": [("Do you truly speak with her?", "I do, as I speak with you: partly, and sometimes wrongly. She has a mind of her own. I do not need her to be everything for her to be someone."),
                   ("I answered Ilan that she cannot be said.", "And yet he talks of her all day. We have shared a roof for twenty years. Neither of us has to leave.", marked("unsayable", "apophatic"))],
 "brother_ilan": [("Is she there at all?", "Something is honoured here. Whether 'there' and 'is' are the right words for it, I decline to say, and I decline to say it is nothing.")],
 "nameless_wanderer": [("Do you follow the Lady?", "I follow the road. I have sat with her people and with those who have other gods, or none. The good ones share food."),
                       ("What do you make of this world?", "Built, I'm told. So is a house. People are born in it just the same.")],
 "vesh": [("Are you well?", "That is not a report I know how to give.", {"quest": "prison", "stage": "new"}),
          ("How are your legs?", "Better. I walked to the pool. No one had told me to.", marked("prison", "sit")),
          ("Did you find your water?", "A small one. It will do to begin with.", marked("prison", "ask")),
          ("At ease, Vesh.", "He does not know what ease is, but he is trying to obey it. You see the difficulty.", marked("prison", "order"))],
 "river_lady": [("Moshe Reed serves you.", "Does he? I do not know the name. Perhaps he serves me elsewhere, as I am there. I will not pretend to remember what another face of me has heard."),
                ("Did you make this world?", "I did not. I came, or arose, or was called; which of those is true of me here I am still finding out. Who made the ones who made it, I do not know either."),
                ("What are you?", "What has washed hands in this water. Past that, any word you give me will be some of it."),
                ("What should I do?", "What would you do if I said nothing? Begin with that, and look at it closely.")],
 "moshe_reed": [("The order worked on Vesh. Instantly.", "It did. That should frighten us more than if it had failed.", marked("prison", "order")),
                ("Jacob will require the oath.", "He rules Aurelheim; I do not. I have told him it troubles me. A forced devotion is not one.", marked("watch_oath", "compel")),
                ("What is the Monad–Logos Framework?", "A way of looking: centres of experience, and the order by which they meet. Both depend on conditions. It is a lamp, and you should be suspicious of anyone who worships the lamp, me included."),
                ("Who is Min-Hapi?", "Call her a goddess, or the Logos showing a face, or a presence no thought exhausts. I serve her. I do not claim to contain her. She did not make all that is."),
                ("What are the seven arms?", "Wisdom, Sovereignty, Compassion, Discernment, Courage, Regeneration, Liberation. Their shrines ring this garden. Keep what helps you; no one must kneel."),
                ("Is this world all there is?", "I have dreamed of a sky behind the sky. I do not yet know what to make of it, and I distrust anyone who says they do.")],
 "sir_jacob": [("Why do you follow her?", "My daughter was sick and I prayed. She lived. Ilan would say I cannot know why. He may be right. I still owe."),
               ("When is it right to fight?", "When someone stands behind you. The man in front of you was made what he is; strike to stop him, and stop when he stops."),
               ("Tell me of Aurelheim.", "Castles, fields, forges, and knights who answer to law before they answer to me.")],
 "master_sean": [("Why do you follow her?", "Because she has never once asked me to stop asking. I have not decided what she is. Devotion need not wait for that."),
                 ("Can a kingdom be free?", "Freer. Then less free, if we stop attending. Overthrowing a tyrant is a day's work beside not becoming him."),
                 ("Tell me of Nefershal.", "Libraries, temples, the river, and smiths who read. Alliance with the north is partnership, not surrender.")],
 "elder_maren": [("Where can I find things here?", "Oaks and ore to the west and north-west, trout in the river, fields to the south. The strongbox keeps what you leave in it.")],
}

settle(globals())
gfields = g
deepen(globals())
guard(globals())

# who bothers whom (see Sim.notices)
for k in ("archon_soldier", "archon_archer"):
    N[k]["wakes_after"] = "pale_warden"
for beast, quest_id in {"black_knight": "beneath_abbey", "siege_captain": "ironvale", "high_priest": "high_priest", "gate_warden": "pale_warden",
        "archon_marshal": "black_citadel", "regulator": "depths_regulator", "administrator": "frontier_throne", "samael_echo": "beyond_samael",
        "archonic_king": "revelation"}.items():
    assert beast in N and quest_id in Q
    N[beast]["rests_after"] = quest_id

fp = area("frostpeak", "Frostpeak", [38, 42], [4, 38], ["#d4dae4", "#c8d0dc", "#e0e6ee"], "#9aa4b4", "#788498", "#c8d4e4", "snow_pine", "#44606a", 271, 45, level=55)
folk(fp, "frost_dragon", [(22, 10)])
build(fp, "ruin_house", [(9, 8), (33, 22)]); build(fp, "obelisk_tall", [(17, 4), (27, 4)])
put(fp, "mithralite_rock", [(6, 6), (8, 4), (34, 8)])
open_lands(globals())
do_deeds(globals())
train(globals())
set_trimming(globals())
found_hub(globals())
compose(M, O)
settle_isles(globals())
raise_hills(globals())
raise_continents(globals())
raise_darklands(globals())
found_knighthoods(globals())
grow_rewards(globals())
set_skilling(globals())
set_thieving(globals())
CLUES = {}
lay_trails(globals())
DIARY = {}
keep_diaries(globals())

for who, said in TALK.items():
    assert who in N, who
    TOPICS.setdefault(who, []).extend(said)

def needs(q):
    r = q["requires"]
    return r if isinstance(r, list) else ([r] if r else [])

def o(text, goto=None, cond=None, do=None):
    r = {"text": text}
    if goto: r["goto"] = goto
    if cond: r["if"] = cond
    if do: r["do"] = do
    return r

for npc in [k for k, v in N.items() if not v["hostile"]]:
    nodes, entry, offers = {}, [], []
    bye = o("Farewell.")
    reports = []
    for qid, q in Q.items():
        if q.get("optional"):
            for i, st in enumerate(q["stages"]):
                if st["to"] != npc:
                    continue
                here = {"quest": qid, "stage": i}
                key = f"{qid}_{i}"
                if "choices" in st:
                    picks = []
                    for c in st["choices"]:
                        node = f"{key}_{c['value']}"
                        nodes[node] = dict(text=c["answer"], options=[bye])
                        acts = [["mark", qid, c["value"]]] + [["rep", f, a] for f, a in c["rep"].items()] + [["advance", qid]]
                        picks.append(o(c["reply"], node, do=acts))
                    nodes[key] = dict(text=st["done"], options=picks + [o("Not yet.")])
                    reports.append(o(f"Report: {q['name']}", key, {"all": [dict(here, ready=True)]}))
                elif q.get("repeat"):
                    nodes[key] = dict(text=st["done"], options=[bye])
                    reports.append(o(f"Report: {q['name']}", key, {"all": [dict(here, ready=True)]}, [["advance", qid]]))
                else:
                    nodes[key] = dict(text=st["done"], options=[o(st["reply"], do=[["advance", qid]]), o("Not yet.")])
                    reports.append(o(f"Report: {q['name']}", key, {"all": [dict(here, ready=True)]}))
                if any(k in st for k in ("kill", "bring", "visit", "read")):
                    nodes[f"{key}_wait"] = dict(text=st["working"], options=[bye])
                    reports.append(o(f"About the work: {q['name']}", f"{key}_wait", {"all": [dict(here, ready=False)]}))
            if q["giver"] == npc:
                conds = [{"quest": qid, "stage": "new"}] + [{"quest": r, "stage": "done"} for r in needs(q)]
                if "standing" in q:
                    conds.append({"rep": [q["faction"], q["standing"]]})
                if "faith" in q:
                    conds.append({"faith": q["faith"]})
                nodes[f"offer_{qid}"] = dict(text=q["offer"], options=[o(q["accept"], do=[["start_quest", qid]]), o("Not now.")])
                label = "Contract" if q.get("repeat") else "About"
                reports.append(o(f"{label}: {q['name']}", f"offer_{qid}", {"all": conds}))
            continue
        for i, st in enumerate(q["stages"]):
            if st["to"] != npc:
                continue
            here = {"quest": qid, "stage": i}
            do = [["advance", qid]]
            if "choices" in st:
                picks = []
                extra = [["vision", st["vision"]]] if "vision" in st else []
                for c in st["choices"]:
                    node = f"{qid}_{i}_{c['value']}"
                    nodes[node] = dict(text=c["answer"], options=[bye])
                    acts = [["mark", qid, c["value"]]] + [["rep", f, a] for f, a in c["rep"].items()] + [["advance", qid]] + extra
                    picks.append(o(c["reply"], node, do=acts))
                nodes[f"{qid}_{i}"] = dict(text=st["done"], options=picks + [o("Something else.", "hello"), o("Not yet.")])
            else:
                if "vision" in st:
                    do = [["vision", st["vision"]], ["advance", qid]]
                nodes[f"{qid}_{i}"] = dict(text=st["done"], options=[o(st["reply"], do=do), o("Something else.", "hello"), o("Not yet.")])
            entry.append({"if": dict(here, ready=True), "node": f"{qid}_{i}"})
            if any(k in st for k in ("kill", "bring", "visit", "read")):
                nodes[f"{qid}_{i}_wait"] = dict(text=st["working"], options=[o("Something else.", "hello"), bye])
                entry.append({"if": here, "node": f"{qid}_{i}_wait"})
        if q["giver"] == npc:
            conds = [{"quest": qid, "stage": "new"}] + [{"quest": r, "stage": "done"} for r in needs(q)]
            nodes[f"offer_{qid}"] = dict(text=q["offer"], options=[o(q["accept"], do=[["start_quest", qid]]), o("Not now.")])
            offers.append(o(f"About: {q['name']}", f"offer_{qid}", {"all": conds}))
    options = list(offers) + reports
    for n, topic in enumerate(TOPICS.get(npc, [])):
        nodes[f"topic_{n}"] = dict(text=topic[1], options=[o("Something else.", "hello"), bye])
        options.append(o(topic[0], f"topic_{n}", topic[2] if len(topic) > 2 else None))
    if npc in SHOPS:
        options.append(o(SHOP_LINE[npc], do=[["shop", npc]]))
    nodes["hello"] = dict(text=HELLO[npc], options=options + [bye])
    entry.append({"node": "hello"})
    D[npc] = dict(entry=entry, nodes=nodes)

wire_hunts(D)

tidy(globals())
set_shore(globals())
set_notes(globals())
set_examine(globals())

def dump(name, data):
    (OUT / f"{name}.json").write_text(json.dumps(data, indent=1) + "\n")

for name, data in [("skills", SKILLS), ("items", I), ("objects", O), ("recipes", recipes), ("maps", M), ("npcs", N),
                   ("shops", SHOPS), ("books", BOOKS), ("factions", FACTIONS), ("abilities", ABILITIES), ("spells", SPELLS), ("faiths", FAITHS), ("clues", CLUES), ("diaries", DIARY), ("quests", Q), ("dialogues", D)]:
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
    ways += ["a clue scroll from creatures of level 8 and up"] if k.startswith("clue_") else []
    ways += ["for finishing a trail"] if k.startswith("trail_casket") else []
    ways += ["for completing a diary"] if k.startswith("diary_cloak_") else []
    ways += [f"fished at a fishing spot"] if any(c[0] == k for o in O.values() for m in o.get("methods", []) for c in m["catch"]) else []
    ways += ["chopped from any tree"] if k == "logs" else []
    ways += ["a rare find"] if k.startswith("uncut_") or k in ("bird_nest", "seed_pouch") else []
    ways += [f"from a {I[s]['name'].lower()}" for s in I if any(e[0] == k for e in I[s].get("open", []))]
    ways += ["hunt points from Garran"] if k.startswith("hunter_") else []
    if k in ("pickaxe", "hatchet", "fishing_net", "bread", "copper_coin", "bronze_shortsword", "traveller_tunic", "traveller_hose", "book_of_return", "tinderbox"):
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
    out.append(f"## {q['name']}\n\n" + ("- Repeatable faction contract\n" if q.get("repeat") else "") + f"- Given by: {N[q['giver']]['name']}\n- After: {', '.join(Q[r]['name'] for r in needs(q)) or 'nothing'}")
    out += [f"- Step {i + 1}: {st['journal']}" for i, st in enumerate(q["stages"])]
    r = q["reward"]
    out.append("- Reward: " + "; ".join([f"{title(a)} {b} xp" for a, b in r["xp"].items()] + [f"{I[a]['name']} x{b}" for a, b in r["items"].items()]
               + [f"{FACTIONS[a]['name']} +{b}" for a, b in r.get("rep", {}).items()]) + "\n")
(DOCS / "QUEST_DATABASE.md").write_text("\n".join(out))

texts = [HEAD + "# Sacred texts\n\nThe books readable in the game. Edit `tools/lore.py`.\n"]
for b in BOOKS.values():
    texts.append(f"## {b['title']}\n\n*{b['author']}*\n\n" + "\n\n".join(page.replace("\n", "  \n") for page in b["pages"]) + "\n")
(DOCS / "SACRED_TEXTS.md").write_text("\n".join(texts))
