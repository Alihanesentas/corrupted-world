extends VirusState
## Counter move against a learned long-range weapon (cable, hook): the boss aims during the
## wind-up (at the learned dodge side, if any), then dashes up to lunge_distance with its
## swing hitbox open, then recovers. Keeping distance with the cable stops being safe.

enum Beat { WINDUP, DASH, RECOVER }

var _beat: Beat = Beat.WINDUP
var _time: float = 0.0
var _dir: Vector3 = Vector3.ZERO
var _speed: float = 0.0
## This lunge's wind-up (shorter in the last phase: VirusBoss.windup_time).
var _windup: float = 0.0


func enter(_previous: StringName, _data: Dictionary) -> void:
	boss.navigation.stop()
	boss.navigation.movement_enabled = false
	_beat = Beat.WINDUP
	_time = 0.0
	_windup = boss.windup_time(boss.moves.lunge_windup)
	boss.telegraph(_windup, VirusGroundTell.LUNGE)


func exit() -> void:
	super()
	boss.navigation.movement_enabled = true
	boss.hitbox.set_active(false)
	boss.restore_swing()
	boss.velocity = Vector3.ZERO


func physics_update(delta: float) -> void:
	_time += delta
	var target := boss.target()
	match _beat:
		Beat.WINDUP:
			if target != null:
				boss.face(boss.habits.lead_point(target.global_position), delta)
			if _time >= _windup:
				_start_dash(target)
		Beat.DASH:
			boss.velocity = _dir * _speed
			boss.move_and_slide()
			if _time >= boss.moves.lunge_time or boss.is_on_wall():
				_next(Beat.RECOVER)
				boss.hitbox.set_active(false)
				boss.velocity = Vector3.ZERO
		Beat.RECOVER:
			if _time >= boss.moves.lunge_recover:
				request(&"Chase")


func _start_dash(target: Node3D) -> void:
	_dir = -boss.global_basis.z  # the body looks along -Z
	_dir.y = 0.0
	_dir = _dir.normalized()
	var distance := boss.moves.lunge_distance
	if target != null:
		# Stop about at the player instead of running far past.
		distance = minf(distance, boss.flat_distance_to(boss.habits.lead_point(target.global_position)) + 1.0)
	_speed = distance / boss.moves.lunge_time
	boss.end_telegraph()
	boss.set_swing(boss.moves.lunge_damage, boss.moves.lunge_knockback)
	boss.hitbox.set_active(true)
	boss.strike_started.emit()
	_next(Beat.DASH)


func _next(beat: Beat) -> void:
	_beat = beat
	_time = 0.0
