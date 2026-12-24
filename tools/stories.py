"""The twelve factions' own stories: two chapters each, told only to those who
have earned some standing. Called by build_data.py, which lends its helpers."""

FRIEND, TRUSTED = 50, 150

def tell(g):
    quest, kill, bring, speak, visit, study, choose = (g[k] for k in ("quest", "kill", "bring", "speak", "visit", "study", "choose"))
    item, task, M, O = g["item"], g["task"], g["M"], g["O"]

    def marks(prefix, name, model, color, verb, done, region, spots):
        keys = []
        for i, (x, y) in enumerate(spots, 1):
            key = f"{prefix}_{i}"
            task(key, name, model, color, verb, done)
            M[region]["objects"].append([key, x, y])
            keys.append(key)
        return keys

    cairns = marks("cairn", "A knight's cairn", "obelisk", "#8fa898", "Tend", "You set the fallen stones back. A name is cut underneath.",
                   "aurelheim", [(6, 6), (24, 6), (6, 17)])
    gauges = marks("gauge", "River gauge", "obelisk", "#4a8ad8", "Read", "The water stands a hand lower than the old cuts.",
                   "nefershal", [(6, 39), (30, 39), (54, 39)])
    wagons = marks("wagon", "A broken wagon", "chest", "#8a6a48", "Search", "Bales slashed, the strongbox gone, and small tracks leading off.",
                   "greenriver", [(46, 12), (50, 30), (16, 45)])
    standards = marks("standard", "Legion standard", "face", "#8a2030", "Pull down", "It comes out of the earth more easily than it was put in.",
                      "marches", [(18, 30), (34, 46), (52, 8)])
    relays = marks("relay", "Warden relay", "obelisk", "#d8a83a", "Restart", "Something inside turns over, hesitates, and begins to hum.",
                   "pale", [(5, 6), (36, 46), (54, 34)])
    lamps = marks("waylamp", "Cold wayside lamp", "altar", "#f2c84a", "Light", "A small flame. Whoever comes after will see it.",
                  "sanctuary", [(6, 46), (50, 46), (6, 6)])

    def chapter(faction, part, name, giver, offer, accept, stages, xp, items, requires="", rep=None):
        key = f"tale_{faction}_{part}"
        needs = [f"tale_{faction}_1"] if part == 2 else []
        needs += [requires] if requires else []
        quest(key, name, giver, offer, accept, stages,
              dict(xp=xp, items=items, rep=dict({faction: 60 if part == 1 else 100}, **(rep or {}))), requires=needs)
        g["Q"][key].update(optional=True, faction=faction, standing=FRIEND if part == 1 else TRUSTED)

    def keepsake(k, name, icon, color, slot, **stats):
        item(k, name, icon, color, 0, slot=slot, req={}, quest=True, **stats)
        return {k: 1}

    # ------------------------------------------------------- Covenant of Min-Hapi
    chapter("covenant", 1, "Lamps Along the Road", "keeper_ysolde",
        "There were lamps for pilgrims once, at the edges of the garden. They went out one at a time, and each time it was nobody's job.", "I'll light them.",
        [visit("Light the three cold lamps at the corners of the Sanctuary.", lamps, "keeper_ysolde", "Two to the south, one to the north-west.",
               "I can see them from here. I did not think I would mind so much.", "They'll need tending.")],
        {"devotion": 1200, "contemplation": 800}, {"copper_coin": 200})
    chapter("covenant", 2, "The One Who Would Not Kneel", "keeper_ysolde",
        "A novice has stopped praying and will not say why. Ilan is better at this than I am. Go to him first, and then come back and tell me what I should do.", "I'll ask Ilan.",
        [speak("Speak with Brother Ilan.", "brother_ilan", "The child has not lost her. The child has lost the picture of her. That is a different grief, and not always a bad one.", "What should Ysolde do?"),
         choose("Advise Keeper Ysolde.", "keeper_ysolde", "Well? What do I do with this child?",
            ("Let them stay, praying or not.", "stay", "A house that keeps only the certain will be very quiet and very small.", {}),
            ("Send them into the world to look.", "go", "Yes. With bread, and with a door that opens from outside.", {}),
            ("Teach them the doctrine again, carefully.", "teach", "I can. I will try to listen between the lines of it.", {}))],
        {"devotion": 2500, "discernment": 1500}, keepsake("novice_cord", "Novice's knotted cord", "amulet", "#e9e4cf", "neck", defence=4, devotion_bonus=5))

    # ------------------------------------------------------------- Emerald Crown
    chapter("emerald_crown", 1, "What the Charter Says", "captain_aldric",
        "A lord on the eastern march says the King's law stops at his gate. Read the charter before I ride. I would like to be right.", "I'll read it.",
        [study("Read 'The Charter of the Emerald Crown'.", ["kings_charter"], "captain_aldric", "It is in the King's hall.",
               "So the law binds him, and binds the King. He will like the first half.", "Both halves."),
         speak("Carry the charter's words to Sir Jacob.", "sir_jacob", "He reminds me that I signed it. Good. Tell Aldric to ride, and to knock first.", "I'll tell him.")],
        {"contemplation": 1500, "construction": 600}, {"copper_coin": 300})
    chapter("emerald_crown", 2, "The Levy", "sir_jacob",
        "Ironvale needs men and the farms need them more. I can order it. I would like to hear it argued before I do.", "Let me look.",
        [speak("Hear Wat of Ironvale.", "miner_wat", "Send us ten who want to come, not fifty who were fetched. Fetched men run.", "And the farms?"),
         speak("Hear the miller's side from Elder Maren.", "elder_maren", "Take them at harvest and you will have a garrison and nothing to feed it.", "I'll tell the King."),
         choose("Counsel Sir Jacob on the levy.", "sir_jacob", "Say it plainly.",
            ("Ask for volunteers and pay them.", "volunteers", "It costs me silver I meant for the walls. Walls do not eat.", {"free_merchants": 40}),
            ("Levy after harvest.", "after", "Ironvale must hold two months longer. I will send the knights to make it so.", {"emerald_knights": 40}),
            ("Levy now, and fairly, by lot.", "lot", "Then my own house draws with the rest.", {}))],
        {"defense": 3000, "discernment": 2000}, keepsake("crown_signet", "Emerald signet", "ring", "#35d18a", "ring", defence=4, power=3, accuracy=3))

    # ------------------------------------------------------------ Sapphire Crown
    chapter("sapphire_crown", 1, "A Gap on the Shelf", "scholar_nefret",
        "Someone has copied 'Of the Makers Who Were Made' with a page left out. Read ours whole, then tell the King what was cut.", "I'll read it.",
        [study("Read 'Of the Makers Who Were Made'.", ["makers_made"], "scholar_nefret", "The lectern in the northern hall.",
               "The missing page is the one that says makers have makers. Now who would rather we forgot that?", "Someone who calls himself first."),
         speak("Tell Master Sean.", "master_sean", "A small cut. They are the ones that do the work. Have the full text copied twenty times.", "Gladly.")],
        {"contemplation": 1500, "dimensional_studies": 800}, {"copper_coin": 300})
    chapter("sapphire_crown", 2, "The Unwelcome Book", "master_sean",
        "The priests want a ledger of the Black Cube burned. My librarian wants it shelved. It is an ugly book. Read it before you have an opinion.", "I'll read it.",
        [study("Read the ledger of the Cube, in the Temple of the Black Cube.", ["cube_ledger"], "master_sean", "It is where they left it, past the High Priest.",
               "You look as if you have eaten something. Yes.", "It's vile."),
         choose("Say what should be done with it.", "master_sean", "Well. Burn, shelve, or something cleverer?",
            ("Shelve it, where anyone may read.", "open", "They will know how it was done, and know it when it is done again.", {"sapphire_guardians": 40}),
            ("Shelve it, with an answer bound beside it.", "answered", "Nefret will write the answer and be insufferable about it. Good.", {}),
            ("Lock it away.", "locked", "Locked things are read by whoever holds the key. I will hold it, and dislike doing so.", {}))],
        {"contemplation": 3000, "sorcery": 1500}, keepsake("librarians_lens", "Librarian's lens", "amulet", "#8fd8ff", "neck", accuracy=6, devotion_bonus=3),
        requires="beneath_abbey")

    # ------------------------------------------------------------ Free Merchants
    chapter("free_merchants", 1, "Three Wagons", "merchant_tilda",
        "Three of my wagons never came in. I need to know whether it was goblins or a driver with ideas.", "I'll find them.",
        [visit("Search the three broken wagons east and south of Greenriver.", wagons, "merchant_tilda", "Across the river, and down the south road.",
               "Small tracks. So the drivers are innocent and I owe one an apology. Annoying.", "You do."),
         kill("Drive off 6 goblins.", "goblin", 6, "merchant_tilda", "Across the eastern river.", "That is the strongbox accounted for, or at least avenged.", "Here's what's left.")],
        {"stealth": 800, "agility": 800}, {"copper_coin": 500})
    chapter("free_merchants", 2, "The Price of Draughts", "merchant_tilda",
        "Fever in Ironvale. I have the only draughts this side of the river. You see my opportunity, I hope.", "I see it.",
        [bring("Bring Tilda 2 healing draughts of your own, so there are enough.", {"healing_draught": 2}, "merchant_tilda", "Herbs south of here, and a cauldron.",
               "Enough for the whole street now. Which leaves the question of price.", "Which is?"),
         choose("Advise Tilda on the price.", "merchant_tilda", "What do I charge them?",
            ("What they cost you.", "cost", "No profit at all. My mother would haunt me. Done.", {"nameless_wanderers": 40}),
            ("The usual price.", "usual", "Fair is fair. Some will pay late. I can wait.", {}),
            ("What the market will bear.", "market", "Honest of you to say it out loud. I find I like it less when you do.", {}))],
        {"cooking": 1500, "herbalism": 2000}, keepsake("merchants_scales", "Merchant's lucky weight", "ring", "#e0b83a", "ring", defence=2, accuracy=5, power=2))

    # -------------------------------------------------------------- Open Current
    chapter("open_current", 1, "Their Own Colours", "captain_rhaz",
        "My people march past those standards every day, and every day their backs remember. Pull them down.", "I'll pull them down.",
        [visit("Pull down the three legion standards in the Marches.", standards, "captain_rhaz", "One by the road, one south, one far north-east.",
               "I watched Sketh walk past the empty hole twice and not notice, and the third time stop.", "What did Sketh do?")],
        {"strength": 2500, "agility": 1500}, {"copper_coin": 400}, requires="black_banner")
    chapter("open_current", 2, "A Deserter at the Line", "captain_rhaz",
        "An archer wants to come over. Yesterday that archer shot one of mine. Clear the others off the ridge so we can hear it out.", "I'll clear them.",
        [kill("Defeat 5 legion archers.", "legion_archer", 5, "captain_rhaz", "They watch from the walls and the south.", "It is quiet enough to talk. It waits.", "And?"),
         choose("Decide with Rhaz about the deserter.", "captain_rhaz", "Do we take it in?",
            ("Take it, and watch it.", "watch", "Watched is not the same as caged. I must remember to mean that.", {}),
            ("Take it as one of you.", "trust", "That is how I was taken. I had forgotten I did not deserve it either.", {}),
            ("Send it on, unharmed, elsewhere.", "send", "A third road. The legion never offers one.", {"nameless_wanderers": 40}))],
        {"attack": 4000, "defense": 3000}, keepsake("current_band", "Open Current armband", "gloves", "#2f8a9a", "hands", defence=7, power=3, accuracy=3),
        requires="black_banner")

    # ----------------------------------------------------------- Emerald Knights
    chapter("emerald_knights", 1, "The Names Under the Stones", "dame_ysara",
        "Three of ours lie under cairns in the pinewood. Frost has had them. I would go, but I am told I am needed, which is what one says to the old.", "I'll tend them.",
        [visit("Tend the three cairns in the Aurelheim pinewood.", cairns, "dame_ysara", "North-west, among the wolves.",
               "Alys, Rowan, and Big Hob. Hob owed me two silver.", "Shall I put it on the stone?")],
        {"defense": 1500, "devotion": 600}, {"copper_coin": 250})
    chapter("emerald_knights", 2, "The Oath's Fine Print", "dame_ysara",
        "A young knight will not ride: says the oath was to defend, and our errand is to burn a camp. Thin the wolves while I think, because I think better when something is being done.", "I'll hunt.",
        [kill("Defeat 8 dire wolves.", "dire_wolf", 8, "dame_ysara", "The pinewood.", "I have thought. Now you tell me if I thought well.", "Try me."),
         choose("Advise Dame Ysara about the young knight.", "dame_ysara", "Punish him, excuse him, or listen?",
            ("Listen. The errand may be wrong.", "listen", "Then I must take it to the King, who will not thank either of us. Good.", {"emerald_crown": 40}),
            ("Excuse him, and send another.", "excuse", "The camp burns and he keeps clean hands. I am not sure that is what he meant.", {}),
            ("An oath is an oath.", "oath", "So it is. Which oath, though, is the thing he asked.", {}))],
        {"attack": 3000, "defense": 3000}, keepsake("knights_spurs", "Ysara's old spurs", "boots", "#c8c8d0", "feet", defence=8, power=2))

    # -------------------------------------------------------- Sapphire Guardians
    chapter("sapphire_guardians", 1, "The Low Water", "warden_hapu",
        "The river is down and the granaries want to know how far. Read the gauges. All three; one lies.", "I'll read them.",
        [visit("Read the three river gauges along the southern bank.", gauges, "warden_hapu", "West, middle and east.",
               "The eastern one is the liar. It has been optimistic since my grandmother.", "So it's worse.")],
        {"mining": 800, "construction": 1200}, {"copper_coin": 250})
    chapter("sapphire_guardians", 2, "Who Drinks First", "warden_hapu",
        "Scarabs have broken the upper sluice. Clear them, and then we will have the harder problem.", "I'll clear them.",
        [kill("Defeat 8 giant scarabs.", "scarab", 8, "warden_hapu", "The eastern sands.", "The sluice holds. There is water for two of the three villages.", "Which two?"),
         choose("Advise Hapu on the water.", "warden_hapu", "Who goes short?",
            ("All three, a little.", "share", "Three angry villages in place of one desperate one. I can live among the angry.", {"free_merchants": 40}),
            ("Those who can best bear it.", "need", "I will have to ask them what they can bear, and believe the answer.", {}),
            ("Those furthest from the granary.", "far", "It is efficient. It is also what was done to my mother's village.", {}))],
        {"strength": 3000, "construction": 2500}, keepsake("sluice_key", "The sluice-warden's key", "amulet", "#40c0c8", "neck", defence=5, power=4),
        rep={"sapphire_crown": 40})

    # --------------------------------------------------------- Seven-Armed Order
    chapter("seven_armed", 1, "The Healer's Reading", "sister_neru",
        "Before you help me nurse, read what we are for. I do not want a helper who thinks it is kindness to never say no.", "I'll read it.",
        [study("Read 'The Book of the Seven Arms'.", ["seven_arms"], "sister_neru", "It lies open in the Sanctuary.",
               "Then you know compassion has a sister called discernment, and they quarrel.", "Which wins?"),
         bring("Bring Neru 3 measures of rivermint.", {"river_herb": 3}, "sister_neru", "South of Greenriver, and in the Sanctuary's beds.",
               "Neither wins. We boil the mint and go on.", "Here it is.")],
        {"herbalism": 2000, "devotion": 800}, {"copper_coin": 200})
    chapter("seven_armed", 2, "The Patient from the Legion", "sister_neru",
        "There is a wounded legionary in my back room, and a mother down the street who lost a son to one. Bring me draughts, and then an opinion.", "I'll bring them.",
        [bring("Bring Neru 2 healing draughts.", {"healing_draught": 2}, "sister_neru", "A cauldron and rivermint.", "He will live. She knows he is here.", "What did she say?"),
         choose("Help Sister Neru answer the mother.", "sister_neru", "She asks why I mend him. What do I say?",
            ("That she owes him nothing.", "nothing", "Yes. It is my work, not her debt.", {}),
            ("That he too was made what he is.", "made", "True, and hard to hear at her door. I will wait to be asked twice.", {"open_current": 40}),
            ("Say nothing. Sit with her.", "sit", "I will take the mending with me and do it in her kitchen, if she lets me.", {}))],
        {"herbalism": 4000, "discernment": 2000}, keepsake("healers_wraps", "Healer's wraps", "gloves", "#f4f1e4", "hands", defence=5, devotion_bonus=4))

    # ------------------------------------------------------------- Radiant Path
    chapter("radiant_path", 1, "Three Teachers", "aster",
        "On the Path we read those who disagree with us before those who agree. It saves time later.", "I'll read them.",
        [study("Read 'Of the Logos, Who Is Not a King' and 'The Two Seers'.", ["logos_treatise", "two_seers"], "aster", "One in Nefershal, one in the Sanctuary.",
               "And which was right?", "Each, in part."),
         speak("Ask Brother Ilan what he makes of the Path.", "brother_ilan", "A lamp. A decent one. Tell Aster to stop polishing it and hold it up.", "I'll tell Aster.")],
        {"contemplation": 2000, "sorcery": 800}, {"copper_coin": 250}, requires="beneath_abbey")
    chapter("radiant_path", 2, "The Raised", "aster",
        "Someone is still raising the dead under the abbey. The cultists, not the bones, are the cruelty.", "I'll stop them.",
        [kill("Defeat 4 obsidian cultists.", "obsidian_cultist", 4, "aster", "Beneath the ruined abbey.", "Quiet. One of them was someone I taught.", "I'm sorry."),
         choose("Answer Aster.", "aster", "Did I fail that one?",
            ("Some of it is yours. Carry that much.", "part", "That much I can carry. All of it I could only drop.", {}),
            ("They chose.", "chose", "Choosers are conditioned too. But it was a choice. Yes.", {}),
            ("I don't know.", "unknown", "No. Thank you for not pretending.", {"covenant": 40}))],
        {"sorcery": 4000, "devotion": 3000}, keepsake("path_lantern", "Lantern of the Path", "shield", "#59b8ff", "shield", defence=16, accuracy=4, devotion_bonus=3),
        requires="beneath_abbey")

    # ---------------------------------------------------------- Pale Architects
    chapter("pale_architects", 1, "The Drawing", "tzira",
        "I left a note in a place between the waters. I no longer remember what I confessed in it. Read it to me.", "I'll find it.",
        [study("Read the Architect's note, beyond the veil in the Sanctuary.", ["architect_note"], "tzira", "You need some Dimensional Studies to pass the veil.",
               "Ah. I was franker then.", "Do you still mean it?")],
        {"dimensional_studies": 3000, "contemplation": 1500}, {"copper_coin": 400}, requires="pale_road")
    chapter("pale_architects", 2, "The Count", "tzira",
        "The sentinels carry pieces of the census: who was made, who was taken. Break six. I want the pieces back.", "I'll collect them.",
        [kill("Defeat 6 Architect sentinels.", "architect_sentinel", 6, "tzira", "East of the camp's road.", "It is nearly whole. Some of these have living descendants.", "What will you do?"),
         choose("Advise Tz'ira on the census.", "tzira", "Who should see it?",
            ("The descendants, if they ask.", "ask", "Then I must make it known there is something to ask for.", {}),
            ("Everyone, at once.", "all", "Some will learn their grandmother was a number. They may still wish to.", {"sapphire_crown": 40}),
            ("No one. Let them be people.", "none", "You would keep from them what I kept. Think how that went. ...But it is heard.", {}))],
        {"dimensional_studies": 6000, "attack": 4000}, keepsake("census_shard", "Shard of the census", "ring", "#cfd8b0", "ring", power=4, accuracy=6, defence=3),
        requires="pale_road")

    # -------------------------------------------------------- Saturnian Wardens
    chapter("saturnian_wardens", 1, "Is Anyone There", "unit_seven",
        "DIRECTIVE: report to the other posts. They do not answer. I would like to know whether that is them or the wire.", "I'll check.",
        [visit("Restart the three warden relays in the Pale Wilderness.", relays, "unit_seven", "North-west, south, and east.",
               "It was the wire. ...It was also them. There is no one at the other end. Now I know.", "I'm sorry."),],
        {"construction": 2500, "dimensional_studies": 1500}, {"copper_coin": 400}, requires="pale_road")
    chapter("saturnian_wardens", 2, "Standing Down", "unit_seven",
        "A warden may be relieved by any citizen. You may be a citizen. First clear the snow of trolls, so that what I do next is safe.", "I'll clear them.",
        [kill("Defeat 6 rime trolls.", "rime_troll", 6, "unit_seven", "South of the camp.", "Post secure. Citizen: what are my orders?", "Let me think."),
         choose("Give Unit Seven its orders.", "unit_seven", "AWAITING. ...I find I do not like that word.",
            ("You're relieved. Do as you wish.", "free", "That is not a directive. I will need time. I appear to have it.", {"open_current": 40}),
            ("Guard the camp, because you care to.", "care", "The same work. Not the same. Yes.", {}),
            ("Carry on as before.", "as_before", "ACKNOWLEDGED. ...Very well.", {}))],
        {"defense": 5000, "strength": 4000}, keepsake("warden_core", "Warden's spare heart", "amulet", "#d8a83a", "neck", defence=8, power=3, devotion_bonus=2),
        requires="pale_road")

    # ------------------------------------------------------- Nameless Wanderers
    chapter("nameless_wanderers", 1, "The Ones Behind", "nameless_wanderer",
        "There are more of us coming by the night road, and the wolves know it. Make the road less interesting to them.", "I'll see to it.",
        [kill("Defeat 5 dire wolves.", "dire_wolf", 5, "nameless_wanderer", "Aurelheim, and the western wild.", "They came through. One is very small.", "Good.")],
        {"agility": 1500, "hunting": 1500}, {"cooked_trout": 4})
    chapter("nameless_wanderers", 2, "A Name, Offered", "nameless_wanderer",
        "One of us has remembered their name and is frightened of it. Feed us first. Nobody decides anything hungry.", "I'll bring food.",
        [bring("Bring 8 cooked trout.", {"cooked_trout": 8}, "nameless_wanderer", "The river, and any range.", "Eaten. Now. The one with the name asks you.", "Ask."),
         choose("Answer the one who remembered.", "nameless_wanderer", "'Must I be that person again?'",
            ("No. A name is not a chain.", "no", "They say it once, aloud, and then ask for more trout.", {}),
            ("Some of it may still be owed.", "owed", "There may be someone waiting. They will go and look, with company.", {"covenant": 40}),
            ("Only you can tell.", "yours", "'That is a very wanderer answer.' It is meant as praise.", {}))],
        {"cooking": 2500, "contemplation": 2500}, keepsake("road_stone", "A stone from every road", "boots", "#8a8a80", "feet", defence=7, devotion_bonus=4))
