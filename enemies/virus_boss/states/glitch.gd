extends VirusCastState
## Phase 2-3: corrupts patches of the arena floor (x 2a). The first zone lands where the
## player is expected to dodge to (the learned side), the rest around the player.


func begin() -> void:
	windup = boss.moves.glitch_windup
	recover = boss.moves.glitch_recover
	boss.tactics.used(&"Glitch", boss.phases.phase)


func act(target: Node3D) -> void:
	if target != null:
		boss.spawner.cast_zones(boss.habits.lead_point(target.global_position), target.global_position)
