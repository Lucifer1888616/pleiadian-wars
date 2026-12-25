"""Sailing, the four islands and the four schools of Min-Hapi that keep them.
New canon, listed in docs/CANON_REGISTRY.md. Called by build_data.py once the
continent is in the sea.

All four honour her and none makes her the first cause or claims the whole of
her. They differ in how she is to be known. A character may follow one at a
time, may set it down whenever they like, and needs none to honour her."""
from sea import isle_spot

def settle_isles(g):
    quest, kill, bring, speak, visit, choose = (g[k] for k in ("quest", "kill", "bring", "speak", "visit", "choose"))
    Q, M, O, foe, person, drop, coins, item, task, station, HELLO = (g[k] for k in
        ("Q", "M", "O", "foe", "person", "drop", "coins", "item", "task", "station", "HELLO"))
    world = M["world"]

    def on(isle, kind, name, *spots):
        for dx, dy in spots:
            world[kind].append([name, *isle_spot(isle, dx, dy)])

    O["mooring"] = dict(name="Mooring", model="mooring", color="#8a6a40", action="Board / go ashore", kind="mooring")

    # ------------------------------------------------------------- religions
    faiths = g["FAITHS"]

    def faith(k, name, isle, color, tenet, blessing, rite, **effects):
        faiths[k] = dict(name=name, tenet=tenet, blessing=blessing, rite=rite, color=color, **effects)
        O[f"shrine_of_{k}"] = dict(name=f"Shrine of {name}", model="faith_shrine", color=color, action="Kneel at", kind="station", faith=k)
        on(isle, "objects", f"shrine_of_{k}", (0, 0))
        item(f"{k}_cloak", f"Cloak of {name}", "cape", color, 800, slot="cape", defence=8, accuracy=3, power=2, devotion_bonus=2, req={})

    faith("presence", "the Presence", "tide", "#1fa0b8",
        "She is someone. Speak to her, and leave her room to answer, or not to.",
        "She shares a name with a river that brings plenty: your boat makes one more tile a tick, and fish come a little more often.", "tide_rite",
        sail=1, gather={"fishing": 0.1})
    faith("unsaid", "the Unsaid", "lantern", "#e8c050",
        "Say what you can of her. Then say that you have not finished.",
        "Devotion held in a power is spent a third more slowly.", "lantern_rite", calm=True)
    faith("mending_hand", "the Mending Hand", "ember", "#d8582a",
        "She is honoured wherever something broken is made whole, whether or not anyone names her.",
        "A tenth more experience in smithing, cooking, crafting and construction.", "ember_rite",
        xp={"smithing": 1.1, "cooking": 1.1, "crafting": 1.1, "construction": 1.1})
    faith("open_question", "the Open Question", "oru", "#4a68c8",
        "Ask how she arose, too. What arises through conditions is not insulted by the question.",
        "A seventh more experience in sailing, navigation and archaeology.", "oru_rite",
        xp={"sailing": 1.15, "navigation": 1.15, "archaeology": 1.15})

    # ------------------------------------------------------------- creatures
    foe("reef_crab", "Reef crab", "crab", 12, 24, 10, 12, 3, "melee",
        [coins(0.8, 8, 30), drop("raw_trout", 0.5), drop("bone", 0.3)], aggro=0, respawn=25, colors={"skin": "#d8643a"}, weak="crush")
    foe("mist_drifter", "Mist drifter", "wraith", 24, 36, 20, 16, 5, "sorcery",
        [coins(0.8, 20, 70), drop("sigil_stone", 0.6, 8, 20), drop("resonance_crystal", 0.15)],
        aggro=0, respawn=35, colors={"skin": "#f4e8b0", "cloth": "#8a7ac8"}, weak="stab")
    foe("cinder_salamander", "Cinder salamander", "crocodile", 36, 56, 30, 26, 7, "melee",
        [drop("hide", 1, 1, 2), coins(0.8, 40, 110), drop("steel_ore", 0.25)],
        aggro=0, respawn=40, colors={"skin": "#c83a1a", "cloth": "#f0a030"}, scale=0.75, weak="stab")
    foe("clay_walker", "Clay walker", "crystal", 48, 80, 38, 36, 9, "melee",
        [coins(1, 80, 200), drop("relic", 0.12), drop("arrows", 0.4, 10, 30)],
        aggro=0, respawn=45, colors={"skin": "#c09058", "cloth": "#f0d898"}, weak="crush")
    on("tide", "npcs", "reef_crab", (-9, -6), (-10, 4), (-6, 9), (3, 10), (-3, -10), (8, -8))
    on("lantern", "npcs", "mist_drifter", (-9, -4), (9, -6), (-7, -9), (10, 3), (0, -10))
    on("ember", "npcs", "cinder_salamander", (7, -8), (10, 2), (6, 10), (-2, -11), (-3, 11))
    on("oru", "npcs", "clay_walker", (-11, 3), (11, 2), (-7, 8), (8, 8), (0, 10))

    # ------------------------------------------------------------- what grows
    on("tide", "objects", "trout_water", (-13, -1), (-12, 7), (6, 11))
    on("tide", "objects", "herb_patch", (4, -6), (6, -5))
    on("tide", "objects", "range", (6, 4))
    on("lantern", "objects", "resonance_bloom", (-12, 2), (12, -2), (5, -9))
    on("lantern", "objects", "yew_tree", (-6, 7), (7, 7), (-9, 8))
    on("ember", "objects", "steel_rock", (8, -4), (9, -2), (8, 6), (10, 7))
    on("ember", "objects", "silversteel_rock", (3, -10), (5, -10))
    on("ember", "objects", "furnace", (-5, -5))
    on("ember", "objects", "anvil", (-3, -6))
    on("oru", "objects", "mithralite_rock", (-9, -5), (-7, -7), (9, -5))
    on("oru", "objects", "old_ruin", (-4, 6), (5, 5), (12, -2))
    for isle in ("tide", "lantern", "ember", "oru"):
        on(isle, "objects", "bank", (-4, -3))
        on(isle, "objects", "spring", (4, 3))

    # ------------------------------------------------------------- people
    person("nerea", "Nerea of the Presence", skin="#b07a54", cloth="#1fa0b8", hair="#e8e4d0", robe=True)
    person("old_cask", "Old Cask", skin="#d8ad88", cloth="#5a6a5a", hair="#8a8478", beard="#c8c4bc")
    person("aumery", "Aumery of the Unsaid", skin="#e8c8a8", cloth="#c8a040", hair="#3a2618", hood="#8a6a28", robe=True)
    person("novice_wren", "Wren, a novice", skin="#c89878", cloth="#6a5a88", hair="#7a2418", robe=True)
    person("mother_sabet", "Mother Sabet, a mender", skin="#8a5638", cloth="#b84a24", hair="#141018", apron="#4a2a1a", robe=True)
    person("tongsman_ferro", "Ferro the tongsman", skin="#a06a48", cloth="#4a3a30", hair="#2a2a30", apron="#6a4426", beard="#2a2a30")
    person("clerk_ibi", "Ibi, who asks", skin="#a87048", cloth="#3a50a8", hair="#e8e4d0", beard="#e8e4d0", staff="#8a6a40", robe=True)
    person("sighter_mela", "Mela the sighter", skin="#c89070", cloth="#d8c890", hair="#2a1c14")
    on("tide", "npcs", "nerea", (2, -1))
    on("tide", "npcs", "old_cask", (8, 3))
    on("lantern", "npcs", "aumery", (2, 1))
    on("lantern", "npcs", "novice_wren", (-2, 9))
    on("ember", "npcs", "mother_sabet", (-2, 1))
    on("ember", "npcs", "tongsman_ferro", (-6, -3))
    on("oru", "npcs", "clerk_ibi", (2, -1))
    on("oru", "npcs", "sighter_mela", (-2, -9))
    HELLO.update({
        "nerea": "Come in off the water. She and I were just talking; I did most of it.", "old_cask": "Boats. Ask me about boats. The other thing, ask Nerea.",
        "aumery": "I was about to say something of her. I have thought better of it.", "novice_wren": "I've lit this lamp four hundred times. I still don't know what to call what I mean by it.",
        "mother_sabet": "Show me your hands before you show me your opinions.", "tongsman_ferro": "Broken things to the left. Mended to the right. Arguments outside.",
        "clerk_ibi": "Yesterday I was wrong about a star. A good day. Ask me anything, and then ask me how I know.", "sighter_mela": "Hold still. You're in front of the horizon.",
    })

    for i in (1, 2, 3):
        task(f"quiet_lamp_{i}", "Unlit lamp", "altar", "#e8c050", "Light", "It takes the flame and says nothing.")
        task(f"sighting_{i}", "Sighting stone", "obelisk", "#4a68c8", "Sight along", "You line the notch up with the horizon and mark where the sun sits.")
    on("lantern", "objects", "quiet_lamp_1", (-11, -7))
    on("lantern", "objects", "quiet_lamp_2", (11, -8))
    on("lantern", "objects", "quiet_lamp_3", (10, 8))
    on("oru", "objects", "sighting_1", (-12, -1))
    on("oru", "objects", "sighting_2", (12, 4))
    on("oru", "objects", "sighting_3", (3, 11))

    # ------------------------------------------------------- out on the water
    res, recipe = g["res"], g["recipe"]
    for raw, cooked, name, lvl, cook, value, heal, color, xp in [
            ("raw_mackerel", "cooked_mackerel", "mackerel", 10, 10, 12, 9, "#5a8aa8", 35),
            ("raw_tuna", "cooked_tuna", "tuna", 40, 40, 45, 18, "#3a5a88", 100),
            ("raw_moonray", "cooked_moonray", "moonray", 65, 65, 110, 24, "#a8a0e8", 135)]:
        item(raw, f"Raw {name}", "fish", color, value)
        item(cooked, f"Cooked {name}", "fish", "#d8a060", value * 2, heal=heal)
        recipe("range", f"Cooked {name}", "cooking", cook, 40 + cook * 3, {raw: 1}, cooked, burn=True)
        res(f"{name}_shoal", f"{name.capitalize()} shoal", "shoal", color, "fishing", lvl, xp, raw, "Net", 0,
            0.45 if lvl < 40 else 0.32, "fishing_net", afloat=True)
    res("shipwreck", "Shipwreck", "wreck", "#6a4a30", "archaeology", 15, 85, "oak_log", "Salvage", 40, 0.4, afloat=True, amount=[1, 3], bonus="copper_coin")

    def afloat(name, *spots):
        world["objects"] += [[name, x, y] for x, y in spots]

    # near the coasts for a beginner, further out for those who have learned
    afloat("mackerel_shoal", (26, 182), (31, 185), (50, 172), (130, 40), (134, 36), (380, 196))
    afloat("tuna_shoal", (222, 26), (227, 29), (400, 210), (403, 214), (30, 300))
    afloat("moonray_shoal", (40, 410), (45, 414), (380, 30), (386, 34))
    afloat("shipwreck", (30, 60), (392, 80), (300, 420), (100, 425))

    quest("cask_catch", "Ask Me About Boats", "old_cask",
        "A boat that only goes from here to there is a cart that leaks. Take mine out past the shelf and bring me what a boat is for.",
        "I'll go fishing.",
        [bring("Bring Old Cask 6 raw mackerel.", {"raw_mackerel": 6}, "old_cask", "Shoals off the west coast. Fishing 10, and a net. Cast from the boat.",
            "Fat ones. Now you know why I never settled ashore.", "I see it.")],
        dict(xp={"fishing": 2500, "sailing": 2000}, items={"cooked_tuna": 6, "copper_coin": 300}, rep={}))
    Q["cask_catch"].update(optional=True)

    # ------------------------------------------------------------- quests
    def errand(key, name, giver, offer, stages, xp, items, **extra):
        quest(key, name, giver, offer, "I'll do it.", stages, dict(xp=xp, items=items, rep={}, **extra))
        Q[key].update(optional=True)

    errand("first_voyage", "The First Voyage", "harbour_anu",
        "Nothing has come in since spring because nothing floats. Bring me six oak logs and I will build you a skiff. Every mooring on the coast will know it.",
        [bring("Bring Anu 6 oak logs.", {"oak_log": 6}, "harbour_anu", "Any oak will do. Your hatchet is not for show.",
            "There. She is not pretty. Board her at any mooring: west, east, north or south of the land.", "Thank you.")],
        {"woodcutting": 300, "sailing": 600, "construction": 200}, {}, marks=["boat"])
    errand("tide_rite", "A Place Set for Her", "nerea",
        "We set a place for her at supper. She may sit, or she may not. Either way the plate goes to whoever is hungry. Clear the shelf so the old can gather, then bring the meal.",
        [kill("Drive off 6 reef crabs on the Isle of Tides.", "reef_crab", 6, "nerea", "They only fight if you do.", "The shelf is safe to walk. Now the supper.", "What shall I bring?"),
         bring("Bring Nerea 5 cooked trout.", {"cooked_trout": 5}, "nerea", "Cooked, mind. Their teeth are not young.", "One plate for her place. Old Cask ate it. I have decided she approves.", "Have you?"),
         choose("Answer Nerea.", "nerea", "If you speak and nothing answers, what then?",
            ("Then I have still said it to someone.", "someone", "Yes. That is the whole of what we hold, and on some nights it is hard. The shrine is open to you.", {}),
            ("Then I wait, and do not invent a reply.", "wait", "Better still. Those who invent her answers soon give her orders. The shrine is open to you.", {}))],
        {"devotion": 2000, "fishing": 1000, "sailing": 800}, {"presence_cloak": 1})
    errand("lantern_rite", "What the Lamps Do Not Show", "aumery",
        "Three lamps stand at the edges of the island. Light them, look, and tell me what she is. There are many honest answers and one I will not take, which is a complete one.",
        [visit("Light the three lamps on Lantern Isle.", ["quiet_lamp_1", "quiet_lamp_2", "quiet_lamp_3"], "aumery", "North-west, north-east, south-east.", "Well. What is she?", "Let me think."),
         choose("Answer Aumery.", "aumery", "What is she?",
            ("Green, seven-armed, and more than that.", "more", "You kept the image and did not mistake it for her. Come to the shrine when you wish.", {}),
            ("I cannot say, and I honour her still.", "cannot", "Both halves. People drop one or the other. Come to the shrine when you wish.", {}),
            ("Not this, and not that either.", "neither", "Careful, or you will grow proud of your noes. But yes. Come to the shrine.", {}))],
        {"contemplation": 2500, "devotion": 1500}, {"unsaid_cloak": 1})
    errand("ember_rite", "Made Whole", "mother_sabet",
        "We do not argue about what she is. We mend. Salamanders are cracking our kilns: move them along, then bring wood so we can fire what can be saved.",
        [kill("Move along 6 cinder salamanders on Emberholm.", "cinder_salamander", 6, "mother_sabet", "Point first. Their backs turn an edge.", "The kilns are quiet. Now the fire.", "How much?"),
         bring("Bring Mother Sabet 8 oak logs.", {"oak_log": 8}, "mother_sabet", "Oak, from the mainland. Nothing grows here that burns twice.", "That will mend a season's pots. Did you honour her just now? Say what you like. The pots hold water. The shrine is open to you.", "Thank you.")],
        {"smithing": 3000, "defense": 3000}, {"mending_hand_cloak": 1})
    errand("oru_rite", "The Makers of the Maker", "clerk_ibi",
        "We ask of her what we ask of a star: from what conditions? Sight along the three stones, then still the clay walkers, which some maker set here and forgot.",
        [visit("Sight along the three stones on the Reading Stones.", ["sighting_1", "sighting_2", "sighting_3"], "clerk_ibi", "West, east and south.", "Good marks. Two agree and one does not.", "Which is wrong?"),
         kill("Still 5 clay walkers so the stones can be read in peace.", "clay_walker", 5, "clerk_ibi", "Crush them. Someone made them, and someone made that someone.", "My table was wrong. So was my teacher's. Which leaves me a last question for you.", "Ask it."),
         choose("Answer Ibi.", "clerk_ibi", "If she too arose from conditions, is she less?",
            ("No. A river has sources and is still a river.", "river", "So say I. Some mornings. The shrine is open to you, and so is the question.", {}),
            ("I do not know, and will keep asking.", "asking", "Then you are one of us already, whether you kneel or not. The shrine is open.", {}))],
        {"archaeology": 4000, "navigation": 4000}, {"open_question_cloak": 1})
