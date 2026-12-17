class_name ObjectiveBeam
extends Node3D
## A tall column of light over the current goal (1.8, x 17 Dec 2026). Listens to
## Events.objective_changed (ObjectiveTracker, 6.3) and jumps to the new target; hidden when
## there is no goal. The column is an unshaded additive mesh, so the ASCII pass reads it as a
## bright stripe from far away; a small light at its foot marks the ground. Pulses slowly.

@export var pulse_speed := 1.6
## How far the pulse dims the column (0 = steady).
@export_range(0.0, 1.0) var pulse_amount := 0.35

@onready var _column: MeshInstance3D = %Column
@onready var _foot: OmniLight3D = %Foot

var target: Node3D
var _time := 0.0
var _column_alpha := 1.0
var _foot_energy := 1.0


func _ready() -> void:
	visible = false
	var material := _column.get_active_material(0) as StandardMaterial3D
	if material:
		_column_alpha = material.albedo_color.a
	_foot_energy = _foot.light_energy
	_foot.shadow_enabled = false
	Events.objective_changed.connect(_on_objective_changed)


func _process(delta: float) -> void:
	if not visible:
		return
	if is_instance_valid(target):
		global_position = target.global_position
	_time += delta
	var level := 1.0 - pulse_amount * (0.5 + 0.5 * sin(_time * pulse_speed * TAU))
	var material := _column.get_active_material(0) as StandardMaterial3D
	if material:
		material.albedo_color.a = _column_alpha * level
	_foot.light_energy = _foot_energy * level


func _on_objective_changed(_id: StringName, _text: String, goal: Node3D) -> void:
	target = goal
	visible = is_instance_valid(goal)
	if visible:
		global_position = goal.global_position
		_time = 0.0
