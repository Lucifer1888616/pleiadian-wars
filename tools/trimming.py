"""Armour trimming: every metal's plate can be edged in that rank's own colour.
New canon, listed in docs/CANON_REGISTRY.md. Called by build_data.py after
training.py and before the dialogue trees are made."""

# metal id -> (the word for its trim, its colour, how rich the work is: 1 to 3)
TRIMS = {
    "bronze": ("cream", "#f2e6c4", 1), "iron": ("black", "#1c1e24", 1), "steel": ("red", "#c02820", 1),
    "silversteel": ("blue", "#2450c8", 2), "mithralite": ("silver", "#f4f6ff", 2), "adamantine": ("gold", "#e8b830", 2),
    "emeraldsteel": ("ivory", "#fff4d0", 2), "sapphiresteel": ("sunset", "#f07820", 3), "celestial": ("violet", "#8a3ad8", 3),
    "resonance": ("rose", "#f060a8", 3), "sevenfold": ("seven-fold", "#ffffff", 3),
}
# bench key -> (name, the metals worked there)
BENCHES = {
    "trim_bench": ("Apprentice's trimming bench", ["bronze", "iron", "steel"]),
    "trim_frame": ("Journeyman's trimming frame", ["silversteel", "mithralite", "adamantine"]),
    "trim_table": ("Master's trimming table", ["emeraldsteel", "sapphiresteel", "celestial", "resonance", "sevenfold"]),
}
# where the benches stand: bench key, region, x, y
PLACES = [("trim_bench", "greenriver", 30, 33), ("trim_bench", "aurelheim", 44, 36),
          ("trim_frame", "ironvale", 16, 34), ("trim_frame", "artificers_hall", 12, 16),
          ("trim_table", "highcrown", 40, 36), ("trim_table", "depths", 30, 62)]
SKILL = "armour_trimming"

def set_trimming(g):
    O, M, N, Q, I, recipes, TIERS, ARMOUR, HELLO, TOPICS = (g[k] for k in
        ("O", "M", "N", "Q", "I", "recipes", "TIERS", "ARMOUR", "HELLO", "TOPICS"))
    item, recipe, station, person, folk, quest, bring, speak, visit, task = (g[k] for k in
        ("item", "recipe", "station", "person", "folk", "quest", "bring", "speak", "visit", "task"))

    def place(region, key, x, y):
        """Puts a thing on the free tile nearest (x, y)."""
        m = M[region]
        taken = {(e[1], e[2]) for e in m["objects"] + m["npcs"]}
        def free(a, b):
            solid = any(rx <= a < rx + w and ry <= b < ry + h for rx, ry, w, h in m["walls"] + m["water"])
            near = any(abs(a - sx) <= 3 and abs(b - sy) <= 3 for _, sx, sy in m["structures"])
            clear = all((a + dx, b + dy) not in taken for dx in (-1, 0, 1) for dy in (-1, 0, 1))
            return 2 <= a < m["size"][0] - 2 and 2 <= b < m["size"][1] - 2 and not solid and not near and clear
        spot = min(((a, b) for a in range(m["size"][0]) for b in range(m["size"][1]) if free(a, b)),
                   key=lambda t: (abs(t[0] - x) + abs(t[1] - y), t))
        (m["npcs"] if key in N else m["objects"]).append([key, *spot])

    for bench, (name, metals) in BENCHES.items():
        station(bench, name, "trimming", "#8a2a3a", "Trim")
        recipes[bench] = []
        for n, (tid, metal, lvl, color, *_) in enumerate(TIERS):
            if tid not in metals:
                continue
            word, edge, grade = TRIMS[tid]
            braid = f"{tid}_edging"
            item(braid, f"{metal} edging ({word})", "edging", edge, int(10 * 1.75 ** n) // 4 + 2, stack=True)
            recipe(bench, f"{metal} edging x4", SKILL, lvl, 16 + n * 16, {f"{tid}_bar": 1}, braid, 4)
            for slot, (aname, bars, _share, icon) in ARMOUR.items():
                plain = f"{tid}_{slot}"
                made = f"{plain}_trimmed"
                fancy = dict(I[plain])
                fancy.pop("name"), fancy.pop("icon"), fancy.pop("color")
                fancy["value"] = int(fancy.pop("value") * 1.6)
                item(made, f"{metal} {aname.lower()} ({word} trim)", icon, color, edge=edge, grade=grade, **fancy)
                recipe(bench, I[made]["name"], SKILL, lvl, (22 + n * 24) * bars, {plain: 1, braid: bars}, made)
    for bench, region, x, y in PLACES:
        place(region, bench, x, y)

    # ------------------------------------------------------------- who teaches it
    person("trimmer_oriel", "Oriel, the trimmer", skin="#b88a68", cloth="#7a2a3a", hair="#e8e4d0", apron="#3a2a4a", pouch="#8a5a2a")
    place("greenriver", "trimmer_oriel", 29, 34)
    HELLO["trimmer_oriel"] = "Plate keeps you alive. Trim says who you are while it does."
    TOPICS.setdefault("trimmer_oriel", []).extend([
        ("Where are the trimming benches?",
         "Apprentice benches here and in Aurelheim, for bronze, iron and steel. Journeyman frames at Ironvale and in the Artificers' Hall, "
         "for silversteel to adamantine. Master's tables at Highcrown and in the Saturnian Depths, for everything finer."),
        ("How does trimming work?",
         "Smith a bar into edging at a bench: one bar, four lengths. Then bring me, or the bench, a piece of plate of the same metal. "
         "It takes as many lengths as the piece took bars. A helm two, a breastplate five."),
        ("What does each trim look like?",
         "Bronze cream, iron black, steel red. Silversteel blue, mithralite silver, adamantine gold, emeraldsteel ivory. "
         "Sapphiresteel sunset, celestial violet, resonance rose, and sevenfold its own white. The finer the metal, the more there is of it."),
    ])
    boards = [("pattern_aurelheim", "aurelheim", 46, 36, "Apprentice's work: a plain band at every edge. Nothing hides a crooked line."),
              ("pattern_ironvale", "ironvale", 18, 34, "Journeyman's work: the edges, and a stripe down the middle to guide the eye."),
              ("pattern_highcrown", "highcrown", 42, 36, "Master's work: edges, stripe, and the seven-pointed star. Earned, never bought.")]
    for key, region, x, y, text in boards:
        task(key, "Trimmers' pattern board", "lectern", "#c8a060", "Study", text)
        place(region, key, x, y)

    # ------------------------------------------------------------- the lessons
    quest("trim_lessons", "Edge and Thread", "trimmer_oriel",
        "You wear your plate as it came off the anvil. I can tell. Would you like to learn to finish it?", "Teach me.",
        [bring("Make 4 bronze edging at Oriel's bench and show them to her. Smelt a bronze bar first.", {"bronze_edging": 4}, "trimmer_oriel",
              "Mine two bronze ore, smelt them at the furnace, then work the bar at my bench.",
              "Even width, no burrs. Keep the next lot. Now you need something to put it on.", "What next?"),
         bring("Smith a bronze helm, trim it at the bench and bring it to Oriel.", {"bronze_head_trimmed": 1}, "trimmer_oriel",
              "Two bars for the helm at the anvil, one more for the edging. Then the bench.",
              "There. It goes on my wall. Now go and see what the others do: there are pattern boards by three benches.", "Where?"),
         visit("Study the pattern boards in Aurelheim, at Ironvale and at Highcrown.", [b[0] for b in boards], "trimmer_oriel",
              "Aurelheim has the apprentice's, Ironvale the journeyman's, Highcrown the master's.",
              "Now you know how far it goes. Show Ostrec at the Artificers' Hall that you have seen them.", "I will."),
         speak("Speak with Ostrec at the Artificers' Hall, through the door in Goldmere.", "master_ostrec",
              "Oriel sent you. She only sends the ones who finish an edge. My frame is yours whenever you like.", "Thank you.")],
        dict(xp={SKILL: 2500, "smithing": 800, "crafting": 800}, items={"bronze_body_trimmed": 1, "iron_edging": 8}, rep={}))
    Q["trim_lessons"].update(optional=True)
