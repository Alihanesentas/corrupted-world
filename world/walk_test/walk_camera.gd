class_name WalkTestCamera
extends Camera3D
## High follow camera for the walk test, with the start values from docs/level-metrics.md.
## Field of view is Camera3D's own `fov` (Inspector), or zoom_in / zoom_out (mouse wheel) in game.

@export var target: Node3D
@export_range(10.0, 89.0) var pitch_degrees := 50.0   ## how far the camera looks down
@export_range(5.0, 40.0) var distance := 15.0         ## metres from the player
@export var fov_narrow := 30.0   ## zoom_in (wheel up)
@export var fov_wide := 45.0     ## zoom_out (wheel down)


func _ready() -> void:
	make_current()   # wins over the preview camera inside world.tscn


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("zoom_in"):
		fov = fov_narrow
	elif event.is_action_pressed("zoom_out"):
		fov = fov_wide


func _process(_delta: float) -> void:
	if target == null:
		return
	# Sit `distance` metres back along a line tilted `pitch_degrees` above the ground, looking at the player's feet.
	var pitch := deg_to_rad(pitch_degrees)
	global_position = target.global_position + Vector3(0.0, sin(pitch), cos(pitch)) * distance
	rotation = Vector3(-pitch, 0.0, 0.0)


## How much ground the screen shows: casts the screen corners and middle edges onto the floor plane
## under the target. Returns width at the far edge, at the player and at the near edge, plus metres
## visible ahead of and behind the player.
func ground_footprint() -> Dictionary:
	var view_size := get_viewport().get_visible_rect().size
	var floor_y := target.global_position.y if target else 0.0
	var p := func(screen: Vector2) -> Vector3:
		var o := project_ray_origin(screen)
		var n := project_ray_normal(screen)
		return o + n * ((floor_y - o.y) / n.y)
	var far_l: Vector3 = p.call(Vector2(0, 0))
	var far_r: Vector3 = p.call(Vector2(view_size.x, 0))
	var near_l: Vector3 = p.call(Vector2(0, view_size.y))
	var near_r: Vector3 = p.call(Vector2(view_size.x, view_size.y))
	var mid_l: Vector3 = p.call(Vector2(0, view_size.y / 2))
	var mid_r: Vector3 = p.call(Vector2(view_size.x, view_size.y / 2))
	var feet := target.global_position if target else Vector3.ZERO
	return {
		"far_width": far_l.distance_to(far_r),
		"mid_width": mid_l.distance_to(mid_r),
		"near_width": near_l.distance_to(near_r),
		"ahead": feet.z - far_l.z,
		"behind": near_l.z - feet.z,
	}
