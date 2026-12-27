"""Treasure trails: clue scrolls that lead a chain of riddles across the world to
a casket of things got no other way. New canon, listed in
docs/CANON_REGISTRY.md. Called by build_data.py after grind.py."""

# riddles about a place: (what it says, landmark kind, region)
NEAR_DIGS = [
    ("Where the capital's water leaps and falls, dig.", "fountain", "aurelheim"),
    ("Dig where the Lady herself stands in stone.", "minhapi_statue", None),
    ("Seven stones wide is the house of the old kings. Dig at its step.", "temple", None),
    ("The cube that would not be moved: dig in its shadow.", "black_cube", None),
    ("Dig by the watchtower that guards Highcrown.", "tower", "highcrown"),
    ("The village draws its water here. Dig where Greenriver drinks.", "well", "greenriver"),
    ("A brotherhood's walls keep the oldest quiet. Dig outside them.", "monastery", None),
]
FAR_DIGS = [
    ("Under the oldest boughs in the Silverwood, dig.", "great_tree", "ast_silverwood"),
    ("Nine stones stand on Starfall Downs. Dig where they can see you.", "stone_ring", "ast_barrows"),
    ("The mere keeps a spire of glass. Dig at its foot.", "crystal_spire", "ast_mere"),
    ("Dig where the Ashen Mountains breathe fire.", "volcano", "thl_ashen"),
    ("A giant of a tree drinks at Deepwell. Dig in its roots.", "great_tree", "thl_oasis"),
    ("The terraces grew something that never needed water. Dig beside the glass.", "crystal_spire", "thl_terraces"),
    ("The Dry Throne had a court of stones. Dig among them.", "stone_ring", "thl_throne"),
    ("Fire on the Crimson Peaks: dig below the burning mouth.", "volcano", "vez_peaks"),
    ("In the Iron Wood one trunk is older than the Covenant. Dig there.", "great_tree", "vez_ironwood"),
    ("The bones have a circle of their own. Dig at its edge.", "stone_ring", "vez_bones"),
    ("Where the Glass Forest grows its tallest, dig.", "crystal_spire", "axi_glass"),
    ("Archives keep their oldest entry in a ring of stone. Dig.", "stone_ring", "axi_archive"),
]
# riddles about a person: (what it says, who)
NEAR_PEOPLE = [
    ("She counts the loaves in Greenriver and frets for strangers. Speak with her.", "elder_maren"),
    ("He beats hot iron where the village began. Speak with him.", "smith_bram"),
    ("A boat is what he is for. Ask him about anything else.", "old_cask"),
    ("She builds what floats, on the northern shore of the sands.", "harbour_anu"),
    ("Two crowns watch each other. Speak to the green one.", "sir_jacob"),
    ("In the capital square, she keeps the kettle on.", "quartermaster_bree"),
    ("He sends others hunting and keeps the tally.", "huntmaster"),
    ("Red thread, black thread, gold: she knows which is which.", "trimmer_oriel"),
]
FAR_PEOPLE = [
    ("A queen who keeps her gates open on an open-skied land.", "queen_maelis"),
    ("She weighs everything twice in Undertow, or her master does. Ask at the dock.", "dockmaster_quell"),
    ("Her family's street is under the water.", "diver_sennet"),
    ("The last to hear confession where the black banner flew.", "confessor_mazra"),
    ("Your access is provisional, says this keeper of filters.", "custodian_tal"),
]
# tier: (steps in a trail, gilded metals in its casket, coins low and high, gem rows)
TIERS_OF = {
    "near": (3, ["bronze", "iron", "steel"], 500, 2500, [["uncut_sapphire", 12], ["uncut_emerald", 6]]),
    "far": (4, ["silversteel", "mithralite", "adamantine"], 3000, 12000, [["uncut_ruby", 10], ["uncut_diamond", 5]]),
}

def lay_trails(g):
    M, N, I, item = (g[k] for k in ("M", "N", "I", "item"))
    ARMOUR = g["ARMOUR"]
    world = M["world"]

    def inside(area, x, y):
        a = world["areas"][area]
        return a["at"][0] <= x < a["at"][0] + a["size"][0] and a["at"][1] <= y < a["at"][1] + a["size"][1]

    tables = {}
    for tier, digs, people in (("near", NEAR_DIGS, NEAR_PEOPLE), ("far", FAR_DIGS, FAR_PEOPLE)):
        steps = []
        for text, kind, region in digs:
            spots = [[x, y] for k, x, y in world["structures"] if k == kind and (region is None or inside(region, x, y))]
            assert spots, f"no {kind} in {region}"
            steps.append({"text": text, "kind": "dig", "map": "world", "spots": spots,
                          "reach": {"volcano": 7, "black_cube": 4, "monastery": 5, "temple": 6}.get(kind, 4)})
        for text, who in people:
            assert who in N, who
            steps.append({"text": text, "kind": "talk", "who": who})
        count, metals, low, high, gems = TIERS_OF[tier]
        tables[tier] = {"count": count, "steps": steps}

        # ------------------------------------------------------- what a trail pays
        gilded = []
        for tid in metals:
            for slot in ("head", "body", "legs", "shield"):
                plain = I[f"{tid}_{slot}"]
                key = f"{tid}_{slot}_gilded"
                extra = {k: v for k, v in plain.items() if k not in ("name", "icon", "color", "value")}
                item(key, f"Gilded {plain['name'].lower()}", plain["icon"], plain["color"], int(plain["value"] * 4) + 200,
                     edge="#ffd23a", grade=3, **extra)
                gilded.append(key)
        finery = {"near": [("wayfarer_hood", "Wayfarer's hood", "hood", "#b84a2a", "head"), ("wayfarer_cloak", "Wayfarer's cloak", "cape", "#b84a2a", "cape")],
                  "far": [("stargazer_hood", "Stargazer's hood", "hood", "#2a2a6a", "head"), ("stargazer_cloak", "Stargazer's cloak", "cape", "#2a2a6a", "cape")]}[tier]
        for key, name, icon, color, slot in finery:
            item(key, name, icon, color, 900 if tier == "near" else 4000, slot=slot, kind="cloth", req={},
                 defence=2 if tier == "near" else 6, accuracy=1 if tier == "near" else 4, devotion_bonus=1)
        rows = [["copper_coin", 30, low, high]] + [[k, w, 1, 1] for k, w in gems] + [[k, 2, 1, 1] for k in gilded] + [[k, 4, 1, 1] for k, *_ in finery]
        casket = f"trail_casket_{tier}"
        item(casket, "Trail casket" if tier == "near" else "Great trail casket", "scroll", "#ffd23a" if tier == "near" else "#e8f0ff", 50,
             open=rows, rolls=2 if tier == "near" else 3)
        item(f"clue_{tier}", "Clue scroll" if tier == "near" else "Sealed clue scroll", "scroll", "#e8c890" if tier == "near" else "#c8d8f8", 0,
             clue=tier, quest=True)
    g["CLUES"].update(tables)
