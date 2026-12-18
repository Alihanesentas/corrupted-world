extends VirusCastState
## Phase change (x 2a: at 66 % and 33 % HP): the boss cannot be hurt for shift_time, swells,
## then pushes the player away. The arena hears VirusPhases.phase_changed for its own effects.


func begin() -> void:
	windup = boss.moves.shift_time
	recover = 0.3
	area = VirusGroundTell.RING
	scales = false  # the windup here is how long the boss cannot be hurt
	boss.hitbox.set_active(false)
	boss.health.make_invulnerable(boss.moves.shift_time)


func act(_target: Node3D) -> void:
	boss.pulse(boss.moves.shift_damage, boss.moves.shift_knockback)
