extends BugState
## One bite from the Bug's AttackData: stand, turn to the target during the wind-up, open the
## hitbox only between active_start and active_end, then decide again. The wind-up is what
## lets the player see the bite coming; the cooldown starts with the bite.
## The wind-up shows the AttackTell (red glow and "!", x 17 Dec 2026) until the hitbox opens.
## Every third attack is the heavy lunge (AttackPlan, x 18 Dec 2026): orange "!!", a long wind-up,
## then the Bug throws itself forward when the hitbox opens. Only a dodge gets out of it.

var _time: float = 0.0
var _hitbox_on: bool = false
var _attack: AttackData


func enter(_previous: StringName, _data: Dictionary) -> void:
	bug.navigation.stop()
	bug.attack_cooldown_left = bug.attack_cooldown
	_time = 0.0
	_set_hitbox(false)
	_attack = bug.plan.begin() if bug.plan else null
	if _attack != null:
		bug.tell.start(_attack.active_start, bug.plan.is_heavy())


func exit() -> void:
	super()
	_set_hitbox(false)
	bug.tell.stop()
	if bug.plan:
		bug.plan.finish()


func physics_update(delta: float) -> void:
	var attack := _attack
	if attack == null:
		request(&"Chase")
		return
	_time += delta
	var target := bug.target()
	# Aim only during the wind-up; once it bites, the direction is fixed (dodgeable).
	if target != null and _time < attack.active_start:
		bug.face(target.global_position, delta)
	_set_hitbox(attack.is_active_at(_time))
	if _time >= attack.duration:
		_after_bite(target)


## Still sees the target: keep fighting (Chase bites again when the cooldown is over).
## Lost it during the bite: search the last seen spot like a lost chase.
func _after_bite(target: Node3D) -> void:
	if target == null:
		request(&"Return")
	elif bug.perception.is_alerted:
		request(&"Chase")
	else:
		request(&"Investigate", {"position": bug.perception.last_seen_position, "speed": bug.chase_speed()})


func _set_hitbox(on: bool) -> void:
	if on != _hitbox_on:
		_hitbox_on = on
		bug.hitbox.set_active(on)
		if on:
			bug.tell.stop()
			bug.navigation.apply_knockback(bug.plan.lunge_impulse(bug))
