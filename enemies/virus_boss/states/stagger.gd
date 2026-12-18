extends VirusState
## The boss took `poise` damage since its last stagger (B4a, x 18 Dec 2026): it reels for
## stagger_time, any wind-up it was in is dropped (VirusState.exit clears the warning) and
## the player gets a free window. Damage during the stagger does not count toward the next
## one, so the boss cannot be stun-locked.

var _time: float = 0.0


func enter(_previous: StringName, _data: Dictionary) -> void:
	boss.navigation.stop()
	boss.hitbox.set_active(false)
	boss.velocity = Vector3.ZERO
	_time = 0.0


func physics_update(delta: float) -> void:
	_time += delta
	if _time >= boss.moves.stagger_time:
		request(&"Chase")
