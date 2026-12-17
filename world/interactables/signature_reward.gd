class_name SignatureReward
extends Node
## The recycle bin's reward (7.1). The room door is a ShardLock door: the three deleted files
## count on its lock, and with all of them in the player opens it with [E]. When that door
## starts opening, the files have combined into the antivirus signature: every SlidingBarrier
## in barrier_group opens too (the wall piece on the south corridor's side, in another scene)
## and `signature_acquired` goes out, once. Integrity +1 listens to it (7.2); what the signature
## does in the boss fight is 9.3's. The flag stays: dying does not clear it.

## The player now holds the antivirus signature.
signal signature_acquired

## The room door's barrier (opened by its ShardLock).
@export var door: SlidingBarrier
## Group of the other exit barriers this opens (they sit in different region scenes).
@export var barrier_group: StringName = &"recycle_bin_exit"

var _acquired: bool = false


func _ready() -> void:
	door.opening.connect(_on_door_opening)


func has_signature() -> bool:
	return _acquired


func _on_door_opening() -> void:
	if _acquired:
		return
	_acquired = true
	if not barrier_group.is_empty():
		get_tree().call_group(barrier_group, &"open")
	signature_acquired.emit()
