# Technical plan

## Project requirements
- Must use Unity, Godot or Unreal Engine. Godot was chosen.
- 3D view.
- Asset use is mandatory.
- Some open-world mechanics.
- Enemy AI is graded.

## Godot building blocks

| Need            | Approach                                    |
|-----------------|---------------------------------------------|
| ASCII look      | Full-screen shader                          |
| Smooth zoom     | `SpringArm3D` camera plus shader parameter  |
| Pathfinding     | `NavigationRegion3D`, `NavigationAgent3D`   |
| Enemy decisions | State machines in GDScript                  |
| Boss            | Simple adaptation to player behaviour       |
| Combat          | `Area3D` hitboxes, `AnimationPlayer`        |
| NPC dialogue    | `Area3D` proximity plus text panel          |

## ASCII shader
1. Split the screen into small cells.
2. Measure the brightness of each cell.
3. Pick a character by brightness (` .:-=+*#@`).
4. Tint the character with the cell colour.

Per-enemy character sets need an extra mask pass and come in a second stage.

## Assets
Few and simple, low-poly and high contrast, since the filter hides fine detail.
Characters and animations, sounds and a monospace font; candidates are Kenney and
Quaternius. Level geometry can use Godot primitives. Check each licence before adding.

## Development machine
Apple M1, 8 GB RAM, about 18 GB free disk (December 2026). Keep the project light.

## Roadmap
1. Prototype: ground, cubes, capsule character, WASD, scroll zoom, ASCII shader
2. Character, camera, combat
3. Bug enemy, then the other enemy types
4. Map, repair objectives, NPCs, boss

## Open questions
- Is classic game AI enough for grading, or is machine learning required?
- Deadline and team size.
