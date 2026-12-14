extends WormState
## Short reaction to a hit: stops, is pushed away from the hitbox and the model shakes for
## hit_time. Afterwards (y, 14 Dec): low HP and not run before → Retreat; the swarm fighting
## → Surround; otherwise the hit is how it notices the player → Alerted toward the hit.
## data: "hitbox" (Hitbox that hit it). A new hit restarts this state.

var _time_left: float = 0.0
var _hit_from: Vector3
var _shake: Tween


func enter(_previous: StringName, data: Dictionary) -> void:
	worm.navigation.stop()
	_time_left = worm.hit_time
	_hit_from = worm.global_position
	var hitbox: Hitbox = data.get("hitbox")
	if hitbox != null and is_instance_valid(hitbox):
		_hit_from = hitbox.global_position
		worm.navigation.apply_knockback(worm.hurtbox.knockback_from(hitbox))
	_start_shake()


func exit() -> void:
	super()
	if _shake != null:
		_shake.kill()
	worm.model.position = Vector3.ZERO


func physics_update(delta: float) -> void:
	_time_left -= delta
	if _time_left > 0.0:
		return
	if worm.should_retreat():
		request(&"Retreat")
	elif swarm.is_fighting and worm.target() != null:
		request(&"Surround")
	else:
		request(&"Alerted", {"position": _hit_from})


## The model jolts left and right a few times while the body is pushed back.
func _start_shake() -> void:
	if _shake != null:
		_shake.kill()
	var side := Vector3(worm.shake_strength, 0.0, 0.0)
	var step := worm.hit_time / 4.0
	_shake = worm.create_tween()
	_shake.tween_property(worm.model, "position", side, step)
	_shake.tween_property(worm.model, "position", -side, step)
	_shake.tween_property(worm.model, "position", Vector3.ZERO, step * 2.0)
