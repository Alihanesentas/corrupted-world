extends TrojanState
## Close the distance without broadcasting an alarm.

func physics_update(delta: float) -> void:
	if not trojan.tracking():
		request(&"Return")
		return
	var goal := trojan.perception.target.global_position
	if trojan.global_position.distance_to(goal) > trojan.data.attack.reach:
		trojan.navigation.go_to(goal, trojan.data.chase_speed_scaled())
		return
	trojan.navigation.stop()
	trojan.face_player(delta)
	if trojan.cooldown <= 0.0 and trojan.perception.can_see_target:
		request(&"Attack")
