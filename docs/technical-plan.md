# Technical plan

## Project requirements
- Course project, 3D track. Godot 4.7.2 is approved by the instructor.
- Team of two, one shared project.
- Asset use is mandatory; third-party assets must be credited.
- Some open-world mechanics.
- NPC and enemy AI carries the most weight. Classic game AI is enough, no machine learning.
- Grading checklist and team rules: `.claude/rubric.md`, `.claude/CLAUDE.md`.

## Godot building blocks

| Need            | Approach                                    |
|-----------------|---------------------------------------------|
| ASCII look      | Full-screen shader                          |
| Smooth zoom     | High follow camera plus shader cell size    |
| Perception      | Vision cone, line-of-sight raycast, noise events |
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
Detailed task board: `.claude/tasks.md`.
1. Setup: project skeleton, shared contracts
2. Vertical slice: player (light figure), camera, ASCII shader, cable combat, Bug enemy
3. Content: progression, Worm, helper NPCs, map, interactables, menus
4. Boss and polish
5. Build, README, video, presentation

## Open questions
- Exact deadline.
