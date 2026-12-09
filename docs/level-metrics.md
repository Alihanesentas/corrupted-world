# Level metrics

Fixed sizes the map is built around. Units are metres (1 Godot unit = 1 m). Build the
greybox with these numbers so the world still fits once the real mechanics arrive.
Values marked *start* are first guesses to tune in stage 4 or 5; anything else needs a
team decision before it changes.

## Player
| Metric | Value | Notes |
|---|---|---|
| Height / capsule radius | 1.8 / 0.35 | Samurai model is scaled to this |
| Top speed | 6 m/s | Walk/run blend comes from acceleration and analog input |
| Jump height | 1.2 m | Gravity ≈ 19.6 m/s², jump velocity ≈ 6.9 m/s (apex ≈ 0.35 s) |
| Max floor slope | 40° | `floor_max_angle` |
| Highest jumpable ledge | 1.0 m | Anything taller blocks the player |
| Widest jumpable gap | 3 m | |
| Dodge distance | 4 m | *start* |
| Light / heavy attack reach | 2 m / 2.5 m | *start* |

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
| Wall height that reads as a wall | ≥ 3 m |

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
| Default distance (`SpringArm3D` length) | 5 m |
| Zoom range | 1.2-8 m |
| ASCII fully on / fully off | ≤ 2 m / ≥ 4 m (*start*, tuned in 2.3) |
| Pitch limits | -60° to +25° |

Leave at least 1.5 m above the player's head in indoor spaces so the camera has room.

## Navigation
| Metric | Value |
|---|---|
| Agent radius / height | 0.4 / 1.8 |
| Max climb / max slope | 0.25 m / 40° |
| Navmesh cell size / height | 0.25 / 0.25 (Godot default) |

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
