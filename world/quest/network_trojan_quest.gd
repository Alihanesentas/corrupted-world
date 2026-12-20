extends RefCounted
## Only the four ambushes in this room can advance the data repair.

signal changed

const TRAPS := [^"TrojanNW", ^"TrojanNE", ^"TrojanSE", ^"NetworkTrojanTrap"]
var count: int = 0
var _started: bool = false


func start(room: Node3D) -> void:
	if _started:
		return
	_started = true
	for path in TRAPS:
		var trap := room.get_node(path) as Node3D
		trap.child_entered_tree.connect(_watch_enemy)
		trap.process_mode = Node.PROCESS_MODE_INHERIT
		trap.show()


func _watch_enemy(child: Node) -> void:
	if child is Trojan:
		child.get_parent().child_entered_tree.disconnect(_watch_enemy)
		# The spawner adds the enemy before its onready fields are initialized.
		var health := child.get_node(^"HealthComponent") as HealthComponent
		health.died.connect(_on_killed, CONNECT_ONE_SHOT)


func _on_killed() -> void:
	count += 1
	changed.emit()
