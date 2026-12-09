extends Node
## Global signal bus. Systems talk through these signals instead of holding
## references to each other. Rule: only add signals, never rename or change one.

signal player_damaged(current_hp: int, max_hp: int)
signal player_died
signal enemy_killed(enemy_id: StringName, xp: int, position: Vector3)
## Emitted by anything that makes a sound enemies can hear.
signal noise_emitted(position: Vector3, radius: float, source: Node3D)
signal xp_changed(current: int, to_next: int, level: int)
signal level_up(new_level: int)
signal skill_unlocked(skill_id: StringName)
## region_id is &"memory", &"network" or &"storage".
signal region_repaired(region_id: StringName)
signal dialogue_started(npc_id: StringName)
signal dialogue_finished(npc_id: StringName)
signal boss_defeated
