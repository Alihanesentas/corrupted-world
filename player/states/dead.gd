extends PlayerState
## The player has no HP left (4.9). Input is ignored, the body slides to a stop
## and plays Death. It never leaves by itself: Player.respawn() moves it to Idle
## when GameState asks for the respawn.


func enter(_previous: StringName, _data: Dictionary) -> void:
	player.combat.cancel_attack()


func physics_update(delta: float) -> void:
	player.accelerate(Vector3.ZERO, delta)
	player.apply_gravity(delta)
	player.move()
