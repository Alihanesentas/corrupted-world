class_name BodyLean
extends Node
## Tilts the model into turns like a rider: the faster the body turns while
## running, the more it leans toward the inside of the turn. Visual only.

@export var body: Player
## The visual node to tilt (its origin is at the feet, so it pivots there).
@export var model: Node3D
## Largest lean in degrees.
@export var max_lean_deg: float = 8.0
## Degrees of lean per rad/s of turning at full speed.
@export var lean_per_turn: float = 3.0
## Seconds the lean takes to follow (higher = softer).
@export var smoothing: float = 0.12

var _last_yaw: float = 0.0
var _lean: float = 0.0


func _ready() -> void:
	_last_yaw = body.rotation.y


func _physics_process(delta: float) -> void:
	var turn_rate := angle_difference(_last_yaw, body.rotation.y) / delta  # rad/s, + = left
	_last_yaw = body.rotation.y
	# No lean when standing or in the air, full lean at run speed.
	var speed := Vector2(body.velocity.x, body.velocity.z).length()
	var amount := clampf(speed / body.max_speed, 0.0, 1.0) if body.is_on_floor() else 0.0
	var target := clampf(turn_rate * lean_per_turn * amount, -max_lean_deg, max_lean_deg)
	_lean = lerpf(_lean, target, 1.0 - exp(-delta / smoothing))
	# Roll around the facing axis; negative z tips the top toward +X (the body's left).
	model.rotation.z = deg_to_rad(-_lean)


## Current lean in degrees, + = toward the body's left (for tests).
func lean_degrees() -> float:
	return _lean
