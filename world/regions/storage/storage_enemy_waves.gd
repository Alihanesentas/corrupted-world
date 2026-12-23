class_name StorageEnemyWaves
extends Node
## Storage's quest enemies (y, 23 Dec 2026). The room starts with none of them. When the expert
## sends the player for the shards (Events.shard_collected with count 0), a small Worm swarm
## appears on each swarm spot along the routes. When the exercise is solved
## (Events.expert_finished), a bigger swarm appears on the same spots and the fake XP traps
## are armed: each wakes a Trojan when the player comes close.
## A loaded save puts the expert back without expert_finished: once the save is in
## (Events.save_committed) a finished expert brings the second wave and the traps. Dying does
## not reload the scene, so nothing comes twice.

## Whose expert this follows.
@export var region_id: StringName = &"storage"
## Where the swarms appear (one swarm per spot and wave).
@export var swarm_spots: Array[Node3D] = []
## The fake XP traps; hidden and switched off until the exercise is solved.
@export var traps: Array[Node3D] = []
@export var worm_scene: PackedScene
## Worms per swarm when the quest starts and after the exercise.
@export var first_wave_size: int = 3
@export var second_wave_size: int = 4
## Distance of each Worm from its spot (they stand on a small circle around it).
@export var spawn_radius: float = 1.2

## Every swarm made so far (read by tests).
var swarms: Array[WormSwarm] = []
var first_wave_done: bool = false
var second_wave_done: bool = false

var _expert: Node


func _ready() -> void:
	for trap in traps:
		_set_trap_armed(trap, false)
	Events.shard_collected.connect(_on_shard_collected)
	Events.expert_finished.connect(_on_expert_finished)
	Events.save_committed.connect(_on_save_committed)
	_find_expert.call_deferred()


## The quest has started: a first_wave_size swarm on every spot. Once per scene.
func start_first_wave() -> void:
	if first_wave_done:
		return
	first_wave_done = true
	_spawn_wave(first_wave_size, 1)


## The exercise is solved: a second_wave_size swarm on every spot and the traps armed.
func start_second_wave() -> void:
	if second_wave_done:
		return
	second_wave_done = true
	_spawn_wave(second_wave_size, 2)
	for trap in traps:
		_set_trap_armed(trap, true)


func _spawn_wave(size: int, wave: int) -> void:
	if worm_scene == null:
		return
	for s in swarm_spots.size():
		var spot := swarm_spots[s]
		var letter := String.chr(65 + s)  # A, B, ...
		var swarm := WormSwarm.new()
		swarm.name = "StorageSwarm%s%d" % [letter, wave]
		spot.get_parent().add_child(swarm)
		swarm.global_position = spot.global_position
		for i in size:
			var worm := worm_scene.instantiate() as Node3D
			worm.name = "StorageWorm%s%d_%d" % [letter, wave, i + 1]
			# Local to the swarm, so the Worm is in place when it joins in _ready.
			worm.position = Vector3(spawn_radius, 0, 0).rotated(Vector3.UP, TAU * i / size)
			swarm.add_child(worm)
		swarms.append(swarm)


## Hidden and frozen (also out of physics, so its sense cannot fire) or shown and live.
func _set_trap_armed(trap: Node3D, armed: bool) -> void:
	trap.visible = armed
	trap.process_mode = Node.PROCESS_MODE_INHERIT if armed else Node.PROCESS_MODE_DISABLED


func _find_expert() -> void:
	for e in get_tree().get_nodes_in_group(&"expert"):
		if e.get(&"region_id") == region_id:
			_expert = e
			return


func _on_shard_collected(id: StringName, count: int, _total: int, _line: String) -> void:
	if id == region_id and count == 0:
		start_first_wave()


func _on_expert_finished(id: StringName) -> void:
	if id == region_id:
		start_second_wave()


func _on_save_committed(_text: String) -> void:
	if _expert and bool(_expert.get(&"is_done")):
		start_second_wave()
