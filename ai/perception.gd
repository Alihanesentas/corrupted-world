class_name Perception
extends Node3D
## An enemy's eyes and ears: reports what it sees and hears and where, never what to do.
## Sight = cone + line of sight, checked a few times a second; a suspicion meter fills while the
## target is seen and target_spotted fires when it is full. Hearing listens to Events.noise_emitted.
## Put it on the enemy at eye height, looking along its -Z axis; the enemy's states decide (5.4).

## Suspicion reached 1: the target is noticed.
signal target_spotted(target: Node3D)
## A noticed target stayed out of sight for lose_time.
signal target_lost(last_seen_position: Vector3)
signal noise_heard(position: Vector3, source: Node3D)
signal suspicion_changed(value: float)

## If set, sight and hearing values are copied from it when the scene starts.
@export var data: EnemyData
## Who to look for. Empty: the first node in the "player" group.
@export var target: Node3D

@export_group("Sight")
@export var sight_range: float = 12.0
## Full opening angle of the cone in degrees.
@export_range(10.0, 360.0) var sight_angle_deg: float = 90.0
## Height above the target's origin the eyes aim at (chest).
@export var target_height: float = 1.0
## Seconds between sight checks (0.1 = ten times a second).
@export_range(0.02, 1.0, 0.01) var check_interval: float = 0.1
## What blocks sight and sound. Only the static world (layer 1).
@export_flags_3d_physics var blocking_mask: int = 1

@export_group("Suspicion")
## Closer than this the target is noticed at once.
@export var instant_range: float = 3.0
## Seconds of steady sight needed at the edge of sight_range.
@export var notice_time_at_range: float = 0.8
## Suspicion lost per second while the target is not seen.
@export var suspicion_decay: float = 0.5
## Seconds a noticed target may stay hidden before target_lost.
@export var lose_time: float = 1.0

@export_group("Hearing")
@export var hearing_radius: float = 8.0
## The hearing radius at which a sound is heard exactly as far as its own radius.
@export var reference_hearing_radius: float = 8.0
## A wall between ear and sound multiplies how far it carries by this.
@export_range(0.0, 1.0) var wall_muffle: float = 0.5
## Sounds made by enemies (this one included) are not counted.
@export var ignore_enemy_noises: bool = true
## The wall check aims this far above the sound, so the floor under it does not count.
@export var noise_check_height: float = 0.5

@export_group("Debug")
## Draw the cone, hearing circle and last heard spot (debug builds only).
@export var debug_draw: bool = false

var suspicion: float = 0.0
var is_alerted: bool = false
## Result of the latest sight check.
var can_see_target: bool = false
var last_seen_position: Vector3 = Vector3.ZERO
var has_heard: bool = false
var last_heard_position: Vector3 = Vector3.ZERO

var _time_to_check: float = 0.0
var _unseen_time: float = 0.0


func _ready() -> void:
	if data != null:
		sight_range = data.sight_range
		sight_angle_deg = data.sight_angle_deg
		hearing_radius = data.hearing_radius
	# Spread enemies over different frames instead of all checking at once.
	_time_to_check = randf() * check_interval
	Events.noise_emitted.connect(_on_noise_emitted)
	if target == null:
		_find_target.call_deferred()
	if debug_draw and OS.is_debug_build():
		var drawer := PerceptionDebug.new()
		drawer.perception = self
		add_child(drawer)


func _physics_process(delta: float) -> void:
	_time_to_check -= delta
	if _time_to_check <= 0.0:
		_time_to_check += check_interval
		_tick(check_interval)


## True if the target is inside the cone and no wall is in between. Cheap checks first:
## distance, then angle, and only then the raycast.
func check_sight() -> bool:
	if target == null or not is_instance_valid(target):
		return false
	var aim := target.global_position + Vector3.UP * target_height
	var to_target := aim - global_position
	if to_target.length() > sight_range:
		return false
	# Angle on the floor plane, so a target on a ramp or upper floor is not lost.
	var flat := Vector2(to_target.x, to_target.z)
	var forward := Vector2(-global_basis.z.x, -global_basis.z.z)
	if flat.length_squared() > 0.0001 and forward.length_squared() > 0.0001:
		if rad_to_deg(absf(forward.angle_to(flat))) > sight_angle_deg * 0.5:
			return false
	return not _is_blocked(global_position, aim)


func _tick(dt: float) -> void:
	var before := suspicion
	can_see_target = check_sight()
	if can_see_target:
		last_seen_position = target.global_position
		_unseen_time = 0.0
		var notice_time := _notice_time(global_position.distance_to(last_seen_position + Vector3.UP * target_height))
		suspicion = 1.0 if notice_time <= 0.0 else minf(suspicion + dt / notice_time, 1.0)
		if suspicion >= 1.0 and not is_alerted:
			is_alerted = true
			target_spotted.emit(target)
	else:
		_unseen_time += dt
		if is_alerted:
			if _unseen_time >= lose_time:
				is_alerted = false
				target_lost.emit(last_seen_position)
		else:
			suspicion = maxf(suspicion - suspicion_decay * dt, 0.0)
	if suspicion != before:
		suspicion_changed.emit(suspicion)


## Seconds of sight needed to notice at this distance: 0 inside instant_range,
## growing to notice_time_at_range at the edge of sight.
func _notice_time(distance: float) -> float:
	if distance <= instant_range:
		return 0.0
	var t := clampf((distance - instant_range) / maxf(sight_range - instant_range, 0.001), 0.0, 1.0)
	return notice_time_at_range * t


func _on_noise_emitted(noise_position: Vector3, radius: float, source: Node3D) -> void:
	if source != null and (source.is_ancestor_of(self) or (ignore_enemy_noises and source.is_in_group("enemy"))):
		return
	# How far this sound carries for these ears.
	var reach := radius * hearing_radius / maxf(reference_hearing_radius, 0.001)
	var distance := global_position.distance_to(noise_position)
	if distance > reach:
		return
	# Muffled by a wall: only the cheap test passed so far, so check for the wall now.
	if distance > reach * wall_muffle and _is_blocked(global_position, noise_position + Vector3.UP * noise_check_height):
		return
	has_heard = true
	last_heard_position = noise_position
	noise_heard.emit(noise_position, source)


func _is_blocked(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to, blocking_mask)
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _find_target() -> void:
	if target == null:
		target = get_tree().get_first_node_in_group("player") as Node3D
