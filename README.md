# System of a Down

A 3D action RPG rendered as ASCII. You are `repair.exe`, a repair program with a blade and a data
cable, inside a computer system that a virus is tearing apart. Clear the Bugs, Worms and Trojans in Memory,
Network and Storage, repair each region's terminal with real shell commands, wire the Core's
gate and defeat the Virus.

- **Course:** CSE 4213 · **Track:** 3D
- **Engine:** Godot 4.7.2 (standard build, GDScript)
- **Team:** Alihan Esentaş (x), Muhammed Salih Yeşilay (y)
- **Play time:** about 10 minutes

## Running the game

**Windows build:** the build is a single file, `System of a Down.exe` (64-bit). There is nothing
to install and no other file is needed: copy it anywhere and double-click it. The file is not
code-signed, so Windows SmartScreen may show a warning on the first launch: choose
**More info**, then **Run anyway**.

**macOS build:** unzip `System of a Down.zip` and open `System of a Down.app`. The build is
ad-hoc signed, so on another Mac Gatekeeper blocks the first launch: right-click the app and
choose **Open**, or run

```sh
xattr -cr "System of a Down.app"
```

**From source:** open `project.godot` in Godot 4.7.2 and press F5 (main menu) or F6 on
`game/game.tscn`.

**Building:** `GODOT=/path/to/Godot tools/release/build_macos.sh` writes
`build/macos/System of a Down.zip` and then runs the packed game headless to check that the
console has no script errors. You need the 4.7.2 export templates once
(Editor → Manage Export Templates).

**Real Linux in the terminals (optional):** with Docker running (Docker Desktop or Colima),
the repair terminals open a real Alpine Linux container instead of the built-in shell. The
main menu offers to install it. Without Docker the built-in shell is used, and the game is
complete either way.

## Controls

| Action | Keyboard / mouse | Gamepad |
|---|---|---|
| Move | W A S D | Left stick |
| Jump | Space | A |
| Dodge | Shift | B |
| Light attack / left weapon | Left mouse | X |
| Heavy attack / right weapon | Right mouse | Y |
| Repair strike | F | RB |
| Interact, talk, open terminal | E | LB |
| Skills | 1 2 3 4 5 | D-pad (skills 1-4) |
| Stats, perks, skills (Tab screen) | Tab | Back |
| Map | M | |
| Inventory | I | |
| Zoom | Mouse wheel | |
| Pause | Esc | Start |
| Skip a cinematic | hold Esc | |
| ASCII view on / off | F2 | |
| AI debug view | F1 | |

In a terminal: type commands, Enter runs, Tab completes, ↑/↓ history, mouse wheel, touchpad or
PageUp/PageDown scroll, `help`, `man <command>`, `hint`, `commit` when the repair is done.

## Features and the rubric

The game is submitted for the **3D track**. Each row is one criterion of the 3D rubric.

| Criterion | What we built | Where |
|---|---|---|
| NPC and enemy AI (25) | Five agents on the NavMesh, each with its own state machine of 4+ states: Bug, Worm swarm, Trojan, Helper (ally) and the Virus boss. Perception: view cone + line-of-sight raycast; Bugs and Worms alert nearby enemies. A combat director takes turns between attackers. The Virus learns the player's weapon and dodge habits over 3 phases. NPCs: Guide, Helper and three region experts with tasks. | `components/state_machine.gd`, `ai/perception.gd`, `ai/enemy_alarm.gd`, `ai/navigation.gd`, `ai/combat_director.gd`, `enemies/`, `npcs/` |
| Player control and camera (15) | `CharacterBody3D` with acceleration, jump, dodge with i-frames, slopes; Input Map actions; two weapons with combos and takedowns. Camera rig with spring-arm collision and wall cut-out. | `player/`, `camera/camera_rig.gd`, `rendering/cutout/` |
| Core loop and game state (10) | Clear goal (repair three regions, wire the Core gate, beat the Virus). Winning ends on the victory screen; dying shows "PROCESS TERMINATED", costs one of three lives and respawns at the last checkpoint; losing the last life opens the game over screen (continue from the checkpoint, new run or main menu). Main menu, pause, restart. Central `GameState` autoload. Git-like save: checkpoints commit, quitting pushes, Continue checks out a commit. Intro and outro cinematics. | `autoload/game_state.gd`, `game/`, `save/`, `cinematics/`, `ui/menus/` |
| Level and environment (10) | One connected level: Hub base, corridors, Memory, Network, Storage, Core arena and hidden rooms, built from modular pieces. Light leads the way; the enemy walk map is baked for the whole level with door pieces. | `world/regions/`, `world/props/`, `world/navigation/` |
| 3D physics and interaction (8) | Rigidbody crates and pushable blocks, triggers, collision layers, raycasts; switches, doors, terminals, pickups, the Storage vault lock (players build a half and a full adder), the Core gate circuit. | `world/interactables/`, `world/terminal/`, `world/core_gate/` |
| UI and HUD (7) | HUD updated through `Events` signals, world-space enemy health bars and interaction prompts, map (M), Tab screen for stats, perks and skills, terminal and circuit panels. | `ui/`, `progression/screen/`, `world/interactables/repair_panel/` |
| Animation and visual feedback (8) | Rigged characters with locomotion blend trees and action states, enemy animation following agent speed, hit stop, screen shake, blood and glyph shatter, blade trail, level-up glow. The ASCII post-process is the art style. | `player/player_animator.gd`, `enemies/enemy_animator.gd`, `combat/vfx/`, `rendering/` |
| Audio (5) | Adaptive music that follows combat, 3D positional enemy sounds and region ambience, terminal sounds, volume sliders in the menu. All generated by our own tools. | `audio/`, `tools/make_sfx.gd`, `tools/make_music.gd` |
| Code architecture (7) | Small single-purpose components, data in `.tres` resources (enemies, attacks, scenarios, perks, cinematics), systems talk through the `Events` bus. 100+ headless tests in `tools/tests/`. | `components/`, `autoload/events.gd`, `tools/tests/` |
| Build, stability and performance (5) | Single-file Windows build; macOS export with a smoke test of the packed game. Frame rate, process time and memory checked with the Godot debugger's monitors. | `export_presets.cfg`, `tools/release/build_macos.sh` |

Every system has a short slide deck in `pres/` (index in `pres/README.md`).

## Teaching chapters

The repairs teach computer science on the way: processes and signals (`ps`, `kill -9`),
file permissions (`chmod`), routing (`route`, `ip route`), disk usage (`du`, `df`), logic
gates, binary addition (half and full adder) and more. Region experts give tasks that unlock
the clue cards for `hint`. What the player learned is listed at the end.

## Tests

```sh
GODOT=/path/to/Godot .claude/scripts/check.sh                       # style and import check
"$GODOT" --headless --path . --script tools/tests/test_perks.gd     # one test
```

## Credits

Third-party assets used in the game:

| Asset | Author | Licence | Used for |
|---|---|---|---|
| [Universal Animation Library (Standard)](https://quaternius.com/packs/universalanimationlibrary.html) | Quaternius | CC0 1.0 | Player and Guide model, animations |
| [Universal Animation Library 2 (Standard)](https://opengameart.org/content/universal-animation-library-2) | Quaternius | CC0 1.0 | Extra player animations |
| [Sci-Fi Essentials Kit (Standard)](https://quaternius.com/packs/scifiessentialskit.html) | Quaternius | CC0 1.0 | Bug model, Virus boss shell |
| [Easy Enemy Pack](https://quaternius.com/packs/easyenemy.html): Snake | Quaternius | CC0 1.0 | Worm model |
| [Animated Robot Pack](https://quaternius.com/packs/animatedrobot.html): Robot | Quaternius | CC0 1.0 | Helper model |
| [JetBrains Mono Regular](https://github.com/JetBrains/JetBrainsMono) | The JetBrains Mono Project Authors | SIL OFL 1.1 | ASCII glyphs, UI text |

Music and sound effects are generated by our own tools (CC0). Our own generated assets are listed
in [assets/CREDITS.md](assets/CREDITS.md).

## Documents

- [Game design](docs/design.md)
- [Technical plan and roadmap](docs/technical-plan.md)
- [Level metrics](docs/level-metrics.md)
