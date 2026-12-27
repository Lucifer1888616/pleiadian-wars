"""What a character makes of a thing: the short remark behind "Examine".

Every item, creature, person and scenery object gets one. Named things have
their own line; the rest take the line of their kind. The lines say only what
can be seen, and add nothing to the canon."""

# ------------------------------------------------------------------ items
# by icon; {metal} is the first word of the name, {name} the whole of it
ITEMS = {
    "amulet": "Something worn close to the heart.",
    "arrow": "Straight enough. Point goes forwards.",
    "axe": "A heavy head on a long haft.",
    "bait": "It wriggles less than you feared.",
    "bar": "A bar of {metal}, ready for the anvil.",
    "blade": "{metal}, with an edge worth respecting.",
    "body": "It takes most of the blows meant for you.",
    "bone": "Someone, or something, has finished with these.",
    "book": "Its pages always fall open at the way home.",
    "boots": "For keeping your toes out of harm.",
    "bow": "It creaks a little when drawn.",
    "cape": "It hangs well from the shoulders.",
    "coin": "Money, or what once was.",
    "curve": "A curved blade, quick in the hand.",
    "dagger": "Short, quick and easy to hide.",
    "edging": "A strip of {metal} to finish a piece of armour.",
    "fish": "Fresh from the water, or recently so.",
    "food": "A meal, more or less.",
    "gloves": "Knuckles are worth protecting.",
    "hammer": "Subtlety is not its strength.",
    "harpoon": "For fish that argue back.",
    "helm": "It keeps the inside of your head inside.",
    "herb": "It smells of the field it came from.",
    "hide": "Soft enough to work, tough enough to wear.",
    "hood": "Keeps the rain off and your thoughts in.",
    "legs": "Armour for the legs. Walking is louder now.",
    "log": "Good for a fire, or a fletcher.",
    "net": "Mostly holes, usefully arranged.",
    "ore": "{metal} still locked in its rock.",
    "pickaxe": "Rock gives way to it, eventually.",
    "pot": "Lobsters walk in and cannot think how to leave.",
    "potion": "It tastes of boiled meadow.",
    "ring": "A small circle that means something to someone.",
    "rod": "Patience, on a stick.",
    "scroll": "Sealed, rolled or both.",
    "shard": "It catches light that is not there.",
    "shield": "Hold it between yourself and the problem.",
    "spear": "Keeps trouble at arm's length, and a bit more.",
    "staff": "Old wood that hums when you hold it.",
    "tinderbox": "Flint, steel and a little hope.",
}
ITEM_NAMES = {
    "burnt_food": "That was food once.",
    "healing_draught": "Bitter, warm and good for wounds.",
    "bread": "Yesterday's, but sound.",
    "feather": "Light as anything. Fish are fooled by them.",
}
# ------------------------------------------------------------------ creatures
LOOKS = {
    "administrator": "It regards you as an entry to be corrected.",
    "amphibinoid": "Cold eyes, wet skin and a soldier's posture.",
    "automaton": "It ticks while it thinks.",
    "bat": "All ears and leather.",
    "bear": "Much larger than it looked from over there.",
    "boar": "Tusks first, questions never.",
    "chicken": "It has no opinion about the war.",
    "cow": "It chews and considers you.",
    "crab": "Sideways, and very sure of itself.",
    "crocodile": "Mostly teeth, and patient about it.",
    "crystal": "Light moves slowly inside it.",
    "cultist": "The hood hides less than it means to.",
    "dragon": "Old, vast and not at all forgotten by itself.",
    "drone": "A little engine that watches.",
    "gearhound": "Brass jaws on a spring.",
    "goblin": "Small, green and after your things.",
    "guardian": "It keeps a door that was not meant to be opened.",
    "husk": "Something left when the light was taken out.",
    "human": "Somebody who means you harm.",
    "knight": "Black plate, and no face behind it that you can see.",
    "mantid": "It folds its arms and waits.",
    "pharaoh": "A crown on something that should be at rest.",
    "rat": "Far too big to be reasonable.",
    "scarab": "Its shell clicks as it walks.",
    "sentinel": "It was built to stand here, and does.",
    "seraph": "Wings of metal, and too many of them.",
    "serpent": "It watches without blinking.",
    "sheep": "Woolly and unconcerned.",
    "skeleton": "Nobody told it to lie down.",
    "spider": "Eight legs and no manners.",
    "troll": "Built like a hillside, and about as clever.",
    "wolf": "It circles, looking for the slow one.",
    "wraith": "Cold air where a person should be.",
}
FOLK = {
    "human": "One of the people of these lands.",
    "amphibinoid": "Of the old legions' people, with a story of their own.",
    "machine": "An engine that answers when spoken to.",
    "mantid": "Tall, still and very old.",
    "minhapi": "You find it hard to look, and harder to look away.",
    "pleiadian": "Far from home, and bearing it well.",
}
PEOPLE = {
    "Elder Maren": "Greenriver's elder. Not much gets past Maren.",
    "Bram the smith": "Arms like anvils. Smells of the forge.",
    "Tilda the merchant": "She has one of most things, at a price.",
    "Moshe Reed": "A writer, by the ink on those fingers.",
    "Prophet of Min-Hapi": "Speaks quietly, and people lean in to hear.",
    "Sir Jacob": "A knight who stands as if expecting to be needed.",
    "King of the Emerald Crown": "Green and gold, and a crown that looks heavy.",
    "Master Sean": "A teacher first, whatever else.",
    "King of the Sapphire Crown": "Blue and silver, and a long, considering look.",
    "Captain Aldric": "A soldier who has not slept enough.",
    "Scholar Nefret": "Ink, dust and questions.",
    "Garran, huntmaster": "Reads tracks the way others read letters.",
    "Hedda, ironmonger": "Sells the iron, and knows what it is worth.",
    "Osk, victualler": "Keeps half the city fed.",
    "Wenna, fletcher": "Feathers in her hair, not all on purpose.",
    "Oriel, the trimmer": "Has never met a plain edge worth leaving.",
}
# ------------------------------------------------------------------ scenery
OBJECTS = {
    "altar": "A place to set something down and be thankful.",
    "anvil": "Scarred by a great many hammers.",
    "beam": "Narrower than you would like.",
    "bench": "A sturdy place to work.",
    "cage": "Built to hold something that did not wish to be held.",
    "cauldron": "Something simmered here for a long time.",
    "cave_exit": "Daylight is that way.",
    "cave_mouth": "Cool air breathes out of it.",
    "chest": "Lids were made to be lifted.",
    "crop": "Nearly ready for gathering.",
    "crystal": "It rings faintly if you stand close.",
    "deer": "Fresh hoof prints lead away.",
    "den": "Something lives near here.",
    "doorway": "A door. It has seen people come and go.",
    "face": "It seems to face you wherever you stand.",
    "faith_shrine": "Candles here are never left to go out.",
    "furnace": "Hot enough to make metal change its mind.",
    "herb": "Useful, if you know what to do with it.",
    "lectern": "A book lies open, waiting for a reader.",
    "loom": "A half-finished cloth waits on it.",
    "maple": "Its leaves are turning already.",
    "mooring": "Somewhere to tie a boat.",
    "oak": "A fine old tree with a broad crown.",
    "obelisk": "Words were cut here to outlast whoever cut them.",
    "offering": "What is left here is not asked back.",
    "pool": "Something moves under the surface.",
    "portal": "The far side looks a long way off, and near.",
    "prayer": "Knees have worn the ground smooth.",
    "range": "It has cooked and burnt many a fish.",
    "rift": "The air is thin and bright here.",
    "rock": "There is metal in it.",
    "ruin": "Someone built here, long ago.",
    "shoal": "The water boils with fins.",
    "shrine_compassion": "It asks you to think of another.",
    "shrine_courage": "It asks you to stand.",
    "shrine_discernment": "It asks you to look twice.",
    "shrine_liberation": "It asks you to let go.",
    "shrine_regeneration": "It asks you to begin again.",
    "shrine_sovereignty": "It asks who rules you.",
    "shrine_wisdom": "It asks you to listen.",
    "site": "Fallen stones that once stood for something.",
    "spot": "Rings spread on the water where fish rise.",
    "spring": "Clear water, welling up of its own accord.",
    "trimming": "Scraps of braid and fine wire litter it.",
    "vault": "What you leave here will be here.",
    "waypost": "It marks a way on.",
    "willow": "It trails its fingers in the water.",
    "wreck": "The sea is not done with it.",
    "yew": "Dark, slow-grown and very hard.",
}


def set_examine(g):
    for key, it in g["I"].items():
        line = ITEM_NAMES.get(key) or ITEMS[it["icon"]]
        it["examine"] = line.format(metal=it["name"].split()[0], name=it["name"])
    for npc in g["N"].values():
        lines = LOOKS if npc.get("hostile") else FOLK
        line = PEOPLE.get(npc["name"]) or lines[npc["look"]]
        if npc.get("boss") and npc["name"] not in PEOPLE:
            line = "This one is no ordinary foe. " + line
        npc["examine"] = line
    for obj in g["O"].values():
        obj["examine"] = OBJECTS[obj["model"]]
