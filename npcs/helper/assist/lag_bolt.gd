class_name LagBolt
extends Node3D
## The Helper's assist shot (6.2, x 16 Dec): a small ASCII packet that flies at an enemy and
## puts a LagEffect on it. It bends a little toward the target as it moves, but a wall in the
## way stops it (it fizzles). Moves by sweeping a ray each frame, so it never skips a thin wall.

@export var speed: float = 16.0
## How fast it turns toward the target, in radians per second (low: it can still miss).
@export var turn_rate: float = 3.0
## Seconds before it fizzles on its own.
@export var lifetime: float = 2.0
## Aim this high above the target's feet.
@export var target_height: float = 0.8
## What stops it: world (1) and enemy bodies (3).
@export_flags_3d_physics var hit_mask: int = 1 | 4
@export var lag_scene: PackedScene = preload("res://npcs/helper/assist/lag_effect.tscn")

## Emitted once when it ends; enemy is the one it lagged, or null when it missed.
signal finished(enemy: Node3D)

var target: Node3D
var direction: Vector3 = Vector3.FORWARD
var _time_left: float = 0.0
var _done: bool = false


## Puts a bolt into parent at from, flying at target.
static func fire(scene: PackedScene, parent: Node, from: Vector3, at: Node3D) -> LagBolt:
	var bolt: LagBolt = scene.instantiate()
	bolt.target = at
	parent.add_child(bolt)
	bolt.global_position = from
	bolt.direction = from.direction_to(bolt._aim_point())
	return bolt


func _ready() -> void:
	_time_left = lifetime


func _physics_process(delta: float) -> void:
	if _done:
		return
	_time_left -= delta
	if _time_left <= 0.0:
		_end(null)
		return
	if is_instance_valid(target):
		var wanted := global_position.direction_to(_aim_point())
		var angle := direction.angle_to(wanted)
		if angle > 0.001:
			direction = direction.slerp(wanted, minf(1.0, turn_rate * delta / angle)).normalized()
	var step := direction * speed * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, global_position + step, hit_mask)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		global_position += step
		return
	global_position = hit.position
	var body := hit.collider as Node3D
	if body and body.is_in_group(&"enemy") and LagEffect.apply_to(body, lag_scene):
		_end(body)
	else:
		_end(null)


func _aim_point() -> Vector3:
	return target.global_position + Vector3.UP * target_height


func _end(enemy: Node3D) -> void:
	_done = true
	finished.emit(enemy)
	queue_free()
