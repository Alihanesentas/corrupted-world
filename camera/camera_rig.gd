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
@export var min_distance: float = 4.0
@export var max_distance: float = 22.0
## Metres per wheel step.
@export var zoom_step: float = 1.5
## Metres per unit of two-finger trackpad scroll (macOS sends it as a pan gesture, not a wheel).
@export var trackpad_zoom_speed: float = 1.0

@export_group("Follow")
## Higher = tighter follow, lower = more lag.
@export var follow_speed: float = 8.0
@export var zoom_speed: float = 10.0
## Share of the player-to-mouse vector the view leans toward, capped below.
@export_range(0.0, 1.0) var look_ahead_ratio: float = 0.25
@export var look_ahead_max: float = 2.0

@export_group("Wall cutout")
## Hole radius around the player, in metres at the player's distance. 0 = off.
@export var cutout_radius: float = 1.6
## Height of the hole's centre above the target's feet (chest).
@export var cutout_height: float = 1.0

## Where the mouse points on the ground plane at the target's feet height.
var aim_point: Vector3 = Vector3.ZERO

@onready var camera: Camera3D = $Camera

var _target_distance: float


func _ready() -> void:
	_target_distance = distance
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
	var focus := feet + look_ahead_offset(feet, aim_point)
	# Frame-rate independent smoothing: the same lag at 60 and 120 fps.
	global_position = global_position.lerp(focus, 1.0 - exp(-follow_speed * delta))
	distance = lerpf(distance, _target_distance, 1.0 - exp(-zoom_speed * delta))
	_place_camera()
	RenderingServer.global_shader_parameter_set(&"cutout_center", feet + Vector3.UP * cutout_height)
	RenderingServer.global_shader_parameter_set(&"cutout_radius", cutout_radius)
	# The ASCII pass sizes its cells from this (2.3).
	RenderingServer.global_shader_parameter_set(&"camera_distance", distance)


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
	var pitch := deg_to_rad(pitch_degrees)
	var yaw := deg_to_rad(yaw_degrees)
	camera.position = Vector3(0.0, sin(pitch), cos(pitch)).rotated(Vector3.UP, yaw) * distance
	camera.rotation = Vector3(-pitch, yaw, 0.0)
