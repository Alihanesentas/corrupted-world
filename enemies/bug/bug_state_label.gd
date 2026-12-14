class_name BugStateLabel
extends Label
## Debug line for test scenes: each Bug's state, HP and suspicion, like the walk test's info
## label. Updated only when a Bug's signals fire. The head label of 3.8 replaces it later.

@export var bugs: Array[Bug] = []

var _lines: Dictionary[Bug, String] = {}


func _ready() -> void:
	for bug in bugs:
		_watch.call_deferred(bug)


func _watch(bug: Bug) -> void:
	var refresh := _refresh.bind(bug)
	bug.state_machine.state_changed.connect(func(_from: StringName, _to: StringName) -> void: refresh.call())
	bug.health.damaged.connect(func(_hp: int, _max: int) -> void: refresh.call())
	bug.perception.suspicion_changed.connect(func(_v: float) -> void: refresh.call())
	bug.tree_exiting.connect(func() -> void:
		_lines[bug] = "%s: removed" % bug.name
		_show())
	refresh.call()


func _refresh(bug: Bug) -> void:
	var sm := bug.state_machine
	_lines[bug] = "%s: %s (from %s)   HP %d/%d   suspicion %.2f" % [bug.name, sm.get_current_name(),
		String(sm.previous_state) if sm.previous_state != &"" else "-", bug.health.current_hp, bug.health.max_hp,
		bug.perception.suspicion]
	_show()


func _show() -> void:
	text = "\n".join(_lines.values())
