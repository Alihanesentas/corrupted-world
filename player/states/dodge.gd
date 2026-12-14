extends PlayerState
## Quick dash along the input direction (or forward with no input) at a fixed
## speed. I-frames cover the start; gravity still works so a dodge off a ledge falls.

var _dir := Vector3.ZERO
var _time_left := 0.0


func enter(_previous: StringName, _data: Dictionary) -> void:
	var input := player.input_direction()
	_dir = input.normalized() if input != Vector3.ZERO else player.forward()
	player.face_now(_dir)  # snap, no turn-in delay
	_time_left = player.dodge_duration
	player.start_dodge()
	player.combat.note_dodge(player.dodge_duration)


func exit() -> void:
	# Leave at run speed so the next state does not inherit the dash burst.
	var flat := Vector2(player.velocity.x, player.velocity.z).limit_length(player.max_speed)
	player.velocity.x = flat.x
	player.velocity.z = flat.y


func physics_update(delta: float) -> void:
	var speed := player.dodge_distance / player.dodge_duration
	player.velocity.x = _dir.x * speed
	player.velocity.z = _dir.z * speed
	player.apply_gravity(delta)
	player.move()
	_time_left -= delta
	if _time_left > 0.0:
		return
	# A press made during the dodge goes straight into the next combo hit.
	var attack_slot := player.combat.wants_attack(player.dodge_duration)
	if attack_slot != -1 and player.is_on_floor():
		request(&"Attack", {"slot": attack_slot})
		return
	if not player.is_on_floor():
		request(&"Fall")
	else:
		request(&"Move" if player.input_direction() != Vector3.ZERO else &"Idle")
