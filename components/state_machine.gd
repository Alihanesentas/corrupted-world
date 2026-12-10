class_name StateMachine
extends Node
## Flat finite state machine shared by the player and every AI. Its State
## children are the states; exactly one is active. It forwards frame, physics
## and input calls to the active state and switches when that state asks.
## It remembers the previous state so short states (Hit) can go back.

## For the debug label (3.8), animation and the boss learning player habits.
signal state_changed(from: StringName, to: StringName)

## State to enter on start. If empty, the first State child is used.
@export var initial_state: State
## Character the states control. If empty, the machine's parent is used.
@export var actor: Node

var current: State
var previous_state: StringName = &""
var _states: Dictionary[StringName, State] = {}


func _ready() -> void:
	if actor == null:
		actor = get_parent()
	for child in get_children():
		if child is State:
			var state := child as State
			state.actor = actor
			state.machine = self
			state.transition_requested.connect(_on_transition_requested.bind(state))
			_states[state.name] = state
	if initial_state == null and not _states.is_empty():
		initial_state = _states.values()[0]
	# Deferred: children are ready before the actor, so wait one step for it.
	_start.call_deferred()


func _start() -> void:
	if initial_state == null:
		push_error("StateMachine on %s has no State children" % actor.name)
		return
	current = initial_state
	current.enter(&"", {})
	state_changed.emit(&"", current.name)


func _process(delta: float) -> void:
	if current:
		current.update(delta)


func _physics_process(delta: float) -> void:
	if current:
		current.physics_update(delta)


func _unhandled_input(event: InputEvent) -> void:
	if current:
		current.handle_input(event)


func get_current_name() -> StringName:
	return current.name if current else &""


func has_state(state_name: StringName) -> bool:
	return _states.has(state_name)


## Switches to the named state. Re-entering the active state is allowed
## (exit then enter again), e.g. a fresh Attack.
func transition_to(to: StringName, data: Dictionary = {}) -> void:
	if not _states.has(to):
		push_error("StateMachine on %s: no state named %s" % [actor.name, to])
		return
	var from: StringName = get_current_name()
	if current:
		current.exit()
	previous_state = from
	current = _states[to]
	current.enter(from, data)
	state_changed.emit(from, to)


func _on_transition_requested(to: StringName, data: Dictionary, sender: State) -> void:
	# A late timer in an old state must not switch the machine.
	if sender != current:
		return
	transition_to(to, data)
