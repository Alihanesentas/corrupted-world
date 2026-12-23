class_name MemoryBugGate
extends Node
## Keeps Memory's patrol Bugs asleep until the expert's terminal talk ends (y, 23 Dec 2026).
## Order: empty room -> the expert's shard quest brings its own Bug per shard -> exercise
## solved (Events.expert_finished) -> the hint talk about the terminal ends
## (Events.dialogue_finished) -> every patrol Bug wakes on its own spot.
## A loaded save wakes them when the expert is already done or the region is repaired;
## a scene with no expert (region tests) wakes them right away.

const Dormant := preload("res://world/regions/recycle_bin/recycle_enemies.gd")

## Holds the patrol Bugs (and their patrol points); hidden and frozen as one group.
@export var enemies: Node3D
## The expert this gate waits for.
@export var region_id: StringName = &"memory"
## The expert's dialogue id (hint.tres), whose end wakes the Bugs.
@export var npc_id: StringName = &"memory_expert"

## True once the Bugs are awake (read by tests).
var awake: bool = false

var _dormant := Dormant.new()
var _expert: Node
## Set by expert_finished: the next talk with the expert is the terminal hint.
var _hint_pending: bool = false


func _ready() -> void:
	# Bugs are earlier siblings, so their senses are ready and can be switched off.
	if enemies:
		_dormant.hold(enemies)
	Events.expert_finished.connect(_on_expert_finished)
	Events.dialogue_finished.connect(_on_dialogue_finished)
	Events.region_repaired.connect(_on_region_repaired)
	Events.save_committed.connect(_on_save_committed)
	_find_expert.call_deferred()


## Shows the patrol Bugs where they stand and lets them move. Safe to call twice.
func wake() -> void:
	if awake:
		return
	awake = true
	_hint_pending = false
	_dormant.release()


func _find_expert() -> void:
	for e in get_tree().get_nodes_in_group(&"expert"):
		if e.get(&"region_id") == region_id:
			_expert = e
			break
	if _expert == null or RegionState.is_repaired(region_id):
		wake()


func _on_expert_finished(id: StringName) -> void:
	if id != region_id or awake:
		return
	# No hint talk to wait for: the panel close is the end of the scene.
	if _expert and _expert.get(&"hint") == null:
		wake()
	else:
		_hint_pending = true


func _on_dialogue_finished(id: StringName) -> void:
	if _hint_pending and id == npc_id:
		wake()


func _on_region_repaired(id: StringName) -> void:
	if id == region_id:
		wake()


## A restored save puts the expert back without expert_finished; the commit message follows.
func _on_save_committed(_text: String) -> void:
	if not _hint_pending and _expert and bool(_expert.get(&"is_done")):
		wake()
