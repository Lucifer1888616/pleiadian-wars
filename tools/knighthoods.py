"""A knighthood for every religion and school: its commander, its ranks, three
quests and armour of its own. The Order of the Six Faces is named in the books;
the rest is new canon, listed in docs/CANON_REGISTRY.md. Called by build_data.py
once every land is laid."""
from sea import _strip

# faith, knighthood, commander id, name, look, skin, plate colour, trim colour, crest, defence level, plate
ORDERS = [
    ("presence", "Order of the Set Place", "kt_ilse", "Dame Ilse", "human", "#b07a54", "#2a8aa0", "#f4ecd0", "plume", 40, 18),
    ("unsaid", "Wardens of the Unlit Lamp", "kt_auber", "Sir Auber", "human", "#e8c8a8", "#4a4260", "#e8c050", "halo", 40, 18),
    ("mending_hand", "Knights of the Mended Plate", "kt_hollis", "Sir Hollis", "human", "#8a5638", "#7a4a34", "#e8a030", "crest", 40, 19),
    ("open_question", "Order of the Long Question", "kt_ysra", "Dame Ysra", "human", "#a87048", "#2a3a80", "#c0d8ff", "fin", 40, 18),
    ("logos", "Knights of the Open Sky", "kt_cael", "Sir Cael", "pleiadian", "#e8d0c0", "#e4e8f8", "#5078e8", "wings", 50, 22),
    ("current", "Wardens of the Current", "kt_ossa", "Commander Ossa", "amphibinoid", "#4a8a78", "#1a7a70", "#a8f0e0", "fin", 50, 22),
    ("six_faces", "Order of the Six Faces", "kt_vrakh", "Commander Vrakh", "amphibinoid", "#5a4a3a", "#16121a", "#c8202a", "horns", 60, 26),
    ("calculation", "Knights of the Null Throne", "kt_unit", "Marshal Theorem", "machine", "#a0b8b8", "#1c2830", "#50f0d0", "gears", 60, 26),
]
# the three trials: what to defeat first, what to bring and defeat next, and the boss at the end
TRIALS = {
    "presence": (("reef_crab", 10), {"cooked_trout": 8}, ("mist_drifter", 8), "bandit_captain"),
    "unsaid": (("mist_drifter", 10), {"silversteel_bar": 3}, ("barrow_wight", 8), "crypt_lord"),
    "mending_hand": (("cinder_salamander", 10), {"steel_bar": 8}, ("rock_golem", 8), "brood_mother"),
    "open_question": (("clay_walker", 8), {"relic": 3}, ("scarab", 10), "seven_eyed_serpent"),
    "logos": (("hill_troll", 10), {"mithralite_bar": 5}, ("peak_wraith", 8), "glass_queen"),
    "current": (("shore_crab", 10), {"mithralite_bar": 5}, ("drowned", 8), "forge_warden"),
    "six_faces": (("tithe_zealot", 12), {"adamantine_bar": 6}, ("face_inquisitor", 10), "pit_mother"),
    "calculation": (("audit_hound", 12), {"adamantine_bar": 6}, ("proof_sentinel", 10), "coolant_leviathan"),
}
PIECES = [("head", "helm", "helm", 1.0), ("body", "platebody", "body", 2.2), ("legs", "platelegs", "legs", 1.5), ("shield", "shield", "shield", 1.6)]
SHORT = {"presence": "Set Place", "unsaid": "Unlit Lamp", "mending_hand": "Mended Plate", "open_question": "Long Question",
         "logos": "Open Sky", "current": "Current", "six_faces": "Six Faces", "calculation": "Null Throne"}
RANKS = [[0, "Outsider"], [50, "Squire"], [100, "Sworn"], [200, "Knight"]]

def found_knighthoods(g):
    O, M, N, Q, I, FAITHS, FACTIONS, HELLO, TOPICS, SHOPS, SHOP_LINE, ranked = (g[k] for k in
        ("O", "M", "N", "Q", "I", "FAITHS", "FACTIONS", "HELLO", "TOPICS", "SHOPS", "SHOP_LINE", "ranked"))
    item, person, quest, kill, bring, choose = (g[k] for k in ("item", "person", "quest", "kill", "bring", "choose"))
    world = M["world"]

    solid = set()
    for x, y, w, h in world["water"] + world["walls"]:
        solid |= _strip(x, y, w, h)
    for kind, x, y in world["structures"]:
        solid |= _strip(x - 4, y - 4, 9, 9)
    for _, x, y in world["objects"] + world["npcs"]:
        solid |= _strip(x - 1, y - 1, 3, 3)

    def beside_shrine(faith, npc):
        """A clear tile near the faith's own shrine."""
        sx, sy = next((x, y) for kind, x, y in world["objects"] if kind == f"shrine_of_{faith}")
        for r in range(3, 20):
            for dx, dy in [(a, b) for a in range(-r, r + 1) for b in range(-r, r + 1) if max(abs(a), abs(b)) == r]:
                at = (sx + dx, sy + dy)
                if all((at[0] + i, at[1] + j) not in solid for i in (-1, 0, 1) for j in (-1, 0, 1)):
                    world["npcs"].append([npc, *at])
                    solid.update(_strip(at[0] - 1, at[1] - 1, 3, 3))
                    return
        raise AssertionError("no room by the shrine of " + faith)

    for faith, order, npc, who, look, skin, plate, edge, crest, req, base in ORDERS:
        word = SHORT[faith]
        faction = f"order_{faith}"
        FACTIONS[faction] = dict(name=order, ranks=RANKS, knights=faith)
        worn = {}
        for slot, noun, icon, share in PIECES:
            k = f"order_{faith}_{slot}"
            extra = dict(crest=crest) if slot == "head" else dict(tabard=edge) if slot == "body" else {}
            item(k, f"{word} {noun}", icon, plate, 900 + req * 30, slot=slot, kind="plate", edge=edge, grade=2,
                 defence=round(base * share), devotion_bonus=1, req={"defense": req}, **extra)
            worn[slot] = k
        mantle = f"order_{faith}_cape"
        item(mantle, f"Mantle of the {word}", "cape", edge, 700, slot="cape", defence=8 + req // 10, accuracy=3, power=3, devotion_bonus=2, req={})

        person(npc, who, look=look, skin=skin, cloth=plate, hair="#3a2618", wears=dict(worn, cape=mantle, weapon="steel_longsword"))
        beside_shrine(faith, npc)
        HELLO[npc] = f"{order}. We are not many, and we do not take the unsworn."
        TOPICS.setdefault(npc, []).extend([
            ("How do I become a knight?", f"Hold to {FAITHS[faith]['name']}: its rite, then its shrine. Then ask me. Vigil, trial and accolade, in that order."),
            ("What does a knight receive?", f"A mantle at the vigil, a shield at the trial, and helm, platebody and platelegs at the accolade. Defense {req} to wear the plate. Lose a piece and you may buy it again.")])
        SHOPS[npc] = dict(name=f"Armoury of the {word}",
                          stock=ranked(faction, 50, mantle) + ranked(faction, 100, worn["shield"]) + ranked(faction, 200, worn["head"], worn["body"], worn["legs"]))
        SHOP_LINE[npc] = "Show me the order's armoury."

        (lesser, n1), goods, (greater, n2), boss = TRIALS[faith]
        level = N[greater]["level"]
        def sworn(key, name, offer, stages, xp, items, rep, requires=""):
            quest(key, name, npc, offer, "I swear it.", stages, dict(xp=xp, items=items, rep={faction: rep}), requires=requires)
            Q[key].update(optional=True, faith=faith)
        def lower(name): return name[0].lower() + name[1:]

        sworn(f"{faith}_vigil", f"{word}: The Vigil",
              "No one is knighted who has not first stood a watch. Show me you can keep one.",
              [kill(f"Defeat {n1} {lower(N[lesser]['name'])}s for the {word}.", lesser, n1, npc, "Keep your feet and your temper.",
                    "Watch kept. Take the mantle: you are a squire now.", "Thank you.")],
              {"defense": req * 80, "vitality": req * 50}, {mantle: 1}, 50)
        what = ", ".join(f"{n} {lower(I[k]['name'])}" for k, n in goods.items())
        sworn(f"{faith}_trial", f"{word}: The Trial",
              "A knight supplies the order before asking anything of it, and then stands where it is hardest.",
              [bring(f"Bring {who} {what}.", goods, npc, "The smiths and the hunters can tell you where.", "Stored. Now the harder part.", "Name it."),
               kill(f"Defeat {n2} {lower(N[greater]['name'])}s.", greater, n2, npc, "Do not go hungry.",
                    "You came back, which is most of it. The shield is yours.", "I'll bear it.")],
              {"attack": level * 120, "defense": level * 120}, {worn["shield"]: 1}, 50, requires=f"{faith}_vigil")
        sworn(f"{faith}_accolade", f"{word}: The Accolade",
              "One deed remains, and then a vow. Do not take the first lightly or the second quickly.",
              [kill(f"Defeat {N[boss]['name']}.", boss, 1, npc, "When the ground glows, move.", "Then kneel, and choose what you swear.", "I am ready."),
               choose(f"Swear your vow before {who}.", npc, "What do you swear?",
                  ("To shield whoever cannot shield themselves.", "shield", "Rise. That is a hard one to keep, which is why we say it aloud.", {}),
                  ("To keep faith with the order.", "order", "Rise. Keep it with your eyes open, or it is not worth having.", {}))],
              {"attack": level * 200, "strength": level * 200, "defense": level * 200},
              {worn["head"]: 1, worn["body"]: 1, worn["legs"]: 1}, 100, requires=f"{faith}_trial")
