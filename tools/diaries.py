"""Achievement diaries: a short list of things worth doing in each land, ticked
off from what a character has really done, with a cloak for the whole list. New
canon, listed in docs/CANON_REGISTRY.md. Called by build_data.py after clues.py.

A task is [what to do, kind, ...]: level skill n, quest id, mark name, slew
creature, or trails/hunts n. src/core/diary.gd reads them."""

DIARIES = [
    ("amenthara", "Amenthara", "#2f8a4a", 1, [
        ["Meet the stranger at Greenriver.", "quest", "stranger"],
        ["Own a boat.", "mark", "boat"],
        ["Reach Mining 20.", "level", "mining", 20],
        ["Reach Cooking 20.", "level", "cooking", 20],
        ["Finish the trimming lessons.", "quest", "trim_lessons"],
        ["Finish three of Garran's hunts.", "hunts", 3],
        ["Defeat the Black Knight of the Marches.", "slew", "black_knight"],
    ]),
    ("isles", "The Four Isles", "#2aa0b8", 2, [
        ["Keep the supper on the Isle of Tides.", "quest", "tide_rite"],
        ["Light the lamps of Lantern Isle.", "quest", "lantern_rite"],
        ["Mend with the menders of Emberholm.", "quest", "ember_rite"],
        ["Sight along the Reading Stones.", "quest", "oru_rite"],
        ["Reach Sailing 30.", "level", "sailing", 30],
        ["Finish a treasure trail.", "trails", 1],
    ]),
    ("asterra", "Asterra", "#8aa0ff", 3, [
        ["Set foot on Asterra.", "mark", "seen:asterra"],
        ["Report to the queen of Caer Astra.", "quest", "ast_landfall"],
        ["Bring in Elsbet's wheat.", "quest", "ast_harvest"],
        ["Bring down the Old Antler.", "slew", "old_antler"],
        ["End the Glass Queen.", "slew", "glass_queen"],
        ["Reach Woodcutting 50.", "level", "woodcutting", 50],
    ]),
    ("thalmar", "Thalmar", "#30c8b8", 4, [
        ["Set foot on Thalmar.", "mark", "seen:thalmar"],
        ["Carry the manifest to Kharzum.", "quest", "thl_landfall"],
        ["Kill Grath, the Mud Tyrant.", "slew", "mud_tyrant"],
        ["Break the Forge Warden.", "slew", "forge_warden"],
        ["Reach Fishing 60.", "level", "fishing", 60],
        ["Finish fifteen hunts.", "hunts", 15],
    ]),
    ("vezzhar", "Vezzhar", "#c8303a", 5, [
        ["Set foot on Vezzhar.", "mark", "seen:vezzhar"],
        ["Present yourself to Warden Ozh.", "quest", "vez_landfall"],
        ["Kill the Mother of Pits.", "slew", "pit_mother"],
        ["Silence the Red Hierarch.", "slew", "red_hierarch"],
        ["Reach Smithing 60.", "level", "smithing", 60],
        ["Finish five treasure trails.", "trails", 5],
    ]),
    ("axiom", "Axiom", "#50f0d0", 6, [
        ["Set foot on Axiom.", "mark", "seen:axiom"],
        ["Be logged at the Cathedral of Machines.", "quest", "axi_landfall"],
        ["Bring down the Scrap Colossus.", "slew", "scrap_colossus"],
        ["Stop the Cantor Prime.", "slew", "cantor_prime"],
        ["Reach Crafting 60.", "level", "crafting", 60],
        ["Unseat the Occupant of the Null Throne.", "slew", "null_throne"],
    ]),
]

def keep_diaries(g):
    item, Q, N, out = g["item"], g["Q"], g["N"], g["DIARY"]
    for key, name, color, rank, tasks in DIARIES:
        for task in tasks:
            if task[1] == "quest":
                assert task[2] in Q, task
            if task[1] == "slew":
                assert N[task[2]].get("boss"), task
        cloak = f"diary_cloak_{key}"
        item(cloak, "Cloak of " + name.replace("The ", "the "), "cape", color, 500 * rank, slot="cape", kind="cloth", req={},
             defence=4 + rank, accuracy=1 + rank // 2, power=rank // 2, devotion_bonus=1 + rank // 3, quest=True)
        out[key] = dict(name=name, tasks=tasks, cloak=cloak, coins=1000 * rank * rank, rank=rank)
