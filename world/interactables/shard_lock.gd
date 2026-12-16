class_name ShardLock
extends Node
## A door lock that counts data shards (7.1: the quarantine shortcut door). Locked, the door's
## prompt reads "[E] Locked 1/3" and the key does nothing; with every shard in, it reads
## "[E] Open" and the key opens the SlidingBarrier, which then stays open both ways.
## The count lives here, on the door's node: dying and respawning do not touch it.
## Put it under the door, beside its Interactable and SlidingBarrier.

## The count changed.
signal shards_changed(collected: int, required: int)
## The last shard came in: the door can be opened.
signal unlocked

## The door's Interactable.
@export var interactable: Interactable
## What the key opens once unlocked.
@export var barrier: SlidingBarrier
## Shards needed to unlock.
@export_range(1, 10, 1) var required_shards: int = 3
## Prompt while locked: collected and required shards.
@export var locked_text: String = "Locked %d/%d"
## Prompt once unlocked.
@export var open_text: String = "Open"

@export_group("Debug")
## Shards counted from the start.
@export_range(0, 10, 1) var start_shards: int = 0

var collected: int = 0


func _ready() -> void:
	interactable.interacted.connect(_on_interacted)
	collected = clampi(start_shards, 0, required_shards)
	_update_prompt()


func is_unlocked() -> bool:
	return collected >= required_shards


## Counts one shard; does nothing once unlocked.
func add_shard() -> void:
	if is_unlocked():
		return
	collected += 1
	_update_prompt()
	shards_changed.emit(collected, required_shards)
	if is_unlocked():
		unlocked.emit()


func _on_interacted(_actor: Node3D) -> void:
	if not is_unlocked():
		return
	interactable.enabled = false
	if barrier:
		barrier.open()


func _update_prompt() -> void:
	interactable.action_text = open_text if is_unlocked() else locked_text % [collected, required_shards]
	# A prompt on screen keeps its old text: turning the Interactable off and on redraws it.
	if interactable.is_focused():
		interactable.enabled = false
		interactable.enabled = true
