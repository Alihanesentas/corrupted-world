extends SceneTree
## Headless test for StateMachine and State.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_state_machine.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const RecordingState := preload("res://tools/tests/fixtures/recording_state.gd")

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _run() -> void:
	var actor := Node3D.new()
	actor.name = "Bug"
	var machine := StateMachine.new()
	var patrol: State = RecordingState.new()
	patrol.name = "Patrol"
	var chase: State = RecordingState.new()
	chase.name = "Chase"
	var hit: State = RecordingState.new()
	hit.name = "Hit"
	for s: State in [patrol, chase, hit]:
		machine.add_child(s)
	actor.add_child(machine)

	var changes: Array = []
	machine.state_changed.connect(func(from: StringName, to: StringName) -> void:
		changes.append([from, to]))
	root.add_child(actor)
	await process_frame
	await physics_frame

	# Start: no initial_state set, so the first child is used.
	_check("actor defaults to parent", patrol.actor == actor)
	_check("starts in first child", machine.get_current_name() == &"Patrol")
	_check("start enter has empty previous", patrol.entered_from == &"" and patrol.enter_count == 1)
	_check("start emits state_changed", changes.size() == 1 and changes[0] == [&"", &"Patrol"])

	# Only the active state gets frame and physics calls.
	await process_frame
	await physics_frame
	_check("active state gets update", patrol.update_count > 0 and patrol.physics_count > 0)
	_check("inactive state gets nothing", chase.update_count == 0 and chase.physics_count == 0)

	# A state requests its own exit and passes data.
	patrol.request(&"Chase", {"target": Vector3(1, 0, 2)})
	_check("request switches state", machine.get_current_name() == &"Chase")
	_check("old state exited", patrol.exit_count == 1)
	_check("new state gets previous name", chase.entered_from == &"Patrol")
	_check("new state gets data", chase.entered_data.get("target") == Vector3(1, 0, 2))
	_check("previous_state remembered", machine.previous_state == &"Patrol")
	_check("state_changed from/to", changes.back() == [&"Patrol", &"Chase"])

	# Requests from an inactive state are ignored (late timers).
	patrol.request(&"Hit")
	_check("inactive request ignored", machine.get_current_name() == &"Chase")

	# Hit goes back to whatever was active before it.
	chase.request(&"Hit")
	hit.request(hit.previous_state())
	_check("return to previous state", machine.get_current_name() == &"Chase")
	_check("previous is now Hit", machine.previous_state == &"Hit")

	# Re-entering the active state runs exit then enter again.
	var enters_before: int = chase.enter_count
	chase.request(&"Chase")
	_check("self transition re-enters", chase.enter_count == enters_before + 1 and chase.exit_count >= 2)

	_check("has_state", machine.has_state(&"Hit") and not machine.has_state(&"Fly"))

	print("DONE, failures: %d" % failures)
	quit(1 if failures > 0 else 0)
