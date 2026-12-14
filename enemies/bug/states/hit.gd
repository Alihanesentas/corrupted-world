extends BugState
## Short reaction to a hit: stops, is pushed away from the hitbox (EnemyNavigation knockback)
## and the model shakes. Afterwards it fights back: Chase if it had noticed the target, else it
## runs to where the hit came from at chase speed (Investigate, y 14 Dec).
## data: "hitbox" (Hitbox that hit it). A new hit restarts this state.

var _time_left: float = 0.0
var _hit_from: Vector3
var _shake: Tween


func enter(_previous: StringName, data: Dictionary) -> void:
	bug.navigation.stop()
	_time_left = bug.hit_time
	_hit_from = bug.global_position
	var hitbox: Hitbox = data.get("hitbox")
	if hitbox != null and is_instance_valid(hitbox):
		_hit_from = hitbox.global_position
		bug.navigation.apply_knockback(bug.hurtbox.knockback_from(hitbox))
	_start_shake()


func exit() -> void:
	super()
	if _shake != null:
		_shake.kill()
	bug.model.position = Vector3.ZERO


func physics_update(delta: float) -> void:
	_time_left -= delta
	if _time_left > 0.0:
		return
	if bug.perception.is_alerted:
		request(&"Chase")
	else:
		request(&"Investigate", {"position": _hit_from, "speed": bug.chase_speed()})


## The model jolts left and right a few times while the body is pushed back.
func _start_shake() -> void:
	if _shake != null:
		_shake.kill()
	# Local sideways offset, so the jolt moves along with the pushed body.
	var side := Vector3(bug.shake_strength, 0.0, 0.0)
	var step := bug.hit_time / 4.0
	_shake = bug.create_tween()
	_shake.tween_property(bug.model, "position", side, step)
	_shake.tween_property(bug.model, "position", -side, step)
	_shake.tween_property(bug.model, "position", Vector3.ZERO, step * 2.0)
