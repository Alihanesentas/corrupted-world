extends Node
## Global signal bus. Systems talk through these signals instead of holding
## references to each other. Rule: only add signals, never rename or change one.
##
## When to use the bus: the sender and the listeners live in different systems
## that should not know about each other (combat -> HUD, enemy -> progression,
## anything -> audio). Parent/child or same-scene links (Hurtbox -> Health,
## Health -> its own enemy) use the node's own signals instead.
##
## Each signal lists who emits it and who is expected to listen.

## Emitter: player HealthComponent owner. Listeners: HUD health bar, camera shake.
signal player_damaged(current_hp: int, max_hp: int)
## Emitter: player. Listeners: GameState (respawn or game over), HUD, audio.
signal player_died
## Emitter: enemy on death. Listeners: progression (XP), quest state, VFX.
signal enemy_killed(enemy_id: StringName, xp: int, position: Vector3)
## Emitted by anything that makes a sound enemies can hear (steps, hits, alarms).
## Listeners: enemy Perception (hearing check against radius).
signal noise_emitted(position: Vector3, radius: float, source: Node3D)
## Emitter: progression. Listeners: HUD XP bar.
signal xp_changed(current: int, to_next: int, level: int)
## Emitter: progression. Listeners: HUD, progression screen, audio.
signal level_up(new_level: int)
## Emitter: progression. Listeners: player skill slots, HUD.
signal skill_unlocked(skill_id: StringName)
## A skill fired and its cooldown started (game seconds). Emitter: PlayerSkills.
## Listeners: HUD skill bar.
signal skill_cooldown_started(skill_id: StringName, seconds: float)
## A skill's cooldown ended. Emitter: PlayerSkills. Listeners: HUD skill bar.
signal skill_ready(skill_id: StringName)
## region_id is &"memory", &"network" or &"storage".
## Emitter: repair terminal. Listeners: GameState flags, region visuals (calm the
## corruption), Core door, music.
signal region_repaired(region_id: StringName)
## Emitter: dialogue system. Listeners: player input (lock/unlock), HUD.
signal dialogue_started(npc_id: StringName)
signal dialogue_finished(npc_id: StringName)
## Emitter: Virus boss. Listeners: GameState (VICTORY), music.
signal boss_defeated
## Emitter: Hurtbox, after the damage went through (4.7). killed = that hit emptied the HP.
## Listeners: GameTime (hitstop), CameraRig (shake).
signal hit_landed(hitbox: Hitbox, hurtbox: Hurtbox, killed: bool)
## Emitter: Checkpoint when the player first touches it (4.9). spawn = where to come back.
## Listeners: GameState (respawn point), other checkpoints (dim), HUD toast, audio.
signal checkpoint_reached(checkpoint_id: StringName, spawn: Transform3D)
## Emitter: GameState, respawn_delay after player_died. Listeners: PlayerLife.
signal respawn_requested
## Emitter: GameState when a life is lost, refilled or restored from a save. Listeners: HUD.
signal lives_changed(current: int, max_lives: int)
## Emitter: PlayerLife after moving the player back. Listeners: CameraRig (snap), HUD, enemies.
signal player_respawned(position: Vector3)
## Emitter: PlayerLife on start, damage, heal and respawn (8.2). Listeners: HUD health bar.
## player_damaged stays for reactions to the hit itself (flash, audio).
signal player_health_changed(current_hp: int, max_hp: int)
## Emitter: TakedownTarget when its enemy staggers at low HP (4.14). real_seconds = how long
## the takedown stays possible. Listeners: PlayerTakedown (candidates).
signal takedown_window_opened(target: TakedownTarget, real_seconds: float)
## Emitter: TakedownTarget when the window ends: missed, or the takedown began.
## Listeners: PlayerTakedown.
signal takedown_window_closed(target: TakedownTarget)
## Emitter: PlayerTakedown when the closest reachable window changes; null = hide.
## Listeners: HUD prompt.
signal takedown_prompt(target: TakedownTarget, real_seconds_left: float)
## Emitter: Takedown state when a takedown begins. Listeners: HUD (name), audio.
signal takedown_started(takedown_name: String)
## Emitter: TakedownTarget on each blow; final = the killing one.
## Listeners: HUD screen flash, audio.
signal takedown_impact(position: Vector3, strength: float, final: bool)
## Emitter: DataExplosion when an enemy's body blows up (x, 17 Dec 2026); size 1 = a normal
## kill. Listeners: HUD ImpactFx (screen kick), music.
signal explosion_happened(position: Vector3, size: float)
## Emitter: ObjectiveTracker (6.3, x 17 Dec 2026) whenever the current goal changes (start,
## region repaired, Core fight, boss down); target = where the goal is (null = nowhere to
## point, text "" = no goal). Listeners: HUD ObjectiveIndicator.
signal objective_changed(objective_id: StringName, text: String, target: Node3D)
## Emitter: an ExpertNPC (12.20) once the player has finished its exercise. Listeners:
## ObjectiveTracker (the region's goal moves on from the expert to the repair).
signal expert_finished(region_id: StringName)
## Emitter: ShardQuest (x 19 Dec 2026) when the player picks up one of an expert's data shards.
## Listeners: HUD toast (the shard's log line), ObjectiveTracker (points at the next shard).
signal shard_collected(region_id: StringName, count: int, total: int, line: String)
## Emitter: ExpertNPC when it hands over a clue card (ClueBook). Listeners: HUD toast.
signal clue_found(clue_id: StringName, text: String)
## Emitter: SaveController (x 19 Dec 2026) after a save commit or a checkout; text is the git-like
## line ("[main 3f2a1c] checkpoint: hub"). Listeners: HUD toast.
signal save_committed(text: String)
## Emitter: RepairTerminal when its shell commit opens a repair PR that waits for the region's
## expert to approve it. Listeners: HUD toast.
signal repair_pr_opened(region_id: StringName, text: String)
## Emitter: SystemEvents (12.16) when the virus breaks a repaired region again. Listeners:
## ObjectiveTracker (the event becomes the goal), HUD toast.
signal system_event_started(region_id: StringName, title: String)
## Emitter: an EventConsole (12.16) once `commit` fixed the event. Listeners: ObjectiveTracker.
signal system_event_finished(region_id: StringName)
