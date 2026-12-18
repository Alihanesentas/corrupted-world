extends VirusState
## One heavy swing from the boss's AttackData: turn to the player during the wind-up, open the
## hitbox only between active_start and active_end, then back to Chase. The long wind-up is
## the player's cue to dodge. Once a dodge side is learned (VirusHabits), the boss aims where
## the player usually dodges to, not where the player stands.

var _time: float = 0.0
var _hitbox_on: bool = false
## Clip seconds per real second during the wind-up: above 1 when the last phase shortens it.
var _windup_speed: float = 1.0


func enter(_previous: StringName, _data: Dictionary) -> void:
	boss.navigation.stop()
	boss.attack_cooldown_left = boss.attack_cooldown
	_time = 0.0
	_set_hitbox(false)
	boss.strike_started.emit()
	var attack := boss.melee_attack()
	_windup_speed = 1.0
	if attack != null:
		var windup := boss.windup_time(attack.active_start)
		_windup_speed = attack.active_start / maxf(windup, 0.01)
		boss.telegraph(windup, VirusGroundTell.SWING)


func exit() -> void:
	super()
	_set_hitbox(false)


func physics_update(delta: float) -> void:
	var attack := boss.melee_attack()
	if attack == null:
		request(&"Chase")
		return
	# The wind-up plays faster when the last phase shortens it; the swing itself does not.
	_time += delta * (_windup_speed if _time < attack.active_start else 1.0)
	var target := boss.target()
	# Aim only during the wind-up; once it swings, the direction is fixed (dodgeable).
	if target != null and _time < attack.active_start:
		boss.face(boss.habits.lead_point(target.global_position), delta)
	_set_hitbox(attack.is_active_at(_time))
	if _time >= attack.duration:
		request(&"Chase")


func _set_hitbox(on: bool) -> void:
	if on != _hitbox_on:
		_hitbox_on = on
		boss.hitbox.set_active(on)
		if on:
			boss.end_telegraph()
