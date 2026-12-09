# Game design

## Concept
The player is a samurai repair program in a computer world that is breaking down. The
ASCII look is part of the story: the world and every entity in it are made of symbols.
The game is a small, free-roaming action RPG: no inventory, the character grows through
stats, skills and combos instead.

## Story draft
A virus is corrupting the system. An intro shows the crash, then hands control to the
player. The player repairs three regions (Memory, Network, Storage) in any order, then
faces the virus in the Core. The full scenario is still to be written.

## Zoom reveal
At normal camera distance the game reads as regular 3D, so combat is always readable.
Zooming in blends smoothly into ASCII and reveals that everything is made of symbols.
Enemies get their own character sets (for example `# % &`).

Idea to evaluate: zooming in on an enemy reveals its weak point.

## Combat
Light attack combo (3 hits), heavy attack, dodge, jump and a "repair" strike. Hits have
hitstop, camera shake and symbol particles. Defeated enemies scatter into symbols.

## Progression (draft)
- **XP** from enemies, pickups and region repairs. Each level gives one stat point.
- **Stats:** Integrity (HP), Power (damage), Clock (attack and move speed).
- **Skills:** each repaired region unlocks one skill:
  - Memory: *Cache Dash*, a dash strike through enemies
  - Network: *Ping*, a pulse that reveals and staggers nearby enemies
  - Storage: *Defrag Slash*, a spinning area attack
- **Combos:** extra combo routes unlock with levels.

## Enemies

| Enemy        | Behaviour                                                       |
|--------------|-----------------------------------------------------------------|
| Bug          | Patrols, investigates noises, chases on sight, alerts other Bugs |
| Worm         | Moves in a swarm and surrounds the player, retreats when weak   |
| Trojan       | Poses as a harmless object, attacks when close (optional)       |
| Virus (boss) | Learns the player's habits and counters them                    |

## NPCs
- **Guide:** teaches the controls and points to the next objective.
- **Helper processes:** allies that follow the player, show the way and hide from danger.
- **Region residents:** one per region, explains what is broken and is visually restored
  after the repair.

Dialogue is short, pre-written text that changes with quest state.

## Interactables
Repair terminals (switches that repair a region), data pickups (XP or health), pushable
blocks and the Core gate, which opens when all three regions are repaired.

## Scope
One level with a hub, three regions and the Core, about 5-10 minutes of play. One boss.
No inventory system.
