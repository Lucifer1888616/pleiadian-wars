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

## range: how far they notice you. cool: seconds between attacks.
const ENEMIES := {
	"legionnaire": {"sheet": "legionnaire", "hp": 2, "speed": 34.0, "range": 165.0, "cool": 1.9, "aim": 0.55, "score": 100},
	"acolyte": {"sheet": "acolyte", "hp": 2, "speed": 72.0, "range": 150.0, "cool": 1.2, "aim": 0.3, "score": 150},
	"trooper": {"sheet": "trooper", "hp": 5, "speed": 24.0, "range": 175.0, "cool": 2.2, "aim": 0.7, "score": 300},
	"mantid": {"sheet": "mantid", "hp": 3, "speed": 56.0, "range": 160.0, "cool": 1.6, "aim": 0.4, "score": 200},
	"drone": {"sheet": "drone", "hp": 1, "speed": 40.0, "range": 180.0, "cool": 2.4, "aim": 0.5, "score": 150},
}
