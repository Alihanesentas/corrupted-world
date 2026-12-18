extends VirusCastState
## Counter move against a learned close-range weapon (blade, hammer): a pulse all around the
## boss that throws the player out of sword reach. The swell before it is the cue to back off.


func begin() -> void:
	windup = boss.moves.repulse_windup
	recover = boss.moves.repulse_recover
	area = VirusGroundTell.RING


func act(_target: Node3D) -> void:
	boss.strike_started.emit()
	boss.pulse(boss.moves.repulse_damage, boss.moves.repulse_knockback)
