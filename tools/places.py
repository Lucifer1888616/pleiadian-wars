"""The named places of the two kingdoms: their landmarks, who lives there and
what they ask. Called by build_data.py before the regions are joined up."""

def settle(g):
    quest, kill, bring, speak, visit, study, choose = (g[k] for k in ("quest", "kill", "bring", "speak", "visit", "study", "choose"))
    a, n_, build, put, folk, task, foe, person, drop, coins, Q = (g[k] for k in
        ("a", "n_", "build", "put", "folk", "task", "foe", "person", "drop", "coins", "Q"))
    item = g["item"]

    def place(region, name, x, y, w, h, clear=True):
        region.setdefault("places", []).append(dict(name=name, rect=[x, y, w, h], clear=clear))

    # ------------------------------------------------------------- Aurelheim
    place(a, "The Royal City of Aurelheim", 22, 36, 18, 10)
    build(a, "house", [(24, 39), (30, 39), (36, 39)]); build(a, "well", [(33, 44)]); build(a, "banner_emerald", [(27, 36), (39, 36)])
    place(a, "The Emerald Knights' Citadel", 18, 47, 16, 11)
    a["walls"] += [[18, 47, 6, 1], [28, 47, 6, 1], [18, 47, 1, 10], [33, 47, 1, 10]]
    build(a, "tent", [(21, 54), (30, 54)]); build(a, "banner_emerald", [(24, 48), (27, 48)])
    place(a, "The Northern Watchtower", 51, 1, 8, 8)
    build(a, "tower", [(55, 3)])
    place(a, "The Abbey of the Seven Arms", 3, 50, 13, 9)
    build(a, "monastery", [(8, 53)]); build(a, "statue_small", [(13, 56)])
    place(a, "The Northern Pinewood", 3, 18, 24, 12, clear=False)

    # ------------------------------------------------------------- Nefershal
    place(n_, "The Sapphire Crown Palace", 8, 8, 22, 14)
    place(n_, "The Great Temple of Min-Hapi", 31, 16, 11, 9)
    place(n_, "The Royal Library of Nefershal", 2, 23, 11, 9)
    build(n_, "column", [(3, 24), (11, 24), (3, 30), (11, 30)])
    place(n_, "The City of the Sacred River", 40, 23, 19, 9)
    build(n_, "house", [(55, 26)]); build(n_, "well", [(46, 27)])
    place(n_, "The Golden Desert", 36, 2, 23, 13, clear=False)
    place(n_, "The Oasis of Regeneration", 2, 33, 12, 8)
    n_["water"] += [[4, 36, 4, 3], [5, 35, 2, 1]]
    put(n_, "spring", [(10, 38)])
    place(n_, "Sapphire Harbour", 20, 37, 15, 5)
    n_["paths"].append([27, 36, 2, 10])
    build(n_, "banner_sapphire", [(23, 37), (31, 37)])
    place(n_, "The Necropolis of the Forgotten Kings", 2, 48, 15, 11)
    build(n_, "tomb", [(4, 50), (10, 50), (4, 56), (10, 56)]); build(n_, "obelisk_tall", [(14, 53)])
    place(n_, "The Valley of the Ancient Gods", 36, 48, 23, 11)
    build(n_, "statue_small", [(40, 51), (45, 57), (50, 50)]); build(n_, "column", [(38, 56), (54, 48), (57, 57)])

    for i in (1, 2, 3):
        task(f"brazier_{i}", "Signal brazier", "altar", "#e8782a", "Light", "It catches. Far off, somebody will be glad to see it.")
        task(f"fallen_god_{i}", "Fallen image", "obelisk", "#c8b078", "Raise", "You stand it upright. The face is too worn to say whose it was.")
    put(a, "brazier_1", [(10, 22)]); put(a, "brazier_2", [(24, 27)]); put(a, "brazier_3", [(56, 16)])
    put(n_, "fallen_god_1", [(43, 53)]); put(n_, "fallen_god_2", [(51, 56)]); put(n_, "fallen_god_3", [(56, 52)])

    # ------------------------------------------------------------- creatures
    foe("sand_serpent", "Desert serpent", "serpent", 18, 30, 15, 12, 4, "melee", [coins(0.8, 10, 45), drop("bone", 1), drop("hide", 0.6)],
        aggro=3, respawn=35, colors={"skin": "#c8a860", "cloth": "#f0e0a8"}, scale=0.55, weak="slash")
    foe("river_crocodile", "Sacred crocodile", "crocodile", 22, 40, 18, 18, 4, "melee", [drop("hide", 1, 1, 2), drop("raw_beef", 0.4), coins(0.4, 10, 30)],
        aggro=2, respawn=50, colors={"skin": "#4a6a3a", "cloth": "#c8c890"}, weak="stab")
    foe("tomb_guardian", "Tomb guardian", "skeleton", 20, 32, 17, 16, 4, "melee", [coins(1, 15, 55), drop("bone", 1), drop("relic", 0.08), drop("arrows", 0.4, 6, 18), drop("sigil_stone", 0.4, 6, 18)],
        aggro=3, respawn=40, colors={"skin": "#d8c8a0", "cloth": "#2257b8"}, weak="crush")
    folk(n_, "sand_serpent", [(40, 5), (48, 4), (55, 9), (45, 13)])
    folk(n_, "river_crocodile", [(23, 48), (28, 49), (33, 48)])
    folk(n_, "tomb_guardian", [(7, 52), (7, 57), (13, 49), (2, 53), (13, 57), (8, 48)])

    # ------------------------------------------------------------- residents
    person("steward_hollin", "Hollin, steward of the city", cloth="#2f6a48", hair="#8a8478", apron="#d8c8a0", pouch="#8a5a2a")
    person("squire_pim", "Pim, a squire", cloth="#1f9a62", hair="#c87a38")
    person("watcher_oda", "Oda of the watch", cloth="#5a6a5a", hair="#2a1c14", wears={"body": "iron_body", "weapon": "ash_shortbow"})
    person("abbess_ymma", "Abbess Ymma", cloth="#e9e4cf", hair="#e8e4d0", hood="#e9e4cf", trim="#1f9a62", robe=True)
    person("copyist_teti", "Teti, a copyist", skin="#b88058", cloth="#e9e0c8", hair="#141018", robe=True)
    person("ferrywoman_ahset", "Ahset the ferrywoman", skin="#a87048", cloth="#2257b8", hair="#141018")
    person("harbour_anu", "Anu, harbourmaster", skin="#b88058", cloth="#3a4a78", hair="#2a2a30", beard="#2a2a30")
    person("oasis_sennu", "Sennu of the oasis", skin="#a87048", cloth="#3f8a5a", hair="#e8e4d0", robe=True)
    person("tombwarden_meri", "Meri, warden of the tombs", skin="#b88058", cloth="#4a3a6a", hair="#141018", hood="#2a2244", robe=True)
    person("old_paser", "Old Paser", skin="#a87048", cloth="#b89a68", hair="#e8e4d0", beard="#e8e4d0", staff="#8a6a40")
    folk(a, "steward_hollin", [(27, 43)]); folk(a, "squire_pim", [(25, 52)]); folk(a, "watcher_oda", [(54, 7)]); folk(a, "abbess_ymma", [(8, 57)])
    folk(n_, "copyist_teti", [(7, 27)]); folk(n_, "ferrywoman_ahset", [(51, 30)]); folk(n_, "harbour_anu", [(24, 39)])
    folk(n_, "oasis_sennu", [(11, 34)]); folk(n_, "tombwarden_meri", [(15, 50)]); folk(n_, "old_paser", [(38, 50)])
    g["HELLO"].update({
        "steward_hollin": "Mind the gutters. I have only just had them dug.", "squire_pim": "I'm not allowed to fight yet. Ask me anything else.",
        "watcher_oda": "Quiet up here. That's how I like it, and how I don't trust it.", "abbess_ymma": "Come in out of the wind, whatever you believe.",
        "copyist_teti": "If you must touch, wash first.", "ferrywoman_ahset": "No ferry today. The bridge has ruined me.",
        "harbour_anu": "Tie up wherever. Nothing's come in since spring.", "oasis_sennu": "Drink. Talk after.",
        "tombwarden_meri": "They are resting. Mostly.", "old_paser": "Gods come down like anyone. Somebody has to pick them up.",
    })

    # ------------------------------------------------------------- their tasks
    def errand(key, giver, name, offer, stages, xp, reward, requires=""):
        quest(key, name, giver, offer, "I'll do it.", stages, dict(xp=xp, items=reward, rep={}), requires=requires)
        Q[key].update(optional=True)

    errand("place_city", "steward_hollin", "Nails for the New Roofs", "Three roofs open to the sky and not a nail between them. Iron bars will do; the smith owes me.",
        [bring("Bring Hollin 3 iron bars.", {"iron_bar": 3}, "steward_hollin", "The furnace and the rocks south-east of the court.", "Dry by nightfall. I could kiss you, and will not.", "Here they are.")],
        {"construction": 900, "smithing": 300}, {"copper_coin": 250})
    errand("place_citadel", "squire_pim", "The Squire's Turn", "Wolves took a lamb from under the wall on my watch. I am forbidden to go after them. You are not.",
        [kill("Drive off 4 dire wolves.", "dire_wolf", 4, "squire_pim", "In the pinewood.", "I'll say I watched you do it. I did watch, from here.", "Keep watching.")],
        {"attack": 1200, "defense": 800}, {"copper_coin": 200})
    errand("place_watch", "watcher_oda", "Three Fires", "If something comes over the north, three braziers warn three towns. All three are cold, and my knees are not what they were.",
        [visit("Light the three signal braziers around the pinewood.", ["brazier_1", "brazier_2", "brazier_3"], "watcher_oda", "Two in the west, one in the east.", "I can see all of them. I'll sleep tonight, which a watcher should not say.", "Your secret's safe.")],
        {"agility": 900, "navigation": 600}, {"arrows": 200, "copper_coin": 100})
    errand("place_abbey", "abbess_ymma", "What We Sing and Why", "A novice asked why there are seven arms and not six. I gave an answer I have given for thirty years and did not like it. Read the book and give me yours.",
        [study("Read 'The Book of the Seven Arms' in the Sanctuary.", ["seven_arms"], "abbess_ymma", "It lies open beneath the statue.", "And why seven?", "Because one reaches out."),
         speak("Stay and hear the Abbess's answer.", "abbess_ymma", "'Because one reaches out.' Better than mine. I shall pretend I thought of it, and then confess it.", "Please do.")],
        {"devotion": 900, "contemplation": 600}, {"healing_draught": 2})
    errand("place_library", "copyist_teti", "Two Books, One Argument", "The Charter and 'The Monad as Vessel' were shelved together by someone with a sense of humour. Read both and tell me if they quarrel.",
        [study("Read the Charter in Aurelheim and 'The Monad as Vessel' in Nefershal.", ["kings_charter", "monad_vessel"], "copyist_teti", "One in each royal hall.", "Well? Do they?", "Politely."),
         speak("Tell Teti what you found.", "copyist_teti", "Politely is how the worst quarrels in this library go. I will move them a shelf apart.", "Wise.")],
        {"contemplation": 900, "discernment": 600}, {"copper_coin": 200})
    errand("place_city_river", "ferrywoman_ahset", "The Ferry That Was", "The harbourmaster says my mooring is his. Speak to him, will you? If I go we only shout.",
        [speak("Speak with Anu at Sapphire Harbour.", "harbour_anu", "Her mooring? She has not tied up there in four years. ...I suppose I could say she may.", "Say it to her."),
         choose("Settle the mooring with Ahset.", "ferrywoman_ahset", "What did the old goat say?",
            ("It's yours when you want it.", "hers", "Hm. Now I shall have to get a boat.", {"free_merchants": 40}),
            ("Share it, turn about.", "share", "Turn about with him. Well. We were married once; we can manage a post.", {"sapphire_crown": 40}))],
        {"navigation": 900, "discernment": 400}, {"copper_coin": 200})
    errand("place_harbour", "harbour_anu", "A Harbour Must Eat", "My two dockhands and I have had barley for nine days. Fish. Cooked. Please.",
        [bring("Bring Anu 5 cooked trout.", {"cooked_trout": 5}, "harbour_anu", "The river and any range.", "You have saved the sapphire navy, such as it is.", "All three of you.")],
        {"cooking": 800, "fishing": 600}, {"copper_coin": 180})
    errand("place_oasis", "oasis_sennu", "What the Water Needs", "The spring mends people and nobody asks what mends the spring. Rivermint holds the bank together.",
        [bring("Bring Sennu 3 rivermint.", {"river_herb": 3}, "oasis_sennu", "South of Greenriver.", "They will root by the new moon. Sit a while before you go.", "Gladly.")],
        {"herbalism": 900}, {"healing_draught": 3})
    errand("place_tombs", "tombwarden_meri", "Back to Sleep", "Something has them walking. They were kings, or said they were. Either way they deserve to lie down.",
        [kill("Lay 5 tomb guardians to rest.", "tomb_guardian", 5, "tombwarden_meri", "Among the tombs. Crush them; blades slide off.", "Five lie quiet. I will say the words over them, and mean some of them.", "Which ones?")],
        {"strength": 1500, "defense": 1000}, {"copper_coin": 300})
    errand("place_valley", "old_paser", "Picking Up Gods", "Three images down in the valley. I am too old to lift them and too fond to leave them.",
        [visit("Raise the three fallen images in the valley.", ["fallen_god_1", "fallen_god_2", "fallen_god_3"], "old_paser", "Spread along the valley floor.", "Up they are. Now: do we name them?", "Let me think."),
         choose("Answer Old Paser.", "old_paser", "Whose names go under them?",
            ("None. Let them be worn smooth.", "none", "A god with no name takes what is offered and asks for nothing. Yes.", {"nameless_wanderers": 40}),
            ("Hers. Min-Hapi's.", "hers", "She'd say they were not her. I'll carve 'perhaps' beside it.", {"covenant": 40}),
            ("Ask those who pass.", "ask", "Then they'll have a hundred names by midsummer. Good company for them.", {"free_merchants": 40}))],
        {"archaeology": 1200, "contemplation": 600}, {"relic": 1})

    item("cartographers_ring", "Cartographer's ring", "ring", "#d8c060", 1200, slot="ring", power=3, accuracy=5, defence=3, req={}, quest=True)
