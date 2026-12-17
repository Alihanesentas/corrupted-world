extends SceneTree
## Headless test for the ObjectiveTracker (6.3, x 17 Dec 2026) on the real world: the goal
## starts at Memory and points at its repair terminal; repairing out of order keeps the fixed
## order (Memory → Network → Storage); after all three the goal is the Core arena; the fight
## turns it into the Virus (the boss), a reset turns it back, the boss's death clears it; a
## GuideWaypoint wins over the terminal.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_objectives.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const EXPECTED_CHECKS := 14

## Loaded at run time: they name autoloads (Events, RegionState), which do not exist yet when
## this script is compiled (architecture.md, tests).
var failures := 0
var checks := 0
var events: Node
var tracker: Node
var sent: Array = []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	events = root.get_node("Events")
	root.get_node("RegionState").reset()
	events.objective_changed.connect(func(id: StringName, text: String, target: Node3D) -> void:
		sent.append([id, text, target]))
	var world: Node3D = load("res://world/world.tscn").instantiate()
	root.add_child(world)
	tracker = load("res://game/objective_tracker.gd").new()
	tracker.world = world
	root.add_child(tracker)
	await _frames(3)

	_check("one goal sent at the start", sent.size() == 1)
	_check("start: Repair MEMORY", _last_id() == &"memory" and _last_text() == "Repair MEMORY")
	_check("points at Memory's repair terminal", _is_terminal(_last_target(), &"memory"))

	events.region_repaired.emit(&"network")
	await _frames(2)
	_check("network first: still Memory (fixed order)", _last_id() == &"memory" and sent.size() == 1)

	events.region_repaired.emit(&"memory")
	await _frames(2)
	_check("memory + network done: Storage", _last_id() == &"storage" and _last_text() == "Repair STORAGE")
	_check("points at Storage's repair terminal", _is_terminal(_last_target(), &"storage"))

	events.region_repaired.emit(&"storage")
	await _frames(2)
	_check("all three: Enter the CORE", _last_id() == &"core" and _last_text() == "Enter the CORE")
	var arena: Node = _last_target()
	_check("points at the boss arena", arena != null and arena.get_script() == load("res://world/arena/boss_arena.gd"))

	arena.fight_started.emit()
	await _frames(1)
	_check("fight: Defeat the VIRUS", _last_id() == &"virus" and _last_text() == "Defeat the VIRUS")
	_check("points at the boss", _last_target() != null and _last_target() == arena.boss)

	arena.fight_reset.emit()
	await _frames(1)
	_check("player died, fight reset: back to the Core", _last_id() == &"core")

	events.boss_defeated.emit()
	await _frames(1)
	_check("boss down: no goal", _last_id() == &"" and _last_text() == "" and _last_target() == null)

	# A waypoint wins over the terminal.
	root.get_node("RegionState").reset()
	tracker.set("_won", false)
	var waypoint: Marker3D = load("res://npcs/helper/guide_waypoint.gd").new()
	waypoint.region_id = &"memory"
	world.add_child(waypoint)
	tracker.refresh()
	await _frames(1)
	_check("after a reset: Memory again", _last_id() == &"memory")
	_check("a GuideWaypoint wins over the terminal", _last_target() == waypoint)

	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


## The node is the body of the region's repair terminal (RepairTerminal is a child Node on it).
func _is_terminal(node: Node, region: StringName) -> bool:
	if node == null:
		return false
	var script: Script = load("res://world/interactables/repair_terminal.gd")
	for child in node.get_children():
		if child.get_script() == script and child.region_id == region:
			return true
	return false


func _last_id() -> StringName:
	return sent[-1][0] if not sent.is_empty() else &"?"


func _last_text() -> String:
	return sent[-1][1] if not sent.is_empty() else "?"


func _last_target() -> Node3D:
	return sent[-1][2] if not sent.is_empty() else null


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS  " if ok else "FAIL  ") + label)
