# Game design

## Concept
The player is a repair program in a computer world that is breaking down. The
ASCII look is part of the story: the world and every entity in it are made of symbols.
The game is a small, free-roaming action RPG: no inventory, the character grows through
stats, skills and combos instead.

**Tone (decided 9 Dec 2026): dystopian.** The machine is old, half dead and lonely, more
abandoned facility than neon cyberspace. Inspiration for mood: SOMA (machines that are not
sure what they are). Quiet, dark spaces, a few dim lights, sparse dialogue. Nothing is
cheerful; repairs bring the world back to a calm, dim normal, not to a bright one.

**Player (decided 9 Dec 2026):** a light, agile figure, not a samurai. It fights with
**data cables and software attack tools** instead of a sword. The figure is small on
screen, so it is read by its silhouette: trailing cables, a long scarf or coat, a clear
head shape. Name and final look are still open (working name: *the process*).

## Story draft
A virus is corrupting the system. An intro shows the crash, then hands control to the
player. The player repairs three regions (Memory, Network, Storage) in any order, then
faces the virus in the Core. The full scenario is still to be written.

**Decided 11 Dec 2026 (x):** no game over on death: the player continues from the last
checkpoint or save point (task 4.9).

**Decided 10 Dec 2026 (x):** the boss is the final mission. The Core door opens only at
the last stage, after the main missions; killing the boss ends the game (Victory). Side
missions off the main path reward exploration (stage 7.7).

## Camera and view (decided 9 Dec 2026)
- **High, iso-like camera.** Looks down at about 50°, follows the player smoothly from
  about 12-18 m with a narrow field of view (about 30°), so the view feels close to
  isometric but keeps depth. No free mouse orbit; rotation, if any, in fixed 45° steps.
- **ASCII is always on.** The whole screen is drawn in symbols at every distance. (This
  replaces the old "zoom reveal", where far away was plain 3D.) Zoom changes the *detail*:
  closer means bigger cells and readable glyphs, farther means a dense glyph texture.
- **Controls:** WASD to move, mouse to aim. Cable attacks go toward the cursor.
- Walls between the camera and the player fade out, so tall walls never hide the player.

Enemies, materials and regions get their own character sets (for example `# % &` for
enemies), so things are told apart by glyph shape, not only by colour.

Idea to evaluate: zooming in on an enemy reveals its weak point.

## Combat (decided 9 Dec 2026, details open)
Combos are the core of the fun. The weapon is a set of **data cables** plus software
attack tools. Cable attacks (lash, stab, pull) are drawn and simulated by our own code,
not taken from an animation pack; the body only plays generic strike and cast animations.
Baseline moveset: two-slot weapon combos (below), dodge, jump and a "repair" strike. Hits have hitstop, camera shake and symbol particles.
Defeated enemies scatter into symbols.

### Weapons and combos (decided by x, 11 Dec 2026)
- **Four weapons:** *data cable* (whip, 3-4 m, wide fast arcs, low damage), *kill blade*
  (`kill -9`, short, fast, high damage), *fetch hook* (pulls an enemy in) and *format hammer*
  (slow, heavy, area damage). Cable and blade are owned from the start; hook and hammer are
  found in the world (where: with y). Hook and hammer can be cut if time runs out.
- **Two slots:** left click and right click. The inventory screen (`I`) shows all weapons
  and puts any two into the slots.
- **Combos per weapon, not per pair:** each weapon has a *chain* (4-5 hits when its button
  is pressed again and again) and *links* (the hit it opens with when its button comes in
  after hit n of the other weapon). So left-left-right and left-right-right play differently
  whatever two weapons are equipped.
- **Moving while attacking:** slow walk (about 30 % speed); the body faces the mouse.
  Dodge cancels an attack.
- **Kill cam:** when the last hit of a combo kills an enemy and no other enemy is near,
  the camera cuts close and time slows for a moment.
- **Data blood:** deaths are a little gory in the game's own terms: red/magenta corrupted
  glyphs spray out and leave short-lived glyph stains on the floor.

## Progression (draft)
- **XP** from enemies, pickups and region repairs. Each level gives one stat point.
- **Stats:** Integrity (HP), Power (damage), Clock (attack and move speed).
- **Skills:** each repaired region unlocks one skill:
  - Memory: *Cache Dash*, a dash strike through enemies
  - Network: *Ping*, a pulse that reveals and staggers nearby enemies
  - Storage: *Defrag Sweep*, a spinning cable area attack
- **Level skills:** two more open with levels:
  - Level 3: *Firewall*, a short barrier: no damage gets in, enemies that touch it are pushed out
  - Level 5: *Kill -9*, a heavy strike on the nearest enemy in front; a weakened one is terminated at once
    (not the Virus)
- Skills use keys 1-5 and cooldowns only (no energy bar). The HUD shows the five slots and their cooldowns.
- **Combos:** extra combo routes unlock with levels.

## Enemies

| Enemy        | Behaviour                                                       |
|--------------|-----------------------------------------------------------------|
| Bug          | Patrols, investigates noises, chases on sight, alerts other Bugs |
| Worm         | Moves in a swarm and surrounds the player, retreats when weak   |
| Trojan       | Poses as a harmless object, attacks when close (optional)       |
| Virus (boss) | Learns the player's habits and counters them                    |

## NPCs
- **Guide:** teaches the controls and points to the next objective.
- **Helper processes:** allies that follow the player, show the way and hide from danger.
- **Region residents:** one per region, explains what is broken and is visually restored
  after the repair.

Dialogue is short, pre-written text that changes with quest state.

## Interactables
Repair terminals (switches that repair a region), data pickups (XP or health), pushable
blocks and the Core gate, which opens when all three regions are repaired.

## Teaching puzzles (decided by x, 17 Dec 2026)
Some doors need real computer knowledge, and the game teaches it on the spot. The concept is the
mechanic: the vault really opens because the player built a working adder, not because they answered
a quiz. Four puzzles on the main path, each with a `man` hint terminal and hints that get clearer
after two wrong tries; no penalty, the circuit just resets.
- **Hub, first gate:** one empty slot, NOT or AND. Teaches the panel and truth tables.
- **Storage, adder lock:** the vault opens with a half adder, then a full adder (binary addition, carry).
- **Core gate logic:** the three region lamps are inputs A, B, C; the gate must open only on 111.
- **Memory, bit plates:** a hex address on the wall, eight floor plates for bits 7..0.
Circuits are drawn in an on-screen ASCII terminal panel with fixed wires; the player picks the gate
type for each empty slot and presses Test, which runs the whole truth table. The game pauses while
the panel is open. Memory's bits are physical plates in the world.

**Every CS topic is its own chapter (decided by x, 17 Dec 2026).** Fourteen chapters, each with its own
station in an existing area (no new region): logic gates, gate chains, binary addition, binary and hex,
processes, networks, file systems, hashing, binary search, regex, SQL, stack and pointers, deadlock,
sorting. A station's terminal opens with `CHAPTER NN // TITLE`, a `man` page and 1-3 steps; solving it
prints one line naming the idea and adds it to a "what you learned" list on the Victory screen. The
terminal is a small fake shell where the player types real commands (`ps`, `kill -9`, `ping`, `chmod`,
`grep`), in English. Repair terminals put a short shell task before the hold-to-repair. Regions are
revisited: after each repair the virus starts an incident in the oldest repaired region (memory leak,
packet loss, disk full) and some locks open only with knowledge from another chapter. Stage 12;
research in `docs/learning-design.md`.

## Hidden path: Memory → Network (map expansion, first piece, 11 Dec 2026)
First optional route of the bigger map (task 1.13), greybox in `world/regions/quarantine.tscn`.
1. In Memory, one piece of the east wall looks different, with a small switch next to it.
   The switch opens the wall; a narrow 31 m path leads east to the **quarantine room**.
2. The virus locked a hidden door to Network here and split its key into 3 data shards
   (a corrupted file), spread over the room's corners. The HUD counts 1/3, 2/3, 3/3.
3. Picking up the 2nd or 3rd shard sounds an alarm and wakes a small Worm swarm.
   An optional log terminal gives a hint about the virus and the boss.
   It also says "the virus hides itself in corners", which points to the fake file in the
   recycle bin room.
4. With all three shards the door at the far end opens, framed by two router pillars,
   with an XP and a heal pickup in front of it. A ramp climbs 3 m and a short bridge
   lands on Network's north upper platform, so the player enters Network from above
   without going back to the hub.
5. The entrance stays open, so a player who cannot find all shards walks back to
   Memory. Once open, the exit door works both ways. Players who never find the path
   reach Network through the hub corridor as before.

Door, switch and shard logic come in 7.1; the quest itself is the first side quest (7.7).

## Hidden room: dead link (map expansion, second piece, 11 Dec 2026)
A side room south of Network (`world/regions/dead_link.tscn`). Not a shortcut: a loop that
rewards exploring and ends back on Network's ground floor.
1. In Network's south-west, behind the corner router pillar, the player finds a small switch.
   It opens a corrupted-looking piece of the south wall; a hidden corridor runs along the
   outside of the wall and enters the room under its bridge.
2. Story: an old, broken link between Memory and Network. When the virus cut it, one process
   from each region got stuck here: a Bug (Memory) on the ground floor and a single Worm
   (Network, not a swarm) on the upper floor.
3. The room has two levels like Network: an upper floor on the north side (two platforms
   and a bridge, reached by a ramp). Three dim routers carry the symbols `<`, `=`, `>`; two are
   on the ground floor, the third upstairs. The correct order is written in corrupted ASCII on
   the north wall. Wrong order: all routers go dark and the sequence restarts. The Bug and the
   Worm attack meanwhile.
4. When the link is restored a data packet appears in the middle of the room: a permanent
   bandwidth upgrade (Clock +1), plus XP.
5. A door opens in the room's north-east corner and leads back to Network's ground floor.
   From Network's side this door looks like a normal wall and cannot be found from outside.

Switch, walls, doors and router order come in 7.1; Clock +1 in 7.2; the quest is the second
side quest (7.7).

## Hidden room: recycle bin (map expansion, third piece, 11 Dec 2026)
Deleted files go to the recycle bin first. Under Storage there is such a place: files the
virus deleted and processes the system threw away pile up here (`world/regions/recycle_bin.tscn`).
The hardest region hides the hardest room to find.
1. At the end of Storage's south-east dead end a corrupted-looking piece of the outer wall is
   visible from the start, as a hint. A pushable block stands in the dead end. Push the block
   away → a hidden floor switch appears under it → step on the switch → the wall opens. An
   L-shaped hidden corridor leads to a two-level room.
2. Enemies from all three regions ended up here: a Bug (Memory), a small group of 2-3 Worms
   (Network, on the upper floor) and a Trojan (Storage).
3. Four "deleted files" (small boxes) lie in the room, one of them upstairs. One is fake: the
   Trojan in disguise. It sits in a corner; the three real files are not in corners. When the
   player gets close, the fake file opens and the Trojan attacks. Picking it up does not break
   the quest, it only starts the Trojan fight. The quarantine room's log terminal hints at
   this: "the virus hides itself in corners".
4. The three real files combine into an **antivirus signature**: permanent Integrity +1 and a
   flag that the player holds the signature. What the signature does in the boss fight is
   still open (boss task 9.3).
5. A door on the room's east side leads through a short passage to the hub → Core corridor.
   From the corridor this door looks like a normal wall. The player does not have to go back
   through the maze and ends up on the way to the finale.

Wall, floor switch, fake file / Trojan trigger, file pickup, doors and the signature flag come
in 7.1; Integrity +1 in 7.2; the quest is the third side quest (7.7).

## Scope
One level with a hub, three regions and the Core. One boss. No inventory system.
**Changed 10 Dec 2026 (x):** the first greybox felt too small. The map grows into a small
open world the player explores and enjoys exploring (task 1.13), so play time goes beyond
the old 5-10 minute target; the new target is set with the map design.
