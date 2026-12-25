"""Quests for the eastern and southern lands. New canon, listed in
docs/CANON_REGISTRY.md. Called by build_data.py after lands.py."""

def do_deeds(g):
    quest, kill, bring, speak, choose = (g[k] for k in ("quest", "kill", "bring", "speak", "choose"))
    Q, M, folk, person, HELLO = (g[k] for k in ("Q", "M", "folk", "person", "HELLO"))

    person("ratcatcher_nim", "Nim, the ratcatcher", skin="#c89878", cloth="#5a5a3a", hair="#7a2418", wears={"weapon": "bronze_dagger"})
    person("herbwife_moll", "Moll, fen herbwife", skin="#b07850", cloth="#4a6a3a", hair="#e8e4d0", hood="#3a5030", robe=True)
    person("trader_corbin", "Corbin, a robbed trader", cloth="#6a4a7a", hair="#3a2618", beard="#3a2618", pouch="#8a5a2a")
    person("dame_aveline", "Dame Aveline of the gate", cloth="#1f7a52", hair="#c87a38", wears={"body": "steel_body", "legs": "steel_legs", "weapon": "steel_longsword"})
    person("master_ostrec", "Ostrec, master artificer", skin="#a06a48", cloth="#8a4a24", hair="#c8c4bc", beard="#c8c4bc", apron="#4a2a1a")
    folk(M["aurelheim"], "ratcatcher_nim", [(36, 38)])
    folk(M["marrowfen"], "herbwife_moll", [(29, 36)])
    folk(M["blackmoor"], "trader_corbin", [(33, 52)])
    folk(M["highcrown"], "dame_aveline", [(38, 40)])
    folk(M["artificers_hall"], "master_ostrec", [(19, 16)])
    # those who keep the black watch, well off the road
    folk(M["blackmoor"], "castle_sentry", [(58, 8), (62, 12), (58, 18), (64, 20)])
    HELLO.update({
        "ratcatcher_nim": "Mind where you step. Mind what steps on you.", "herbwife_moll": "If it grows here it either mends you or it doesn't.",
        "trader_corbin": "I had a cart once. It was a good cart.", "dame_aveline": "Highcrown is open. Behave as if it could close.",
        "master_ostrec": "Every bench in this room has taught somebody patience.",
    })

    def deed(key, name, giver, offer, stages, xp, items, requires=""):
        quest(key, name, giver, offer, "I'll do it.", stages, dict(xp=xp, items=items, rep={}), requires=requires)
        Q[key].update(optional=True)

    # ------------------------------------------------------------- the undercity
    deed("under_rats", "Rats Under the King's Feet", "ratcatcher_nim",
        "There is a whole city of them under the real one. I used to manage. Thin them out, will you? The grate is just there.",
        [kill("Kill 8 giant rats under Aurelheim.", "giant_rat", 8, "ratcatcher_nim", "Down the grate, any of the chambers.", "I can hear myself think down there again. Here.", "Glad to.")],
        {"attack": 500, "strength": 500}, {"copper_coin": 150, "iron_dagger": 1})

    # ------------------------------------------------------------- Eastwold
    deed("wood_boar", "Boar on the Paths", "warden_ashby",
        "Charcoal burners will not walk the east path. Boar. Big ones. I have my hands full and one of them is bitten.",
        [kill("Drive off 6 wild boar in Eastwold.", "wild_boar", 6, "warden_ashby", "West side of the forest.", "The burners are back at their mounds. Take these.", "Thank you.")],
        {"hunting": 1200, "attack": 800}, {"oak_shortbow": 1, "arrows": 100})
    deed("wood_crypt", "What Lies Under Eastwold", "warden_ashby",
        "The old stair has been warm at night. Something down there is giving orders, and things that should be still are taking them.",
        [kill("Lay 4 barrow wights to rest in the Sunken Crypt.", "barrow_wight", 4, "warden_ashby", "Down the stair in the west of the wood. Crush them.", "Four. And still warm? Then it is him.", "Who?"),
         kill("End the Lord Under Eastwold.", "crypt_lord", 1, "warden_ashby", "At the far end of the crypt. Watch his arms.", "Cold at last. Nobody will thank you who knows what he was, because nobody does. I will.", "Good enough.")],
        {"defense": 9000, "strength": 9000}, {"mithralite_shield": 1, "copper_coin": 1500}, requires="wood_boar")

    # ------------------------------------------------------------- the Deepdelve
    deed("delve_ore", "Iron for the Winches", "foreman_dun",
        "Winch is down, pawl has sheared. I need iron out of the ground and my diggers will not go past the bats.",
        [bring("Bring Dun 6 iron ore.", {"iron_ore": 6}, "foreman_dun", "North-west rocks or the upper mine. A pickaxe and mining 10.", "That'll do it. Keep the change.", "You're welcome.")],
        {"mining": 1500, "smithing": 500}, {"copper_coin": 300})
    deed("delve_golem", "Sitting on the Good Seam", "foreman_dun",
        "The best seam we ever opened got up and sat on us. Break a few of them and the lads can work.",
        [kill("Break 4 rock golems in the Deepdelve Mine.", "rock_golem", 4, "foreman_dun", "At the far end of the mine. Hammers, not edges.", "You broke my seam's lodgers. Have the first of what comes out.", "I will.")],
        {"mining": 5000, "defense": 4000}, {"mithralite_ore": 8, "adamantine_ore": 2})

    # ------------------------------------------------------------- Marrowfen
    deed("fen_remedy", "Fen Remedies", "herbwife_moll",
        "Adders got two of the reed cutters. I can brew for them if someone quiets the beds and fetches me mint.",
        [kill("Kill 5 fen adders in Marrowfen.", "swamp_adder", 5, "herbwife_moll", "They lie in the long grass.", "The beds are safe to cut. Now the mint.", "How much?"),
         bring("Bring Moll 6 rivermint.", {"river_herb": 6}, "herbwife_moll", "It grows by the pools.", "They'll keep their legs. Take some of the brew.", "Thank you.")],
        {"herbalism": 2500, "alchemy": 1500}, {"healing_draught": 6})
    deed("fen_mother", "The Mother in the Moss", "herbwife_moll",
        "The cavern lights are going out one patch at a time. Spiders eat in the dark, and something is feeding a great many of them.",
        [kill("Kill 6 cave spiders in Glowmoss Cavern.", "cave_spider", 6, "herbwife_moll", "Carry healing draughts. They bite deep.", "Six, and more behind them? Then find what lays them.", "Where?"),
         kill("Kill the Brood Mother.", "brood_mother", 1, "herbwife_moll", "At the very back of the cavern. She calls her young when hurt.", "The moss will come back. Slowly, which is the only way it does anything.", "I'll wait.")],
        {"vitality": 7000, "herbalism": 4000}, {"healing_draught": 6, "copper_coin": 1200}, requires="fen_remedy")

    # ------------------------------------------------------------- Blackmoor
    deed("moor_toll", "The Toll Road", "trader_corbin",
        "They call it a toll. A toll leaves you your boots. Make the road dear to them.",
        [kill("Defeat 6 Blackmoor bandits.", "bandit", 6, "trader_corbin", "Camped about the castle.", "That is the swords. Now the bows.", "Right."),
         kill("Defeat 4 bandit archers.", "bandit_archer", 4, "trader_corbin", "They stand back. Close on them.", "Word is they'll not work this road for a week. A week is money.", "Spend it well.")],
        {"defense": 2500, "agility": 1000}, {"copper_coin": 600, "steel_head": 1})
    deed("moor_hark", "Red Hark", "trader_corbin",
        "He sits in the keep on everything they ever took. My cart's wheels are probably his footstool.",
        [kill("Defeat Red Hark in Blackmoor Keep.", "bandit_captain", 1, "trader_corbin", "Through the door inside the castle walls.", "He's down? Then there is a hall full of other people's goods.", "What of it?"),
         choose("Say what should become of the hoard.", "trader_corbin", "You won it. What happens to it?",
            ("Give it back to whoever can name it.", "return", "That will take all winter and I shall hate every day. All right.", {"free_merchants": 80}),
            ("Share it with the fen and forest folk.", "share", "Not a soul will name anything, and all will eat. I can live with it.", {"nameless_wanderers": 80}))],
        {"attack": 5000, "strength": 5000}, {"steel_shield": 1, "copper_coin": 800}, requires="moor_toll")
    deed("moor_watch", "The Black Watch", "dame_aveline",
        "Four in black stand east of Blackmoor keeping a post for a lord who no longer exists. Relieve them.",
        [kill("Defeat 4 black sentries on Blackmoor.", "castle_sentry", 4, "dame_aveline", "North-east of the bandits' camp. They hit very hard.", "Relieved. I will write their names down, if I can ever learn them.", "I hope you do.")],
        {"attack": 7000, "defense": 7000}, {"mithralite_head": 1, "copper_coin": 1000})

    # ------------------------------------------------------- Highcrown and Goldmere
    deed("crown_fit", "Fitted for the Gate", "armourer_hode",
        "Aveline wants a new guard kitted and I am out of metal. Three iron bars and there's a helm in it for you too.",
        [bring("Bring Hode 3 iron bars.", {"iron_bar": 3}, "armourer_hode", "Any furnace. Two ore a bar.", "Good bars. Yours is the helm on the left.", "It fits.")],
        {"smithing": 1200}, {"steel_head": 1})
    deed("gold_harvest", "Harvest Home", "farmer_tibb",
        "Rain by the week's end and half the field standing. Bring in what you can.",
        [bring("Bring Tibb 8 barley and 6 flax.", {"barley": 8, "flax": 6}, "farmer_tibb", "The fields north of the house.", "Under a roof before the rain. Sit and eat something.", "Gladly.")],
        {"farming": 2000}, {"bread": 8, "copper_coin": 200})
    deed("gold_masterwork", "A Piece for the Hall", "master_ostrec",
        "Anyone may use these benches. To have your name on the wall you make something that will outlast you, or at least the week.",
        [bring("Bring Ostrec 4 steel bars.", {"steel_bar": 4}, "master_ostrec", "Steel ore from the Deepdelve, smelted at smithing 20.", "Square, clean, no slag. Your name goes up.", "Where?"),
         speak("Show Hode at Highcrown what a good bar looks like.", "armourer_hode", "Ostrec sent you to gloat at me. They are very fine bars. Tell Ostrec nothing.", "Not a word.")],
        {"smithing": 6000, "crafting": 3000}, {"steel_body": 1}, requires="gold_harvest")
