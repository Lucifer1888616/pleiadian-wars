"""The six Guardians of the Six Faces of Dominion: optional fights in the
Marches for those who have toppled the Faces. Each fights as its Face rules.
New canon, listed in docs/CANON_REGISTRY.md. Called by build_data.py."""

def guard(g):
    quest, visit, Q, foe, folk, drop, coins, m, item = (g[k] for k in ("quest", "visit", "Q", "foe", "folk", "drop", "coins", "m", "item"))

    def guardian(face, level, hp, attack, defence, hit, spot, skin, weak, **kw):
        k = f"guardian_{face.lower()}"
        foe(k, f"Guardian of {face}", "guardian", level, hp, attack, defence, hit, "melee",
            [coins(1, 200, 420), drop("relic", 0.2), drop("sigil_stone", 0.5, 10, 30), drop("arrows", 0.5, 10, 30)],
            aggro=0, respawn=200, colors={"skin": skin, "cloth": "#d8283a"}, boss=True, scale=1.2, weak=weak, mark=k, **kw)
        folk(m, k, [spot])
        return k

    six = [
        # decrees which weapon may be raised against it
        guardian("Authority", 52, 250, 49, 24, 14, (19, 8), "#c8a838", "crush",
                 wards={"every": 9, "styles": ["melee", "archery", "sorcery"]}),
        # never fights without ranks beneath it
        guardian("Hierarchy", 53, 216, 48, 24, 13, (28, 10), "#8a7ac8", "slash",
                 summon={"type": "obsidian_legionary", "count": 2, "at": [85, 55, 25]}),
        # charges over whatever stands before it
        guardian("Conquest", 54, 250, 50, 24, 14, (47, 12), "#b84838", "stab",
                 slam={"every": 8, "delay": 3, "damage": 18, "shape": "line", "warn": "levels its spear. Out of its path!"}),
        # takes into itself whatever is used on it
        guardian("Assimilation", 55, 260, 51, 25, 14, (55, 33), "#3a9a78", "crush", adapts=15),
        # lives on what it takes from others
        guardian("Sacrifice", 57, 265, 52, 25, 14, (39, 50), "#d8d0c0", "slash", drains=2),
        # does not accept that it has ended
        guardian("Perpetuity", 60, 245, 53, 26, 15, (17, 53), "#4a5a8a", "crush", rises=True,
                 slam={"every": 11, "delay": 3, "damage": 17, "shape": "ring", "warn": "turns like a wheel. Close in, or far off!"}),
    ]

    item("unruled_seal", "Seal of the Unruled", "amulet", "#f2e8c0", 3000, slot="neck", power=6, accuracy=7, defence=6, req={}, quest=True)
    quest("guardians", "The Six Guardians", "moshe_reed",
          "The Faces are down, and I hoped that was all. It is not. What each Face stood for has got up and is standing beside the rubble. You need not go. If you do, do not fight any two the same way.",
          "I'll go.",
          [visit("Overcome the six Guardians beside the fallen Faces in the Obsidian Marches, in any order.", six, "moshe_reed",
                 "Six of them, each by its Face. Watch what each one does before you decide what to do.",
                 "All six. I notice you did not come back ruling anything. Keep this; it has no authority whatever.", "Good.")],
          dict(xp={"attack": 12000, "strength": 12000, "defense": 9000}, items={"unruled_seal": 1}, rep={"covenant": 120}), requires="six_faces")
    Q["guardians"].update(optional=True)
