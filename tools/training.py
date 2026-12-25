"""Better things to train on as a skill rises, set out in the newer lands.
Called by build_data.py after lands.py and deeds.py."""

def train(g):
    O, M, item, res, recipe, practice = (g[k] for k in ("O", "M", "item", "res", "recipe", "practice"))

    def place(region, key, x, y, count=1, step=3):
        """Sets out `count` of a thing from (x, y), shuffling past whatever is there."""
        m = M[region]
        taken = {(e[1], e[2]) for e in m["objects"] + m["npcs"]}
        def free(a, b):
            solid = any(rx <= a < rx + w and ry <= b < ry + h for rx, ry, w, h in m["walls"] + m["water"] + m["paths"])
            near = any(abs(a - sx) <= 3 and abs(b - sy) <= 3 for _, sx, sy in m["structures"])
            ground = "islands" not in m or any(rx <= a < rx + w and ry <= b < ry + h for rx, ry, w, h in m["islands"])
            clear = all((a + dx, b + dy) not in taken for dx in (-1, 0, 1) for dy in (-1, 0, 1))
            return 2 <= a < m["size"][0] - 2 and 2 <= b < m["size"][1] - 2 and ground and not solid and not near and clear
        for i in range(count):
            want = (x + i * step, y)
            spot = min(((a, b) for a in range(m["size"][0]) for b in range(m["size"][1]) if free(a, b)),
                       key=lambda t: (abs(t[0] - want[0]) + abs(t[1] - want[1]), t))
            m["objects"].append([key, *spot])
            taken.add(spot)

    def like(other):
        return O[other]["model"]

    # ------------------------------------------------------------- wood and arrows
    item("ironwood_log", "Ironwood logs", "log", "#6a5a52", 34)
    item("sunwood_log", "Sunwood logs", "log", "#e0a848", 110)
    res("ironwood_tree", "Ironwood", like("yew_tree"), "#4a5a58", "woodcutting", 40, 150, "ironwood_log", "Chop", 30, 0.3, "hatchet")
    res("sunwood_tree", "Sunwood", like("oak_tree"), "#c8a038", "woodcutting", 70, 280, "sunwood_log", "Chop", 40, 0.25, "hatchet")
    recipe("workbench", "Ironwood arrows x45", "fletching", 40, 260, {"ironwood_log": 1, "feather": 8}, "arrows", 45)
    recipe("workbench", "Sunwood arrows x60", "fletching", 70, 560, {"sunwood_log": 1, "feather": 10}, "arrows", 60)
    place("eastwold", "ironwood_tree", 12, 56, 4)
    place("highcrown", "sunwood_tree", 8, 8, 3)

    # ------------------------------------------------------------- herbs and brews
    item("moonwort", "Moonwort", "herb", "#a8c8f0", 22)
    item("starbloom", "Starbloom", "herb", "#f0c0f8", 70)
    item("strong_draught", "Strong healing draught", "potion", "#c83a90", 120, heal=20, cures=True)
    item("great_draught", "Great healing draught", "potion", "#8a2ad8", 320, heal=30, cures=True)
    res("moonwort_patch", "Moonwort", like("herb_patch"), "#a8c8f0", "herbalism", 25, 90, "moonwort", "Pick", 18, 0.5)
    res("starbloom_patch", "Starbloom", like("herb_patch"), "#f0c0f8", "herbalism", 55, 280, "starbloom", "Pick", 30, 0.35)
    recipe("cauldron", "Strong healing draught", "alchemy", 25, 130, {"moonwort": 2}, "strong_draught")
    recipe("cauldron", "Great healing draught", "alchemy", 55, 330, {"starbloom": 2}, "great_draught")
    place("marrowfen", "moonwort_patch", 24, 24, 4)
    place("glowcave", "starbloom_patch", 24, 9, 3)

    # ------------------------------------------------------------- crops and bread
    item("wheat", "Wheat", "herb", "#e8d060", 9)
    item("sunfruit", "Sunfruit", "food", "#f08830", 30, heal=4)
    item("loaf", "Country loaf", "food", "#c8903c", 40, heal=12)
    item("sunfruit_pie", "Sunfruit pie", "food", "#e8a848", 120, heal=21)
    res("wheat_field", "Wheat", like("barley_field"), "#e8d060", "farming", 30, 78, "wheat", "Harvest", 14, 0.6)
    res("sunfruit_vine", "Sunfruit vine", like("flax_field"), "#f08830", "farming", 60, 150, "sunfruit", "Harvest", 25, 0.4)
    recipe("range", "Country loaf", "cooking", 25, 120, {"wheat": 2}, "loaf", burn=True)
    recipe("range", "Sunfruit pie", "cooking", 55, 300, {"sunfruit": 2, "wheat": 1}, "sunfruit_pie", burn=True)
    place("goldmere", "wheat_field", 8, 24, 6, 2)
    place("goldmere", "sunfruit_vine", 50, 24, 5, 2)

    # ------------------------------------------------------------- the hunt and the dig
    res("deep_trail", "Deer run", like("game_trail"), "#8a6a48", "hunting", 30, 110, "raw_venison", "Follow", 22, 0.45, bonus="hide")
    res("old_trail", "Great stag's track", like("game_trail"), "#c8a060", "hunting", 60, 240, "raw_venison", "Follow", 35, 0.35, amount=[2, 3], bonus="hide")
    place("eastwold", "deep_trail", 40, 24, 3, 5)
    place("eastwold", "old_trail", 46, 60, 2, 6)
    res("barrow_dig", "Barrow diggings", like("old_ruin"), "#a89070", "archaeology", 35, 140, "relic", "Excavate", 45, 0.2)
    res("elder_dig", "Elder foundations", like("old_ruin"), "#d8c8a8", "archaeology", 65, 300, "relic", "Excavate", 60, 0.25)
    place("downs", "barrow_dig", 8, 38, 3, 5)
    place("sunken_crypt", "elder_dig", 15, 6, 3, 7)

    # ------------------------------------------------------------- quiet hands
    res("strongbox_iron", "Bandit strongbox", like("locked_coffer"), "#8a8f96", "stealth", 30, 110, "copper_coin", "Pick", 30, 0.35, amount=[30, 120])
    res("strongbox_gold", "Lord's coffer", like("locked_coffer"), "#e0b83a", "stealth", 60, 340, "copper_coin", "Pick", 40, 0.3, amount=[90, 320])
    place("blackmoor", "strongbox_iron", 28, 10, 3, 6)
    place("bandit_hold", "strongbox_gold", 14, 5, 2, 14)

    # ------------------------------------------------------------- practice
    def tiers(skill, verb, base, entries):
        for key, name, level, xp, color, spots in entries:
            practice(key, name, like(base), color, skill, xp, verb, level)
            for region, x, y in spots:
                place(region, key, x, y)

    tiers("agility", "Cross", "balance_beam", [
        ("rope_walk", "Rope walk", 25, 33, "#c8b070", [("highcrown", 56, 26), ("highcrown", 56, 32)]),
        ("high_ledge", "High ledge", 55, 48, "#d8d0c0", [("downs", 56, 36), ("downs", 58, 40)])])
    tiers("beast_lore", "Observe", "beast_den", [
        ("bear_signs", "Bear signs", 35, 34, "#8a5a32", [("eastwold", 52, 58), ("eastwold", 16, 60)]),
        ("golem_tracks", "Golem scorings", 65, 48, "#b0a898", [("delve_mine", 34, 10), ("delve_mine", 44, 12)])])
    tiers("discernment", "Weigh", "lore_stone", [
        ("forged_stele", "Disputed stele", 30, 20, "#a8a8c0", [("undercity", 20, 12), ("undercity", 30, 12)]),
        ("false_oracle", "Silent oracle", 60, 32, "#d8c0f0", [("sunken_crypt", 10, 40), ("sunken_crypt", 36, 40)])])
    tiers("dimensional_studies", "Study", "veil_rift", [
        ("narrow_rift", "Narrow rift", 35, 36, "#70d8f0", [("glowcave", 40, 30), ("glowcave", 12, 36)]),
        ("deep_rift", "Deep rift", 65, 50, "#f070c0", [("sunken_crypt", 36, 24), ("sunken_crypt", 10, 24)])])

    # ------------------------------------------------------------- building and weaving
    recipe("site", "Mend the old wall", "construction", 30, 190, {"ironwood_log": 2, "steel_bar": 1}, "")
    recipe("site", "Raise a watch beacon", "construction", 60, 430, {"sunwood_log": 2, "mithralite_bar": 1}, "")
    for region, x, y in [("goldmere", 30, 44), ("highcrown", 24, 44)]:
        place(region, "site", x, y)
    item("fen_cloak", "Fenweave cloak", "cape", "#6a9a80", 420, slot="cape", defence=10, devotion_bonus=2, req={"defense": 30})
    item("sun_cloak", "Sunweave cloak", "cape", "#e8b848", 1400, slot="cape", defence=14, devotion_bonus=4, req={"defense": 55})
    recipe("loom", "Fenweave cloak", "tailoring", 40, 380, {"linen": 6, "moonwort": 3}, "fen_cloak")
    recipe("loom", "Sunweave cloak", "tailoring", 60, 700, {"linen": 8, "starbloom": 4}, "sun_cloak")

    # ------------------------------------------------------------- bows and sceptres
    # The craftable ones went no further than the fifties; these carry on, below
    # the legendary weapons and, level for level, a little under the sword.
    for k, name, icon, lvl, color, power, fam, style, inputs in [
            ("ironwood_longbow", "Ironwood longbow", "bow", 72, "#6a7a78", 44, "longbow", "archery", {"ironwood_log": 6, "sapphiresteel_bar": 2}),
            ("sunwood_longbow", "Sunwood longbow", "bow", 90, "#f0b040", 56, "longbow", "archery", {"sunwood_log": 6, "resonance_bar": 2}),
            ("ironwood_scepter", "Ironwood sceptre", "staff", 70, "#88a8a0", 33, "scepter", "sorcery", {"ironwood_log": 4, "resonance_crystal": 20}),
            ("sunwood_scepter", "Sunwood sceptre", "staff", 90, "#ffd060", 46, "scepter", "sorcery", {"sunwood_log": 4, "resonance_crystal": 30})]:
        bow = style == "archery"
        item(k, name, icon, color, 30 + lvl * 16, slot="weapon", style=style, family=fam, power=power, accuracy=power + (10 if bow else 6),
             speed=5, damage="pierce" if bow else "sorcery", two_handed=bow, range=7, ammo="arrows" if bow else "sigil_stone", req={style: lvl})
        recipe("workbench", name, "fletching", lvl - 3, 40 + lvl * 8, inputs, k)
