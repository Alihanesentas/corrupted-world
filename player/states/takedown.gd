extends PlayerState
## The player finishes a staggered enemy (4.14). Stands stand_distance in front
## of it and plays the takedown's moves one after another; each move's blow
## bleeds the enemy, the killing blow shatters it and slows time. No input, no
## damage taken. Back to Idle when the last move ends.
## enter() data: {"target": TakedownTarget, "takedown": TakedownData}.

## Fastest the body slides to its spot, in m/s.
const SNAP_SPEED := 10.0

## Light close-up from the takedown's camera numbers (x, 17 Dec 2026). Off: the view keeps
## its normal distance and angle and only centres on the fight.
@export var close_up: bool = true
## Height of the camera's focus above the floor (chest), so the fighters sit mid-screen.
@export var focus_height: float = 0.9
## What blocks the camera's view of the fight (world = 1).
@export_flags_3d_physics var wall_mask: int = 1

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
	# Every takedown ends in a short slow motion (x, 17 Dec 2026).
	GameTime.request(_data.final_slow_scale, _data.final_slow_time)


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
## player stood when E was pressed). With close_up it comes in a little and turns to a
## side that sees the fight line across with no wall in between; if both sides are
## walled it keeps the normal angle.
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
	var line := _target.global_position - _spot
	for side in _sides_across(rig, line):
		if _view_clear(rig, middle, _data.camera_yaw * side, _data.camera_pitch, _data.camera_distance):
			rig.punch_in(middle, _data.camera_distance, real_seconds, _data.camera_yaw * side, _data.camera_pitch)
			return
	rig.punch_in(middle, rig.get_target_distance(), real_seconds)


## [+1, -1] or [-1, +1]: the turn whose camera looks more across `line` (flat) first.
func _sides_across(rig: CameraRig, line: Vector3) -> Array[float]:
	line.y = 0.0
	line = line.normalized()
	var across: Array[float] = []
	for side: float in [1.0, -1.0]:
		var yaw := deg_to_rad(rig.yaw_degrees + _data.camera_yaw * side)
		across.append(absf(Vector3(sin(yaw), 0.0, cos(yaw)).dot(line)))
	return [1.0, -1.0] if across[0] <= across[1] else [-1.0, 1.0]


## True when nothing of wall_mask lies between the focus and where the camera would be
## (same placement maths as CameraRig._place_camera). Once per takedown, not per frame.
func _view_clear(rig: CameraRig, focus: Vector3, yaw_offset: float, pitch_deg: float, distance: float) -> bool:
	var pitch := deg_to_rad(pitch_deg)
	var yaw := deg_to_rad(rig.yaw_degrees + yaw_offset)
	var eye := focus + Vector3(0.0, sin(pitch), cos(pitch)).rotated(Vector3.UP, yaw) * distance
	var query := PhysicsRayQueryParameters3D.create(focus, eye, wall_mask)
	return player.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _leave() -> void:
	request(&"Fall" if not player.is_on_floor() else &"Idle")
