extends SceneTree
## Headless test for the Core gate (12.3, chapter 02): lamps A, B, C follow the repaired regions;
## [E] opens the circuit panel with the chained puzzle (two gate slots, eight rows); a wrong
## chain fails the test and leaves it unwired; AND then AND wires it. Lamps at 111 without the
## wiring keep it shut and the tracker says "Wire the CORE gate"; wiring then opens it, tells the
## enemies' walk map (HubCoreGate) and moves the goal on to "Enter the CORE".
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_core_gate.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const EXPECTED_CHECKS := 10

## Untyped: autoloads (Events, RegionState) do not exist when this compiles.
var failures := 0
var checks := 0
var events
var gate
var tracker
var doors: Array = []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	root.get_node("RegionState").reset()
	events = root.get_node("Events")
	var nav := Node.new()
	nav.add_to_group(&"world_navigation")
	nav.set_script(_nav_script())
	nav.set_meta(&"doors", doors)
	root.add_child(nav)
	var world := Node3D.new()
	root.add_child(world)
	gate = load("res://world/core_gate/core_gate.tscn").instantiate()
	world.add_child(gate)
	tracker = load("res://game/objective_tracker.gd").new()
	tracker.world = world
	root.add_child(tracker)
	var player := CharacterBody3D.new()
	root.add_child(player)
	await _frames(3)
	_check("starts shut, unwired, lamps 0 0 0, [E] Wire on",
		not gate.is_open() and not gate.is_wired and gate.lamps[0].text.begins_with("A=0")
		and gate.logic.text.contains("NOT WIRED") and gate.interactable.enabled)

	events.region_repaired.emit(&"memory")
	events.region_repaired.emit(&"network")
	await _frames(2)
	_check("two repairs light A and B, C stays 0",
		gate.lamps[0].text.begins_with("A=1") and gate.lamps[1].text.begins_with("B=1")
		and gate.lamps[2].text.begins_with("C=0") and gate.lamps[0].modulate == gate.lamp_on)

	gate.interactable.interact(player)
	await _frames(2)
	_check("[E] opens the circuit panel with the 3-input chain",
		gate.panel.is_circuit_open() and paused and gate.puzzle.expected.length() == 8)
	var screen = gate.panel.get_node(^"%Circuit")
	screen.change(1)
	screen.select(1)
	screen.change(1)
	screen.run_test()
	await _frames(2)
	_check("OR then OR fails the test, still unwired", not gate.is_wired and gate.panel.is_circuit_open())
	gate.panel.close()
	await _frames(2)

	events.region_repaired.emit(&"storage")
	await _frames(3)
	_check("lamps 1 1 1 but unwired: still shut", not gate.is_open())
	_check("goal: Wire the CORE gate, at the gate", tracker.current_id == &"core_gate"
		and tracker.current_text == "Wire the CORE gate" and tracker.current_target == gate)

	gate.open_circuit()
	await _frames(2)
	for i in 3:
		screen.change(1)
	screen.select(1)
	for i in 4:
		screen.change(1)
	screen.run_test()
	await _frames(2)
	_check("AND then AND wires it: formula (1 AND 1) AND 1 = 1, [E] off",
		gate.is_wired and gate.logic.text.contains("(1 AND 1) AND 1 = 1")
		and not gate.interactable.enabled)
	await _wait(3.5)
	_check("the gate slides down and opens HubCoreGate for enemies",
		gate.is_open() and gate.barrier.is_open() and doors.has(&"HubCoreGate"))
	_check("the panel is closed, the game runs", not gate.panel.is_open() and not paused)
	await _frames(2)
	_check("goal moves on: Enter the CORE", tracker.current_id == &"core")
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


## A stand-in walk map: records which doors were opened.
func _nav_script() -> GDScript:
	var script := GDScript.new()
	script.source_code = """extends Node
func set_door_open(door: StringName, open: bool) -> void:
	if open:
		get_meta(&"doors").append(door)
"""
	script.reload()
	return script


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
