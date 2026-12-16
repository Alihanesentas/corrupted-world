class_name DataShard
extends Node3D
## A data shard the player takes with [E] (7.1, stand-in until the 7.6 pickups): it vanishes
## and counts on its ShardLock. A taken shard stays taken; dying does not bring it back.

## The shard was taken.
signal taken

## The lock it counts on. Empty: it only vanishes.
@export var lock: ShardLock
@export var interactable: Interactable
## Prompt verb: "[E] Take".
@export var action_text: String = "Take"

var _taken: bool = false


func _ready() -> void:
	interactable.action_text = action_text
	interactable.one_shot = true
	interactable.interacted.connect(_on_interacted)


func is_taken() -> bool:
	return _taken


func _on_interacted(_actor: Node3D) -> void:
	if _taken:
		return
	_taken = true
	visible = false
	if lock:
		lock.add_shard()
	taken.emit()
