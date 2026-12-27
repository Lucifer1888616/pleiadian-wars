"""The capital hub: Aurelheim, with every common service in one square, and the
Book of the Way Home that brings a traveller back to it. New canon, listed in
docs/CANON_REGISTRY.md. Called by build_data.py before the regions are joined."""

REGION = "aurelheim"

def found_hub(g):
    O, M, N, item, station, person, HELLO, TOPICS, SHOPS, SHOP_LINE = (g[k] for k in
        ("O", "M", "N", "item", "station", "person", "HELLO", "TOPICS", "SHOPS", "SHOP_LINE"))
    item("book_of_return", "Book of the Way Home", "book", "#8a2a3a", 0, quest=True, recall=True)
    station("hearthstone", "Hearthstone of Aurelheim", "obelisk", "#e8c050", "Touch", hearth=True)

    m = M[REGION]
    def place(key, x, y):
        """Sets a thing on the free tile nearest (x, y), with room to walk round it."""
        taken = {(e[1], e[2]) for e in m["objects"] + m["npcs"]}
        def free(a, b):
            solid = any(rx <= a < rx + w and ry <= b < ry + h for rx, ry, w, h in m["walls"] + m["water"] + m["paths"])
            near = any(abs(a - sx) <= 3 and abs(b - sy) <= 3 for _, sx, sy in m["structures"])
            clear = all((a + dx, b + dy) not in taken for dx in (-1, 0, 1) for dy in (-1, 0, 1))
            return 2 <= a < m["size"][0] - 2 and 2 <= b < m["size"][1] - 2 and not solid and not near and clear
        spot = min(((a, b) for a in range(m["size"][0]) for b in range(m["size"][1]) if free(a, b)),
                   key=lambda t: (abs(t[0] - x) + abs(t[1] - y), t))
        (m["npcs"] if key in N else m["objects"]).append([key, *spot])

    place("hearthstone", 17, 32)
    # what the square still lacked: the bank, furnace, anvil, range and a trimming bench were here
    for key, x, y in [("workbench", 14, 30), ("loom", 14, 34), ("cauldron", 17, 36), ("altar", 23, 34), ("prayer_altar", 23, 28),
                      ("spring", 20, 34), ("range", 24, 32), ("furnace", 24, 36), ("anvil", 27, 36)]:
        place(key, x, y)
    person("quartermaster_bree", "Bree, quartermaster", skin="#c89878", cloth="#1f6a4a", hair="#7a2418", apron="#6a4426", pouch="#8a5a2a")
    place("quartermaster_bree", 17, 27)
    HELLO["quartermaster_bree"] = "Back again, or here the first time? Either way the kettle is on."
    TOPICS.setdefault("quartermaster_bree", []).extend([
        ("What is this place for?", "Aurelheim is where the roads and the books lead back to. Bank, fire, forge, bench, loom, altar and water, all within a short walk of the hearthstone."),
        ("Tell me about the Book of the Way Home.", "Read it and you stand by the hearthstone, wherever you were. Then it needs ten minutes to gather itself. Stand still while you read. If you lose it, touch the stone.")])
    SHOPS["quartermaster_bree"] = dict(name="The capital stores", stock=["bread", "cooked_sturgeon", "healing_draught", "arrows", "sigil_stone",
        "pickaxe", "hatchet", "fishing_net", "tinderbox", "bronze_shortsword", "traveller_tunic", "traveller_hose"])
    SHOP_LINE["quartermaster_bree"] = "What do you have in stock?"
