class_name EnemyNavigation
extends Node
## Walks its CharacterBody3D parent to a point on the enemy walk map (1.10) and says how it went.
## It never decides where to go: the enemy's states call go_to(point, speed) or stop().
## Path finding and avoidance come from a NavigationAgent3D it creates; on top it adds gravity,
## smooth turning, stuck detection and knockback, and moves the body with move_and_slide.

## Reached the target (within arrive_distance).
signal arrived
## The target is on the map but cannot be reached (e.g. behind a closed door). The enemy stops.
signal path_not_found
## No progress even after stuck_retries new paths. The enemy stops.
signal stuck

@export_group("Movement")
## m/s² toward the wanted speed, for a smooth start and stop.
@export var acceleration: float = 12.0
## How fast the body turns toward where it walks (higher = snappier).
@export var turn_speed: float = 8.0
## m/s², same as the player (docs/level-metrics.md).
@export var gravity: float = 19.6
## Off: this component leaves the body alone (a hit reaction can move it instead).
@export var movement_enabled: bool = true
## m/s² a knockback slows down by.
@export var knockback_friction: float = 8.0

@export_group("Path")
## Arrived when this close to the target.
@export var arrive_distance: float = 0.6
## A path corner counts as passed when this close to it.
@export var path_point_distance: float = 0.5
## go_to calls that move the target less than this keep the current path (cheap chasing).
@export var retarget_distance: float = 0.5

@export_group("Avoidance")
## Steer around other enemies (Godot's RVO avoidance in NavigationAgent3D).
@export var avoidance_enabled: bool = true
## Personal space kept from other enemies, in metres.
@export var avoidance_radius: float = 0.6
@export var agent_height: float = 1.8
## Only enemies this close are taken into account.
@export var neighbor_distance: float = 6.0
@export var max_neighbors: int = 8
## Seconds ahead the avoidance looks for collisions.
@export var time_horizon: float = 1.0

@export_group("Stuck")
## Seconds between progress checks.
@export var stuck_time: float = 1.0
## Less movement than this (metres) in stuck_time counts as no progress.
@export var stuck_min_move: float = 0.3
## New paths to try before giving up with the stuck signal.
@export var stuck_retries: int = 2

@export_group("Debug")
## Draw the current path (debug builds only).
@export var debug_draw: bool = false
@export var debug_color: Color = Color(0.3, 0.6, 1.0)

var _body: CharacterBody3D
var _agent: NavigationAgent3D
var _moving := false
var _arrived := false
var _speed := 0.0
## Target as asked by go_to, before it is moved onto the map.
var _wanted_target := Vector3.ZERO
var _needs_path := false
var _check_reachable := false
## Horizontal walking velocity, kept apart from knockback so the two do not mix.
var _walk := Vector3.ZERO
var _knockback := Vector3.ZERO
var _delta := 0.0
var _stuck_timer := 0.0
var _stuck_from := Vector3.ZERO
var _retries := 0


func _ready() -> void:
	_body = get_parent() as CharacterBody3D
	if _body == null:
		push_error("EnemyNavigation needs a CharacterBody3D parent.")
		set_physics_process(false)
		return
	_agent = NavigationAgent3D.new()
	_agent.path_desired_distance = path_point_distance
	_agent.target_desired_distance = arrive_distance
	_agent.avoidance_enabled = avoidance_enabled
	_agent.radius = avoidance_radius
	_agent.height = agent_height
	_agent.neighbor_distance = neighbor_distance
	_agent.max_neighbors = max_neighbors
	_agent.time_horizon_agents = time_horizon
	_agent.debug_enabled = debug_draw
	_agent.debug_use_custom = true
	_agent.debug_path_custom_color = debug_color
	_agent.velocity_computed.connect(_on_velocity_computed)
	# The agent follows its parent's position, so it goes on the body. Deferred: the body
	# is still adding its own children while this runs.
	_body.add_child.call_deferred(_agent)


## Walk to target at speed (m/s). Targets off the map (a jumping player, a wall) are moved to
## the closest walkable point. Calling it again with a nearby target keeps the current path.
func go_to(target: Vector3, speed: float) -> void:
	_speed = maxf(speed, 0.0)
	if _agent != null:
		_agent.max_speed = maxf(_speed, 0.01)
	if _moving and target.distance_to(_wanted_target) < retarget_distance:
		return
	_wanted_target = target
	_needs_path = true
	_moving = true
	_arrived = false
	_reset_stuck()


func stop() -> void:
	_moving = false
	_needs_path = false
	_check_reachable = false
	_reset_stuck()


func is_moving() -> bool:
	return _moving


func has_arrived() -> bool:
	return _arrived


## Horizontal speed in m/s, for animation (5.7).
func get_speed() -> float:
	return Vector2(_body.velocity.x, _body.velocity.z).length()


## True once the walk map really holds polygons. Right after a scene starts the map exists
## (iteration > 0) but its regions may not be synced yet; a path asked for then is empty and
## the closest point is the world origin. A valid owner of the closest point means polygons.
func is_map_ready() -> bool:
	if _agent == null or not _agent.is_inside_tree():
		return false
	var map := _agent.get_navigation_map()
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return false
	return NavigationServer3D.map_get_closest_point_owner(map, _body.global_position).is_valid()


## A push from a hit. Horizontal part fades with knockback_friction, upward part meets gravity.
func apply_knockback(impulse: Vector3) -> void:
	_knockback += Vector3(impulse.x, 0.0, impulse.z)
	_body.velocity.y += impulse.y


func _physics_process(delta: float) -> void:
	if not movement_enabled:
		return
	_delta = delta
	if not is_map_ready():
		_move(Vector3.ZERO)
		return
	if _needs_path:
		_needs_path = false
		_agent.target_position = NavigationServer3D.map_get_closest_point(_agent.get_navigation_map(), _wanted_target)
		_check_reachable = true
	if _moving:
		_follow_path()
	_request_velocity(_path_velocity() if _moving else Vector3.ZERO)


func _follow_path() -> void:
	# Asking for the next corner also builds the path the first time.
	_agent.get_next_path_position()
	if _check_reachable:
		_check_reachable = false
		if not _agent.is_target_reachable():
			stop()
			path_not_found.emit()
			return
	if _agent.is_navigation_finished():
		stop()
		_arrived = true
		arrived.emit()
		return
	_update_stuck()


## Wanted horizontal velocity toward the next path corner.
func _path_velocity() -> Vector3:
	var to_next := _agent.get_next_path_position() - _body.global_position
	to_next.y = 0.0
	if to_next.length() < 0.01:
		return Vector3.ZERO
	return to_next.normalized() * _speed


## With avoidance, the agent answers with a safe velocity through velocity_computed.
func _request_velocity(wanted: Vector3) -> void:
	if avoidance_enabled:
		_agent.velocity = wanted
	else:
		_move(wanted)


func _on_velocity_computed(safe_velocity: Vector3) -> void:
	if movement_enabled:
		_move(safe_velocity)


func _move(horizontal: Vector3) -> void:
	_walk = _walk.move_toward(Vector3(horizontal.x, 0.0, horizontal.z), acceleration * _delta)
	_knockback = _knockback.move_toward(Vector3.ZERO, knockback_friction * _delta)
	var v := _body.velocity
	v.x = _walk.x + _knockback.x
	v.z = _walk.z + _knockback.z
	if not _body.is_on_floor():
		v.y -= gravity * _delta
	_body.velocity = v
	_body.move_and_slide()
	# Face the walking direction (the body looks along its -Z).
	if _walk.length() > 0.1:
		var yaw := atan2(-_walk.x, -_walk.z)
		_body.rotation.y = lerp_angle(_body.rotation.y, yaw, clampf(turn_speed * _delta, 0.0, 1.0))


## Every stuck_time: too little movement asks for a new path; after stuck_retries, give up.
func _update_stuck() -> void:
	if _speed * stuck_time < stuck_min_move:
		return
	_stuck_timer += _delta
	if _stuck_timer < stuck_time:
		return
	var moved := Vector2(_body.global_position.x - _stuck_from.x, _body.global_position.z - _stuck_from.z).length()
	_stuck_timer = 0.0
	_stuck_from = _body.global_position
	if moved >= stuck_min_move:
		_retries = 0
	elif _retries >= stuck_retries:
		stop()
		stuck.emit()
	else:
		_retries += 1
		_needs_path = true


func _reset_stuck() -> void:
	_stuck_timer = 0.0
	_retries = 0
	if _body != null:
		_stuck_from = _body.global_position
