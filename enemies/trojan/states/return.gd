extends TrojanState
## Guard the corner with the shell open, facing into the room.

func physics_update(delta: float) -> void:
	if trojan.tracking():
		request(&"Chase")
	elif trojan.global_position.distance_to(trojan.home) > trojan.navigation.arrive_distance:
		trojan.navigation.go_to(trojan.home, trojan.data.chase_speed_scaled())
	else:
		trojan.navigation.stop()
		trojan.rotation.y = rotate_toward(trojan.rotation.y, trojan.guard_yaw, trojan.turn_speed * delta)
