extends Node3D
## Show the real room's ambush state without changing the encounter.

@onready var spawner: Node3D = $World/Navigation/RecycleBin/Interactions/TrojanSpawner
@onready var label: Label = $Info/State


func _ready() -> void:
	spawner.child_entered_tree.connect(_watch)


func _watch(child: Node) -> void:
	if child is Trojan:
		child.ready.connect(_bind_enemy.bind(child), CONNECT_ONE_SHOT)


func _bind_enemy(enemy: Trojan) -> void:
	enemy.state_machine.state_changed.connect(_show_state)


func _show_state(_from: StringName, to: StringName) -> void:
	label.text = "Trojan   %s" % to
