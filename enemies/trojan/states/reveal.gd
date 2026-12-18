extends TrojanState
## Open before allowing damage or attacks.

var elapsed: float


func enter(_previous: StringName, _data: Dictionary) -> void:
	elapsed = 0.0


func physics_update(delta: float) -> void:
	elapsed += delta
	trojan.face_player(delta)
	trojan.pose(smoothstep(0.0, trojan.reveal_time, elapsed))
	if elapsed >= trojan.reveal_time:
		trojan.hurtbox.set_deferred("monitoring", true)
		request(&"Chase")
