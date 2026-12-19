class_name CircuitLock
extends Node
## A lever that only moves once its circuit is built (12.4, x 19 Dec 2026: the Storage vault
## asks for a half adder the player wires up from empty gates). The WallSwitch hands its press
## here while wants_circuit(); the circuit panel opens, and once the test passes and the panel
## closes, the lever pulls and the barrier opens. Solved stays solved for the run.

## The circuit passed its test.
signal solved

## What the player builds, in order (BuildPuzzles, or fixed CircuitPuzzles).
@export var puzzles: Array[CircuitPuzzle] = []
## The lever this lock holds shut.
@export var switch: WallSwitch
## The panel the circuit opens on.
@export var panel: RepairPanel
## The lever's prompt while the circuit is not built: "[E] Wire the lock".
@export var action_text: String = "Wire the lock"

var is_solved: bool = false


func _ready() -> void:
	if panel:
		panel.committed.connect(_on_committed)
		panel.closed.connect(_on_closed)
	if switch and switch.interactable and wants_circuit():
		switch.interactable.action_text = action_text


## True until the circuit passes: a press opens the panel instead of pulling.
func wants_circuit() -> bool:
	return not is_solved and not puzzles.is_empty() and panel != null


## Opens the circuit panel (what the lever's [E] does while locked; tests call it directly).
func open_lock() -> void:
	if not wants_circuit():
		return
	panel.open_circuit(puzzles)


func _on_committed() -> void:
	if is_solved:
		return
	is_solved = true
	if switch and switch.interactable:
		switch.interactable.action_text = switch.action_text
	solved.emit()


## The lever moves once the panel is out of the way, so the player sees the vault open.
func _on_closed() -> void:
	if is_solved and switch and not switch.is_pulled():
		switch.pull()
