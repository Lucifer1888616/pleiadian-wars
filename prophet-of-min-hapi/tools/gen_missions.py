#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Writes data/missions/*.json and data/campaign.json.

Level layouts live here so they stay compact. Floor 0 is the ground, 1 the upper walk.
Story text in this file is new game fiction: CC BY-SA 4.0 (see docs/CANON.md).
"""
import json
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data")


def doors(*spec):
    return [{"x": x, "floor": f, "type": t} for x, f, t in spec]


def E(kind, floor, *xs):
    return [[x, floor, kind] for x in xs]


M = {}

M[1] = dict(
    title="THE PROPHET'S COMMISSION", place="TEMPLE OF THE SEVEN ARMS", theme="temple", character="moshe",
    length=2560,
    ledges=[[250, 700], [860, 1330], [1480, 2020], [2256, 2344], [2456, 2544]],
    doors=doors((180, 0, "plain"), (320, 1, "ammo"), (540, 0, "plain"), (640, 1, "plain"), (790, 0, "rifle"),
                (980, 0, "plain"), (1060, 1, "health"), (1270, 1, "plain"), (1400, 0, "ammo"),
                (1560, 0, "plain"), (1700, 1, "dual"), (1960, 1, "hidden"), (2120, 0, "health"),
                (2200, 0, "ammo")),
    crates=[[430, 0], [1120, 0], [1180, 1], [1640, 0], [1850, 0], [2280, 0], [2520, 0]],
    captives=[[660, 0], [1300, 1], [1900, 0]],
    terminals=[[1220, 1], [1980, 0]],
    require={"terminals": 2},
    pickups=[[470, 1, "ankh"], [900, 1, "energy"], [1760, 0, "ammo"]],
    enemies=E("legionnaire", 0, 360, 580, 880, 1180, 1520, 1760, 2060) + E("legionnaire", 1, 560, 1150, 1600, 1860)
            + E("acolyte", 0, 740, 1330, 1900) + E("acolyte", 1, 1720) + E("trooper", 0, 1460, 2140)
            + E("drone", 0, 1040, 1680),
    spawners=[{"door": 5, "type": "legionnaire", "count": 2, "every": 5},
              {"door": 9, "type": "acolyte", "count": 2, "every": 4}],
    checkpoints=[820, 1440, 2060],
    defense=[["legionnaire", "legionnaire", "legionnaire", "legionnaire"],
             ["acolyte", "legionnaire", "acolyte", "drone", "legionnaire"],
             ["trooper", "acolyte", "legionnaire", "drone", "trooper"]],
    boss={"kind": "commander", "name": "IMPERIAL INFILTRATION COMMANDER", "short": "COMMANDER", "hp": 46},
    optional=["FREE ALL THREE TEMPLE ATTENDANTS", "FIND THE SACRED CACHE", "FINISH WITHOUT A CONTINUE"],
    briefing=[
        ["minhapi", "Moshe. Come to the river of my court. Before I ask anything of you, hear what I have seen."],
        ["minhapi", "The priests of the Black Cube, renegade Mantid Architects and the machines of Saturn have made a covenant."],
        ["minhapi", "They call it Project PERPETUUM: worlds folded within worlds, where the living are born, made to forget, and set to war again."],
        ["minhapi", "Its governor is NEKHAR-6, grown from the sovereign pattern of Samael. It does not merely rule. It cannot imagine that anyone should leave."],
        ["moshe", "What would you have me do, O Min-Hapi?"],
        ["minhapi", "Not rule. Not conquer. Open what has been closed. But first..."],
        ["commander", "Sanctuary breach confirmed. Silence the prophet before the oath is spoken."],
        ["moshe", "Attendants, take cover. I will raise the temple wards and hold the altar."],
    ],
    outro=[
        ["commander", "You defend... a goddess who will not even command you..."],
        ["moshe", "That is why I defend her."],
        ["minhapi", "Moshe Reed, you have guarded my house without seeking to own it. Kneel by the water."],
        ["minhapi", "I name you my prophet and servant: an office to be carried, not a crown to be worn."],
        ["minhapi", "Gather those who will come freely. Seven arms I have; let your resistance be a sevenfold current."],
        ["moshe", "I accept. Not by compulsion, but in devotion."],
    ])

M[2] = dict(
    title="KNIGHT OF THE EMERALD SANCTUARY", place="OUTER TEMPLE DISTRICTS", theme="districts", character="jacob",
    length=2400,
    ledges=[[220, 560], [700, 1080], [1240, 1760], [2096, 2184], [2296, 2384]],
    doors=doors((150, 0, "plain"), (300, 1, "rifle"), (520, 0, "plain"), (760, 1, "plain"), (940, 0, "health"),
                (1010, 1, "plain"), (1160, 0, "rifle"), (1500, 0, "plain"), (1700, 1, "hidden"),
                (1860, 0, "health"), (2040, 0, "rifle")),
    crates=[[400, 0], [620, 0], [880, 1], [1340, 0], [1440, 1], [1980, 0]],
    captives=[[480, 1], [820, 0], [1040, 1], [1600, 0], [1680, 1]],
    captive_name="CITIZEN", captive_short="CITIZENS",
    terminals=[[1100, 0], [1920, 0]], terminal_name="DEFENSE GRID ONLINE", terminal_short="GRIDS",
    require={"terminals": 2, "captives": 4},
    gate_text="CONFRONT THE SIEGE CAPTAIN",
    enemies=E("legionnaire", 0, 330, 560, 720, 1200, 1400, 1780) + E("legionnaire", 1, 420, 900, 1560)
            + E("trooper", 0, 660, 1020, 1520, 1860) + E("trooper", 1, 1320) + E("acolyte", 0, 960, 1660)
            + E("drone", 0, 800, 1360, 2000),
    spawners=[{"door": 7, "type": "legionnaire", "count": 3, "every": 4}],
    checkpoints=[640, 1240, 1900],
    boss={"kind": "siege", "name": "OBSIDIAN SIEGE CAPTAIN", "short": "CAPTAIN", "hp": 60},
    optional=["SAVE ALL FIVE CITIZENS", "FIND THE SACRED CACHE", "FINISH WITHOUT A CONTINUE"],
    briefing=[
        ["minhapi", "Sir Jacob. The Martians have landed in the outer districts. My people are there."],
        ["jacob", "Then that is where my shield belongs."],
        ["minhapi", "Bring them out. Wake the defense grids. A sanctuary is its people before it is its stones."],
    ],
    outro=[
        ["jacob", "The districts are held. No one is left kneeling to the invader."],
        ["minhapi", "Nor need they kneel to you, my knight. That you know it is why you carry my Ankh."],
    ])

M[3] = dict(
    title="MASTER OF THE HIDDEN CURRENT", place="SUBTERRANEAN SACRED ARCHIVES", theme="archives",
    character="sean", length=2400,
    ledges=[[200, 640], [760, 1200], [1320, 1800], [1880, 2000], [2096, 2184], [2296, 2384]],
    doors=doors((140, 0, "plain"), (280, 1, "ammo"), (560, 0, "plain"), (900, 1, "hidden"), (980, 0, "ammo"),
                (1180, 0, "plain"), (1420, 1, "health"), (1640, 0, "plain"), (1760, 1, "hidden"),
                (2040, 0, "ammo")),
    crates=[[360, 0], [700, 0], [1100, 1], [1500, 0], [1960, 0]],
    relics=[[600, 1], [1140, 1], [1560, 0], [1940, 1]],
    relic_name="SACRED RECORD", relic_short="RECORDS",
    terminals=[[2000, 0]], terminal_name="GATEWAY SEALED", terminal_short="GATEWAY",
    require={"relics": 4, "terminals": 1},
    gate_text="TRACE THE HUNTER",
    enemies=E("mantid", 0, 420, 760, 1240, 1700) + E("mantid", 1, 500, 1000, 1660)
            + E("drone", 0, 620, 880, 1340, 1500, 1820) + E("legionnaire", 0, 1060, 1900)
            + E("legionnaire", 1, 820, 1500) + E("trooper", 0, 1580),
    spawners=[{"door": 5, "type": "mantid", "count": 2, "every": 5}],
    checkpoints=[660, 1220, 1860],
    boss={"kind": "hunter", "name": "MANTID DIMENSIONAL HUNTER", "short": "HUNTER", "hp": 40},
    optional=["FIND BOTH SACRED CACHES", "FINISH WITHOUT A CONTINUE"],
    briefing=[
        ["minhapi", "Master Sean. A door has opened beneath my archive that no one here has built."],
        ["sean", "A door built from outside still has to agree with the walls it enters. I will find the disagreement."],
        ["minhapi", "Recover what was taken, and close it. Do not burn what you can merely return."],
    ],
    outro=[
        ["sean", "Gateway sealed. The hunter carried coordinates: an orbital station of the Emerald Realm."],
        ["minhapi", "Then three must go together. Knowledge alone will not hold that station."],
    ])

M[4] = dict(
    title="THE THREE DISCIPLES", place="EMERALD REALM ORBITAL STATION", theme="station", character="moshe",
    length=2560,
    ledges=[[240, 720], [880, 1400], [1540, 2100], [2256, 2344], [2456, 2544]],
    doors=doors((170, 0, "plain"), (340, 1, "dual"), (600, 0, "ammo"), (940, 1, "plain"), (1100, 0, "rifle"),
                (1460, 0, "health"), (1620, 1, "plain"), (1780, 0, "plain"), (2040, 1, "hidden"),
                (2180, 0, "health"), (2224, 0, "rifle")),
    crates=[[440, 0], [800, 0], [1040, 1], [1360, 0], [1900, 1], [2000, 0]],
    captives=[[700, 1], [1380, 0], [1980, 1]], captive_name="TECHNICIAN", captive_short="CREW",
    terminals=[[660, 1], [1320, 1], [2080, 0]], terminal_name="VAULT LOCKED", terminal_short="VAULTS",
    require={"terminals": 3},
    gate_text="HOLD THE DOCKING BAY",
    enemies=E("legionnaire", 0, 380, 620, 920, 1240, 1700, 2120) + E("legionnaire", 1, 560, 1200, 1860)
            + E("trooper", 0, 840, 1540, 1980) + E("trooper", 1, 1700) + E("acolyte", 0, 1140, 1820)
            + E("acolyte", 1, 1000) + E("drone", 0, 500, 1060, 1440, 1620, 2160),
    spawners=[{"door": 3, "type": "legionnaire", "count": 2, "every": 5},
              {"door": 7, "type": "trooper", "count": 2, "every": 6}],
    checkpoints=[840, 1480, 2100],
    boss={"kind": "walker", "name": "IMPERIAL ASSAULT WALKER", "short": "WALKER", "hp": 80},
    optional=["SAVE THE STATION CREW", "FIND THE SACRED CACHE", "FINISH WITHOUT A CONTINUE"],
    briefing=[
        ["minhapi", "The Empire has come for the resonance engines. What heals a memory can also rewrite one."],
        ["moshe", "Jacob holds the line, Sean reads the locks, and I will go where they point."],
        ["jacob", "Together, then."],
        ["sean", "Seal all three vaults before their walker breaches the bay."],
    ],
    outro=[
        ["sean", "The engines are safe. The walker's memory names a Commonwealth frontier post."],
        ["moshe", "Then it is time the Commonwealth heard from us."],
    ])

M[5] = dict(
    title="OPERATION SEVENFOLD", place="PLEIADIAN FRONTIER INSTALLATION", theme="frontier", character="moshe",
    length=2560,
    ledges=[[220, 640], [780, 1260], [1400, 1620], [1700, 2120], [2256, 2344], [2456, 2544]],
    doors=doors((160, 0, "plain"), (300, 1, "ammo"), (520, 0, "plain"), (860, 1, "health"), (1000, 0, "dual"),
                (1300, 0, "plain"), (1500, 1, "rifle"), (1760, 0, "plain"), (2060, 1, "hidden"),
                (2200, 0, "health")),
    crates=[[420, 0], [720, 0], [940, 1], [1200, 0], [1660, 0], [1900, 1]],
    captives=[[600, 1], [1580, 1]], captive_name="ENVOY", captive_short="ENVOYS",
    relics=[[1180, 1], [1660, 0], [2000, 1]], relic_name="INTELLIGENCE CORE", relic_short="CORES",
    require={"relics": 3},
    gate_text="INTERCEPT THE CONSTRUCT",
    enemies=E("drone", 0, 400, 660, 940, 1120, 1480, 1860, 2100) + E("legionnaire", 0, 560, 1080, 1440, 1980)
            + E("legionnaire", 1, 480, 1100, 1800) + E("mantid", 0, 860, 1720) + E("trooper", 0, 1340, 2040)
            + E("acolyte", 1, 920, 2040),
    spawners=[{"door": 5, "type": "drone", "count": 3, "every": 4},
              {"door": 7, "type": "legionnaire", "count": 2, "every": 5}],
    checkpoints=[740, 1360, 2080],
    boss={"kind": "construct", "name": "SATURNIAN RECONNAISSANCE CONSTRUCT", "short": "CONSTRUCT", "hp": 48},
    optional=["ESCORT BOTH ENVOYS TO SAFETY", "FIND THE SACRED CACHE", "FINISH WITHOUT A CONTINUE"],
    briefing=[
        ["minhapi", "Speak with the Commonwealth as allies speak: openly, and asking no one to worship."],
        ["moshe", "We will offer what we know and ask for what they know of PERPETUUM."],
        ["sean", "Saturnian scouts are already inside their relay. Three intelligence cores are exposed."],
        ["jacob", "Then we reach them first."],
    ],
    outro=[
        ["moshe", "The cores agree: the incarnation machinery is supplied through Orion, and built beneath Mars."],
        ["jacob", "And the Commonwealth?"],
        ["moshe", "They will stand with us. The Sevenfold Resistance begins today."],
        ["minhapi", "Then go, my three. Let the waters find a way."],
    ])

CAMPAIGN = [
    ("THE CALL OF THE PROPHET", ["THE PROPHET'S COMMISSION", "KNIGHT OF THE EMERALD SANCTUARY",
     "MASTER OF THE HIDDEN CURRENT", "THE THREE DISCIPLES", "OPERATION SEVENFOLD"]),
    ("SHADOWS OF MARS", ["THE ORION CONNECTION", "PRISONERS OF PHOBOS", "THE CRIMSON FOUNDRY",
     "THE CATHEDRAL OF SIX FACES", "ESCAPE FROM THE RED PLANET"]),
    ("THE ARCHITECTS OF CAPTIVITY", ["THE SUNLESS WORLD", "THE LABORATORY OF BORROWED BODIES",
     "THE FALSE EMERALD REALM", "THE FOREST OF REPEATING LIVES", "THE PALE CITADEL"]),
    ("THE MACHINE DOMINION", ["THE RINGS OF SATURN", "TITAN'S IRON CITY", "THE MEMORY FOUNDRY",
     "THE CAPTURED PROPHET", "THE PROPHET UNBOUND"]),
    ("THE WAR OF ARTIFICIAL WORLDS", ["THE TERRAN ENCLOSURE", "THE TEMPLE OF THE FALSE GODDESS",
     "THE HEAVEN OF OBEDIENCE", "THE INFINITE BATTLEFIELD", "THE SIEGE OF THE SEVEN ARMS"]),
    ("THE PROPHET'S FINAL COMMISSION", ["THE BLESSING OF MIN-HAPI", "FORTRESS BEYOND THE CUBE",
     "THE THREEFOLD ASSAULT", "THE GOD OF PERPETUITY", "THE OPEN CURRENT"]),
]


def main():
    os.makedirs(f"{ROOT}/missions", exist_ok=True)
    for n, m in M.items():
        m.update(id=n, music="mission")
        with open(f"{ROOT}/missions/m{n:02d}.json", "w") as f:
            json.dump(m, f, indent=1)
    camp, n = [], 1
    for act, titles in CAMPAIGN:
        camp.append({"act": act, "missions": [{"id": n + i, "title": t} for i, t in enumerate(titles)]})
        n += len(titles)
    with open(f"{ROOT}/campaign.json", "w") as f:
        json.dump(camp, f, indent=1)


if __name__ == "__main__":
    main()
