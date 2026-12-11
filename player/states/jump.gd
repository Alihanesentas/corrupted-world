extends PlayerState
## Going up. Releasing jump early cuts the rise once (short hop).

var _cut := false


func enter(_previous: StringName, _data: Dictionary) -> void:
	player.start_jump()
	_cut = false


func physics_update(delta: float) -> void:
	if player.can_dodge():
		request(&"Dodge")  # air dodge keeps the jump's rise, gravity bends it
		return
	var dir := player.input_direction()
	player.accelerate(dir, delta, player.air_control)
	player.face(dir, delta)
	if not _cut and not Input.is_action_pressed("jump"):
		player.velocity.y *= player.jump_cut
		_cut = true
	player.apply_gravity(delta)
	player.move()
	if player.velocity.y <= 0.0:
		request(&"Fall")  # apex reached or head hit a ceiling
