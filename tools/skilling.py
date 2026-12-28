"""Woodcutting and fishing in the manner of the period: ordinary logs from any
tree, willows and maples to move on to, and fishing spots with a choice of
method that shift about. Called by build_data.py after grind.py."""

def set_skilling(g):
    O, M, N, I, item, recipe, res, SHOPS = (g[k] for k in ("O", "M", "N", "I", "item", "recipe", "res", "SHOPS"))
    world = M["world"]

    # ------------------------------------------------------------- wood
    item("logs", "Logs", "log", "#8a6238", 4)
    item("willow_log", "Willow logs", "log", "#9a9a5a", 18)
    item("maple_log", "Maple logs", "log", "#c07038", 45)
    res("willow_tree", "Willow", "willow", "#7a9a4a", "woodcutting", 30, 68, "willow_log", "Chop down", 20, 0.4, "hatchet", falls=0.12)
    res("maple_tree", "Maple", "maple", "#c8602a", "woodcutting", 45, 100, "maple_log", "Chop down", 30, 0.32, "hatchet", falls=0.14)
    # a standing tree gives more than one log before it comes down
    for k, falls in (("oak_tree", 0.3), ("yew_tree", 0.2), ("ironwood_tree", 0.15), ("sunwood_tree", 0.12)):
        O[k].update(falls=falls, action="Chop down")
    for log, level, xp in [("logs", 1, 40), ("oak_log", 15, 60), ("willow_log", 30, 90), ("maple_log", 45, 135),
                           ("ironwood_log", 50, 160), ("yew_log", 60, 200), ("sunwood_log", 75, 300)]:
        I[log]["fire"] = [level, xp]
    recipe("workbench", "Ash arrows x15", "fletching", 1, 14, {"logs": 1, "feather": 3}, "arrows", 15)
    recipe("workbench", "Willow arrows x30", "fletching", 30, 120, {"willow_log": 1, "feather": 6}, "arrows", 30)
    recipe("workbench", "Maple arrows x40", "fletching", 45, 220, {"maple_log": 1, "feather": 8}, "arrows", 40)
    # Bows from the newer woods. Quick and short-reaching like the oak one, and
    # set so that none beats a bow that asks more of its owner.
    for wood, name, color, value, archery, power, accuracy, fletching, xp in [
            ("willow", "Willow shortbow", "#a8a860", 320, 25, 13, 24, 32, 216),
            ("maple", "Maple shortbow", "#c8803c", 540, 40, 17, 33, 47, 330)]:
        key = f"{wood}_shortbow"
        item(key, name, "bow", color, value, slot="weapon", style="archery", family="shortbow", power=power,
             accuracy=accuracy, speed=3, damage="pierce", two_handed=True, range=6, ammo="arrows", req={"archery": archery})
        recipe("workbench", name, "fletching", fletching, xp, {f"{wood}_log": 3}, key)

    # ------------------------------------------------------------- better tools
    # metal, level to use, level to smith, colour, how much surer each stroke is
    for tid, level, smith, color, edge in [("iron", 6, 12, "#8a8f96", 0.12), ("steel", 16, 22, "#b8c0c8", 0.24),
            ("mithralite", 30, 42, "#7f9ff0", 0.38), ("adamantine", 45, 52, "#5d8a70", 0.52), ("celestial", 65, 82, "#e8e2ff", 0.72)]:
        metal = tid.capitalize()
        for base, noun, icon, skill in [("hatchet", "hatchet", "axe", "woodcutting"), ("pickaxe", "pickaxe", "pickaxe", "mining")]:
            key = f"{tid}_{base}"
            item(key, f"{metal} {noun}", icon, color, int(20 + level * level * 0.8), tool=True, tool_for=base, edge_bonus=edge,
                 use=[skill, level])
            recipe("anvil", f"{metal} {noun}", "smithing", smith, 30 + smith * 4, {f"{tid}_bar": 2}, key)
            if tid in ("iron", "steel"):
                SHOPS["stall_smith"]["stock"].append(key)
    for base in ("hatchet", "pickaxe"):
        I[base]["tool_for"] = base

    # ------------------------------------------------------------- fish and tackle
    for k, name, icon, color, value in [("fishing_rod", "Fishing rod", "rod", "#8a6a3a", 8), ("fly_rod", "Fly fishing rod", "rod", "#3a7a5a", 12),
                                        ("harpoon", "Harpoon", "harpoon", "#8a8f96", 30), ("lobster_pot", "Lobster pot", "pot", "#a8884a", 20)]:
        item(k, name, icon, color, value, tool=True)
    item("fishing_bait", "Fishing bait", "bait", "#a86a4a", 2, stack=True)
    for raw, name, color, value, cook, heal in [("shrimp", "shrimp", "#e89878", 3, 1, 3), ("sardine", "sardine", "#88a8c0", 6, 1, 4),
            ("herring", "herring", "#90b0b0", 10, 5, 5), ("salmon", "salmon", "#e8806a", 40, 25, 9), ("pike", "pike", "#6a8a4a", 34, 20, 8),
            ("lobster", "lobster", "#c83a2a", 90, 40, 12), ("swordfish", "swordfish", "#8a90b8", 140, 45, 14)]:
        item(f"raw_{raw}", f"Raw {name}", "fish", color, value)
        item(f"cooked_{raw}", f"Cooked {name}", "fish", "#d8a060", value * 2, heal=heal)
        recipe("range", f"Cooked {name}", "cooking", cook, 30 + cook * 3, {f"raw_{raw}": 1}, f"cooked_{raw}", burn=True)

    def spot(key, color, methods):
        first = methods[0]
        O[key] = dict(name="Fishing spot", model="spot", color=color, action=first["verb"], kind="resource", skill="fishing",
                      level=min(m["level"] for m in methods), xp=first["catch"][0][2], gives=first["catch"][0][0], respawn=0,
                      chance=first["chance"], tool=first["tool"], methods=methods, roams=True)

    def way(verb, tool, level, chance, catch, bait=""):
        return dict(verb=verb, tool=tool, bait=bait, level=level, chance=chance, catch=catch)

    spot("spot_shallows", "#c8f0ff", [
        way("Net", "fishing_net", 1, 0.55, [["raw_shrimp", 1, 10, 1]]),
        way("Bait", "fishing_rod", 5, 0.45, [["raw_sardine", 5, 20, 6], ["raw_herring", 10, 30, 4]], "fishing_bait")])
    spot("spot_river", "#a8e8d0", [
        way("Lure", "fly_rod", 20, 0.42, [["raw_trout", 20, 50, 6], ["raw_salmon", 30, 70, 4]], "feather"),
        way("Bait", "fishing_rod", 25, 0.38, [["raw_pike", 25, 60, 1]], "fishing_bait")])
    spot("spot_sea", "#e8f8ff", [
        way("Cage", "lobster_pot", 40, 0.34, [["raw_lobster", 40, 90, 1]]),
        way("Harpoon", "harpoon", 35, 0.32, [["raw_tuna", 35, 80, 6], ["raw_swordfish", 50, 100, 4]])])

    # ------------------------------------------------------------- where they are
    tackle = ["fishing_net", "fishing_rod", "fly_rod", "harpoon", "lobster_pot", "fishing_bait", "feather"]
    for seller in ("stall_food", "merchant_tilda"):
        SHOPS[seller]["stock"] += [t for t in tackle if t not in SHOPS[seller]["stock"]]

    water, solid = set(), set()
    for x, y, w, h in world["water"]:
        water |= {(a, b) for a in range(x, x + w) for b in range(y, y + h)}
    for x, y, w, h in world["paths"]:
        water -= {(a, b) for a in range(x, x + w) for b in range(y, y + h)}
    for x, y, w, h in world["walls"]:
        solid |= {(a, b) for a in range(x, x + w) for b in range(y, y + h)}
    for _, x, y in world["structures"]:
        solid |= {(x + i, y + j) for i in range(-4, 5) for j in range(-4, 5)}
    taken = {(e[1], e[2]) for e in world["objects"] + world["npcs"]}
    W, H = world["size"]

    def near(region):
        a = world["areas"][region]
        sx, sy = a["spawn"]
        return sorted(((x, y) for x in range(max(a["at"][0] - 6, 2), min(a["at"][0] + a["size"][0] + 6, W - 2))
                       for y in range(max(a["at"][1] - 6, 2), min(a["at"][1] + a["size"][1] + 6, H - 2))),
                      key=lambda t: (abs(t[0] - sx) + abs(t[1] - sy), t))

    banks = [(x, y) for k, x, y in world["objects"] if k == "bank"]
    def banked(x, y):
        return any(max(abs(x - a), abs(y - b)) <= 32 for a, b in banks)

    def place(region, kind, count, at_water):
        placed = []
        for x, y in near(region):
            if len(placed) == count:
                return
            beside = [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
            if at_water:
                ok = (x, y) in water and any(b not in water and b not in solid and b not in taken for b in beside)
            else:
                ok = (x, y) not in water and (x, y) not in solid and any(n in water for n in ((x + 2, y), (x - 2, y), (x, y + 2), (x, y - 2), (x + 3, y), (x - 3, y), (x, y + 3), (x, y - 3))) \
                    and all((x + i, y + j) not in taken and (x + i, y + j) not in water for i in (-1, 0, 1) for j in (-1, 0, 1))
            if ok and all(abs(x - a) + abs(y - b) >= 3 for a, b in placed) and not any(t in taken for t in [(x, y)] + beside):
                world["objects"].append([kind, x, y])
                taken.add((x, y))
                placed.append((x, y))
        assert placed, f"nowhere for {kind} in {region}"

    for region in ("greenriver", "tide", "ast_clearwater", "thl_undertow", "nefershal"):
        place(region, "spot_shallows", 3, True)
    for region in ("greenriver", "eastwold", "marrowfen", "ast_mere", "thl_reedmarsh", "vez_pits"):
        place(region, "spot_river", 3, True)
    for region in ("ember", "ast_clearwater", "thl_undertow", "vez_strand", "axi_landing"):
        place(region, "spot_sea", 3, True)
    for region in ("greenriver", "marrowfen", "ast_mere", "thl_reedmarsh"):
        place(region, "willow_tree", 4, False)

    def grove(region, kind, count):
        placed = 0
        for x, y in near(region):
            if placed == count:
                return
            if (x, y) not in water and (x, y) not in solid and all((x + i, y + j) not in taken and (x + i, y + j) not in water
                                                                  for i in (-2, -1, 0, 1, 2) for j in (-2, -1, 0, 1, 2)):
                if (x + y) % 3 == 0:
                    world["objects"].append([kind, x, y])
                    taken.add((x, y))
                    placed += 1
    for region in ("eastwold", "ast_silverwood", "vez_ironwood"):
        grove(region, "maple_tree", 6)

    # ------------------------------------------------------------- and a bank near each
    mine = {"spot_shallows", "spot_river", "spot_sea", "willow_tree", "maple_tree"}
    for k, x, y in [o for o in world["objects"] if o[0] in mine and not banked(o[1], o[2])]:
        if banked(x, y):
            continue          # a bank set for its neighbour serves it
        spot_at = next(((a, b) for r in range(6, 24) for a in range(x - r, x + r + 1) for b in range(y - r, y + r + 1)
                        if max(abs(a - x), abs(b - y)) == r and 2 <= a < W - 2 and 2 <= b < H - 2
                        and all((a + i, b + j) not in water and (a + i, b + j) not in solid and (a + i, b + j) not in taken
                                for i in (-1, 0, 1) for j in (-1, 0, 1))), None)
        assert spot_at, f"no room for a bank near {k} at {x},{y}"
        world["objects"].append(["bank", *spot_at])
        taken.add(spot_at)
        banks.append(spot_at)
