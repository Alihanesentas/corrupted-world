class_name HitImpulse
extends Area3D
## Lets a loose physics prop (a RigidBody3D parent) be knocked around by attacks
## (4.7/4.8, decided 19 Dec 2026 by x): when an active Hitbox switches on inside
## this area, the prop gets a push away from the hitbox, plus a little lift.
## Works like a Hurtbox but has no health and sends no hit_landed, so a crate
## gives no hitstop, shake or XP; it only moves.
## Both teams' hits count (a Bug's bite also shoves the crate). The arc check is
## the same one-sided test Hurtbox uses (Hitbox.reaches).
## Layer: none. Mask: player_hitbox (5) + enemy_hitbox (6).

## Impulse per point of the hitbox's knockback, in N·s. A 4 kg crate hit by a
## knockback-4 blade (12 N·s) hops off at 3 m/s; a 20 kg block only shifts.
@export var impulse_per_knockback: float = 3.0
## Part of the push that goes up, so light props hop instead of only sliding.
@export_range(0.0, 1.0) var lift: float = 0.45
## A small random spin, so crates tumble instead of sliding like a puck.
@export var spin: float = 0.4

@onready var _body: RigidBody3D = get_parent() as RigidBody3D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 16 | 32
	monitorable = false
	area_entered.connect(_on_area_entered)


func _on_area_entered(area: Area3D) -> void:
	var hitbox := area as Hitbox
	if hitbox == null or _body == null or not hitbox.reaches(_body.global_position):
		return
	push_from(hitbox.global_position, hitbox.knockback * impulse_per_knockback)


## Pushes the prop away from `origin` (world space) with `impulse` N·s.
func push_from(origin: Vector3, impulse: float) -> void:
	if _body == null or impulse <= 0.0:
		return
	var away := _body.global_position - origin
	away.y = 0.0
	if away.length_squared() < 0.0001:
		away = Vector3.FORWARD
	var direction := (away.normalized() + Vector3.UP * lift).normalized()
	_body.sleeping = false
	_body.apply_central_impulse(direction * impulse)
	_body.apply_torque_impulse(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * spin * impulse * 0.1)
