"""The second chapter of each of the seven arms: the principle tried against the
way it goes wrong. Finishing one deepens that arm's power. New canon, listed in
docs/CANON_REGISTRY.md. Called by build_data.py after places.py."""

def deepen(g):
    quest, kill, bring, speak, visit, study, choose = (g[k] for k in ("quest", "kill", "bring", "speak", "visit", "study", "choose"))
    Q, A, foe, folk, drop, coins, a, pw = (g[k] for k in ("Q", "ABILITIES", "foe", "folk", "drop", "coins", "a", "pw"))
    g_fields = g["gfields"]

    foe("crystal_guardian", "Crystal guardian", "crystal", 38, 58, 30, 36, 7, "melee",
        [drop("resonance_crystal", 0.35), coins(1, 40, 120), drop("relic", 0.06)],
        aggro=0, respawn=40, colors={"skin": "#8fd8e8", "cloth": "#d8f4ff"}, weak="crush")
    foe("cube_parasite", "Cube parasite", "scarab", 20, 26, 18, 12, 4, "melee",
        [coins(0.8, 10, 40), drop("sigil_stone", 0.4, 4, 10)],
        aggro=0, respawn=25, colors={"skin": "#5a1420"}, scale=0.6, weak="slash")
    folk(pw, "crystal_guardian", [(27, 46), (33, 44), (44, 52), (22, 54), (36, 57)])
    # the sour ground south of Greenriver
    folk(g_fields, "cube_parasite", [(34, 52), (38, 55), (30, 55), (36, 58), (27, 53), (28, 50)])

    def second(name, power, title, giver, offer, accept, stages, deeper, xp):
        first, key = f"arm_{name}", f"arm2_{name}"
        xp = dict(xp, devotion=2000)
        quest(key, title, giver, offer, accept, stages, dict(xp=xp, items={}, rep={"covenant": 40}), requires=first)
        Q[key].update(optional=True, deepens=power)
        A[power]["deeper"] = deeper

    second("wisdom", "lamp_of_wisdom", "The Arm of Wisdom: The Lamp Turned Down", "brother_ilan",
        "A novice has learned every sentence I ever said and says them back in my own voice. I am horrified. Ask two people who never studied with me what they do when they do not know.",
        "I'll ask them.",
        [speak("Ask Old Paser, in the Valley of the Ancient Gods.", "old_paser", "When I don't know whose face it was? I stand it up anyway, and I don't carve a name.", "Thank you."),
         speak("Ask Ahset the ferrywoman, in the City of the Sacred River.", "ferrywoman_ahset", "On water you don't know? Slowly, with a pole, and you don't pretend to the passengers.", "Thank you."),
         choose("Tell Brother Ilan what the novice should hear.", "brother_ilan", "What shall I tell the child?",
            ("Say 'I don't know' to them, often.", "admit", "In front of them. Yes. That will cost me, which is how I know it is right.", {}),
            ("Send them away to another teacher.", "away", "To one who disagrees with me. I shall write the letter before I can think better of it.", {}))],
        "You learn faster still: a sixth again.", {"discernment": 2500, "contemplation": 1500})

    second("sovereignty", "unbowed", "The Arm of Sovereignty: Orders From Nobody", "nameless_wanderer",
        "In the Pale there are guardians of crystal still keeping a door for masters long gone. They cannot leave off. Break some, and then tell me whether that freed anything.",
        "I'll go north.",
        [kill("Break 4 crystal guardians in the south of the Pale Wilderness.", "crystal_guardian", 4, "nameless_wanderer",
            "Crush them. They will not start it.", "Well. Did you free them, or only stop them?", "Let me think."),
         choose("Answer the Wanderer.", "nameless_wanderer", "Which was it?",
            ("Only stopped them.", "stopped", "Yes. Remember that the next time you free someone with a weapon.", {}),
            ("Freed them: an order with no end is a prison.", "freed", "Perhaps. Be slower to decide it for someone who can answer back.", {}),
            ("I cannot tell from outside.", "unknown", "No. Nor can the ones giving orders, which ought to trouble them more.", {}))],
        "While unbowed you are also harder to strike.", {"defense": 5000, "discernment": 1500})

    second("compassion", "open_hand", "The Arm of Compassion: Letting Go of Vesh", "elder_maren",
        "Vesh has been packing and unpacking a sack for three days. He will not say he wants to go, because nobody has ordered him to want it. Go to him.",
        "I'll go.",
        [speak("Speak with Vesh in the Sanctuary.", "vesh", "'There are others. In the east. Not told they may stop.' A long silence. 'It is not permitted to want this.'", "Who would forbid it?"),
         bring("Bring Vesh 6 cooked trout and 2 healing draughts for the road.", {"cooked_trout": 6, "healing_draught": 2}, "vesh",
            "He waits.", "He takes them, and then does not know how to stand.", "One more thing."),
         choose("Say goodbye to Vesh.", "vesh", "'State... say what you want me to do.'",
            ("Go, and come back only if you choose.", "choose", "'If I choose.' He says it twice. He does not leave today. He leaves tomorrow, early.", {}),
            ("I will miss you. Go all the same.", "miss", "He had no order for this. He puts his hand flat on your chest, briefly, as the legion never would.", {}))],
        "The open hand reaches further and restores more.", {"cooking": 2000, "herbalism": 2000})

    second("discernment", "true_sight", "The Arm of Discernment: The Voice in the Spring", "scholar_nefret",
        "They say the oasis spring has begun to speak, that it says it is the Lady, and that it asks for everything people own. Sennu keeps it. Find out what you can.",
        "I'll listen.",
        [speak("Ask Sennu at the Oasis of Regeneration.", "oasis_sennu", "I hear it too, at dusk. It is kind until you hesitate. What she said before, as I have it, never minded hesitation.", "What did she say?"),
         study("Read 'The Book of the Seven Arms' in the Sanctuary.", ["seven_arms"], "oasis_sennu", "It lies beneath the statue.", "You have it fresh. Now tell me what to tell the village.", "Here it is."),
         choose("Advise Sennu.", "oasis_sennu", "What do I say to them?",
            ("Judge it by what it asks, whoever it is.", "fruits", "Then it does not matter whose voice it is, to refuse it. Good. That I can say to a frightened man.", {}),
            ("Give nothing to a voice that punishes doubt.", "doubt", "A rule short enough to remember at dusk. I will paint it by the water.", {}),
            ("Listen, and keep your purse shut.", "listen", "And if it is her, she will not mind. If it minds, we learn something.", {}))],
        "The ground warns you a tick sooner again.", {"discernment": 4000})

    second("courage", "stand_between", "The Arm of Courage: The Ones Left on the Field", "captain_aldric",
        "My men cheer when a legionary falls. I did too. Drive them off the road once more, and afterwards go to their wounded with the Abbess, before anyone can tell you not to.",
        "I'll do it.",
        [kill("Drive back 6 Obsidian legionaries in the Marches.", "obsidian_legionary", 6, "abbess_ymma",
            "In the Marches. The Abbess waits in Aurelheim.", "You did the first part. The second is harder and nobody will sing about it.", "What do you need?"),
         bring("Bring Abbess Ymma 4 healing draughts.", {"healing_draught": 4}, "abbess_ymma",
            "Draughts from the cauldron.", "We will carry these out tonight. Some of them will try to bite.", "I expect so."),
         speak("Tell Captain Aldric where the draughts went.", "captain_aldric", "Hm. I would have stopped you. Which is why you weren't to ask.", "I didn't.")],
        "Stand Between wakes sooner: below three quarters of your health.", {"attack": 3000, "defense": 3000})

    second("regeneration", "green_rising", "The Arm of Regeneration: What Feeds on the Field", "oasis_sennu",
        "Little black things with red seams are in the soil south of Greenriver. They came with the banner and stayed. Nothing you sow will hold while they drink.",
        "I'll clear them.",
        [kill("Clear out 8 Cube parasites south of Greenriver.", "cube_parasite", 8, "oasis_sennu",
            "In the sour ground south of the village. They will not come for you.", "Good. Now the ground needs something back.", "What?"),
         bring("Bring Sennu 10 barley and 4 rivermint.", {"barley": 10, "river_herb": 4}, "oasis_sennu",
            "Seed and mint.", "It will not be the field it was. It may be a good one.", "That will do.")],
        "Green Rising lasts half as long again.", {"farming": 3000, "herbalism": 2000})

    second("liberation", "seventh_arm", "The Arm of Liberation: After the Ring", "moshe_reed",
        "People who are given a ring for letting go tend to hold the ring very tightly. I did. Sit at all seven shrines once more, for nothing.",
        "For nothing, then.",
        [visit("Meditate at each of the seven shrines in the Sanctuary.", [f"shrine_{x.lower()}" for x in g["ARMS"]], "moshe_reed",
            "All seven. Nothing is at the end of it.", "Well? What did you get?", "Nothing."),
         choose("Answer Moshe Reed.", "moshe_reed", "Are you sure?",
            ("Sore knees.", "knees", "Ha! The only report I have ever believed.", {}),
            ("A quiet I did not have to keep.", "quiet", "Don't describe it further. You'll start keeping it.", {}),
            ("Nothing, and I did not mind.", "nothing", "Then I have nothing to add, which for me is a discipline.", {}))],
        "The Seventh Arm costs half the devotion.", {"contemplation": 5000})
