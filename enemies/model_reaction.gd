class_name ModelReaction
extends Node
## Hit and death motion made in code, for an enemy whose model has no such clips
## (the Worm). Listens to the StateMachine like EnemyAnimator does:
##   Hit  -> the model squashes flat and springs back.
##   Dead -> the model tips over onto its side.
## It only touches the model's scale and rotation; the Hit state's shake moves its
## position and the Dead state shrinks it away afterwards.

@export var state_machine: StateMachine
@export var model: Node3D
@export var hit_state: StringName = &"Hit"
@export var dead_state: StringName = &"Dead"

@export_group("Squash")
## How much flatter (and wider) the model gets on a hit: 0.25 = 25 %.
@export_range(0.0, 0.9) var squash_amount: float = 0.25
## Seconds for the whole squash and spring back.
@export var squash_time: float = 0.2

@export_group("Topple")
## How far it tips over onto its side, in degrees.
@export var topple_angle_deg: float = 90.0
## Seconds the fall takes. Keep it below the enemy's remove_delay - shrink_time.
@export var topple_time: float = 0.4

var _base_scale: Vector3
var _base_rotation: Quaternion
var _tween: Tween


func _ready() -> void:
	_base_scale = model.scale
	_base_rotation = model.quaternion
	state_machine.state_changed.connect(_on_state_changed)


func _on_state_changed(_from: StringName, to: StringName) -> void:
	if to == hit_state:
		_squash()
	elif to == dead_state:
		_topple()


## Flat and wide quickly, then back to normal a little slower.
func _squash() -> void:
	_restart()
	var flat := _base_scale * Vector3(1.0 + squash_amount, 1.0 - squash_amount, 1.0 + squash_amount)
	_tween.tween_property(model, "scale", flat, squash_time * 0.35)
	_tween.tween_property(model, "scale", _base_scale, squash_time * 0.65) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Rolls around its own forward axis, speeding up like a real fall.
func _topple() -> void:
	_restart()
	model.scale = _base_scale  # a squash cut short must not stay
	_tween.tween_method(_set_roll, 0.0, deg_to_rad(topple_angle_deg), topple_time) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## Rotation only (quaternion), so a scale tween on the same model is not undone.
func _set_roll(angle: float) -> void:
	model.quaternion = _base_rotation * Quaternion(Vector3.BACK, angle)


func _restart() -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
