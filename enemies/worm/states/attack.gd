extends WormState
## Its turn to bite (the swarm allows one at a time): dashes from the ring to bite reach, then
## one bite from the Worm's AttackData (hitbox open only between active_start and active_end).
## Back to Surround afterwards. A dash that takes longer than lunge_time is given up. The turn
## is always handed back on exit, whatever ends the state (a hit, death, a search).
## The dash and wind-up show the AttackTell (x, 17 Dec 2026) until the hitbox opens.
## Every third attack is the heavy leap (AttackPlan, x 18 Dec 2026): orange "!!", it stops
## further out, winds up longer and jumps at the target when the hitbox opens. Dodge it.

var _time: float = 0.0
var _biting: bool = false
var _hitbox_on: bool = false
var _attack: AttackData


func enter(_previous: StringName, _data: Dictionary) -> void:
	_time = 0.0
	_biting = false
	_set_hitbox(false)
	_attack = worm.plan.begin() if worm.plan else null
	if _attack != null:
		worm.tell.start(worm.lunge_time * 0.5 + _attack.active_start, worm.plan.is_heavy())


func exit() -> void:
	super()
	_set_hitbox(false)
	worm.tell.stop()
	worm.navigation.stop()
	swarm.ring.release_attack(worm)
	if worm.plan and _biting:
		worm.plan.finish()


func physics_update(delta: float) -> void:
	var attack := _attack
	var target := worm.target()
	if attack == null or target == null:
		request(&"Surround")
		return
	_time += delta
	if not _biting:
		_dash(attack, target)
		return
	# Aim only during the wind-up; once it bites, the direction is fixed (dodgeable).
	if _time < attack.active_start:
		worm.face(target.global_position, delta)
	_set_hitbox(attack.is_active_at(_time))
	if _time >= attack.duration:
		request(&"Surround")


func _dash(attack: AttackData, target: Node3D) -> void:
	if worm.flat_distance_to(target.global_position) <= attack.reach:
		worm.navigation.stop()
		worm.attack_cooldown_left = worm.attack_cooldown
		_biting = true
		_time = 0.0
		worm.start_bite()
	elif _time > worm.lunge_time:
		# Could not get close: wait a little before asking for the next turn.
		worm.attack_cooldown_left = worm.attack_cooldown * 0.5
		request(&"Surround")
	else:
		worm.navigation.go_to(target.global_position, worm.run_speed())


func _set_hitbox(on: bool) -> void:
	if on != _hitbox_on:
		_hitbox_on = on
		worm.hitbox.set_active(on)
		if on:
			worm.tell.stop()
			worm.navigation.apply_knockback(worm.plan.lunge_impulse(worm))
