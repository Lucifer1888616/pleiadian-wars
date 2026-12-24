# Game design

## Loop

Take a quest, train what it needs, gather and make equipment, face something
harder, open a new road.

## Ticks and movement

One tick is 0.6 s. The world is a square grid; walking is one tile a tick,
running two. The client interpolates between ticks.

## Skills

Thirty skills, 1 to 99. Experience for level L is
`floor(15 * (L-1)^2 * 1.04^(L-1))`: level 10 is about 1,700, level 25 about
22,000, level 99 about 6.7 million. Each has at least one way to train and a
mastery cape at 99. The Skills tab lists what every level unlocks.

## Combat

- **Melee** beats **archery** beats **sorcery** beats melee (about 20% either way).
- Attack sets melee accuracy, Strength its force. Stances choose where
  experience goes. Weapons have their own speed; some creatures are weak to
  slash or crush.
- One creature can fight you at a time.
- The Black Knight slams the ground: the tiles glow, then erupt three ticks later.

- The Obsidian High Priest raises a ward against one style at a time, in turn,
  cutting its damage by four fifths. Change weapon or wait.

## The two stories

The main story plays offline or online. *The Prophet's Road* is offline only,
with a fixed character, its own cast and save. In it the old roads are open
without main-story quests, and the war's places are closed. A scripted player
finishes it in about 18 minutes.

## Devotion

Wards (against one style), auras, and instant blessings. Held powers drain;
devotion returns on its own and faster at an altar.

## Death

You keep your three most valuable items, plus all tools and quest items. The
rest waits where you fell for 15 minutes, marked on the maps. You wake in
Greenriver, or in the Sanctuary once you have reached it.

## Equipment

Ten slots, all but the ring clearly visible. Two-handed weapons and shields
exclude each other. Eleven metal tiers from Bronze (Smithing 1) to Sevenfold
Sacred (99), each with 13 weapons and 6 armour pieces.

## Balance, as measured by the scripted player

The story to the Black Knight takes about 80 minutes, 45 of them mostly
training for him. The seven arms add about 20, and Act III 30 to 60. These are a bot's numbers, not a person's.
