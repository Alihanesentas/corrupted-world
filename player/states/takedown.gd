extends PlayerState
## The player finishes a staggered enemy (4.14). Stands stand_distance in front
## of it and plays the takedown's moves one after another; each move's blow
## bleeds the enemy, the killing blow shatters it and slows time. No input, no
## damage taken. Back to Idle when the last move ends.
## enter() data: {"target": TakedownTarget, "takedown": TakedownData}.

## Fastest the body slides to its spot, in m/s.
const SNAP_SPEED := 10.0

## Turned, low close-up from the takedown's camera numbers. Off (x, 16 Dec 2026): the
## view keeps its normal distance and angle and only centres on the fight.
@export var close_up: bool = false
## Height of the camera's focus above the floor (chest), so the fighters sit mid-screen.
@export var focus_height: float = 0.9

var _target: TakedownTarget
var _data: TakedownData
var _beat_index: int = 0
var _t: float = 0.0
var _struck: bool = false
var _killed: bool = false
var _spot := Vector3.ZERO


func enter(_previous: StringName, data: Dictionary) -> void:
	_target = data.get("target")
	_data = data.get("takedown")
	_killed = false
	player.combat.cancel_attack()
	player.clear_knockback()
	if _target == null or _data == null or _data.beats.is_empty():
		_data = null  # physics_update leaves at once
		return
	var away := player.global_position - _target.global_position
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = player.forward() * -1.0
	_spot = _target.global_position + away.normalized() * _data.stand_distance
	_spot.y = player.global_position.y
	player.face_now(-away)
	player.health.make_invulnerable(_data.total_duration() + _data.final_slow_time + 0.5)
	_close_up()
	Events.takedown_started.emit(_data.display_name)
	_beat_index = 0
	_start_beat()


func exit() -> void:
	if not _killed and is_instance_valid(_target):
		_target.release()  # cut short: the enemy fights on
	player.root_motion.clear()


func physics_update(delta: float) -> void:
	if _data == null:
		_leave()
		return
	_t += delta
	var beat := _data.beats[_beat_index]
	if not _struck and beat.impact_at >= 0.0 and _t >= beat.impact_at:
		_strike(beat)
	_hold_spot(delta)
	if _t < beat.duration:
		return
	_beat_index += 1
	if _beat_index < _data.beats.size():
		_start_beat()
		return
	if not _killed:
		_strike_kill(beat)  # data without a killing blow still ends the enemy
	_leave()


func _start_beat() -> void:
	_t = 0.0
	_struck = false
	player.root_motion.clear()
	player.takedown.play_beat(_data.beats[_beat_index])


func _strike(beat: TakedownBeat) -> void:
	_struck = true
	if beat.kills:
		_strike_kill(beat)
	elif is_instance_valid(_target):
		_target.impact(beat.impact_strength, player.global_position)
	GameTime.request(GameTime.hit_stop_scale, beat.hit_stop)
	if player.combat.camera_rig:
		player.combat.camera_rig.add_trauma(beat.shake)


func _strike_kill(beat: TakedownBeat) -> void:
	_killed = true
	if is_instance_valid(_target):
		_target.finish(beat.impact_strength, player.global_position)
		# Slow motion only now and then, in a crowd (KillCam's rule).
		var enemy := _target.owner as Node3D
		if enemy:
			player.kill_cam.try_slow(enemy, _data.final_slow_scale, _data.final_slow_time)


## Slides to the spot in front of the enemy and stays there, facing it. The
## clips' own travel (root motion) is dropped so a dash does not walk through it.
func _hold_spot(delta: float) -> void:
	player.root_motion.take_velocity(delta)
	var to_spot := _spot - player.global_position
	to_spot.y = 0.0
	var step := to_spot / delta if delta > 0.0 else Vector3.ZERO
	step = step.limit_length(SNAP_SPEED)
	player.velocity.x = step.x
	player.velocity.z = step.z
	player.apply_gravity(delta)
	player.move()
	if is_instance_valid(_target):
		player.face(_target.global_position - player.global_position, delta)


## Centres the camera between the spot the player slides to and the enemy (not where the
## player stood when E was pressed). With close_up it also comes in and turns to the side
## that sees the fight line across, so neither fighter hides behind the other.
func _close_up() -> void:
	var rig := player.combat.camera_rig
	if rig == null:
		return
	var middle := _spot.lerp(_target.global_position, 0.5)
	middle.y = _spot.y + focus_height
	var real_seconds := _data.total_duration() + _data.final_slow_time
	if not close_up:
		rig.punch_in(middle, rig.get_target_distance(), real_seconds)
		return
	var side := _side_across(rig, _target.global_position - _spot)
	rig.punch_in(middle, _data.camera_distance, real_seconds, _data.camera_yaw * side, _data.camera_pitch)


## +1 or -1: the turn whose camera looks most across `line` (flat).
func _side_across(rig: CameraRig, line: Vector3) -> float:
	line.y = 0.0
	line = line.normalized()
	var best_side := 1.0
	var best := INF
	for side: float in [1.0, -1.0]:
		var yaw := deg_to_rad(rig.yaw_degrees + _data.camera_yaw * side)
		var along := absf(Vector3(sin(yaw), 0.0, cos(yaw)).dot(line))
		if along < best:
			best = along
			best_side = side
	return best_side


func _leave() -> void:
	request(&"Fall" if not player.is_on_floor() else &"Idle")
