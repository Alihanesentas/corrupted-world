# Game design

## Concept
The player is a repair program in a computer world that is breaking down. The ASCII look
is part of the story: the world and every entity in it are made of symbols.

## Story draft
A virus is corrupting the system. The player repairs three regions (Memory, Network,
Storage) in any order, then faces the virus in the Core. The full scenario is still to
be written.

## Zoom reveal
From far away the world looks close to normal 3D. Zooming in transitions smoothly to
show that everything is made of ASCII symbols. Enemies get their own character sets
(for example `# % &`).

Idea to evaluate: zooming in on an enemy reveals its weak point.

## Combat
Melee attacks, dodging and a "repair" strike. Defeated enemies scatter into symbols.

## Enemies

| Enemy        | Behaviour                                         |
|--------------|---------------------------------------------------|
| Bug          | Patrols, chases on sight                          |
| Worm         | Moves in a swarm and surrounds the player         |
| Trojan       | Poses as a harmless object, attacks when close    |
| Virus (boss) | Learns the player's habits and counters them      |

## Guide NPCs
- **Helper process:** teaches the controls and points to the next objective.
- **Region residents:** one per region, explains what is broken and is visually restored
  after the repair.

Dialogue is short, pre-written text that changes with quest state.

## Scope
One small map (2-3 minutes to walk across), three points of interest, one boss.
No large map or inventory system.
