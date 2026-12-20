# Asset credits

Every third-party or generated asset gets a row. Required by the rubric (README credits).

| Asset | Author | License | Source | Used for |
|-------|--------|---------|--------|----------|
| KayKit Character Pack: Adventurers 1.0 (Mage, Rogue_Hooded) | Kay Lousberg (kaylousberg.com) | CC0 1.0 | https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0 | Guide and residents (planned) |
| value_lift.gdshader | own/generated | CC0 | `rendering/value_lift.gdshader` | Grey, bright player material for the ASCII look |
| Universal Animation Library (Standard): mannequin + 43 animations | Quaternius (quaternius.com) | CC0 1.0 | https://quaternius.com/packs/universalanimationlibrary.html | Player model and animations |
| Universal Animation Library 2 (Standard): sword combo, dash and other clips | Quaternius (quaternius.com) | CC0 1.0 | https://opengameart.org/content/universal-animation-library-2 | Extra player clips (`ual2/`), sword clips also mirrored for the left-hand cable (`mirror/`) |
| Sci-Fi Essentials Kit (Standard): Enemy_Trilobite, Enemy_QuadShell + base colour textures | Quaternius (quaternius.com) | CC0 1.0 | https://quaternius.com/packs/scifiessentialskit.html | Bug model; Virus boss shell. Packed to .glb without normal/ORM maps (`assets/models/quaternius/scifi_essentials/`) |
| Easy Enemy Pack: Snake | Quaternius (quaternius.com) | CC0 1.0 | https://quaternius.com/packs/easyenemy.html | Worm model |
| Animated Robot Pack: Robot | Quaternius (quaternius.com) | CC0 1.0 | https://quaternius.com/packs/animatedrobot.html | Helper process model |
| Virus boss core (sphere + emissive material) | own/generated | CC0 | `enemies/virus_boss/virus_boss_model.tscn` | Bright core on the boss shell |
| Environment props (terminal, memory slab, router pillar, shelf rack, cable, cable bridge, signal tower, floor strip, door, switch, pushable block, pickups) | own/generated | CC0 | `world/props/`, `world/interactables/` | Reusable level pieces built from Godot primitives |
| Network power fuse, voltage regulator and adapter | own/generated | CC0 | `world/quest/network_power_part.gd` | Collectible components built from Godot primitives |
| Prop materials | own/generated | CC0 | `world/props/materials/` | Shared body, trim, glow, cable, chip, beacon and pickup materials |
| cable_mesh.gd, repeat_mesh.gd | own/generated | CC0 | `world/props/` | Curved cable meshes and repeated prop details built at load time |
| Memory room wiring | own/generated | CC0 | `world/props/memory_cables.gd` | Floor runs, RAM connections and overhead cables built from the shared cable mesh |
| Memory RAM faults | own/generated | CC0 | `world/props/materials/memory/memory_fault.gdshader` | Blinking chips and red LED modules on the ten RAM slabs |
| Greybox level (hub, corridors, Memory, Network, Storage, Core) and greybox_floor material | own/generated | CC0 | `world/world.tscn`, `world/regions/` | CSG block-out of the whole map |
| JetBrains Mono Regular | The JetBrains Mono Project Authors | SIL OFL 1.1 (`assets/fonts/OFL.txt`) | https://github.com/JetBrains/JetBrainsMono | ASCII glyph atlas, UI text |
| glyph_atlas.png | own/generated | CC0 | `tools/make_glyph_atlas.gd` | ASCII shader glyphs, one row per set, sorted by measured ink |
| Music stems (pad, perc, kick, bass, lead, danger, swell, puzzle, menu, sting) | own/generated | CC0 | `tools/make_music.gd`, `tools/music/synth.gd` | Adaptive techno (`audio/music/`), played by the `Music` autoload |
| Sound effects and region ambience (`audio/sfx/`: swings, hits, kills, booms, hurt, steps, Bug/Worm calls, region drones) | own/generated | CC0 | `tools/make_sfx.gd`, `tools/music/sfx_voices.gd` | Played by the `Sfx` autoload |
| Teaching chapter interface sounds, generated set (`audio/sfx/ui/gen/`: key, ok, error, open, close, toggle, ping, glitch) | own/generated | CC0 | `tools/make_ui_sfx.gd`, `tools/music/ui_voices.gd` | Terminal and circuit panel (12.18), played by `audio/ui_sfx.gd` |
