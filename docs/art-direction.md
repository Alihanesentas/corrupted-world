# Art direction

The world is the inside of a computer, drawn by a terminal. The ASCII filter picks a
character from each cell's **brightness**, so everything here is decided by value
(light vs dark) first and hue second.

## Core rules
1. **Value carries readability, hue carries identity.** Two objects with the same
   brightness turn into the same characters. Separate gameplay objects by brightness.
2. **Dark world, bright signals.** Floors and walls stay dark (value ≤ 35%). Light comes
   from emissive lines, screens and guidance lights. Dark areas become spaces (` `) and
   `.`, which keeps the ASCII view clean.
3. **Brightness ladder** (brightest first):
   1. Player, interactables, objective lights
   2. Enemies (saturated, so they stand out by hue too)
   3. Allies and NPCs
   4. Region accents (emissive strips, cables, screens)
   5. Architecture (walls, floor): darkest
4. **Chunky silhouettes.** Low-poly, large shapes, no fine detail or noisy textures; the
   filter turns detail into noise. Flat colours or simple gradients, no photo textures.
5. **Few real lights.** Mostly emissive materials plus one directional light per area
   (performance on M1, and emissive reads better through the filter).

## Palettes
Base = architecture, Accent = emissive lines and screens, Glow = guidance lights.

| Area | Base | Accent | Glow | Idea |
|---|---|---|---|---|
| Hub | `#0A0F14` | `#9FB3C8` | `#E6F1FF` | Neutral kernel, cool white |
| Memory | `#0B1F12` | `#33FF66` | `#B8FFC9` | Green phosphor terminal |
| Network | `#08131F` | `#2EC5FF` | `#B5ECFF` | Cyan data streams |
| Storage | `#1F1608` | `#FFB000` | `#FFE2A1` | Amber monitor, archives |
| Core | `#1A0710` | `#FF2E63` | `#FFC2D1` | Infected heart of the system |

**Corruption** (unrepaired regions, enemies): magenta `#FF2EC4` with glitch flicker.
After a repair, the region loses the magenta and its accent colour becomes steady.

## Characters
| Who | Colour | Brightness | Notes |
|---|---|---|---|
| Samurai (player) | Ivory `#F2EFE6`, gold katana glow `#FFD166` | Highest | Must read at 5 m on every region palette |
| Enemies | Magenta-red `#FF2E63` / `#FF2EC4` | High | Same corruption family as the Core |
| Helper processes | Teal `#3DDBD9` | Medium | Friendly, never red or magenta |
| Guide | White with teal accent | Medium-high | Stands out in the hub |
| Virus boss | Magenta core with black shell | Changes by phase | |

## ASCII character sets
| Use | Characters (dark → bright) |
|---|---|
| Default (world) | ` .:-=+*#%@` |
| Enemies (stage 2.6, optional) | ` .;!?&$#` (looks broken) |
| Player (optional) | ` .-/\|#@` (blade-like strokes) |

## Font
**JetBrains Mono** (SIL Open Font License 1.1). Used for the ASCII glyph atlas and the UI.
Alternatives if it reads badly at small cell sizes: IBM Plex Mono or Source Code Pro (both OFL).
Font files go to `assets/fonts/` with a line in `assets/CREDITS.md`.

## UI
Terminal style: monospace text, thin 1 px frames, region accent colour for highlights,
no rounded panels. World-space prompts use the same font.

## Asset sourcing (hybrid)
- **Characters:** rigged CC0 models with animations from free packs, recoloured to the
  palettes above. The samurai needs idle, walk, run, attack, dodge, hit and death.
- **Environment and props:** built from Godot primitives and CSG (boxes, cylinders,
  extruded paths) plus emissive materials. Server racks, cables, terminals and data
  pillars are simple to model this way and look right through the filter.

## Shader check (stage 1.12)
Rough shader on `rendering/ascii/ascii_test.tscn` (Memory palette, cell 10 px):
- The brightness ladder works: terminal reads as `@`, the samurai as `#`/`*` with the gold
  cape separate, the floor strip as `#`, the floor as `.`.
- **Enemies need more light.** A magenta enemy with emission 0.6 only reaches `=`. Use
  emission ≥ 1.2 or a lighter magenta so enemies sit second on the ladder.
- **Architecture needs emissive edges.** Dark walls turn into dots, and unlit faces into
  black holes. Every wall, slab and platform gets an emissive trim in the region accent.
- Screen-texture mipmaps in Godot are blurred, so the shader averages a few sharp samples
  per cell instead of reading a mip level.
