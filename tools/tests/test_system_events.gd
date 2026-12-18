extends SceneTree
## Headless test for system events (12.16, E2) in the real game scene: the first repair starts
## nothing; the second breaks the oldest repaired region (memory): an EventConsole on its
## terminal with the alert up, 2 Bugs near it, the HUD goal "Fix the MEMORY LEAK ..." pointing
## at the console. [E] opens the shell; fixing it gives XP, sends system_event_finished, frees
## the console and the goal moves on. The third repair breaks network (the oldest without an
## event), and there are never more than 2 events in a run. Storage, whose terminal is
## in y's overlay scene, still finds its Bug markers.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_system_events.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const EXPECTED_CHECKS := 12

## Untyped: autoloads (Events, RegionState, Progression) do not exist when this compiles.
var failures := 0
var checks := 0
var events
var finished: Array[StringName] = []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	root.get_node("RegionState").reset()
	var progression = root.get_node("Progression")
	progression.reset()
	events = root.get_node("Events")
	events.system_event_finished.connect(func(id: StringName) -> void: finished.append(id))
	var game: Node3D = load("res://game/game.tscn").instantiate()
	root.add_child(game)
	await _frames(5)
	var system = game.get_node("SystemEvents")
	system.start_delay = 0.0
	var tracker = game.get_node("Objectives")

	events.region_repaired.emit(&"memory")
	await _frames(3)
	_check("one repair starts no event", system.started.is_empty()
		and root.get_tree().get_nodes_in_group(&"system_event").is_empty())

	events.region_repaired.emit(&"network")
	await _frames(3)
	var consoles := root.get_tree().get_nodes_in_group(&"system_event")
	_check("the second repair breaks memory, the oldest", system.started == [&"memory"]
		and consoles.size() == 1 and consoles[0].region_id == &"memory")
	var console = consoles[0] if consoles.size() == 1 else null
	if console == null:
		_finish()
		return
	var terminal: Node3D = game.get_node("World/Navigation/Memory/Interactions/RepairTerminal")
	_check("the console sits on the memory terminal, alert up",
		console.global_position.distance_to(terminal.global_position) < 0.01
		and console.alert.text == "! MEMORY LEAK")
	var near: Array = system.bugs.filter(func(b: Node3D) -> bool:
		return is_instance_valid(b) and b.global_position.distance_to(terminal.global_position) < 30.0)
	_check("2 Bugs come back near the terminal", system.bugs.size() == 2 and near.size() == 2)
	await _frames(2)
	_check("goal: fix the leak, pointing at the console", tracker.current_id == &"memory_event"
		and tracker.current_text == "Fix the MEMORY LEAK at the MEMORY terminal"
		and tracker.current_target == console)

	var player: Node3D = game.get_node("Player")
	console.interactable.interact(player)
	await _frames(2)
	_check("[E] Fix opens the shell and pauses", console.panel.is_shell_open() and paused)
	var xp_before: int = progression.xp + progression.level * 1000
	var screen = console.panel.get_node(^"%Shell")
	screen.shell.run("kill 2716")
	screen.shell.run("commit")
	await _frames(2)
	_check("commit ends it: XP and system_event_finished(memory)",
		finished == [&"memory"] and progression.xp + progression.level * 1000 > xp_before)
	await _wait(2.0)
	_check("the console frees itself once the panel closes",
		not is_instance_valid(console) and not paused)
	_check("the goal moves on to the next region", tracker.current_id == &"storage_expert")

	events.region_repaired.emit(&"storage")
	await _frames(3)
	var second := root.get_tree().get_nodes_in_group(&"system_event")
	_check("the third repair breaks network, the oldest without an event",
		system.started == [&"memory", &"network"] and second.size() == 1
		and second[0].region_id == &"network")
	_check("no third event: max 2 per run", system.next_event() == null)
	var bugs_before: int = system.bugs.size()
	var storage = system.start(load("res://world/events/event_storage.tres"))
	var storage_terminal: Node3D = game.get_node("World/Navigation/StorageInteractions/RepairTerminal")
	_check("storage (terminal in y's overlay) still gets its console and Bugs",
		storage != null and storage.global_position.distance_to(storage_terminal.global_position) < 0.01
		and system.bugs.size() == bugs_before + 2)
	_finish()


func _finish() -> void:
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(seconds: float) -> void:
	await create_timer(seconds, true, true).timeout


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS  " if ok else "FAIL  ") + label)
