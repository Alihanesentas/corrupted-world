class_name State
extends Node
## Base class for one state (Patrol, Chase, Attack...). Lives as a child of a
## StateMachine. A state decides its own exits: it calls request() and the
## machine does the switch. Only the active state gets update calls.

## Emitted by request(). The machine listens; requests from inactive states
## are ignored.
signal transition_requested(to: StringName, data: Dictionary)

## The character this state controls (player, Bug...). Set by the machine.
var actor: Node
## Set by the machine, used for previous_state().
var machine: StateMachine


## Called when the state becomes active. previous is the old state's name
## (empty on start); data is what the old state passed to request().
func enter(_previous: StringName, _data: Dictionary) -> void:
	pass


## Called right before another state becomes active. Clean up timers here.
func exit() -> void:
	pass


func update(_delta: float) -> void:
	pass


func physics_update(_delta: float) -> void:
	pass


func handle_input(_event: InputEvent) -> void:
	pass


## Ask the machine to switch to the state named `to` (the child node's name).
func request(to: StringName, data: Dictionary = {}) -> void:
	transition_requested.emit(to, data)


## Name of the state that was active before this one, e.g. to return after Hit.
func previous_state() -> StringName:
	return machine.previous_state if machine else &""
