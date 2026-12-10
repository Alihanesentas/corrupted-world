# Map layout

One level, about 160 × 160 m, built around `docs/level-metrics.md`. A safe hub in the
middle, three regions the player repairs in any order, and the Core behind a gate.
Coordinates are Godot metres: x = east, -z = north, y = up. Each area is its own scene
under `world/regions/`, instanced in `world/world.tscn`.

```
                         z = -80
               ┌───────────────────────┐
               │   MEMORY  (green)     │   easy
               │   RAM-slab lanes      │   4 Bugs
               │   [T] on ramp, far end│
               └──────────┬────────────┘
                          │ 25 m corridor, green floor strip
 ┌───────────────┐   ┌────┴────┐   ┌───────────────┐
 │ STORAGE       │   │   HUB   │   │ NETWORK       │
 │ (amber)  hard ├───┤ (white) ├───┤ (cyan) medium │
 │ shelf maze    │   │ Guide   │   │ pillars +     │
 │ vault door,[T]│   │ Helper  │   │ cable bridges │
 └───────────────┘   └────┬────┘   └───────────────┘
x = -80                   ║ Core gate (3 lock lights)            x = 80
                     ┌────╨────┐
                     │  CORE   │   boss arena, 30 m
                     │ (red)   │   pillars for cover
                     └─────────┘
                         z = 80
[T] = repair terminal
```

## Areas

| Area | Centre | Size | Layout idea | Enemies | Interactables |
|---|---|---|---|---|---|
| Hub (Kernel) | (0, 0) | Ø 30 m | Round plaza. Three coloured floor strips lead out to the regions; the Core gate is south. | None (safe) | Guide, Helper, Core gate |
| Memory | (0, -60) | 40 × 40 m | Long parallel slabs (RAM sticks) make lanes: clear patrol routes and line-of-sight breaks. Terminal on a raised platform at the far end, reached by a ramp. | 4 Bugs | Terminal, pushable block to reach a pickup ledge, pickups |
| Network | (60, 0) | 40 × 40 m | Router pillars joined by cable bridges over a lower floor. Height changes: ramps, ≤ 1 m ledges, ≤ 3 m gaps. Terminal on the central router tower. | 2 Bugs on bridges, 1 Worm swarm below | Terminal, pickups |
| Storage | (-60, 0) | 40 × 40 m | Archive shelving maze with 5 m corridors and blind corners. Terminal inside a vault; a switch elsewhere opens the vault door. | 3 Bugs, 1 Worm swarm, Trojan (optional) | Switch + vault door, terminal, pickups |
| Core | (0, 60) | Ø 30 m arena | Circular arena with 4 pillars for cover. Entered through the gate and a short corridor. | Virus boss | Core gate |

Corridors from the hub edge to each region are about 25 m long and at least 5 m wide.

## How the layout guides the player
- **Light, not text:** each corridor has a dim floor strip with the region's glyph texture.
  Repaired regions turn their strip steady; unrepaired ones flicker with broken glyphs.
- **Landmarks:** every region has one tall glowing object visible from the hub (Memory: slab
  tower, Network: router tower, Storage: archive spire). From the high camera they read by
  brightness and shape, not by colour (see `docs/art-direction.md`, 9 Dec 2026 change).
- **Core gate:** three lock lights, one per region, light up as regions are repaired.
- **Terminals** are the brightest objects in each region (art direction brightness ladder).

## Difficulty
Regions differ in difficulty (Memory easy, Network medium, Storage hard). The guide suggests
that order, but the player may choose freely. Open question for the team: should difficulty
also rise with each repair (for example a system alert level that adds enemies to the
remaining regions)? That keeps the rubric's "difficulty rises gradually" true in any order.

## Rubric checklist
- One level with distinct areas: hub, three regions, Core
- Lighting guides the player: floor strips, landmarks, gate lights
- NavMesh across the whole level: every area is walkable ground connected by corridors
- At least two interactable types: terminals and switches, doors, pickups, pushable blocks
