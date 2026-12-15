class_name PlayerTakedown
extends Node
## Takedowns on the player's side (4.14). Keeps the staggered enemies it hears
## of (TakedownTarget windows on Events), shows the prompt for the closest one
## in reach, and on interact starts the Takedown state with a takedown picked
## here. The state asks this node to play each move (the animator listens).

## A move of the running takedown starts: PlayerAnimator plays its clip.
signal beat_started(beat: TakedownBeat)

@export var player: Player
@export var state_machine: StateMachine
@export var takedowns: Array[TakedownData] = []
## Metres from the enemy within which the prompt shows.
@export var reach: float = 3.0
## States a takedown may start from (not mid-air, not dead).
@export var start_states: Array[StringName] = [&"Idle", &"Move", &"Attack", &"Dodge"]

var _open: Array[TakedownTarget] = []
var _prompted: TakedownTarget = null
var _last_pick: int = -1


func _ready() -> void:
	Events.takedown_window_opened.connect(_on_window_opened)
	Events.takedown_window_closed.connect(_on_window_closed)


func _physics_process(_delta: float) -> void:
	var best := closest_target()
	if best != _prompted:
		_prompted = best
		Events.takedown_prompt.emit(best, best.time_left() if best else 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact") and _prompted != null and start(_prompted):
		get_viewport().set_input_as_handled()  # E here is not also a terminal's E


## The open window closest to the player and in reach, or null. null too when
## the player is busy (mid-air, dead, already in a takedown).
func closest_target() -> TakedownTarget:
	if not start_states.has(state_machine.get_current_name()):
		return null
	var best: TakedownTarget = null
	var best_distance := reach
	for target in _open:
		if not is_instance_valid(target) or not target.is_open():
			continue
		var distance := _flat_distance(target.global_position)
		if distance <= best_distance:
			best = target
			best_distance = distance
	return best


## Locks the target and runs the Takedown state. false = it cannot start now.
func start(target: TakedownTarget) -> bool:
	if takedowns.is_empty() or not start_states.has(state_machine.get_current_name()):
		return false
	if not target.begin():
		return false
	state_machine.transition_to(&"Takedown", {"target": target, "takedown": pick()})
	return true


## A random takedown, never the same one twice in a row.
func pick() -> TakedownData:
	var index := randi() % takedowns.size()
	if takedowns.size() > 1 and index == _last_pick:
		index = (index + 1) % takedowns.size()
	_last_pick = index
	return takedowns[index]


## Called by the Takedown state at the start of every move.
func play_beat(beat: TakedownBeat) -> void:
	beat_started.emit(beat)


func _on_window_opened(target: TakedownTarget, _real_seconds: float) -> void:
	if not _open.has(target):
		_open.append(target)


func _on_window_closed(target: TakedownTarget) -> void:
	_open.erase(target)


func _flat_distance(point: Vector3) -> float:
	var offset := point - player.global_position
	offset.y = 0.0
	return offset.length()
