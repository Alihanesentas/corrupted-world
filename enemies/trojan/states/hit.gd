extends TrojanState
## Recoil without interrupting the takedown freeze.

var elapsed: float


func enter(_previous: StringName, _data: Dictionary) -> void:
	trojan.navigation.stop()
	elapsed = 0.0


func physics_update(delta: float) -> void:
	elapsed += delta
	trojan.model.rotation.x = 0.45 * sin(PI * elapsed / trojan.hit_time)
	if elapsed >= trojan.hit_time:
		request(&"Chase" if trojan.tracking() else &"Return")


func exit() -> void:
	trojan.model.rotation.x = 0.0
