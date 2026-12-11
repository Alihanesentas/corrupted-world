extends PlayerState
## Walking or running on the floor, turning toward the movement direction.


func physics_update(delta: float) -> void:
	var dir := player.input_direction()
	player.accelerate(dir, delta)
	player.face(dir, delta)
	player.apply_gravity(delta)
	player.move()
	var attack_slot := player.combat.wants_attack()
	if not player.is_on_floor():
		request(&"Fall")  # walked off a ledge: coyote time starts now
	elif player.can_dodge():
		request(&"Dodge")
	elif attack_slot != -1:
		request(&"Attack", {"slot": attack_slot})
	elif player.jump_buffered():
		request(&"Jump")
	elif dir == Vector3.ZERO:
		request(&"Idle")
