class_name CameraRig
extends Node3D
## High, iso-like follow camera (4.2). The rig node is the focus point on the
## ground; its Camera child sits `distance` metres back, tilted `pitch_degrees`.
## Follows the target smoothly, leans toward the mouse, zooms with the wheel,
## finds the mouse's point on the ground (aim for attacks) and tells the world
## materials where the player is, so walls in front of them get a hole.

## Emitted when the wheel changes the zoom (for 2.3: cell size follows zoom).
signal zoom_changed(distance: float)

@export var target: Node3D

@export_group("View")
## Fixed yaw; the map is designed for this angle.
@export var yaw_degrees: float = 0.0
@export_range(20.0, 89.0) var pitch_degrees: float = 50.0
@export var distance: float = 15.0
@export var min_distance: float = 3.0
@export var max_distance: float = 28.0
## Metres per wheel step.
@export var zoom_step: float = 1.5
## Metres per unit of two-finger trackpad scroll (macOS sends it as a pan gesture, not a wheel).
@export var trackpad_zoom_speed: float = 1.0

@export_group("Follow")
## Higher = tighter follow, lower = more lag.
@export var follow_speed: float = 8.0
## Tighter follow while a close-up (takedown, kill cam) runs, so it settles on the fight
## quickly instead of drifting toward it (x, 17 Dec 2026).
@export var punch_follow_speed: float = 16.0
@export var zoom_speed: float = 10.0
## Share of the player-to-mouse vector the view leans toward, capped below.
@export_range(0.0, 1.0) var look_ahead_ratio: float = 0.25
@export var look_ahead_max: float = 2.0

@export_group("Wall cutout")
## Hole radius around the player, in metres at the player's distance. 0 = off.
@export var cutout_radius: float = 1.6
## Height of the hole's centre above the target's feet (chest).
@export var cutout_height: float = 1.0

@export_group("Shake")
## Trauma model (4.7): hits add trauma (0-1), it fades by `shake_decay` per real
## second and the shake is trauma squared, so small hits barely move the view.
@export var shake_max_offset: float = 0.35
## Most roll in degrees at full trauma.
@export var shake_max_roll: float = 1.5
@export var shake_decay: float = 2.2
## Wobbles per second.
@export var shake_frequency: float = 22.0
## Trauma multiplier for the hit that kills and for hits the player takes.
@export var shake_kill_multiplier: float = 1.6
@export var shake_hurt_multiplier: float = 1.8

## Where the mouse points on the ground plane at the target's feet height.
var aim_point: Vector3 = Vector3.ZERO

@onready var camera: Camera3D = $Camera

var _target_distance: float
## Current shake amount, 0-1.
var trauma: float = 0.0
var _shake_noise := FastNoiseLite.new()
var _shake_time: float = 0.0
## Kill cam close-up (4.13): where to look, how close, until when (real msec).
var _punch_focus := Vector3.ZERO
var _punch_distance: float = 0.0
var _punch_until_ms: int = 0
# Close-up angle (takedowns): offsets from yaw_degrees/pitch_degrees, eased.
var _punch_yaw: float = 0.0
var _punch_pitch: float = -1.0
var _yaw_offset: float = 0.0
var _pitch_offset: float = 0.0


func _ready() -> void:
	_target_distance = distance
	_shake_noise.frequency = 1.0
	Events.hit_landed.connect(_on_hit_landed)
	Events.player_respawned.connect(_on_player_respawned)
	camera.make_current()
	if target:
		global_position = target.global_position
	_place_camera()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("zoom_in"):
		set_zoom(_target_distance - zoom_step)
	elif event.is_action_pressed("zoom_out"):
		set_zoom(_target_distance + zoom_step)
	elif event is InputEventPanGesture:
		# Two-finger scroll on a trackpad: same direction as the wheel.
		set_zoom(_target_distance + event.delta.y * trackpad_zoom_speed)
	elif event is InputEventMagnifyGesture:
		# Pinch: fingers apart (factor > 1) comes closer.
		set_zoom(_target_distance / event.factor)


func _process(delta: float) -> void:
	if target == null:
		return
	var feet := target.global_position
	aim_point = ground_point(get_viewport().get_mouse_position(), feet.y)
	# The camera moves on real time, so hitstop and slow motion do not drag it.
	var real_delta := delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
	var punching := Time.get_ticks_msec() < _punch_until_ms
	var focus := _punch_focus if punching else feet + look_ahead_offset(feet, aim_point)
	var want := _punch_distance if punching else _target_distance
	# Frame-rate independent smoothing: the same lag at 60 and 120 fps.
	var speed := punch_follow_speed if punching else follow_speed
	global_position = global_position.lerp(focus, 1.0 - exp(-speed * real_delta))
	distance = lerpf(distance, want, 1.0 - exp(-zoom_speed * real_delta))
	_ease_angle(punching, real_delta)
	_place_camera()
	_shake(real_delta)
	RenderingServer.global_shader_parameter_set(&"cutout_center", feet + Vector3.UP * cutout_height)
	RenderingServer.global_shader_parameter_set(&"cutout_radius", cutout_radius)
	# The ASCII pass sizes its cells from this (2.3).
	RenderingServer.global_shader_parameter_set(&"camera_distance", distance)


## Adds shake; trauma is capped at 1.
func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


## Offsets the lens (h/v offset keeps placement and aim maths untouched) and rolls
## it a little. Gets real time so a hitstop does not freeze the shake.
func _shake(real_delta: float) -> void:
	trauma = maxf(trauma - shake_decay * real_delta, 0.0)
	_shake_time += real_delta * shake_frequency
	# The player's screen shake setting (8.3) scales the whole shake; 0 = none.
	var amount := trauma * trauma * Settings.get_shake()
	camera.h_offset = shake_max_offset * amount * _shake_noise.get_noise_2d(_shake_time, 0.0)
	camera.v_offset = shake_max_offset * amount * _shake_noise.get_noise_2d(0.0, _shake_time)
	camera.rotation.z = deg_to_rad(shake_max_roll) * amount * _shake_noise.get_noise_2d(_shake_time, 100.0)


## Close-up for `real_seconds`: the view moves to `point` and comes in to
## `close_distance` (kill cam, 4.13), then eases back to the normal follow.
## A takedown (4.14) also turns the view by `yaw_offset` degrees and lowers it
## to `pitch` degrees (-1 = keep the normal pitch).
func punch_in(point: Vector3, close_distance: float, real_seconds: float,
		yaw_offset: float = 0.0, pitch: float = -1.0) -> void:
	_punch_focus = point
	_punch_distance = clampf(close_distance, min_distance, max_distance)
	_punch_until_ms = Time.get_ticks_msec() + int(real_seconds * 1000.0)
	_punch_yaw = yaw_offset
	_punch_pitch = pitch


## Eases the angle offsets toward the close-up's angle, or back to 0 after it.
## Without a turned close-up they stay exactly 0.
func _ease_angle(punching: bool, real_delta: float) -> void:
	var want_yaw := _punch_yaw if punching else 0.0
	var want_pitch := (_punch_pitch - pitch_degrees) if punching and _punch_pitch > 0.0 else 0.0
	var weight := 1.0 - exp(-(punch_follow_speed if punching else follow_speed) * 0.5 * real_delta)
	_yaw_offset = lerpf(_yaw_offset, want_yaw, weight)
	_pitch_offset = lerpf(_pitch_offset, want_pitch, weight)
	if absf(_yaw_offset - want_yaw) < 0.01:
		_yaw_offset = want_yaw
	if absf(_pitch_offset - want_pitch) < 0.01:
		_pitch_offset = want_pitch


func is_punching() -> bool:
	return Time.get_ticks_msec() < _punch_until_ms


## Jumps to the target without the follow lag (respawn: no sweep across the map).
func snap_to_target() -> void:
	if target:
		global_position = target.global_position
		trauma = 0.0


func _on_player_respawned(_position: Vector3) -> void:
	snap_to_target()


func _on_hit_landed(hitbox: Hitbox, hurtbox: Hurtbox, killed: bool) -> void:
	var amount := hitbox.shake
	if killed:
		amount *= shake_kill_multiplier
	if hurtbox.owner and hurtbox.owner.is_in_group(&"player"):
		amount *= shake_hurt_multiplier
	add_trauma(amount)


func set_zoom(new_distance: float) -> void:
	var clamped := clampf(new_distance, min_distance, max_distance)
	if is_equal_approx(clamped, _target_distance):
		return
	_target_distance = clamped
	zoom_changed.emit(_target_distance)


func get_target_distance() -> float:
	return _target_distance


## Flat offset from the feet toward the aim point, `look_ahead_ratio` of the way,
## never longer than `look_ahead_max`.
func look_ahead_offset(feet: Vector3, aim: Vector3) -> Vector3:
	var to_aim := aim - feet
	to_aim.y = 0.0
	return (to_aim * look_ahead_ratio).limit_length(look_ahead_max)


## Point where the ray through a screen position hits the flat plane y = height.
## Returns the rig's own position if the ray runs parallel to the plane.
func ground_point(screen_pos: Vector2, height: float) -> Vector3:
	var from := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	var hit: Variant = Plane(Vector3.UP, height).intersects_ray(from, dir)
	return hit if hit != null else global_position


func _place_camera() -> void:
	var pitch := deg_to_rad(pitch_degrees + _pitch_offset)
	var yaw := deg_to_rad(yaw_degrees + _yaw_offset)
	camera.position = Vector3(0.0, sin(pitch), cos(pitch)).rotated(Vector3.UP, yaw) * distance
	camera.rotation = Vector3(-pitch, yaw, 0.0)
