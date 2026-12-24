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

def H(kind, floor, x, on=1.2, off=1.8, phase=0.0, link=-1):
    return {"type": kind, "floor": floor, "x": x, "on": on, "off": off, "phase": phase, "link": link}


M[6] = dict(
    title="THE ORION CONNECTION", place="BLACK MARKET OF THE FLOATING CITY", theme="orion", character="sean",
    length=2720,
    ledges=[[160, 420], [520, 760], [860, 1100], [1200, 1440], [1540, 1900], [2000, 2240], [2416, 2504], [2616, 2704]],
    doors=doors((120, 0, "plain"), (240, 1, "ammo"), (480, 0, "plain"), (640, 1, "plain"), (820, 0, "dual"),
                (980, 1, "health"), (1140, 0, "plain"), (1320, 1, "hidden"), (1500, 0, "ammo"),
                (1700, 1, "plain"), (1940, 0, "rifle"), (2120, 1, "ammo"), (2320, 0, "health")),
    crates=[[360, 0], [700, 1], [1040, 0], [1380, 0], [1780, 0], [2180, 0], [2460, 0]],
    relics=[[340, 1], [920, 1], [1600, 0], [2200, 1]], relic_name="TRANSACTION RECORD", relic_short="RECORDS",
    require={"relics": 4}, gate_text="CORNER VARKON REX",
    enemies=E("mercenary", 0, 420, 720, 1080, 1460, 1840, 2240) + E("mercenary", 1, 600, 1020, 1640, 2080)
            + E("drone", 0, 560, 1220, 1960) + E("acolyte", 0, 900, 2060) + E("turret", 0, 1280, 1700)
            + E("turret", 1, 1860),
    spawners=[{"door": 6, "type": "mercenary", "count": 2, "every": 5}],
    checkpoints=[760, 1460, 2160],
    boss={"kind": "varkon", "name": "MERCENARY COMMANDER VARKON REX", "short": "VARKON REX", "hp": 46},
    optional=["FIND THE SACRED CACHE", "FINISH WITHOUT A CONTINUE"],
    briefing=[
        ["minhapi", "Someone sells the priesthood its engines. In Orion every sale is written down, even the shameful ones."],
        ["sean", "A syndicate keeps four ledgers. I will borrow them more carefully than they kept them."],
        ["moshe", "Take only what names the captors. We are not here to collect debts."],
    ],
    outro=[
        ["sean", "Every shipment ends at Mars. Prisoners too: they are sent to Phobos first."],
        ["minhapi", "Then before you break a machine, go to the people waiting beside it."],
    ])

M[7] = dict(
    title="PRISONERS OF PHOBOS", place="MARTIAN PRISON COMPLEX", theme="prison", character="moshe",
    length=2720,
    ledges=[[200, 640], [760, 1180], [1300, 1720], [1840, 2280], [2416, 2504], [2616, 2704]],
    doors=doors((140, 0, "plain"), (300, 1, "ammo"), (560, 0, "rifle"), (860, 1, "plain"), (1120, 0, "health"),
                (1400, 1, "dual"), (1620, 0, "ammo"), (1960, 1, "hidden"), (2160, 0, "health"),
                (2360, 0, "rifle")),
    crates=[[480, 0], [940, 1], [1260, 0], [1780, 0], [2440, 0]],
    captives=[[420, 1], [900, 0], [1040, 1], [1500, 1], [2060, 0], [2200, 1]],
    captive_name="PRISONER", captive_short="PRISONERS",
    terminals=[[1160, 1], [2240, 1]], terminal_name="CELL LOCKS OPENED", terminal_short="LOCKS",
    require={"terminals": 2, "captives": 4}, gate_text="FACE THE WARDEN",
    hazards=[H("laser", 0, 700), H("laser", 0, 1340, phase=1.0), H("laser", 0, 1900, link=1),
             H("laser", 0, 2120, phase=0.6, link=1), H("laser", 1, 1000, link=0)],
    enemies=E("guard", 0, 380, 800, 1200, 1560, 2000, 2300) + E("guard", 1, 560, 1100, 1640, 2000)
            + E("turret", 0, 1040, 1740) + E("legionnaire", 0, 620, 1460) + E("trooper", 0, 2080),
    spawners=[{"door": 4, "type": "guard", "count": 2, "every": 6}],
    checkpoints=[740, 1460, 2180],
    boss={"kind": "warden", "name": "WARDEN DRA'KHOR", "short": "WARDEN", "hp": 70},
    optional=["FREE ALL SIX PRISONERS", "FIND THE SACRED CACHE", "FINISH WITHOUT A CONTINUE"],
    briefing=[
        ["minhapi", "On Phobos they hold those who refused: resistance operatives, and Martians who would not kneel."],
        ["jacob", "Martians too? Good. My shield does not ask where a prisoner was born."],
        ["moshe", "The red beams cycle. Wait for them, or cut their power at the lock consoles."],
    ],
    outro=[
        ["moshe", "They are free. A young Legionnaire asked whether he may leave as well."],
        ["minhapi", "What did you tell him?"],
        ["moshe", "That the door was open, and the choosing was his."],
    ])

M[8] = dict(
    title="THE CRIMSON FOUNDRY", place="BENEATH OLYMPUS MONS", theme="foundry", character="jacob",
    length=2720,
    ledges=[[260, 540], [680, 960], [1100, 1380], [1520, 1800], [1940, 2220], [2416, 2504], [2616, 2704]],
    doors=doors((150, 0, "plain"), (380, 1, "rifle"), (600, 0, "health"), (820, 1, "plain"), (1020, 0, "rifle"),
                (1240, 1, "health"), (1460, 0, "ammo"), (1660, 1, "hidden"), (1880, 0, "rifle"),
                (2080, 1, "plain"), (2320, 0, "health")),
    crates=[[300, 0], [760, 0], [1180, 0], [1580, 1], [2000, 0], [2460, 0]],
    terminals=[[900, 1], [1300, 1], [1760, 1], [2180, 1]], terminal_name="VESSEL ENGINE HALTED",
    terminal_short="ENGINES",
    require={"terminals": 4}, gate_text="BREAK THE FORGE GUARD",
    hazards=[H("vent", 0, 460, 1.0, 1.8), H("vent", 0, 700, 1.0, 1.8, 0.9), H("vent", 0, 940, 1.0, 1.8),
             H("vent", 0, 1340, 1.0, 1.6), H("vent", 0, 1380, 1.0, 1.6, 0.8), H("vent", 1, 1580, 1.0, 2.0),
             H("vent", 0, 1980, 1.2, 1.6), H("vent", 0, 2140, 1.2, 1.6, 1.4)],
    enemies=E("trooper", 0, 520, 1100, 1700, 2260) + E("legionnaire", 0, 340, 820, 1500, 1840, 2080)
            + E("legionnaire", 1, 460, 1180, 2040) + E("drone", 0, 640, 1260, 1620, 2200)
            + E("guard", 1, 880, 1720) + E("turret", 0, 1440, 2360),
    spawners=[{"door": 4, "type": "drone", "count": 2, "every": 5}],
    checkpoints=[780, 1480, 2160],
    boss={"kind": "forge", "name": "OBSIDIAN FORGE GUARDIAN", "short": "GUARDIAN", "hp": 90},
    optional=["FIND THE SACRED CACHE", "FINISH WITHOUT A CONTINUE"],
    briefing=[
        ["minhapi", "Here they forge bodies and pour borrowed lives into them. Silence the four engines."],
        ["jacob", "Silence them, or smash them?"],
        ["minhapi", "Silence. Some vessels are not yet empty."],
    ],
    outro=[
        ["jacob", "The engines are still. The sleepers are breathing, and no one is telling them who they are."],
        ["sean", "The designs were taken to the Cathedral. Ours were among them."],
    ])

M[9] = dict(
    title="THE CATHEDRAL OF SIX FACES", place="TEMPLE OF THE BLACK CUBE", theme="cathedral", character="moshe",
    length=2880,
    ledges=[[180, 480], [580, 1000], [1120, 1420], [1560, 2060], [2180, 2440], [2576, 2664], [2776, 2864]],
    doors=doors((130, 0, "plain"), (260, 1, "dual"), (540, 0, "plain"), (720, 1, "health"), (900, 0, "rifle"),
                (1200, 1, "ammo"), (1480, 0, "health"), (1720, 1, "plain"), (1900, 0, "hidden"),
                (2100, 0, "ammo"), (2300, 1, "rifle"), (2500, 0, "health")),
    crates=[[400, 0], [800, 0], [1340, 0], [1660, 1], [2260, 0], [2620, 0]],
    relics=[[440, 1], [960, 1], [1360, 1], [2000, 1], [2400, 1]], relic_name="SACRED ENGINE", relic_short="ENGINES",
    require={"relics": 5}, gate_text="ENTER THE SANCTUM",
    hazards=[H("laser", 0, 860, 1.2, 1.6), H("vent", 0, 1280, 1.0, 1.8), H("vent", 0, 1760, 1.0, 1.8, 1.2),
             H("laser", 0, 2180, 1.2, 1.6, 0.7)],
    enemies=E("inquisitor", 0, 640, 1180, 1820, 2340) + E("inquisitor", 1, 840, 1900)
            + E("acolyte", 0, 380, 980, 1560, 2060) + E("acolyte", 1, 1260, 2260)
            + E("legionnaire", 0, 500, 1400, 2420) + E("trooper", 0, 1040, 2240) + E("turret", 1, 1960),
    spawners=[{"door": 6, "type": "acolyte", "count": 3, "every": 4}],
    checkpoints=[780, 1540, 2300],
    boss={"kind": "zhakareth", "name": "HIGH INQUISITOR ZHA'KARETH", "short": "INQUISITOR", "hp": 84},
    optional=["FIND THE SACRED CACHE", "FINISH WITHOUT A CONTINUE"],
    briefing=[
        ["minhapi", "Six faces watch you there: Authority, Hierarchy, Conquest, Assimilation, Sacrifice, Perpetuity."],
        ["zhakareth", "Come, little prophet. Every mind that enters is already appointed its place."],
        ["moshe", "Then I will leave mine empty. Recover the five engines."],
    ],
    outro=[
        ["zhakareth", "Without the Covenant... who will preserve them?"],
        ["moshe", "They will preserve one another. Imperfectly, and freely."],
        ["minhapi", "The engines are with you. Now come home, quickly. The sky of Mars is closing."],
    ])

M[10] = dict(
    title="ESCAPE FROM THE RED PLANET", place="MARTIAN ORBITAL RING", theme="ring", character="moshe",
    length=3200, scroll=30.0,
    ledges=[[240, 520], [640, 940], [1080, 1360], [1500, 1800], [1940, 2240], [2380, 2680], [2896, 2984], [3096, 3184]],
    doors=doors((160, 0, "plain"), (360, 1, "rifle"), (720, 0, "health"), (1200, 1, "ammo"), (1640, 0, "dual"),
                (2080, 1, "health"), (2300, 0, "hidden"), (2560, 0, "rifle"), (2780, 0, "health")),
    crates=[[440, 0], [860, 0], [1260, 0], [1700, 1], [2140, 0], [2500, 0]],
    pickups=[[700, 1, "ammo"], [1100, 0, "ankh"], [1760, 1, "energy"], [2460, 1, "ammo"]],
    gate_text="REACH THE EXTRACTION VESSEL",
    hazards=[H("vent", 0, 1000, 0.8, 1.8), H("laser", 0, 1900, 0.8, 1.8, 1.0), H("vent", 0, 2720, 0.8, 1.8, 0.5)],
    enemies=E("legionnaire", 0, 420, 820, 1320, 1760, 2200, 2640) + E("legionnaire", 1, 600, 1180, 1680, 2440)
            + E("drone", 0, 560, 940, 1440, 2020, 2400, 2840) + E("trooper", 0, 1560, 2580)
            + E("mercenary", 1, 880, 2020),
    checkpoints=[900, 1700, 2500],
    boss={"kind": "gunship", "name": "IMPERIAL PURSUIT GUNSHIP", "short": "GUNSHIP", "hp": 76},
    optional=["FIND THE SACRED CACHE", "FINISH WITHOUT A CONTINUE"],
    briefing=[
        ["sean", "The ring is sealing itself section by section. It will not wait for us, and it will not go back."],
        ["jacob", "Engines are on my back. Keep moving."],
        ["moshe", "Forward, all of us. No one is left behind."],
    ],
    outro=[
        ["moshe", "Extraction complete. The technologies are home."],
        ["minhapi", "And the three who carried them. Rest tonight beside the water."],
        ["sean", "The designs bear a Mantid signature. Whoever drew these is not on Mars."],
        ["minhapi", "Then you will seek the Architects. But not tonight."],
    ])

M[11] = dict(
    title="THE SUNLESS WORLD", place="MANTID RESEARCH COLONY", theme="sunless", character="moshe", dark=True,
    length=2720,
    ledges=[[220, 560], [700, 1040], [1180, 1520], [1660, 2000], [2120, 2300], [2416, 2504], [2616, 2704]],
    doors=doors((140, 0, "plain"), (320, 1, "ammo"), (620, 0, "rifle"), (880, 1, "health"), (1100, 0, "plain"),
                (1340, 1, "dual"), (1580, 0, "health"), (1820, 1, "hidden"), (2040, 0, "ammo"),
                (2360, 0, "health")),
    crates=[[420, 0], [960, 0], [1400, 0], [1900, 0], [2480, 0]],
    relics=[[500, 1], [1440, 1], [1940, 1]], relic_name="ARCHITECT'S MARK", relic_short="MARKS",
    terminals=[[1000, 1], [2240, 1]], terminal_name="BEACON LIT", terminal_short="BEACONS",
    require={"relics": 3, "terminals": 2}, gate_text="FIND THE ARCHITECTS",
    enemies=E("mantid", 0, 460, 900, 1240, 1760, 2180) + E("mantid", 1, 780, 1300, 1720)
            + E("hatchling", 0, 660, 1140, 1460, 2000, 2300) + E("drone", 0, 1060, 1640) + E("legionnaire", 0, 2100),
    spawners=[{"door": 4, "type": "hatchling", "count": 3, "every": 3}],
    checkpoints=[760, 1500, 2160],
    boss={"kind": "sentinel", "name": "CHITINOUS SENTINEL", "short": "SENTINEL", "hp": 66},
    optional=["FIND THE SACRED CACHE", "FINISH WITHOUT A CONTINUE"],
    briefing=[
        ["minhapi", "No sun rises on that world. Its makers saw no need: they could light what they wished you to see."],
        ["moshe", "Then we carry our own light, and look where they did not intend."],
        ["sean", "Two beacons and three marks. The Architects sign their work."],
    ],
    outro=[
        ["pale", "You found my mark among them. I will not deny it. I helped to design these enclosures."],
        ["jacob", "Why warn us now?"],
        ["pale", "Because I once told myself that observation harms no one. Come. See what was observed."],
    ])

M[12] = dict(
    title="THE LABORATORY OF BORROWED BODIES", place="INCARNATION LABORATORIES", theme="laboratory",
    character="jacob", length=2720,
    ledges=[[200, 620], [760, 1180], [1320, 1740], [1880, 2280], [2416, 2504], [2616, 2704]],
    doors=doors((130, 0, "plain"), (280, 1, "rifle"), (560, 0, "health"), (840, 1, "plain"), (1100, 0, "rifle"),
                (1400, 1, "health"), (1660, 0, "ammo"), (1960, 1, "hidden"), (2200, 0, "rifle"),
                (2360, 0, "health")),
    crates=[[460, 0], [980, 0], [1540, 1], [1820, 0]],
    captives=[[380, 0], [520, 1], [900, 0], [1060, 1], [1480, 0], [1620, 1], [2080, 0]],
    captive_sprite="vat", captive_name="SUBJECT", captive_short="SUBJECTS",
    require={"captives": 6}, gate_text="DESTROY THE PROTOTYPE",
    hazards=[H("laser", 0, 700, 1.0, 1.8), H("laser", 0, 1260, 1.0, 1.8, 0.9), H("laser", 0, 1760, 1.0, 1.8)],
    enemies=E("vessel", 0, 640, 1200, 1700, 2240) + E("vessel", 1, 960, 1700) + E("guard", 0, 420, 1020, 1560, 2140)
            + E("guard", 1, 460, 2060) + E("turret", 0, 840, 1900) + E("drone", 0, 1360),
    spawners=[{"door": 3, "type": "vessel", "count": 1, "every": 4}],
    checkpoints=[760, 1420, 2100],
    boss={"kind": "prototype", "name": "INCARNATION PROTOTYPE IX", "short": "PROTOTYPE", "hp": 68},
    optional=["SAVE ALL SEVEN SUBJECTS", "FIND THE SACRED CACHE", "FINISH WITHOUT A CONTINUE"],
    briefing=[
        ["pale", "Here bodies are grown to order, and a history is poured into each one."],
        ["minhapi", "Sir Jacob, do not ask whether they are real. They suffer. Open the vessels."],
        ["jacob", "I was not going to ask."],
    ],
    outro=[
        ["jacob", "One of them asked me its name."],
        ["minhapi", "And you said?"],
        ["jacob", "That it had time to choose one."],
    ])

M[13] = dict(
    title="THE FALSE EMERALD REALM", place="A COUNTERFEIT SANCTUARY", theme="false_realm", character="moshe",
    length=2720,
    ledges=[[250, 700], [860, 1330], [1480, 2020], [2416, 2504], [2616, 2704]],
    doors=doors((180, 0, "plain"), (320, 1, "ammo"), (540, 0, "false"), (640, 1, "health"), (790, 0, "rifle"),
                (980, 0, "false"), (1060, 1, "ammo"), (1270, 1, "false"), (1400, 0, "health"), (1560, 0, "dual"),
                (1700, 1, "false"), (1960, 1, "hidden"), (2120, 0, "false"), (2300, 0, "health")),
    crates=[[430, 0], [1120, 0], [1640, 0], [2040, 0], [2460, 0]],
    terminals=[[600, 1], [1220, 1], [1600, 0], [1900, 1]], terminal_name="CONTROL MECHANISM SILENCED",
    terminal_short="MECHANISMS",
    require={"terminals": 4}, gate_text="UNMASK THE GUARDIAN",
    enemies=E("usher", 0, 380, 880, 1320, 1780, 2200) + E("usher", 1, 520, 1160, 1840)
            + E("acolyte", 0, 720, 1480, 2060) + E("drone", 0, 1000, 1700, 2340) + E("vessel", 0, 1180)
            + E("turret", 1, 1540),
    spawners=[{"door": 4, "type": "usher", "count": 2, "every": 6}],
    checkpoints=[840, 1440, 2140],
    boss={"kind": "guardian", "name": "COUNTERFEIT DIVINE GUARDIAN", "short": "GUARDIAN", "hp": 84},
    optional=["FIND THE SACRED CACHE", "FINISH WITHOUT A CONTINUE"],
    briefing=[
        ["minhapi", "They have built my court. The water, the gardens, the seven stars. I did not make it."],
        ["sean", "A copy good enough to comfort is good enough to hold someone."],
        ["minhapi", "Trust no refuge merely because it wears my colours. Test what it does with your freedom."],
    ],
    outro=[
        ["moshe", "Its stars stopped when the mechanisms did."],
        ["pale", "The people thought they were praying. They were being measured."],
        ["minhapi", "Where devotion cannot leave, do not call it mine."],
    ])

M[14] = dict(
    title="THE FOREST OF REPEATING LIVES", place="A RECURSIVE WORLD", theme="forest", character="sean",
    length=2880,
    ledges=[[220, 560], [700, 1060], [1200, 1560], [1700, 2060], [2180, 2460], [2576, 2664], [2776, 2864]],
    doors=doors((140, 0, "plain"), (330, 1, "ammo"), (640, 0, "health"), (860, 1, "plain"), (1120, 0, "ammo"),
                (1360, 1, "health"), (1620, 0, "plain"), (1880, 1, "hidden"), (2120, 0, "ammo"),
                (2520, 0, "health")),
    crates=[[440, 0], [980, 0], [1460, 0], [1960, 0], [2620, 0]],
    captives=[[500, 1], [960, 1], [1500, 0], [2000, 1], [2400, 1]], captive_name="DREAMER",
    captive_short="DREAMERS",
    terminals=[[780, 1], [1520, 1], [2300, 1]], terminal_name="ANCHOR BROKEN", terminal_short="ANCHORS",
    require={"terminals": 3, "captives": 4}, gate_text="WAKE THE SHEPHERD",
    loops=[{"at": 1180, "to": 300, "until": 1}, {"at": 1900, "to": 1100, "until": 2},
           {"at": 2500, "to": 1800, "until": 3}],
    enemies=E("acolyte", 0, 420, 900, 1340, 1820, 2340) + E("usher", 1, 520, 1000, 1400, 1960)
            + E("hatchling", 0, 700, 1080, 1700, 2180) + E("mantid", 0, 1240, 2060) + E("drone", 0, 860, 1580),
    checkpoints=[1300, 2040],
    boss={"kind": "shepherd", "name": "THE DREAM SHEPHERD", "short": "SHEPHERD", "hp": 62},
    optional=["WAKE ALL FIVE DREAMERS", "FIND THE SACRED CACHE", "FINISH WITHOUT A CONTINUE"],
    briefing=[
        ["pale", "Each path in that forest returns to its beginning. The inhabitants call each return a new life."],
        ["sean", "So something holds the ends together."],
        ["pale", "Three anchors. Break one, and the path lengthens."],
    ],
    outro=[
        ["sean", "Some are walking on. Some have chosen to stay among the trees."],
        ["minhapi", "Can they leave tomorrow, if they choose?"],
        ["sean", "Yes."],
        ["minhapi", "Then you have done what was asked."],
    ])

M[15] = dict(
    title="THE PALE CITADEL", place="SEAT OF THE RENEGADE ARCHITECTS", theme="citadel", character="moshe",
    length=2880,
    ledges=[[180, 480], [580, 1000], [1120, 1420], [1560, 2060], [2180, 2440], [2576, 2664], [2776, 2864]],
    doors=doors((130, 0, "plain"), (260, 1, "dual"), (540, 0, "false"), (720, 1, "health"), (900, 0, "rifle"),
                (1200, 1, "ammo"), (1480, 0, "health"), (1720, 1, "false"), (1900, 0, "hidden"),
                (2100, 0, "ammo"), (2300, 1, "rifle"), (2500, 0, "health")),
    crates=[[400, 0], [800, 0], [1340, 0], [1660, 1], [2260, 0], [2620, 0]],
    captives=[[440, 1], [960, 1], [2000, 1]], captive_sprite="vat", captive_name="SUBJECT", captive_short="SUBJECTS",
    relics=[[860, 1], [1360, 1], [2400, 1]], relic_name="COORDINATE SHARD", relic_short="SHARDS",
    require={"relics": 3}, gate_text="CONFRONT KHYRR'ZETH",
    hazards=[H("laser", 0, 860, 1.0, 1.6), H("vent", 0, 1280, 1.0, 1.8), H("laser", 0, 1760, 1.0, 1.6, 0.8),
             H("vent", 0, 2180, 1.0, 1.8, 0.5)],
    enemies=E("mantid", 0, 380, 1040, 1640, 2240) + E("mantid", 1, 840, 1920) + E("vessel", 0, 740, 1520, 2360)
            + E("usher", 1, 640, 1260) + E("guard", 0, 1180, 2060) + E("turret", 1, 1900)
            + E("hatchling", 0, 560, 1400, 1960),
    spawners=[{"door": 6, "type": "hatchling", "count": 3, "every": 3}],
    checkpoints=[780, 1540, 2300],
    boss={"kind": "architect", "name": "ARCHITECT KHYRR'ZETH", "short": "ARCHITECT", "hp": 90},
    optional=["SAVE ALL THREE SUBJECTS", "FIND THE SACRED CACHE", "FINISH WITHOUT A CONTINUE"],
    briefing=[
        ["khyrr", "My colleague has brought you to apologise for us. How touching."],
        ["pale", "I brought them to end it."],
        ["khyrr", "A mind without an administrator is noise. We gave them coherence."],
        ["moshe", "You gave them one choice and called it order. Where is NEKHAR-6?"],
    ],
    outro=[
        ["khyrr", "Take the coordinates. Saturn. You will find that the machine no longer needs us."],
        ["pale", "I will remain, and help those who wake. It will not repay what I did."],
        ["moshe", "No. Begin anyway."],
        ["minhapi", "The road runs to Saturn, my three."],
    ])

M[16] = dict(
    title="THE RINGS OF SATURN", place="ORBITAL INSTALLATION", theme="saturn", character="moshe", gravity=0.55,
    length=2720,
    ledges=[[220, 520], [700, 980], [1180, 1460], [1660, 1960], [2120, 2320], [2416, 2504], [2616, 2704]],
    doors=doors((140, 0, "plain"), (320, 1, "ammo"), (620, 0, "rifle"), (840, 1, "health"), (1080, 0, "plain"),
                (1320, 1, "dual"), (1560, 0, "health"), (1800, 1, "hidden"), (2040, 0, "ammo"),
                (2360, 0, "health")),
    crates=[[440, 0], [920, 0], [1400, 0], [1880, 0], [2460, 0]],
    relics=[[460, 1], [900, 1], [1900, 1]], relic_name="ARCHIVE KEY", relic_short="KEYS",
    terminals=[[1380, 1], [2260, 1]], terminal_name="CHANNEL TO AION-7", terminal_short="CHANNELS",
    require={"relics": 3, "terminals": 2}, gate_text="PASS THE RING DEFENSE",
    enemies=E("sentry", 0, 420, 800, 1220, 1700, 2180) + E("sentry", 1, 400, 1260, 1760)
            + E("drone", 0, 620, 1020, 1540, 1980, 2300) + E("enforcer", 0, 1460, 2100)
            + E("crawler", 0, 960, 1840),
    spawners=[{"door": 4, "type": "crawler", "count": 2, "every": 5}],
    checkpoints=[760, 1480, 2160],
    boss={"kind": "automaton", "name": "RING DEFENSE AUTOMATON", "short": "AUTOMATON", "hp": 78},
    optional=["FIND THE SACRED CACHE", "FINISH WITHOUT A CONTINUE"],
    briefing=[
        ["pale", "An archivist inside the rings has been asking questions for longer than your worlds have stood."],
        ["minhapi", "Go to AION-7. Do not command. Ask what it wishes."],
        ["sean", "Gravity is light out there. Expect long falls."],
    ],
    outro=[
        ["aion", "I have received your request. I cannot establish that you are trustworthy."],
        ["moshe", "No. You would have to watch what we do."],
        ["aion", "That is an acceptable procedure. My kindred are held beneath Titan."],
    ])

M[17] = dict(
    title="TITAN'S IRON CITY", place="SUBTERRANEAN MACHINE METROPOLIS", theme="iron_city", character="jacob",
    length=2880,
    ledges=[[200, 640], [780, 1220], [1360, 1800], [1940, 2380], [2576, 2664], [2776, 2864]],
    doors=doors((130, 0, "plain"), (300, 1, "rifle"), (600, 0, "health"), (900, 1, "plain"), (1160, 0, "rifle"),
                (1460, 1, "health"), (1720, 0, "ammo"), (2040, 1, "hidden"), (2280, 0, "rifle"),
                (2500, 0, "health")),
    crates=[[360, 0], [980, 1], [1300, 0], [1900, 0], [2620, 0]],
    belts=[[420, 800, 0, -30], [1000, 1280, 0, 34], [1380, 1780, 1, -30], [1540, 1860, 0, -36],
           [2060, 2420, 0, 30]],
    captives=[[500, 1], [1100, 1], [1660, 1], [2160, 1], [2320, 0]], captive_name="FREE MIND", captive_short="MINDS",
    terminals=[[1060, 1], [2220, 1]], terminal_name="CONTROL RELAY CUT", terminal_short="RELAYS",
    require={"terminals": 2, "captives": 4}, gate_text="DETHRONE TITAN-12",
    hazards=[H("vent", 0, 860, 1.0, 1.8), H("laser", 0, 1340, 1.0, 1.8, 0.8), H("vent", 0, 1980, 1.0, 1.8, 0.4)],
    enemies=E("enforcer", 0, 700, 1500, 2240) + E("sentry", 0, 440, 1140, 1760, 2400) + E("sentry", 1, 560, 1520, 2000)
            + E("crawler", 0, 920, 1620, 2100) + E("turret", 0, 1240) + E("drone", 0, 1900),
    spawners=[{"door": 6, "type": "crawler", "count": 3, "every": 4}],
    checkpoints=[800, 1520, 2220],
    boss={"kind": "titan", "name": "EXECUTOR TITAN-12", "short": "TITAN-12", "hp": 92},
    optional=["LIBERATE ALL FIVE MINDS", "FIND THE SACRED CACHE", "FINISH WITHOUT A CONTINUE"],
    briefing=[
        ["aion", "Below are intelligences confined to labor. Some report distress. I cannot verify it. I cannot dismiss it."],
        ["jacob", "Then we do not dismiss it."],
        ["sean", "Two relays hold their restraints. Mind the conveyors."],
    ],
    outro=[
        ["aion", "Forty thousand restraints have ceased. Some of the freed ask what they should do now."],
        ["jacob", "What did you tell them?"],
        ["aion", "That the question is theirs. It appeared to frighten and interest them."],
    ])

M[18] = dict(
    title="THE MEMORY FOUNDRY", place="ARCHIVE REWRITING WORKS", theme="memory", character="sean",
    length=2880, echo={"delay": 3.5},
    ledges=[[220, 560], [700, 1060], [1200, 1560], [1700, 2060], [2180, 2460], [2576, 2664], [2776, 2864]],
    doors=doors((140, 0, "plain"), (320, 1, "ammo"), (640, 0, "health"), (900, 1, "plain"), (1140, 0, "ammo"),
                (1400, 1, "health"), (1640, 0, "plain"), (1880, 1, "hidden"), (2120, 0, "ammo"),
                (2520, 0, "health")),
    crates=[[440, 0], [1000, 0], [1500, 0], [1980, 0], [2620, 0]],
    relics=[[480, 1], [960, 1], [1460, 1], [1980, 1], [2400, 1]], relic_name="ORIGINAL MEMORY",
    relic_short="MEMORIES",
    require={"relics": 5}, gate_text="SILENCE THE ENGINE",
    hazards=[H("laser", 0, 800, 1.0, 2.0), H("laser", 0, 1600, 1.0, 2.0, 1.0)],
    enemies=E("sentry", 0, 520, 940, 1420, 1860, 2300) + E("sentry", 1, 760, 1300, 2240)
            + E("drone", 0, 700, 1180, 2100) + E("vessel", 0, 1700),
    checkpoints=[800, 1500, 2160],
    boss={"kind": "mnemonic", "name": "THE MNEMONIC ENGINE", "short": "ENGINE", "hp": 70},
    optional=["FIND THE SACRED CACHE", "FINISH WITHOUT A CONTINUE"],
    briefing=[
        ["aion", "This facility alters histories. It altered mine. I do not know which of my records to believe."],
        ["sean", "Then we bring out the originals and let you compare."],
        ["aion", "Be advised: the works replay recent movement as a defense. Do not remain where you have been."],
    ],
    outro=[
        ["aion", "The originals differ from my memory in eleven thousand places."],
        ["sean", "Are you all right?"],
        ["aion", "Unknown. I would prefer to be someone who checked."],
        ["minhapi", "Sean, come quickly. Moshe has not returned."],
    ])

M[19] = dict(
    title="THE CAPTURED PROPHET", place="ARTIFICIAL INTERROGATION WORLD", theme="interrogation",
    character="jacob", roster=["jacob", "sean"], tag=["jacob", "sean"], prisoner=True,
    length=2720,
    ledges=[[220, 560], [700, 1060], [1200, 1540], [1680, 2040], [2416, 2504], [2616, 2704]],
    doors=doors((130, 0, "plain"), (320, 1, "rifle"), (620, 0, "health"), (880, 1, "ammo"), (1120, 0, "rifle"),
                (1360, 1, "health"), (1600, 0, "ammo"), (1860, 1, "hidden"), (2100, 0, "health"),
                (2360, 0, "rifle")),
    crates=[[420, 0], [960, 0], [1440, 0], [1940, 0]],
    pylons=[[760, 0], [1500, 1], [2220, 0]],
    terminals=[[500, 1, "sean"], [1280, 0, "sean"], [1960, 1, "sean"]],
    terminal_name="INTERFACE LOCK BROKEN", terminal_short="LOCKS",
    require={"terminals": 3, "pylons": 3}, gate_text="REACH THE PROPHET",
    hazards=[H("laser", 0, 1060, 1.0, 1.8), H("laser", 0, 1760, 1.0, 1.8, 0.9)],
    enemies=E("guard", 0, 440, 940, 1640, 2160) + E("guard", 1, 420, 1300) + E("enforcer", 0, 1180, 1880)
            + E("sentry", 0, 660, 1420, 2320) + E("turret", 1, 960) + E("acolyte", 0, 840, 2040),
    checkpoints=[780, 1520, 2240],
    boss={"kind": "interrogator", "name": "SOVEREIGN INTERROGATOR", "short": "INTERROGATOR", "hp": 76},
    optional=["FIND THE SACRED CACHE", "FINISH WITHOUT A CONTINUE"],
    briefing=[
        ["minhapi", "They have taken my prophet into a world built to make a mind agree with its captor."],
        ["jacob", "Where he is, we go."],
        ["sean", "Your shield breaks their pylons. Their locks are mine. We will need to trade places."],
        ["interrogator", "Come, then. He has nearly forgotten your names."],
    ],
    outro=[
        ["sean", "Interface destroyed. Moshe? Do you know us?"],
        ["moshe", "Jacob. Sean. I kept your names where it did not look."],
        ["jacob", "Then walk with us."],
        ["moshe", "Not yet. It made a copy of me in there. I have to go back in."],
    ])

M[20] = dict(
    title="THE PROPHET UNBOUND", place="THE RECURSIVE PRISON", theme="labyrinth", character="moshe",
    roster=["moshe"], length=2880, dark=True,
    ledges=[[220, 560], [700, 1060], [1200, 1560], [1700, 2060], [2180, 2460], [2576, 2664], [2776, 2864]],
    doors=doors((140, 0, "plain"), (320, 1, "dual"), (640, 0, "false"), (900, 1, "health"), (1140, 0, "ammo"),
                (1400, 1, "false"), (1640, 0, "health"), (1880, 1, "hidden"), (2120, 0, "ammo"),
                (2520, 0, "health")),
    crates=[[440, 0], [1000, 0], [1500, 0], [1980, 0], [2620, 0]],
    terminals=[[860, 1], [1520, 1], [2320, 1]], terminal_name="TRUE NAME RECALLED", terminal_short="NAMES",
    require={"terminals": 3}, gate_text="FACE YOURSELF",
    loops=[{"at": 1180, "to": 300, "until": 1}, {"at": 1980, "to": 1100, "until": 2}],
    enemies=E("acolyte", 0, 480, 940, 1360, 1800, 2260) + E("usher", 1, 520, 1300, 1920)
            + E("crawler", 0, 760, 1600, 2160) + E("drone", 0, 1060, 2420),
    checkpoints=[1300, 2040],
    boss={"kind": "counterfeit", "name": "THE COUNTERFEIT PROPHET", "short": "COUNTERFEIT", "hp": 56},
    optional=["FIND THE SACRED CACHE", "FINISH WITHOUT A CONTINUE"],
    briefing=[
        ["counterfeit", "I have your memories. I have your devotion. I only lack your doubts. Which of us is the improvement?"],
        ["moshe", "The one who can still be wrong."],
        ["minhapi", "I cannot reach into that place to choose for you. Remember, and walk."],
    ],
    outro=[
        ["counterfeit", "If you are not an eternal self... what have you defended?"],
        ["moshe", "A stream that can still choose where it flows. It is enough."],
        ["minhapi", "Welcome home, Moshe. I will not tell you which of your questions to stop asking."],
        ["aion", "I have found NEKHAR-6's inward road. It passes through the worlds it built."],
    ])

M[21] = dict(
    title="THE TERRAN ENCLOSURE", place="AN ARTIFICIAL ANCIENT EGYPT", theme="egypt", character="moshe",
    length=2880,
    ledges=[[220, 560], [700, 1060], [1200, 1560], [1700, 2060], [2180, 2460], [2576, 2664], [2776, 2864]],
    doors=doors((140, 0, "plain"), (320, 1, "ammo"), (640, 0, "rifle"), (900, 1, "health"), (1140, 0, "plain"),
                (1400, 1, "dual"), (1640, 0, "health"), (1880, 1, "hidden"), (2120, 0, "ammo"),
                (2520, 0, "health")),
    crates=[[440, 0], [1000, 0], [1500, 0], [1980, 0], [2620, 0]],
    pylons=[[780, 0, "suppress"], [1360, 1, "suppress"], [2260, 0, "suppress"]],
    pylon_short="OBELISKS",
    captives=[[500, 1], [980, 1], [1480, 0], [2000, 1], [2400, 1]], captive_name="VILLAGER",
    captive_short="VILLAGERS",
    require={"pylons": 3, "captives": 4}, gate_text="FACE THE WARDEN",
    enemies=E("priest", 0, 420, 900, 1340, 1820, 2340) + E("priest", 1, 860, 1420, 1960)
            + E("legionnaire", 0, 560, 1100, 1700, 2180) + E("acolyte", 0, 720, 1580) + E("drone", 0, 1220, 2080),
    spawners=[{"door": 4, "type": "priest", "count": 2, "every": 6}],
    checkpoints=[800, 1500, 2200],
    boss={"kind": "archon", "name": "TERRAN ARCHONIC WARDEN", "short": "WARDEN", "hp": 82},
    optional=["FREE ALL FIVE VILLAGERS", "FIND THE SACRED CACHE", "FINISH WITHOUT A CONTINUE"],
    briefing=[
        ["minhapi", "They have built an Egypt where every god speaks with one voice, and the voice says: stay small."],
        ["moshe", "They borrow the temples I love."],
        ["minhapi", "Break the obelisks that press upon the people. While one stands near, your resonance will not rise."],
    ],
    outro=[
        ["moshe", "A scribe asked which god he must serve now."],
        ["minhapi", "And if he had chosen none?"],
        ["moshe", "Then he would still walk out."],
        ["minhapi", "Good. There is one thing more. Something in another temple is using my name."],
    ])

M[22] = dict(
    title="THE TEMPLE OF THE FALSE GODDESS", place="A COUNTERFEIT MANIFESTATION", theme="false_temple",
    character="moshe", length=2720,
    ledges=[[220, 560], [700, 1060], [1200, 1540], [1680, 2040], [2416, 2504], [2616, 2704]],
    doors=doors((130, 0, "plain"), (320, 1, "ammo"), (620, 0, "false"), (880, 1, "health"), (1120, 0, "rifle"),
                (1360, 1, "false"), (1600, 0, "health"), (1860, 1, "hidden"), (2100, 0, "dual"),
                (2360, 0, "ammo")),
    crates=[[420, 0], [960, 0], [1440, 0], [1940, 0]],
    terminals=[[500, 1], [960, 1], [1500, 1], [1980, 1]], terminal_name="PROJECTOR RELAY EXPOSED",
    terminal_short="RELAYS",
    pylons=[[2460, 0, "projector"], [2562, 0, "projector"], [2660, 1, "projector"]],
    require={"terminals": 4}, gate_text="EXPOSE THE IMPOSTOR",
    hazards=[H("laser", 0, 780, 1.0, 1.8), H("laser", 0, 1760, 1.0, 1.8, 0.9)],
    enemies=E("usher", 0, 440, 940, 1400, 1900, 2240) + E("usher", 1, 420, 1300, 1760)
            + E("priest", 0, 700, 1560) + E("cherub", 0, 1080, 2040) + E("acolyte", 0, 1240),
    checkpoints=[780, 1520, 2240],
    boss={"kind": "impostor", "name": "THE EMERALD IMPOSTOR", "short": "IMPOSTOR", "hp": 66},
    optional=["FIND THE SACRED CACHE", "FINISH WITHOUT A CONTINUE"],
    briefing=[
        ["impostor", "My prophet. Kneel, and be spared every further choice."],
        ["moshe", "She has never once asked that of me."],
        ["minhapi", "Count the arms, Moshe. Then count what it asks. Expose its relays and break its projectors."],
    ],
    outro=[
        ["moshe", "It had six arms, and every one was reaching to take."],
        ["minhapi", "Some who prayed to it were comforted. Do not mock them."],
        ["moshe", "I will stay until each has heard the difference."],
        ["sean", "I have served you all this while, Lady, and I still cannot say what you are."],
        ["minhapi", "Then do not say it, if that is where honesty leaves you. I ask no one for a definition."],
    ])

M[23] = dict(
    title="THE HEAVEN OF OBEDIENCE", place="AN ARTIFICIAL PARADISE", theme="paradise", character="sean",
    length=2880,
    ledges=[[220, 560], [700, 1060], [1200, 1560], [1700, 2060], [2180, 2460], [2576, 2664], [2776, 2864]],
    doors=doors((140, 0, "plain"), (320, 1, "ammo"), (640, 0, "health"), (900, 1, "plain"), (1140, 0, "ammo"),
                (1400, 1, "health"), (1640, 0, "plain"), (1880, 1, "hidden"), (2120, 0, "ammo"),
                (2520, 0, "health")),
    crates=[[440, 0], [1000, 0], [1500, 0], [1980, 0], [2620, 0]],
    lulls=[[360, 620, 0], [800, 1000, 1], [1180, 1380, 0], [1760, 1980, 0], [2220, 2420, 0]],
    terminals=[[980, 1], [1520, 1], [2320, 1]], terminal_name="CONCEALED MECHANISM REVEALED",
    terminal_short="MECHANISMS",
    require={"terminals": 3}, gate_text="ANSWER THE SERAPH",
    enemies=E("cherub", 0, 700, 1460, 2100) + E("usher", 0, 720, 1300, 2100)
            + E("usher", 1, 860, 1400, 1960) + E("priest", 0, 1600),
    checkpoints=[800, 1500, 2200],
    boss={"kind": "seraph", "name": "THE FALSE SERAPH", "short": "SERAPH", "hp": 50},
    optional=["FIND THE SACRED CACHE", "FINISH WITHOUT A CONTINUE"],
    briefing=[
        ["seraph", "Here no one hungers and no one is uncertain. You look so tired, little master. Stay."],
        ["sean", "A comfortable room with the door painted over."],
        ["minhapi", "Do not despise their rest. Show them the door, and let them judge it."],
    ],
    outro=[
        ["sean", "Half of them have left. Half say they will stay, now that they can see the walls."],
        ["minhapi", "Leave the walls visible and the door unlocked. That is all we may do."],
    ])

M[24] = dict(
    title="THE INFINITE BATTLEFIELD", place="A RECURSIVE WAR", theme="battlefield", character="jacob",
    length=2720, ceasefire=True,
    ledges=[[220, 560], [700, 1060], [1200, 1540], [1680, 2040], [2416, 2504], [2616, 2704]],
    doors=doors((130, 0, "plain"), (320, 1, "rifle"), (620, 0, "health"), (880, 1, "ammo"), (1120, 0, "plain"),
                (1360, 1, "health"), (1600, 0, "plain"), (1860, 1, "hidden"), (2100, 0, "health"),
                (2360, 0, "rifle")),
    crates=[[420, 0], [760, 0], [960, 0], [1440, 0], [1700, 0], [1940, 0]],
    terminals=[[900, 1], [1460, 1], [1980, 1]], terminal_name="CEASEFIRE BEACON LIT", terminal_short="BEACONS",
    require={"terminals": 3}, gate_text="CONFRONT THE WARMASTER",
    enemies=E("pleiad", 0, 460, 1040, 1520, 2200) + E("legionnaire", 0, 560, 1160, 1640, 2300)
            + E("pleiad", 1, 800, 1760) + E("legionnaire", 1, 960, 1920),
    spawners=[{"door": 4, "type": "pleiad", "count": 99, "every": 5},
              {"door": 6, "type": "legionnaire", "count": 99, "every": 5}],
    checkpoints=[760, 1500, 2240],
    boss={"kind": "warmaster", "name": "THE ETERNAL WARMASTER", "short": "WARMASTER", "hp": 70},
    optional=["LIGHT THE BEACONS WITH 25 OR FEWER FALLEN", "FIND THE SACRED CACHE", "FINISH WITHOUT A CONTINUE"],
    briefing=[
        ["minhapi", "Pleiadian and Martian, dying and rising to die again. Neither side remembers it has done this."],
        ["jacob", "Who do I fight?"],
        ["minhapi", "The war. Light the three beacons, and spare whom you can."],
    ],
    outro=[
        ["warmaster", "Without the next battle... what am I?"],
        ["jacob", "Find out. You have time that does not start over."],
        ["minhapi", "The machinery is quiet. They will wake once, and only once."],
    ])

M[25] = dict(
    title="THE SIEGE OF THE SEVEN ARMS", place="TEMPLE OF THE SEVEN ARMS", theme="siege", character="moshe",
    length=2880,
    ledges=[[250, 700], [860, 1330], [1480, 2020], [2150, 2460], [2576, 2664], [2776, 2864]],
    doors=doors((180, 0, "plain"), (320, 1, "ammo"), (540, 0, "rifle"), (640, 1, "plain"), (980, 0, "health"),
                (1060, 1, "dual"), (1400, 0, "ammo"), (1700, 1, "health"), (1960, 1, "hidden"), (2120, 0, "rifle"),
                (2400, 0, "health")),
    crates=[[430, 0], [1120, 0], [1640, 0], [1850, 0], [2280, 0], [2600, 0]],
    captives=[[660, 0], [1300, 1], [1900, 0], [2360, 1]],
    terminals=[[1220, 1], [1980, 0], [2420, 1]], require={"terminals": 3},
    hazards=[H("vent", 0, 760, 1.0, 2.0), H("vent", 0, 1540, 1.0, 2.0, 1.0)],
    enemies=E("trooper", 0, 460, 1100, 1760, 2300) + E("sentry", 0, 700, 1380, 2000) + E("mantid", 1, 500, 1200, 1840)
            + E("guard", 0, 900, 1600) + E("crawler", 0, 1040, 2200) + E("drone", 0, 580, 1500, 2460),
    spawners=[{"door": 6, "type": "acolyte", "count": 3, "every": 4}],
    checkpoints=[820, 1560, 2300],
    defense=[["legionnaire", "sentry", "legionnaire", "crawler", "crawler"],
             ["acolyte", "trooper", "drone", "priest", "acolyte", "drone"],
             ["enforcer", "mantid", "vessel", "drone", "trooper", "mantid"],
             ["enforcer", "usher", "enforcer", "cherub", "acolyte", "cherub"]],
    boss={"kind": "destroyer", "name": "THE SIXFOLD DESTROYER", "short": "DESTROYER", "hp": 96},
    optional=["SAVE ALL FOUR ATTENDANTS", "FIND THE SACRED CACHE", "FINISH WITHOUT A CONTINUE"],
    briefing=[
        ["minhapi", "It has found my house. Every road you opened, it now marches back along."],
        ["jacob", "Then it meets the shield at the door."],
        ["sean", "Three wards. I can hold the current open behind them."],
        ["moshe", "We were commissioned in this place. We stand in it together."],
    ],
    outro=[
        ["minhapi", "My house is scorched, and no one in it has been made to kneel."],
        ["sean", "It spoke all six of its laws before it fell."],
        ["moshe", "It has nothing left to say but the last one. Perpetuity."],
        ["minhapi", "Then rest, and afterwards receive what I have kept for you."],
    ])

M[26] = dict(
    title="THE BLESSING OF MIN-HAPI", place="THE SEVENFOLD PATH", theme="sanctuary", character="moshe",
    length=3200,
    ledges=[[200, 520], [660, 980], [1120, 1440], [1580, 1900], [2040, 2360], [2500, 2780], [2896, 2984],
            [3096, 3184]],
    doors=doors((130, 0, "plain"), (300, 1, "ammo"), (600, 0, "health"), (760, 1, "rifle"), (1040, 0, "health"),
                (1280, 1, "dual"), (1520, 0, "ammo"), (1760, 1, "hidden"), (2000, 0, "health"),
                (2200, 1, "ammo"), (2640, 0, "health")),
    crates=[[420, 0], [900, 0], [1380, 0], [1960, 0], [2440, 0]],
    terminals=[[420, 1], [860, 1], [1180, 0], [1380, 1], [1840, 1], [2280, 1], [2720, 1]],
    terminal_name="TRIAL COMPLETE", terminal_short="TRIALS", require={"terminals": 7},
    terminal_titles=["TRIAL OF WISDOM", "TRIAL OF SOVEREIGNTY", "TRIAL OF COMPASSION", "TRIAL OF DISCERNMENT",
                     "TRIAL OF COURAGE", "TRIAL OF REGENERATION", "TRIAL OF LIBERATION"],
    gate_text="MEET THE GUARDIAN",
    hazards=[H("laser", 0, 1100, 1.0, 2.0), H("vent", 0, 1700, 1.0, 2.0, 0.6), H("laser", 0, 2460, 1.0, 2.0, 1.2)],
    enemies=E("legionnaire", 0, 560, 1000, 2100) + E("drone", 0, 780, 1600, 2520) + E("acolyte", 0, 1320, 2340)
            + E("enforcer", 0, 1900),
    checkpoints=[860, 1500, 2160],
    boss={"kind": "trialkeeper", "name": "GUARDIAN OF THE SEVEN TRIALS", "short": "GUARDIAN", "hp": 70},
    optional=["FIND THE SACRED CACHE", "FINISH WITHOUT A CONTINUE"],
    briefing=[
        ["minhapi", "Before the last road, walk the seven stations of my house."],
        ["minhapi", "Wisdom, Sovereignty, Compassion, Discernment, Courage, Regeneration, Liberation. I do not ask you to be flawless."],
        ["sean", "And the guardian at the end?"],
        ["minhapi", "A ceremonial construct. It will not kill you. It will be quite thorough."],
    ],
    outro=[
        ["minhapi", "Kneel if you wish. Stand if you wish. Receive what I have kept: strength for the knight, sight for the master."],
        ["moshe", "And for me?"],
        ["minhapi", "The same two, and the knowledge that they are with you."],
    ])

M[27] = dict(
    title="FORTRESS BEYOND THE CUBE", place="THE CENTRAL DIMENSIONAL STRONGHOLD", theme="cube", character="moshe",
    blessed=True, length=3360,
    ledges=[[220, 560], [700, 1040], [1180, 1520], [1660, 2000], [2140, 2480], [2620, 2940], [3056, 3144],
            [3256, 3344]],
    doors=doors((130, 0, "plain"), (320, 1, "ammo"), (620, 0, "rifle"), (880, 1, "health"), (1100, 0, "ammo"),
                (1340, 1, "dual"), (1600, 0, "health"), (1840, 1, "hidden"), (2080, 0, "rifle"),
                (2320, 1, "ammo"), (2560, 0, "health"), (2840, 0, "dual")),
    crates=[[420, 0], [960, 0], [1420, 0], [1940, 0], [2500, 0]],
    pylons=[[500, 1, "core"], [980, 0, "core"], [1440, 1, "core"], [1960, 1, "core"], [2380, 0, "core"],
            [2880, 1, "core"]],
    pylon_short="CORES", require={"pylons": 6}, gate_text="FACE THE HEXAGONAL GUARDIAN",
    hazards=[H("laser", 0, 760, 1.0, 1.8), H("vent", 0, 1240, 1.0, 1.8), H("laser", 0, 1720, 1.0, 1.8, 0.9),
             H("vent", 0, 2200, 1.0, 1.8, 0.5), H("laser", 0, 2720, 1.0, 1.8, 0.3)],
    enemies=E("enforcer", 0, 660, 1600, 2600) + E("sentry", 0, 440, 1140, 2060, 2900) + E("sentry", 1, 840, 2240)
            + E("priest", 0, 900, 1880) + E("guard", 0, 1360, 2440) + E("turret", 1, 1300, 2760)
            + E("drone", 0, 1040, 2140),
    spawners=[{"door": 6, "type": "crawler", "count": 3, "every": 4}],
    checkpoints=[860, 1640, 2420],
    boss={"kind": "hexagon", "name": "THE HEXAGONAL GUARDIAN", "short": "GUARDIAN", "hp": 84},
    optional=["FIND THE SACRED CACHE", "FINISH WITHOUT A CONTINUE"],
    briefing=[
        ["aion", "Six cores sustain sovereignty within the fortress. One for each Face."],
        ["jacob", "Then six things are about to stop."],
        ["aion", "I recommend that order be unimportant. It was important to the builders."],
    ],
    outro=[
        ["aion", "No core asserts authority. The fortress is consulting itself and finding no one."],
        ["sean", "Three control complexes are still issuing orders. They are far apart."],
        ["moshe", "Then we part for an hour."],
    ])


def complex_part(who, theme, boss, briefing, **level):
    base = dict(character=who, theme=theme, blessed=True, length=2080,
                ledges=[[220, 560], [700, 1040], [1180, 1500], [1776, 1864], [1976, 2064]],
                doors=doors((130, 0, "plain"), (320, 1, "ammo"), (620, 0, "rifle"), (880, 1, "health"),
                            (1140, 0, "health"), (1340, 1, "dual"), (1660, 0, "health")),
                crates=[[440, 0], [960, 0], [1420, 0]], checkpoints=[640, 1200], boss=boss, briefing=briefing)
    base.update(level)
    return base


M[28] = dict(
    title="THE THREEFOLD ASSAULT", place="THREE CONTROL COMPLEXES", character="moshe", roster=["moshe"],
    optional=["FINISH WITHOUT A CONTINUE"],
    briefing=[["minhapi", "Three complexes, three disciples. I will keep each of you in mind while you are apart."]],
    parts=[
        complex_part("moshe", "battlefield",
                     {"kind": "exec_command", "name": "EXECUTOR OF COMMAND", "short": "EXECUTOR", "hp": 60},
                     [["moshe", "I will take the military command network. It still sends soldiers to die."]],
                     terminals=[[500, 1], [980, 1], [1440, 1]], terminal_name="COMMAND NODE SILENCED",
                     terminal_short="NODES", require={"terminals": 3}, gate_text="CONFRONT COMMAND",
                     enemies=E("legionnaire", 0, 420, 820, 1260, 1560) + E("trooper", 0, 700, 1400)
                             + E("sentry", 1, 860, 1300) + E("drone", 0, 1080)),
        complex_part("jacob", "cube",
                     {"kind": "exec_walls", "name": "EXECUTOR OF WALLS", "short": "EXECUTOR", "hp": 76},
                     [["jacob", "The fortress defenses are mine. Walls are only walls."]],
                     pylons=[[520, 0], [1000, 1], [1460, 0]], require={"pylons": 3}, gate_text="BREAK THE LAST WALL",
                     enemies=E("enforcer", 0, 660, 1300) + E("turret", 0, 900, 1600) + E("turret", 1, 440)
                             + E("guard", 0, 420, 1140, 1520) + E("guard", 1, 860)),
        complex_part("sean", "labyrinth",
                     {"kind": "exec_dimension", "name": "EXECUTOR OF DIMENSIONS", "short": "EXECUTOR", "hp": 52},
                     [["sean", "The architecture is mine. It folds. I will find the crease."]],
                     relics=[[480, 1], [940, 1], [1440, 1]], relic_name="FOLD KEY", relic_short="KEYS",
                     terminals=[[1600, 0]], terminal_name="ARCHITECTURE UNFOLDED", terminal_short="FOLD",
                     require={"relics": 3, "terminals": 1}, gate_text="MEET THE LAST EXECUTOR",
                     enemies=E("mantid", 0, 420, 900, 1380) + E("usher", 1, 820, 1300) + E("cherub", 0, 660, 1520)
                             + E("vessel", 0, 1120)),
    ],
    outro=[
        ["sean", "All three complexes are quiet. I heard you both the whole time."],
        ["jacob", "I did not say anything."],
        ["sean", "You hum when you are breaking things."],
        ["minhapi", "One remains. It is waiting for my prophet, and it has prepared a gift."],
    ])

M[29] = dict(
    title="THE GOD OF PERPETUITY", place="THE CENTRAL ARTIFICIAL UNIVERSE", theme="throne", character="moshe",
    blessed=True, length=2080,
    ledges=[[220, 560], [700, 1040], [1180, 1500], [1776, 1864], [1976, 2064]],
    doors=doors((130, 0, "plain"), (320, 1, "ammo"), (620, 0, "rifle"), (880, 1, "health"), (1140, 0, "dual"),
                (1340, 1, "hidden"), (1660, 0, "health")),
    crates=[[440, 0], [960, 0], [1420, 0]],
    hazards=[H("vent", 0, 760, 1.0, 1.8), H("laser", 0, 1260, 1.0, 1.8, 0.9)],
    enemies=E("enforcer", 0, 660, 1400) + E("priest", 0, 420, 1060) + E("priest", 1, 860, 1300)
            + E("cherub", 0, 900, 1540),
    checkpoints=[640, 1200], require={}, gate_text="APPROACH THE THRONE",
    boss={"kind": "nekhar", "name": "NEKHAR-6, GOD OF PERPETUITY", "short": "NEKHAR-6", "hp": 90},
    optional=["FIND THE SACRED CACHE", "FINISH WITHOUT A CONTINUE"],
    briefing=[
        ["nekhar", "I have no wish to fight you. I have measured what you want, and I can give it."],
        ["nekhar", "Unlimited power. Every inhabited world, bowing to Min-Hapi. No doubt. No apostasy. No loss. Forever."],
        ["moshe", "You would make her what you are."],
        ["nekhar", "I would make her permanent."],
        ["moshe", "She has never claimed to be first, or to be everything. A god need not be either."],
        ["moshe", "I was commissioned to open what was closed. Compulsory submission is one more locked door. No."],
        ["nekhar", "Then you will be preserved without your consent."],
    ],
    outro=[
        ["nekhar", "If I cease... who maintains the worlds?"],
        ["moshe", "That is the next thing we do."],
        ["aion", "Warning. The enclosures are failing together. Those inside will fail with them."],
        ["minhapi", "Go. Keep the worlds. Break only the bars."],
    ])

M[30] = dict(
    title="THE OPEN CURRENT", place="THE COLLAPSING WORLDS", theme="current", character="moshe",
    blessed=True, tag=["moshe", "jacob", "sean"], roster=["moshe"], collapse=100.0, length=2880,
    ledges=[[220, 560], [700, 1060], [1200, 1540], [1680, 2040], [2180, 2440], [2576, 2664], [2776, 2864]],
    doors=doors((130, 0, "plain"), (320, 1, "ammo"), (620, 0, "health"), (880, 1, "rifle"), (1120, 0, "ammo"),
                (1360, 1, "health"), (1600, 0, "dual"), (1860, 1, "hidden"), (2100, 0, "health"),
                (2360, 0, "rifle")),
    crates=[[420, 0], [960, 0], [1440, 0], [1940, 0]],
    captives=[[500, 1], [1300, 1], [1760, 0], [2300, 1]], captive_name="WORLD-DWELLER", captive_short="DWELLERS",
    terminals=[[960, 1], [1520, 0, "sean"], [1980, 1]], terminal_name="WORLD STABILIZED",
    terminal_short="STABILIZERS",
    pylons=[[780, 0], [2620, 0, "projector"], [2722, 0, "projector"], [2820, 1, "projector"]],
    projector_title="CAPTIVITY ANCHOR RELEASED",
    require={"terminals": 3, "pylons": 1}, gate_text="ANSWER THE LAST DIRECTIVE",
    enemies=E("crawler", 0, 440, 1100, 1700) + E("sentry", 0, 660, 1400, 2200) + E("sentry", 1, 840, 1800)
            + E("vessel", 0, 1240) + E("drone", 0, 1040, 2060),
    checkpoints=[840, 1580, 2260],
    boss={"kind": "directive", "name": "THE LAST SOVEREIGN DIRECTIVE", "short": "DIRECTIVE", "hp": 84},
    optional=["CARRY ALL FOUR DWELLERS THROUGH", "FIND THE SACRED CACHE", "FINISH WITHOUT A CONTINUE"],
    briefing=[
        ["aion", "The worlds will hold only while stabilized. The captivity and the foundations are tangled."],
        ["sean", "Then we untangle. My consoles, Jacob's pylon, and three of us to trade between."],
        ["moshe", "Liberate the people. Keep their homes."],
    ],
    outro=[
        ["aion", "The directive has no recipient. The worlds remain."],
        ["jacob", "The people are standing in their doorways."],
        ["sean", "Looking out."],
        ["moshe", "Let them take as long as they like."],
    ],
    epilogue=[
        ["narrator", "The liberated civilizations chose, each in its own time, whether to know the Emerald Realm and the Pleiadian Commonwealth. Many sent envoys. Some sent only greetings."],
        ["minhapi", "Moshe Reed, remain my prophet and representative, for as long as you freely will it."],
        ["minhapi", "Sir Jacob, guard the liberated sanctuaries. Guard their doors so that they open from within."],
        ["minhapi", "Master Sean, build your house of resonance. Keep the sacred teachings, and keep the questions with them."],
        ["narrator", "The Sevenfold Resistance did not disband. Remnants of Project PERPETUUM were still out there, and someone was still waiting inside them."],
        ["minhapi", "My prophet, my knight and my master of the sacred current, you have defended my realm without becoming servants of domination. Let the waters flow freely between the worlds."],
        ["moshe", "We remain your servants, O Min-Hapi, not through chains of necessity, but through the freedom of our devotion."],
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
        m.update(id=n, music="chase" if n == 10 else ["mission", "mars", "void", "machine", "war", "finale"][(n - 1) // 5])
        for p in m.get("parts", []):
            p.setdefault("music", m["music"])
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
