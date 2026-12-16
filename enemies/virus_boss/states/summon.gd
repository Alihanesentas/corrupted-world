extends VirusCastState
## Phase 1-2: calls Bugs around itself, sent straight at the player (x 2a).


func begin() -> void:
	windup = boss.moves.summon_windup
	recover = boss.moves.summon_recover
	boss.tactics.used(&"Summon", boss.phases.phase)


func act(target: Node3D) -> void:
	boss.spawner.summon(target)
