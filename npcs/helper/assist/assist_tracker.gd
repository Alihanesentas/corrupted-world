class_name AssistTracker
extends Node3D
## Knows whom the Helper should help against (6.2 Assist, x 16 Dec): the enemy the player hit
## last, remembered for a few seconds. Also holds the assist cooldown, and answers whether the
## Helper can shoot that enemy from where it stands (it does not move to get a shot).
## Put it at the Helper's eye height: the line-of-sight ray starts here.

## Seconds the player's last target is remembered after the last hit.
@export var memory_time: float = 5.0
## Seconds between two assists.
@export var cooldown: float = 6.0
## No assist shot farther than this.
@export var max_range: float = 14.0
## Aim at this height above the enemy's feet (its chest).
@export var target_height: float = 0.8
## Walls that block the shot (same as ThreatSense: world).
@export_flags_3d_physics var blocking_mask: int = 1

## The enemy the player is fighting, or null.
var target: Node3D
var _target_health: HealthComponent
var _memory_left: float = 0.0
var _cooldown_left: float = 0.0


func _ready() -> void:
	Events.hit_landed.connect(_on_hit_landed)


func _physics_process(delta: float) -> void:
	_cooldown_left = maxf(0.0, _cooldown_left - delta)
	if target == null:
		return
	_memory_left -= delta
	if _memory_left <= 0.0 or not is_instance_valid(target) \
			or (_target_health and _target_health.is_dead()):
		_forget()


func is_ready() -> bool:
	return _cooldown_left <= 0.0


## Starts the cooldown (the Assist state calls it when it shoots).
func start_cooldown() -> void:
	_cooldown_left = cooldown


## The target if the Helper can shoot it now: cooldown over, in range, nothing in between.
func shootable_target() -> Node3D:
	if target == null or not is_ready():
		return null
	var aim := aim_point()
	if global_position.distance_to(aim) > max_range:
		return null
	var query := PhysicsRayQueryParameters3D.create(global_position, aim, blocking_mask)
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return null
	return target


## Where to shoot at on the target (its chest).
func aim_point() -> Vector3:
	return target.global_position + Vector3.UP * target_height


func _forget() -> void:
	target = null
	_target_health = null


## Only hits from the player on an enemy count; the enemy root is the hurtbox's
## ancestor in the "enemy" group.
func _on_hit_landed(hitbox: Hitbox, hurtbox: Hurtbox, killed: bool) -> void:
	if killed or _ancestor_in_group(hitbox, &"player") == null:
		return
	var enemy := _ancestor_in_group(hurtbox, &"enemy")
	if enemy == null:
		return
	target = enemy
	_target_health = hurtbox.health
	_memory_left = memory_time


static func _ancestor_in_group(node: Node, group: StringName) -> Node3D:
	var current := node.get_parent()
	while current:
		if current.is_in_group(group):
			return current as Node3D
		current = current.get_parent()
	return null
