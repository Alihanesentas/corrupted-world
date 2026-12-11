extends PlayerState
## Standing on the floor. Slows to a stop; leaves on input, jump or losing the floor.


func physics_update(delta: float) -> void:
	player.accelerate(Vector3.ZERO, delta)
	player.apply_gravity(delta)
	player.move()
	var attack_slot := player.combat.wants_attack()
	if not player.is_on_floor():
		request(&"Fall")
	elif player.can_dodge():
		request(&"Dodge")
	elif attack_slot != -1:
		request(&"Attack", {"slot": attack_slot})
	elif player.jump_buffered():
		request(&"Jump")
	elif player.input_direction() != Vector3.ZERO:
		request(&"Move")
