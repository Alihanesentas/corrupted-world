class_name WormStateLabel
extends Label
## Debug lines for the Worm test scene: each enemy's state, HP and suspicion (Worms and the
## Bug alike: both have state_machine, health and perception), then the swarm's mode and how
## many Worms are biting. Updated only when a signal fires, never every frame.

@export var enemies: Array[Node3D] = []
@export var swarm: WormSwarm

var _lines: Dictionary[Node3D, String] = {}


func _ready() -> void:
	for e in enemies:
		_watch.call_deferred(e)


func _watch(e: Node3D) -> void:
	var refresh := _refresh.bind(e)
	e.state_machine.state_changed.connect(func(_from: StringName, _to: StringName) -> void: refresh.call())
	e.health.damaged.connect(func(_hp: int, _max: int) -> void: refresh.call())
	e.health.healed.connect(func(_hp: int, _max: int) -> void: refresh.call())
	e.perception.suspicion_changed.connect(func(_v: float) -> void: refresh.call())
	e.tree_exiting.connect(func() -> void:
		_lines[e] = "%s: removed" % e.name
		update_text())
	refresh.call()


func _refresh(e: Node3D) -> void:
	var sm: StateMachine = e.state_machine
	_lines[e] = "%s: %s (from %s)   HP %d/%d   suspicion %.2f" % [e.name, sm.get_current_name(),
		String(sm.previous_state) if sm.previous_state != &"" else "-", e.health.current_hp, e.health.max_hp,
		e.perception.suspicion]
	update_text()


func update_text() -> void:
	var swarm_line := ""
	if swarm != null:
		var mode := "fighting" if swarm.is_fighting else ("searching" if swarm.is_searching else "wandering")
		swarm_line = "\nswarm: %s   biting %d/%d" % [mode, swarm.ring.attackers() if swarm.ring else 0, swarm.max_attackers]
	text = "\n".join(_lines.values()) + swarm_line
