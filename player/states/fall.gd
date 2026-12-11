extends PlayerState
## In the air going down. A jump still works shortly after leaving a ledge;
## the one air dodge works here too.


func physics_update(delta: float) -> void:
	var dir := player.input_direction()
	if player.jump_buffered() and player.in_coyote_time():
		request(&"Jump")
		return
	if player.can_dodge():
		request(&"Dodge")
		return
	player.accelerate(dir, delta, player.air_control)
	player.face(dir, delta)
	player.apply_gravity(delta)
	player.move()
	if player.is_on_floor():
		request(&"Move" if dir != Vector3.ZERO else &"Idle")
