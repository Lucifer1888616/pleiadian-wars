"""Bank notes: one slip that stands for any number of a thing, so that a load
of goods can be carried to a stall or a buyer in a single space. A banker turns
it back. A note can be sold, traded, dropped or deposited, and nothing else."""

# goods gathered or made in quantity; worn gear, tools and quest things are not noted
GOODS = {"log", "ore", "bar", "fish", "food", "herb", "hide", "bone", "potion", "shard"}


def set_notes(g):
    items = g["I"]
    for key, it in list(items.items()):
        if it["icon"] not in GOODS or any(it.get(k) for k in ("stack", "quest", "tool", "slot")) or key == "burnt_food":
            continue
        items["note_" + key] = dict(name=f"{it['name']} (note)", icon="note", color=it["color"], value=it["value"],
                                    stack=True, note_of=key)
