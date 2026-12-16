class_name EnemySounds
extends Node
## Enemy voices (5.9), a helper of the Sfx autoload. Every enemy (group "enemy") is hooked
## once when it enters the tree, no enemy scene is edited: a quiet idle loop rides on it
## (a 3D player added at runtime), and its own signals call one-shots at its position:
## Perception.target_spotted -> alert, StateMachine into Attack -> bite, into Hit -> hurt,
## HealthComponent.died -> death (and the idle stops). Sounds are named <kind>_<what>,
## kind from the enemy's class (Bug -> bug, Worm -> worm); unknown kinds use `fallback`.

@export var fallback: String = "bug"
## Idle loop per kind.
@export var idle_loops: Dictionary = {"bug": "bug_chitter", "worm": "worm_hiss"}
@export var idle_db: float = -16.0
@export var idle_unit_size: float = 2.5
@export var idle_max_distance: float = 16.0
@export var alert_db: float = -4.0
@export var bite_db: float = -6.0
@export var hurt_db: float = -6.0
@export var death_db: float = -3.0

var _sfx: Node


func _ready() -> void:
	_sfx = get_parent()
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node.is_in_group(&"enemy") and node is Node3D:
		if node.is_node_ready():
			_hook(node)
		else:
			node.ready.connect(_hook.bind(node), CONNECT_ONE_SHOT)


## "bug", "worm"... from the enemy's class name, or the fallback.
func kind_of(enemy: Node) -> String:
	var script: Script = enemy.get_script()
	var kind := script.get_global_name().to_lower() if script else ""
	return kind if _sfx.variants(StringName(kind + "_death")).size() > 0 else fallback


func _hook(enemy: Node3D) -> void:
	if enemy.has_meta(&"enemy_sounds"):
		return
	enemy.set_meta(&"enemy_sounds", true)
	var kind := kind_of(enemy)
	var idle := _add_idle(enemy, kind)
	var eyes := enemy.get_node_or_null(^"Perception")
	if eyes and eyes.has_signal(&"target_spotted"):
		eyes.connect(&"target_spotted", func(_t: Node3D) -> void: _say(enemy, kind, "alert", alert_db))
	var machine := enemy.get_node_or_null(^"StateMachine") as StateMachine
	if machine:
		machine.state_changed.connect(_on_state_changed.bind(enemy, kind))
	var health := enemy.get_node_or_null(^"HealthComponent") as HealthComponent
	if health:
		health.died.connect(_on_died.bind(enemy, kind, idle))


func _on_state_changed(_from: StringName, to: StringName, enemy: Node3D, kind: String) -> void:
	if to == &"Attack":
		_say(enemy, kind, "bite", bite_db)
	elif to == &"Hit":
		_say(enemy, kind, "hurt", hurt_db)


func _on_died(enemy: Node3D, kind: String, idle: AudioStreamPlayer3D) -> void:
	_say(enemy, kind, "death", death_db)
	if idle:
		idle.stop()


func _say(enemy: Node3D, kind: String, what: String, db: float) -> void:
	if is_instance_valid(enemy):
		_sfx.play(StringName(kind + "_" + what), enemy.global_position, db)


## The idle loop, as a quiet 3D player on the enemy, started at a random point so a group
## does not chitter in step. null when the kind has none.
func _add_idle(enemy: Node3D, kind: String) -> AudioStreamPlayer3D:
	var sound: String = idle_loops.get(kind, "")
	var list: Array = _sfx.variants(StringName(sound)) if sound != "" else []
	if list.is_empty():
		return null
	var stream: AudioStream = list[0]
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	var idle := AudioStreamPlayer3D.new()
	idle.name = "IdleVoice"
	idle.stream = stream
	idle.bus = _sfx.bus
	idle.volume_db = idle_db
	idle.unit_size = idle_unit_size
	idle.max_distance = idle_max_distance
	idle.position.y = 0.5
	enemy.add_child(idle)
	if DisplayServer.get_name() != "headless":
		idle.play(randf() * stream.get_length())
	return idle
