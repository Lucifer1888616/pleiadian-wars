# SPDX-License-Identifier: MIT
## Tuning for the three disciples and the rank-and-file enemies.
extends RefCounted

const ORDER := ["moshe", "jacob", "sean"]

const HEROES := {
	"moshe": {
		"name": "MOSHE REED", "title": "PROPHET AND COMMANDER",
		"hp": 6, "speed": 82.0, "pistol": 50, "rifle": 0, "melee": 2, "reach": 22.0,
		"special": "PROPHETIC RESONANCE", "tech": "HARMONIC SHIELD (HOLD)", "heavy": "RESONANCE BLADE",
		"ratings": {"COMBAT": 8, "SPEED": 8, "DEFENSE": 7, "ESPIONAGE": 9, "RESONANCE": 9},
	},
	"jacob": {
		"name": "SIR JACOB", "title": "KNIGHT OF THE SACRED CURRENT",
		"hp": 9, "speed": 62.0, "pistol": 30, "rifle": 45, "melee": 4, "reach": 28.0,
		"special": "BASTION OF MIN-HAPI", "tech": "ARMORED CHARGE", "heavy": "GRAVITY HAMMER",
		"ratings": {"COMBAT": 10, "SPEED": 5, "DEFENSE": 10, "ESPIONAGE": 4, "RESONANCE": 7},
	},
	"sean": {
		"name": "MASTER SEAN", "title": "MASTER OF RESONANCE",
		"hp": 5, "speed": 102.0, "pistol": 44, "rifle": 0, "melee": 2, "reach": 27.0,
		"special": "OPEN CURRENT", "tech": "CAMOUFLAGE", "heavy": "DEFLECTING STAFF",
		"ratings": {"COMBAT": 6, "SPEED": 10, "DEFENSE": 5, "ESPIONAGE": 10, "RESONANCE": 9},
	},
}

## Bosses. w/h: hit box. flies: hovers and sweeps. attacks: chosen at random.
const BOSSES := {
	"commander": {"w": 26.0, "h": 60.0, "speed": 46.0, "attacks": ["volley", "volley", "lob", "leap"]},
	"siege": {"w": 26.0, "h": 60.0, "speed": 26.0, "attacks": ["volley", "quake", "charge", "lob"]},
	"hunter": {"w": 26.0, "h": 60.0, "speed": 66.0, "attacks": ["blink", "fan", "charge", "blink"]},
	"walker": {"w": 56.0, "h": 68.0, "speed": 20.0, "attacks": ["low", "lob", "volley", "low"]},
	"construct": {"w": 40.0, "h": 40.0, "speed": 0.0, "flies": true, "shields": true,
		"attacks": ["rain", "aimed", "aimed", "rain"]},
	"varkon": {"w": 26.0, "h": 60.0, "speed": 60.0, "attacks": ["volley", "leap", "lob", "volley"]},
	"warden": {"w": 28.0, "h": 60.0, "speed": 34.0, "attacks": ["charge", "quake", "volley", "flames"]},
	"forge": {"w": 52.0, "h": 70.0, "speed": 16.0, "attacks": ["flames", "lob", "low", "quake"]},
	"zhakareth": {"w": 28.0, "h": 62.0, "speed": 30.0, "shields": true,
		"attacks": ["blink", "fan", "flames", "rain", "volley"]},
	"gunship": {"w": 72.0, "h": 34.0, "speed": 0.0, "flies": true,
		"attacks": ["aimed", "bombs", "aimed", "rain"]},
	"sentinel": {"w": 56.0, "h": 56.0, "speed": 34.0, "attacks": ["charge", "fan", "brood", "charge"]},
	"prototype": {"w": 26.0, "h": 60.0, "speed": 76.0, "attacks": ["volley", "leap", "charge", "blink"]},
	"guardian": {"w": 44.0, "h": 72.0, "speed": 22.0, "shields": true,
		"attacks": ["low", "rain", "quake", "fan"]},
	"shepherd": {"w": 28.0, "h": 66.0, "speed": 30.0, "attacks": ["flames", "blink", "rain", "brood", "fan"]},
	"architect": {"w": 30.0, "h": 68.0, "speed": 48.0, "shields": true,
		"attacks": ["blink", "fan", "flames", "bombs", "volley", "brood"]},
	"automaton": {"w": 52.0, "h": 60.0, "speed": 40.0, "shields": true, "brood": "crawler",
		"attacks": ["charge", "low", "fan", "brood", "quake"]},
	"titan": {"w": 40.0, "h": 72.0, "speed": 24.0, "attacks": ["quake", "low", "lob", "charge", "volley"]},
	"mnemonic": {"w": 56.0, "h": 72.0, "speed": 0.0, "shields": true, "brood": "crawler",
		"attacks": ["rain", "flames", "aimed", "brood", "fan"]},
	"interrogator": {"w": 28.0, "h": 64.0, "speed": 44.0, "attacks": ["blink", "flames", "fan", "volley", "charge"]},
	"counterfeit": {"w": 22.0, "h": 46.0, "speed": 80.0, "shields": true,
		"attacks": ["volley", "leap", "blink", "charge", "volley", "lob"]},
	"trialkeeper": {"w": 30.0, "h": 68.0, "speed": 46.0, "attacks": ["volley", "leap", "fan", "quake", "blink"]},
	"hexagon": {"w": 56.0, "h": 60.0, "speed": 0.0, "flies": true, "shields": true, "attacks": ["aimed", "rain", "bombs"]},
	"exec_command": {"w": 28.0, "h": 66.0, "speed": 52.0, "brood": "crawler", "attacks": ["volley", "brood", "lob", "leap"]},
	"exec_walls": {"w": 40.0, "h": 72.0, "speed": 24.0, "attacks": ["charge", "quake", "low", "lob"]},
	"exec_dimension": {"w": 28.0, "h": 66.0, "speed": 60.0, "attacks": ["blink", "fan", "flames", "blink"]},
	"nekhar": {"w": 60.0, "h": 76.0, "speed": 18.0, "faces": true, "lives": 2, "brood": "crawler",
		"revive": "NEKHAR-6 INSISTS UPON ITS PERPETUITY", "attacks": ["volley"]},
	"directive": {"w": 48.0, "h": 56.0, "speed": 0.0, "flies": true, "brood": "cherub",
		"attacks": ["aimed", "rain", "flames", "brood", "bombs"]},
	"archon": {"w": 30.0, "h": 68.0, "speed": 32.0, "attacks": ["flames", "lob", "fan", "quake"]},
	"impostor": {"w": 44.0, "h": 70.0, "speed": 0.0, "flies": true, "attacks": ["aimed", "rain", "aimed", "bombs"]},
	"seraph": {"w": 48.0, "h": 56.0, "speed": 0.0, "flies": true, "shields": true, "brood": "cherub",
		"attacks": ["rain", "aimed", "brood", "bombs"]},
	"warmaster": {"w": 34.0, "h": 72.0, "speed": 42.0, "lives": 2,
		"attacks": ["volley", "charge", "quake", "lob", "leap"]},
	"destroyer": {"w": 56.0, "h": 74.0, "speed": 26.0, "brood": "crawler", "faces": true, "attacks": ["volley"]},
}

## The Sixfold Destroyer changes its law as it weakens: one face per sixth.
const FACES := [
	["AUTHORITY", ["volley", "low"]], ["HIERARCHY", ["brood", "volley"]], ["CONQUEST", ["charge", "quake"]],
	["ASSIMILATION", ["blink", "fan"]], ["SACRIFICE", ["flames", "lob"]], ["PERPETUITY", ["rain", "bombs", "fan"]],
]

## range: how far they notice you. cool: seconds between attacks.
const ENEMIES := {
	"legionnaire": {"sheet": "legionnaire", "hp": 2, "speed": 34.0, "range": 165.0, "cool": 1.9, "aim": 0.55, "score": 100},
	"acolyte": {"sheet": "acolyte", "hp": 2, "speed": 72.0, "range": 150.0, "cool": 1.2, "aim": 0.3, "score": 150},
	"trooper": {"sheet": "trooper", "hp": 5, "speed": 24.0, "range": 175.0, "cool": 2.2, "aim": 0.7, "score": 300},
	"mantid": {"sheet": "mantid", "hp": 3, "speed": 56.0, "range": 160.0, "cool": 1.6, "aim": 0.4, "score": 200},
	"mercenary": {"sheet": "mercenary", "hp": 3, "speed": 50.0, "range": 170.0, "cool": 1.8, "aim": 0.45, "score": 200},
	"guard": {"sheet": "guard", "hp": 4, "speed": 38.0, "range": 160.0, "cool": 1.7, "aim": 0.5, "score": 250},
	"inquisitor": {"sheet": "inquisitor", "hp": 4, "speed": 28.0, "range": 185.0, "cool": 2.6, "aim": 0.7, "score": 350},
	"turret": {"sheet": "turret", "hp": 3, "speed": 0.0, "range": 160.0, "cool": 2.6, "aim": 0.8, "score": 250},
	"hatchling": {"sheet": "hatchling", "hp": 1, "speed": 78.0, "range": 190.0, "cool": 0.9, "aim": 0.25, "score": 120},
	"vessel": {"sheet": "vessel", "hp": 5, "speed": 40.0, "range": 160.0, "cool": 1.4, "aim": 0.45, "score": 300},
	"usher": {"sheet": "usher", "hp": 3, "speed": 36.0, "range": 175.0, "cool": 1.8, "aim": 0.55, "score": 250},
	"sentry": {"sheet": "sentry", "hp": 3, "speed": 42.0, "range": 180.0, "cool": 1.6, "aim": 0.5, "score": 250},
	"crawler": {"sheet": "crawler", "hp": 2, "speed": 70.0, "range": 190.0, "cool": 1.0, "aim": 0.3, "score": 150},
	"enforcer": {"sheet": "enforcer", "hp": 6, "speed": 24.0, "range": 175.0, "cool": 2.3, "aim": 0.7, "score": 350},
	"echo": {"sheet": "moshe", "hp": 3, "speed": 0.0, "range": 0.0, "cool": 9.0, "aim": 0.5, "score": 300},
	"priest": {"sheet": "priest", "hp": 3, "speed": 34.0, "range": 180.0, "cool": 1.9, "aim": 0.6, "score": 250},
	"pleiad": {"sheet": "pleiad", "hp": 2, "speed": 36.0, "range": 165.0, "cool": 1.9, "aim": 0.55, "score": 100},
	"cherub": {"sheet": "cherub", "hp": 2, "speed": 48.0, "range": 190.0, "cool": 2.2, "aim": 0.5, "score": 200},
	"drone": {"sheet": "drone", "hp": 1, "speed": 40.0, "range": 180.0, "cool": 2.4, "aim": 0.5, "score": 150},
}
