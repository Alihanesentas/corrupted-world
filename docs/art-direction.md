# Art direction

The world is the inside of an old, dying computer, drawn by a terminal. **Tone: dystopian**
(see `docs/design.md`). The ASCII filter picks a character from each cell's
**brightness**, so everything here is decided by value (light vs dark) first, glyph shape
second and hue last.

> **Direction change, 9 Dec 2026.** The first version of this file used bright, separate
> colours per region (green, cyan, amber, red, magenta). It is replaced by a dim, almost
> black-and-white look with faded colour, a high iso-like camera and ASCII always on.
> The reference for mood is a screenshot set the team collected (dark ground, dense small
> glyphs, faded olive / teal / brown / cream). We take the mood, not another game's look.

## Core rules
1. **Value carries readability, glyph shape carries identity, hue only whispers.** Two
   objects with the same brightness turn into the same characters, so separate gameplay
   objects by brightness and by character set. Colour is a faint hint, never the only cue.
2. **Dark, but never empty.** From the high camera the floor fills most of the screen. A
   black floor turns into blank space and the screen looks dead. Floors get a dim value
   (about 15-25%) and their own glyph texture, so the ground reads as a quiet carpet of
   symbols. Only voids, pits and the sky are truly black.
3. **Brightness ladder** (brightest first):
   1. Player, interactables, objective lights
   2. Enemies (also their own broken character set)
   3. Allies and NPCs
   4. Landmarks and guidance (strips, cables, screens)
   5. Architecture: walls, then floor (dimmest that is not black)
4. **Silhouette first.** The camera is high and far, so characters are small. Shapes must
   read in a few cells: trailing cables, long scarf or coat, clear head shape. Low-poly,
   large shapes, no fine detail; the filter turns detail into noise.
5. **Few real lights.** Mostly emissive materials plus one directional light per area
   (performance on M1, and emissive reads better through the filter).

## Colour
> **Change, 15 Dec 2026 (x):** after comparing with an ASCII MMORPG reference, colour goes to
> **natural, about 0.8** (`tint_saturation`). Models keep their own colours; the dystopian tone
> now comes from black empty space, a dark sparse floor and few lights. The 0.35 text below is
> the old decision, kept for history.

The shader keeps only part of each cell's hue: `tint_saturation` on the ASCII material
(0 = pure black and white, 1 = full colour).

- **Default 0.35** (faded). Chosen because enemies and guidance stay readable by a hint
  of colour while the world still looks almost monochrome. Pure black and white (0) is
  still an option; the final value is decided after the first greybox under the shader.
- **Full colour (1) is not used:** it looks neon and breaks the dystopian tone.
- Scene colours are muted to begin with. Region identity comes mainly from glyph sets
  and architecture, colour only supports it.

| Area | Base (floor/walls) | Accent | Glyph texture idea | Idea |
|---|---|---|---|---|
| Hub | `#0C0D0E` | `#A8ADB0` grey | `. : -` | Quiet kernel, dust |
| Memory | `#0D100C` | `#8C9A6E` olive | `0 1 i !` | Rows of dead cells |
| Network | `#0B0F11` | `#5F8A8B` dim teal | `< > = -` | Signals still flowing |
| Storage | `#100E0B` | `#9A7E58` faded brown | `[ ] # =` | Dusty archive |
| Core | `#110B0B` | `#A0524A` rust red | `% & $ #` | Sick heart of the system |

**Corruption** (unrepaired regions, enemies): flicker, glyphs swapping to the broken set,
a slight rust or dull red tint. After a repair the region calms down: steady glyphs, no
flicker. It does not become bright or colourful.

## Characters
| Who | Value | Notes |
|---|---|---|
| Player (light figure, cables) | Highest | Pale grey-white; cables slightly brighter when attacking |
| Enemies | High | Broken character set, flicker, faint rust tint |
| Helper processes | Medium | Calm, steady glyphs |
| Guide | Medium-high | Stands out in the hub |
| Virus boss | Changes by phase | Dark shell, bright core |

`rendering/value_lift.gdshader` makes a textured model grey and bright, with a rim light
for the silhouette. Use it on the player model.

## ASCII character sets
Each kind of surface gets its own set, ordered dark → bright (stage 2.6, now core).

| Use | Characters |
|---|---|
| Default | ` .:-=+*#%@` |
| Floors (dim carpet) | ` .,:;i!` |
| Enemies (broken) | ` .;!?&$#` |
| Player (strokes) | ` .-/\|#@` |
| Region textures | see the Colour table |

Distinguishing models (10 Dec 2026): colour stays faint; each kind of model gets its own
character set instead. A mask pass tells the ASCII shader which set a cell uses (stage 2.6).
Cell size is 8 px: silhouettes read clearly and glyphs are still recognisable.

## Font
**JetBrains Mono** (SIL Open Font License 1.1). Used for the ASCII glyph atlas and the UI.
Alternatives if it reads badly at small cell sizes: IBM Plex Mono or Source Code Pro (both OFL).
Font files go to `assets/fonts/` with a line in `assets/CREDITS.md`.

## UI
Quiet terminal style: small monospace text, thin 1 px frames, a serif only for big titles
(optional), small diamond or bracket markers, faded cream or grey highlights. No rounded
panels, no bright colours. World-space prompts use the same font.

## Asset sourcing (hybrid)
- **Characters:** rigged CC0 models with animations from free packs, made grey and bright
  with `value_lift`. The player needs idle, walk, run, strike/cast, dodge, hit and death;
  cable attacks themselves are our own code.
- **Environment and props:** built from Godot primitives and CSG (boxes, cylinders,
  extruded paths) plus emissive materials. Server racks, cables, terminals and data
  pillars are simple to model this way and look right through the filter.

## Shader check (stage 1.12)
Rough shader on `rendering/ascii/ascii_test.tscn` (old Memory palette, cell 10 px,
low over-the-shoulder camera):
- The brightness ladder works: terminal reads as `@`, the floor strip as `#`, the floor
  as `.`.
- **Enemies need more light.** A magenta enemy with emission 0.6 only reaches `=`. Use
  emission ≥ 1.2 or a lighter colour so enemies sit second on the ladder.
- **Architecture needs emissive edges.** Dark walls turn into dots, and unlit faces into
  black holes. Walls, slabs and platforms get a dim emissive trim.
- Screen-texture mipmaps in Godot are blurred, so the shader averages a few sharp samples
  per cell instead of reading a mip level.

Follow-up checks (9 Dec 2026):
- **Dark textured models vanish.** A dark red armoured model became floor-like dots.
  Fixed by `value_lift` (grey, lifted to 55-100% value, rim light).
- **Colour amount:** renders at 0, 0.35 and 1. At 0 the enemy only differs by glyph
  shape; at 0.35 it is easy to spot and the world still looks nearly monochrome.
- **High camera:** from 50° the floor is most of the screen; with the old "dark floor"
  rule the screen was almost empty. Hence rule 2 (dim floor with its own glyph texture)
  and a smaller cell (about 6 px at 1152 × 648).
