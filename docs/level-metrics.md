# Level metrics

Fixed sizes the map is built around. Units are metres (1 Godot unit = 1 m). Build the
greybox with these numbers so the world still fits once the real mechanics arrive.
Values marked *start* are first guesses to tune in stage 4 or 5; anything else needs a
team decision before it changes.

## Player
| Metric | Value | Notes |
|---|---|---|
| Height / capsule radius | 1.8 / 0.35 | Player model is scaled to this |
| Top speed | 4.5 m/s | Was 6; lowered 11 Dec 2026 (x) because the map went by too fast. Walk/run blend comes from acceleration and analog input |
| Jump height | 1.2 m | Gravity ≈ 19.6 m/s², jump velocity ≈ 6.9 m/s (apex ≈ 0.35 s) |
| Max floor slope | 40° | `floor_max_angle` |
| Highest jumpable ledge | 1.0 m | Anything taller blocks the player |
| Widest jumpable gap | 3 m | A full run jump carries ~3.15 m at 4.5 m/s; an air dodge adds more, but do not build gaps that need it |
| Dodge distance | 4 m | *start*; also once in the air per jump (gravity keeps working) |
| Light / heavy attack reach | 2 m / 2.5 m | *start*, melee strikes |
| Cable lash reach | 4-6 m | *start*, decided in stage 4 |

**Stairs:** `CharacterBody3D` does not step up on its own. Use ramps (≤ 35°), or stairs whose
collision is a hidden ramp.

## Spaces
| Metric | Value |
|---|---|
| Narrowest walkable corridor | 3 m |
| Corridor where fights happen | ≥ 5 m |
| Combat arena (region) | 15-25 m across |
| Boss arena (Core) | ~30 m across |
| Door opening | 2 m wide, 2.5 m high |
| Wall height that reads as a wall | ≥ 3 m; walls in front of the player fade out, so keep the side facing the camera simple |
| Low cover / maze walls (Storage) | 1.5-2.5 m, so the player stays visible from above |
| Hidden path (Memory → quarantine room → Network) | 3 m wide, 3 m walls; doors at both ends 2 × 2.5 m |
| Hidden path exit ramp | 6 m run, 3 m rise (26.6°), no steps; side walls stay ≥ 3 m above the walking surface (6 m), so nobody falls off the map |
| Side room (quarantine room) | 16 × 16 m inside, 3 m walls; three 1.5 m low covers; two router pillars (r 0.95 m, 4 m) frame the exit door |
| Two-level side room (dead link) | 18 × 20 m inside; upper floor 3 m on the north side only (5 × 5 and 4 × 5 m platforms, 6 m bridge, 26.6° ramp), 1 m rails on inner edges, outer walls ≥ 3 m above the walking surface (6 m) |
| Dead link obstacles | three server boxes (2 × 1.5 × 4 m) with a 2 m gap between two of them; two router pillars (r 0.95 m, 4 m); every obstacle ≥ 1.6 m (here ≥ 2 m) from walls and from each other |
| Dead link paths | hidden entry corridor 3 m wide, about 19 m with two turns (about 4.5 s); return passage 3 m wide, 3 m long; all doors 2 × 2.5 m |
| Two-level side room (recycle bin) | 20 × 20 m inside (4-5 enemies); upper floor 3 m on the north side only (6 × 5 and 8 × 5 m platforms, 6 m bridge, 26.6° ramp along the east wall), 1 m rails on inner edges, outer walls ≥ 3 m above the walking surface (6 m) |
| Recycle bin obstacles | three shelves at Storage maze-wall size (0.8 × 2 m, 4.42 m long); two server boxes (4 × 1.5 × 2 m) with a 2 m gap; every obstacle ≥ 2 m from walls and from each other |
| Recycle bin paths | hidden entry corridor from Storage's south-east dead end: 3 m wide, L-shaped, about 18 m (about 3.8 s); exit passage to the south corridor 3 m wide, 10 m long; all doors 2 × 2.5 m |

## Map
| Metric | Value |
|---|---|
| Whole level | about 150 × 150 m |
| Hub | about 30 m across, central |
| Each region (Memory, Network, Storage) | about 40 × 40 m |
| Hub → region walk | 5-8 s (30-50 m) |
| Crossing the whole map | about 30 s without fights |

Target play time is 5-10 minutes, mostly combat, dialogue and repairs, not walking.

## Camera
| Metric | Value |
|---|---|
High, iso-like follow camera (decided 9 Dec 2026, see `docs/design.md`).

| Metric | Value |
|---|---|
| Pitch (looking down) | about 50° (*start*) |
| Default distance | 15 m (*start*) |
| Zoom range | 3-28 m (*start*; 15 Dec 2026: 9-18 → 6-18 → 4-22 → 3-28 so glyphs are crisp up close and the far view is wide and fine) |
| Field of view | about 30° (*start*) |
| Yaw | fixed; optional 45° steps |
| ASCII | always on; zoom changes glyph rows on screen (*start*: 28 rows at 3 m, 180 rows at 22 m and beyond) |
| What fits on screen | about 25 × 15 m of ground at default distance |

Walls between the camera and the player fade out (see Spaces). No ceilings over walkable
areas, or they are hidden from the camera.

## Navigation
| Metric | Value |
|---|---|
| Agent radius / height | 0.4 / 1.8 |
| Max climb / max slope | 0.25 m / 40° |
| Navmesh cell size / height | 0.1 / 0.05 (also the map's, `project.godot` → `navigation/3d`) |
| Smallest kept island | `region_min_size` 25 → 25² cells = 6.25 m² (pillar, box and wall tops vanish) |
| Walkable width left | 2 m door or gap → about 1.1-1.2 m; 3 m path → about 2.2 m |

Rebuilding the walk map (one command, when to run it, doors): `world/navigation/README.md`.

## Props and characters
| Thing | Size |
|---|---|
| Repair terminal | 1.2 m high, interaction radius 2 m |
| Pushable block | 1 m cube |
| Pickup | 0.5 m, floats at 1 m |
| Bug | about 1 m tall |
| Worm segment | about 0.6 m |
| Helper NPC | about 1.2 m tall |
| Virus boss | 4-5 m tall |
