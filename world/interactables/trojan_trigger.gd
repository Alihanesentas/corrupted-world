class_name TrojanTrigger
extends Node
## The recycle bin's fake file (7.1): it looks like a deleted file, but when the player comes
## close it bursts open (the file vanishes) and wakes the Trojan hidden in its corner; it never
## counts and needs no key. Until the Trojan enemy exists (5.6) this only sends `triggered`
## with the spawn point; the enemy spawner will listen to it. Once.

## The player came close: the Trojan should appear at `at`.
signal triggered(at: Vector3)

## The bait: a DataShard with no lock (it never counts on the door), or any look-alike
## such as Storage's fake XP crystal.
@export var fake_file: Node3D
## Area3D around the fake file that feels the player (mask: player layer only). Its radius is
## larger than the file's [E] reach, so it opens before the prompt could be used.
@export var sense: Area3D
## Where the Trojan appears (the TrojanSpawn spot).
@export var spawn_point: Node3D

var _triggered: bool = false


func _ready() -> void:
	sense.body_entered.connect(_on_body_entered)


func is_triggered() -> bool:
	return _triggered


## Opens the fake file and wakes the Trojan, once.
func trigger() -> void:
	if _triggered:
		return
	_triggered = true
	fake_file.visible = false
	if fake_file is DataShard:
		(fake_file as DataShard).interactable.enabled = false
	sense.set_deferred(&"monitoring", false)
	triggered.emit(spawn_point.global_position)


func _on_body_entered(_body: Node3D) -> void:
	trigger()
