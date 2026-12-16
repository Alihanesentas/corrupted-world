class_name EngagedEnemies
extends Node
## Counts the living enemies that have noticed the player and are fighting (x, 17 Dec 2026:
## the music follows how many are on you, not how many are around). Event driven: every
## enemy (group "enemy") is hooked once when it enters the tree; after that only its own
## signals move the count: Perception.target_spotted / target_lost, StateMachine changes
## into or out of a fighting state (an alarm can start a chase without the eyes), death
## and leaving the tree. No per-frame walks over the scene.

signal count_changed(count: int)

## Enemy states that count as fighting the player (Bug and Worm state names).
@export var fighting_states: Array[StringName] = [
	&"Chase", &"Attack", &"Hit", &"Alerted", &"Surround", &"Retreat",
]

var count: int = 0
## enemy -> [noticed by its eyes, in a fighting state]
var _status: Dictionary = {}


func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)
	for node in get_tree().get_nodes_in_group(&"enemy"):  # enemies already there (once)
		_hook(node)


## Forget everything (a new run).
func reset() -> void:
	_status.clear()
	_recount()


func _on_node_added(node: Node) -> void:
	if node.is_in_group(&"enemy"):
		if node.is_node_ready():
			_hook(node)
		else:
			node.ready.connect(_hook.bind(node), CONNECT_ONE_SHOT)


func _hook(enemy: Node) -> void:
	if _status.has(enemy) or not is_instance_valid(enemy):
		return
	_status[enemy] = [false, false]
	var eyes := enemy.get_node_or_null(^"Perception")
	if eyes and eyes.has_signal(&"target_spotted"):
		eyes.connect(&"target_spotted", func(_t: Node3D) -> void: _mark(enemy, 0, true))
		eyes.connect(&"target_lost", func(_p: Vector3) -> void: _mark(enemy, 0, false))
	var machine := enemy.get_node_or_null(^"StateMachine") as StateMachine
	if machine:
		machine.state_changed.connect(_on_state_changed.bind(enemy))
	var health := enemy.get_node_or_null(^"HealthComponent") as HealthComponent
	if health:
		health.died.connect(_forget.bind(enemy))
	enemy.tree_exiting.connect(_forget.bind(enemy), CONNECT_ONE_SHOT)


func _on_state_changed(_from: StringName, to: StringName, enemy: Node) -> void:
	_mark(enemy, 1, fighting_states.has(to))


func _mark(enemy: Node, which: int, on: bool) -> void:
	if not _status.has(enemy):
		return
	_status[enemy][which] = on
	_recount()


func _forget(enemy: Node) -> void:
	if _status.erase(enemy):
		_recount()


func _recount() -> void:
	var n := 0
	for status: Array in _status.values():
		if status[0] or status[1]:
			n += 1
	if n != count:
		count = n
		count_changed.emit(count)
