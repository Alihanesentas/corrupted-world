extends State
## Test-only state that records what the machine calls on it.

var entered_from: StringName = &"-"
var entered_data: Dictionary = {}
var enter_count: int = 0
var exit_count: int = 0
var update_count: int = 0
var physics_count: int = 0


func enter(previous: StringName, data: Dictionary) -> void:
	entered_from = previous
	entered_data = data
	enter_count += 1


func exit() -> void:
	exit_count += 1


func update(_delta: float) -> void:
	update_count += 1


func physics_update(_delta: float) -> void:
	physics_count += 1
