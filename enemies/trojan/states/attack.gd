extends TrojanState
## Telegraph the strike and lock its direction when the jaws extend.

var elapsed: float
var active: bool


func enter(_previous: StringName, _data: Dictionary) -> void:
	elapsed = 0.0
	active = false
	trojan.navigation.stop()
	trojan.cooldown = trojan.attack_cooldown
	trojan.tell.start(trojan.data.attack.active_start)


func physics_update(delta: float) -> void:
	elapsed += delta
	var strike := trojan.data.attack
	if elapsed < strike.active_start:
		trojan.face_player(delta)
	if strike.is_active_at(elapsed) != active:
		active = strike.is_active_at(elapsed)
		trojan.hitbox.set_active(active)
		trojan.tell.stop()
	trojan.model.position.z = move_toward(trojan.model.position.z, -0.65 if active else 0.0, 6.0 * delta)
	if elapsed >= strike.duration:
		request(&"Chase" if trojan.tracking() else &"Return")


func exit() -> void:
	trojan.hitbox.set_active(false)
	trojan.tell.stop()
	trojan.model.position.z = 0.0
