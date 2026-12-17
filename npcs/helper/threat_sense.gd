class_name ThreatSense
extends Area3D
## The Helper's eyes for danger (6.2): sees enemies in a wide cone with line of sight, and
## remembers enemy alarms for a while. Reports what it knows; the Helper's states decide.
## Enemies are tracked with this area (body_entered/exited), so nothing scans groups per frame.
## Put it on the Helper at eye height, looking along its -Z; give it a sphere shape of sight_range.

## Alert: an enemy is seen or an alarm was heard lately. The fight is on.
signal alert_changed(alert: bool)
## Danger: a seen enemy is within danger_radius. Time to hide.
signal danger_changed(in_danger: bool)

## Seen this far. Also the radius of the area's sphere shape.
@export var sight_range: float = 12.0
## Full opening angle of the cone in degrees (wide: a nervous little process looks around).
@export_range(10.0, 360.0) var sight_angle_deg: float = 220.0
## A seen enemy closer than this means danger (x, 15 Dec: about 6 m).
@export var danger_radius: float = 6.0
## Seconds an enemy alarm keeps the Helper alert.
@export var alarm_memory: float = 4.0
## Seconds a seen enemy is remembered at its last seen place after it goes out of sight
## (turning away while running must not make the Helper forget it).
@export var forget_time: float = 3.0
## Seconds between sight checks.
@export_range(0.02, 1.0, 0.01) var check_interval: float = 0.15
## What blocks sight: only the static world (layer 1), as for the enemies.
@export_flags_3d_physics var blocking_mask: int = 1
## Height above an enemy's origin the eyes aim at.
@export var target_height: float = 0.6
## Enemy alarm receiver on the Helper (EnemyAlarm, receive only). Optional.
@export var alarm: EnemyAlarm

## Enemies seen at the last check, nearest first.
var visible_threats: Array[Node3D] = []
## Enemies seen lately (visible ones included), nearest last seen place first.
var known_threats: Array[Node3D] = []
var is_alert: bool = false
var in_danger: bool = false
## Where the last alarm said the player was seen.
var last_alarm_position: Vector3 = Vector3.ZERO

var _nearby: Array[Node3D] = []
## Each nearby enemy's HealthComponent (or null), read once when it comes into range.
var _health: Dictionary[Node3D, HealthComponent] = {}
var _check_left: float = 0.0
var _alarm_left: float = 0.0
var _last_seen: Dictionary[Node3D, Vector3] = {}
var _forget_left: Dictionary[Node3D, float] = {}


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if alarm:
		alarm.alarm_received.connect(_on_alarm_received)


func _physics_process(delta: float) -> void:
	_alarm_left = maxf(0.0, _alarm_left - delta)
	_check_left -= delta
	if _check_left > 0.0:
		return
	_check_left = check_interval
	_look()
	_remember()
	_set_alert(not known_threats.is_empty() or _alarm_left > 0.0)
	_set_danger(nearest_distance() <= danger_radius)


## Nearest known enemy (seen now or lately), or null.
func nearest_threat() -> Node3D:
	return known_threats[0] if not known_threats.is_empty() else null


## Flat distance to where the nearest known enemy was last seen (INF if none).
func nearest_distance() -> float:
	var enemy := nearest_threat()
	return _flat_distance(_last_seen[enemy]) if enemy else INF


## Living enemies inside the sense sphere, seen or not (Trapped: is the area clear?).
func living_nearby_count() -> int:
	var count := 0
	for enemy in _nearby:
		if is_instance_valid(enemy) and not _is_dead(enemy):
			count += 1
	return count


## Where a known enemy was last seen.
func last_seen_position(enemy: Node3D) -> Vector3:
	return _last_seen.get(enemy, enemy.global_position)


## True if a wall (blocking_mask) is between the two points.
func is_blocked(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to, blocking_mask)
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _look() -> void:
	visible_threats.clear()
	var half_cone := deg_to_rad(sight_angle_deg) / 2.0
	var forward := -global_basis.z
	for enemy in _nearby:
		if not is_instance_valid(enemy) or _is_dead(enemy):
			continue
		var aim := enemy.global_position + Vector3.UP * target_height
		var to_enemy := aim - global_position
		if to_enemy.length() > sight_range:
			continue
		var flat := Vector3(to_enemy.x, 0.0, to_enemy.z)
		if flat.length() > 0.01 and Vector3(forward.x, 0.0, forward.z).angle_to(flat) > half_cone:
			continue
		if is_blocked(global_position, aim):
			continue
		visible_threats.append(enemy)
	visible_threats.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return _flat_distance(a.global_position) < _flat_distance(b.global_position))


## Refreshes the memory: visible enemies are remembered where they stand now, the others
## fade out after forget_time; dead or freed ones are dropped at once.
func _remember() -> void:
	for enemy in visible_threats:
		_last_seen[enemy] = enemy.global_position
		_forget_left[enemy] = forget_time
	for enemy in _forget_left.keys():
		_forget_left[enemy] -= check_interval
		if _forget_left[enemy] <= 0.0 or not is_instance_valid(enemy) or _is_dead(enemy):
			_forget_left.erase(enemy)
			_last_seen.erase(enemy)
	known_threats.assign(_last_seen.keys())
	known_threats.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return _flat_distance(_last_seen[a]) < _flat_distance(_last_seen[b]))


func _is_dead(enemy: Node3D) -> bool:
	var health: HealthComponent = _health.get(enemy)
	return health != null and health.is_dead()


func _flat_distance(point: Vector3) -> float:
	var d := point - global_position
	d.y = 0.0
	return d.length()


func _set_alert(value: bool) -> void:
	if value != is_alert:
		is_alert = value
		alert_changed.emit(value)


func _set_danger(value: bool) -> void:
	if value != in_danger:
		in_danger = value
		danger_changed.emit(value)


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group(&"enemy") and not _nearby.has(body):
		_nearby.append(body)
		_health[body] = body.get_node_or_null(^"HealthComponent") as HealthComponent
		if not body.tree_exiting.is_connected(_forget):
			body.tree_exiting.connect(_forget.bind(body))


## An enemy leaves the scene (removed after death, cleared): drop it from every list now,
## while it is still a valid object. A freed object left as a key in the typed memory
## dictionaries made each check fail (x, 17 Dec 2026).
func _forget(enemy: Node3D) -> void:
	_nearby.erase(enemy)
	_health.erase(enemy)
	_last_seen.erase(enemy)
	_forget_left.erase(enemy)
	visible_threats.erase(enemy)
	known_threats.erase(enemy)


func _on_body_exited(body: Node3D) -> void:
	_nearby.erase(body)
	_health.erase(body)


func _on_alarm_received(target_position: Vector3, _from: EnemyAlarm) -> void:
	last_alarm_position = target_position
	_alarm_left = alarm_memory
