"""What makes long work worth doing: the capital's market and gates, the three
skill guilds, banks within reach of every training ground, rare finds and the
Huntmaster's tasks. New canon, listed in docs/CANON_REGISTRY.md. Called by
build_data.py once every land is laid; wire_hunts runs after the dialogues."""
from sea import _strip
from lands import interiors
from realm import FOOT

FOOTPRINT = dict(FOOT, fountain=(3, 3), stall=(3, 2), lamp=(1, 1), impossible_tower=(3, 3), last_gate=(5, 1), clockface=(5, 1),
                 minhapi_statue=(3, 2), palisade=(1, 1), pylon=(2, 1), star_arch=(1, 1))
# lands a gate in the capital leads to, once they have been reached by boat
GATES = [("asterra", "ast_clearwater", "#8aa0ff"), ("thalmar", "thl_undertow", "#30c8b8"),
         ("vezzhar", "vez_strand", "#e8404a"), ("axiom", "axi_landing", "#50f0d0")]
BANK_REACH = 34  # no training ground is further than this from a bank
PRICES = [("hunter_cape", 25), ("hunter_head", 35), ("hunter_legs", 50), ("hunter_body", 70), ("sunken_casket", 6)]

def grow_rewards(g):
    O, M, N, I, item, station, person, recipe, HELLO, TOPICS, SHOPS, SHOP_LINE = (g[k] for k in
        ("O", "M", "N", "I", "item", "station", "person", "recipe", "HELLO", "TOPICS", "SHOPS", "SHOP_LINE"))
    put, folk = g["put"], g["folk"]
    inside, door = interiors(g)
    world = M["world"]

    # ================================================================ rare finds
    for k, name, color, value, level, xp in [("sapphire", "sapphire", "#3f7fe8", 120, 1, 50), ("emerald", "emerald", "#35d18a", 260, 25, 80),
                                             ("ruby", "ruby", "#e8303a", 520, 40, 120), ("diamond", "diamond", "#e8f8ff", 1100, 55, 180)]:
        item(f"uncut_{k}", f"Uncut {name}", "shard", color, value)
        item(f"cut_{k}", f"Cut {name}", "ring", color, int(value * 1.8))
        recipe("workbench", f"Cut {name}", "crafting", level, xp, {f"uncut_{k}": 1}, f"cut_{k}")
    item("bird_nest", "Bird's nest", "herb", "#a8864a", 80,
         open=[["feather", 30, 15, 45], ["copper_coin", 30, 80, 300], ["moonwort", 15, 1, 3], ["uncut_sapphire", 14, 1, 1], ["uncut_ruby", 3, 1, 1]])
    item("seed_pouch", "Old seed pouch", "herb", "#7a9a4a", 80,
         open=[["river_herb", 30, 3, 8], ["wheat", 30, 3, 8], ["moonwort", 20, 1, 4], ["starbloom", 10, 1, 2], ["copper_coin", 10, 150, 400]])
    item("sunken_casket", "Sunken casket", "scroll", "#c8a040", 200,
         open=[["copper_coin", 40, 200, 1200], ["uncut_sapphire", 22, 1, 1], ["uncut_emerald", 14, 1, 1], ["uncut_ruby", 8, 1, 1],
               ["uncut_diamond", 3, 1, 1], ["relic", 8, 1, 1], ["mithralite_bar", 5, 1, 3]])

    # ================================================================ guilds
    def guild(mid, name, skill, at_region, floor, wall, sky, seed, color):
        m = inside(mid, name, [40, 40], [(5, 6, 30, 28)], [], floor, wall, sky, "crate", seed)
        m.update(relief=[0.0, "grass" if skill == "woodcutting" else "cobble", "meadow" if skill == "woodcutting" else "rubble"])
        put(m, "bank", [(18, 31), (20, 31)])
        return m
    delve = guild("delvers_guild", "The Delvers' Guild", "mining", "downs", ["#7a6e62", "#706458", "#84786c"], "#6a5e52", "#14100c", 801, "#c8a060")
    for i, tid in enumerate(["mithralite", "adamantine", "emeraldsteel", "sapphiresteel"]):
        put(delve, f"{tid}_rock", [(8 + i * 7 + d, 10) for d in (0, 2)] + [(8 + i * 7, 13)])
    put(delve, "furnace", [(9, 30), (12, 30)]); put(delve, "anvil", [(28, 30), (31, 30)])
    angle = guild("anglers_guild", "The Anglers' Guild", "fishing", "marrowfen", ["#5a7a78", "#507070", "#648482"], "#4a6a70", "#061418", 802, "#50b0c8")
    put(angle, "trout_water", [(8 + i * 3, 10) for i in range(8)]); put(angle, "sturgeon_water", [(9 + i * 4, 16) for i in range(6)])
    put(angle, "range", [(9, 30), (12, 30), (28, 30)])
    grove = guild("wood_guild", "The Woodwrights' Grove", "woodcutting", "eastwold", ["#5a8a48", "#508040", "#649450"], "#4a5a30", "#a8d0e8", 803, "#6a9a3a")
    for x in range(8, 33, 4):
        put(grove, "yew_tree", [(x, 10)]); put(grove, "ironwood_tree", [(x, 15)]); put(grove, "sunwood_tree", [(x, 20)])
    put(grove, "workbench", [(9, 30), (12, 30)])

    # ----------------------------------------------- where things can stand
    solid, near_things = set(), set()
    for x, y, w, h in world["water"] + world["walls"]:
        solid |= _strip(x, y, w, h)
    paved = set()
    for x, y, w, h in world["paths"]:
        paved |= _strip(x, y, w, h)
    solid -= paved
    for kind, x, y in world["structures"]:
        w, h = FOOTPRINT.get(kind, (5, 5))
        solid |= _strip(x - (w - 1) // 2, y - (h - 1) // 2, w, h)
    for _, x, y in world["objects"] + world["npcs"]:
        near_things |= _strip(x - 1, y - 1, 3, 3)

    def settle(kind, want, shape=(1, 1), reach=30, on_road=False, accept=None):
        """Puts a thing on the free ground nearest `want`; returns where."""
        w, h = shape
        for r in range(0, reach):
            ring = sorted((want[0] + dx, want[1] + dy) for dx in range(-r, r + 1) for dy in range(-r, r + 1) if max(abs(dx), abs(dy)) == r)
            for x, y in ring:
                tiles = _strip(x - (w - 1) // 2, y - (h - 1) // 2, w, h)
                if not (tiles.isdisjoint(solid) and tiles.isdisjoint(near_things)) or (not on_road and tiles & paved) or (accept and not accept(x, y)):
                    continue
                if kind in N:
                    world["npcs"].append([kind, x, y])
                elif kind in O:
                    world["objects"].append([kind, x, y])
                else:
                    world["structures"].append([kind, x, y])
                    solid.update(tiles)
                near_things.update(_strip(x - (w - 1) // 2 - 1, y - (h - 1) // 2 - 1, w + 2, h + 2))
                return x, y
        raise AssertionError(f"nowhere for {kind} near {want}")

    # ================================================================ guild doors
    for mid, region, skill, key, name, model, color in [
            ("delvers_guild", "downs", "mining", "delve_door", "Door of the Delvers' Guild", "doorway", "#c8a060"),
            ("anglers_guild", "marrowfen", "fishing", "angle_door", "Door of the Anglers' Guild", "doorway", "#50b0c8"),
            ("wood_guild", "eastwold", "woodcutting", "grove_gate", "Gate of the Woodwrights' Grove", "doorway", "#6a9a3a")]:
        a = world["areas"][region]
        sx, sy = a["spawn"]
        def room(x, y):
            return all((x + i, y + j) not in solid and (x + i, y + j) not in near_things for i in (-1, 0, 1) for j in (-1, 0, 1, 2))
        for r in range(4, 30):
            spots = [(sx + dx, sy + dy) for dx in range(-r, r + 1) for dy in range(-r, r + 1) if max(abs(dx), abs(dy)) == r]
            at = next((s for s in sorted(spots) if room(*s) and s not in paved), None)
            if at:
                break
        door("world", at, mid, (19, 33), key, name, model, color)
        O[key]["require"] = {"skill": [skill, 60]}
        near_things.update(_strip(at[0] - 1, at[1] - 1, 3, 4))

    # ================================================================ the capital square
    ox, oy = world["areas"]["aurelheim"]["at"]
    def here(x, y): return (ox + x, oy + y)
    settle("fountain", here(19, 26), (3, 3), on_road=True)
    stalls = [("stall_smith", "Hedda, ironmonger", 9, 28, "Iron for those who won't dig it.",
               ["pickaxe", "hatchet", "tinderbox", "bronze_bar", "iron_bar", "steel_bar", "iron_longsword", "steel_longsword"]),
              ("stall_food", "Osk, victualler", 27, 24, "Hot, mostly.", ["bread", "cooked_trout", "cooked_sturgeon", "healing_draught", "fishing_net"]),
              ("stall_bows", "Wenna, fletcher", 12, 45, "Straight shafts, honest price.", ["arrows", "ash_shortbow", "oak_shortbow", "yew_longbow"]),
              ("stall_runes", "Ambrel, sigil-seller", 27, 45, "Stones that answer, if you can ask.", ["sigil_stone", "resonance_crystal", "pilgrim_scepter"])]
    for key, name, x, y, hello, stock in stalls:
        stock = [s for s in stock if s in I]
        at = settle("stall", here(x, y), (3, 2), on_road=False)
        person(key, name, skin="#c89878", cloth="#8a5a2a" if key == "stall_smith" else "#4a6a7a", hair="#3a2618", apron="#6a4426")
        settle(key, (at[0], at[1] + 2), on_road=True)
        HELLO[key] = hello
        SHOPS[key] = dict(name=name.split(",")[0] + "'s stall", stock=stock)
        SHOP_LINE[key] = "Let me see your wares."
        TOPICS.setdefault(key, []).append(("How is trade?", "Better since the roads opened. Everyone comes through this square sooner or later."))
    for x, y in [(15, 23), (24, 23), (10, 31), (30, 31), (15, 40), (24, 40)]:
        settle("lamp", here(x, y), on_road=True)
    for x, y in [(21, 30), (22, 30)]:
        for dx in range(0, 6):
            at = (ox + x + dx, oy + y)
            if at not in solid and ["bank", *at] not in world["objects"] and not any((e[1], e[2]) == at for e in world["objects"] + world["npcs"]):
                world["objects"].append(["bank", *at])
                near_things.update(_strip(at[0] - 1, at[1] - 1, 3, 3))
                break
    # the gates stand in a row north of the square
    for i, (isle, region, color) in enumerate(GATES):
        a = world["areas"][region]
        name = f"Gate to {isle.capitalize()}"
        station(f"gate_{isle}", name, "portal", color, "Step through", dest="world", arrive=list(a["spawn"]), require={"seen": isle})
        settle(f"gate_{isle}", here(12 + i * 4, 19), on_road=True)

    # paved from the gates to the road, so the square reads as one place
    world["paths"] += [[ox + 10, oy + 18, 17, 4], [ox + 8, oy + 22, 25, 11]]

    # ================================================================ the Huntmaster
    person("huntmaster", "Garran, huntmaster", skin="#a06a48", cloth="#3a5a2a", hair="#8a8478", beard="#8a8478",
           wears={"weapon": "yew_longbow", "cape": "wool_cape"})
    settle("huntmaster", here(31, 28), on_road=True)
    HELLO["huntmaster"] = "There is always something that wants thinning. Take a hunt, finish it, spend what you earn."
    TOPICS.setdefault("huntmaster", []).append(("How do hunts pay?", "Coin and hardiness when the last one falls, and hunt points: more for harder quarry, five times as many on every tenth hunt."))
    item("hunter_head", "Hunter's hood", "hood", "#4a6a2a", 1400, slot="head", kind="cloth", defence=10, accuracy=6, req={"defense": 30})
    item("hunter_body", "Hunter's coat", "body", "#4a6a2a", 2800, slot="body", kind="leather", defence=22, accuracy=8, power=3, req={"defense": 30})
    item("hunter_legs", "Hunter's leggings", "legs", "#3a5422", 2000, slot="legs", kind="leather", defence=14, accuracy=5, power=2, req={"defense": 30})
    item("hunter_cape", "Hunter's cloak", "cape", "#3a5422", 900, slot="cape", defence=7, accuracy=5, power=4, req={})
    # everything hostile that can be got at without a quest, and is not one of a kind
    barred = {o["dest"] for o in O.values() if o.get("require", {}).get("quest") and o.get("dest") != "world"}
    prey = []
    for mid, m in M.items():
        if mid in barred:
            continue
        for kind, x, y in m["npcs"]:
            d = N[kind]
            if d["hostile"] and not d.get("boss") and not d.get("mark") and not d.get("rises") and not d.get("wakes_after") and not d.get("rests_after") \
                    and kind not in [p[0] for p in prey]:
                where = m["name"]
                for a in m.get("areas", {}).values():
                    if a["at"][0] <= x < a["at"][0] + a["size"][0] and a["at"][1] <= y < a["at"][1] + a["size"][1]:
                        where = a["name"]
                        break
                prey.append([kind, d["level"], where])
    N["huntmaster"]["prey"] = sorted(prey, key=lambda p: (p[1], p[0]))

    # ================================================================ a bank within reach
    def work_spots():
        return [(x, y) for k, x, y in world["objects"] if O[k]["kind"] in ("resource", "practice") and not O[k].get("afloat")]
    banks = [(x, y) for k, x, y in world["objects"] if k == "bank"]
    hostile = [(x, y) for k, x, y in world["npcs"] if N[k]["hostile"]]
    far = lambda s: all(max(abs(s[0] - bx), abs(s[1] - by)) > BANK_REACH for bx, by in banks)
    unreached = [s for s in work_spots() if far(s)]
    while unreached:
        best = max(unreached, key=lambda s: (sum(max(abs(s[0] - t[0]), abs(s[1] - t[1])) <= 24 for t in unreached), -s[0], -s[1]))
        group = [t for t in unreached if max(abs(best[0] - t[0]), abs(best[1] - t[1])) <= 24]
        cx, cy = sum(t[0] for t in group) // len(group), sum(t[1] for t in group) // len(group)
        def clear(x, y):
            return (all((x + i, y + j) not in solid for i in (-2, -1, 0, 1, 2) for j in (-2, -1, 0, 1, 2))
                    and all(max(abs(x - a), abs(y - b)) > 9 for a, b in hostile)
                    and min(max(abs(x - a), abs(y - b)) for a, b in group) >= 6)
        try:
            at = settle("bank", (cx, cy), reach=26, accept=clear)
        except AssertionError:
            unreached = [t for t in unreached if t != best]
            continue
        banks.append(at)
        unreached = [s for s in unreached if far(s) and s != best]

def wire_hunts(D):
    """The Huntmaster's own replies, which no quest makes."""
    hello = D["huntmaster"]["nodes"]["hello"]["options"]
    bye = hello.pop()
    D["huntmaster"]["nodes"]["rewards"] = dict(text="Points well earned are points well spent.", options=[
        dict(text=f"{name} ({cost} points)", do=[["redeem", key, cost]], goto="rewards") for key, cost in PRICES
        for name in [{"hunter_cape": "Hunter's cloak", "hunter_head": "Hunter's hood", "hunter_legs": "Hunter's leggings",
                      "hunter_body": "Hunter's coat", "sunken_casket": "A sunken casket"}[key]]]
        + [dict(text="Something else.", goto="hello"), dict(text="Farewell.")])
    hello[:0] = [dict(text="Give me a hunt.", do=[["hunt"]]), dict(text="Call off this hunt (2 points).", do=[["hunt_drop"]]),
                 dict(text="Spend my hunt points.", goto="rewards")]
    hello.append(bye)
