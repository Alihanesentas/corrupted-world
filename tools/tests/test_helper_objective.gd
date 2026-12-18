extends SceneTree
## Headless test for the Helper as the guide (12.19, x 18 Dec 2026: H1a, H2a) on the real map
## with an ObjectiveTracker, a stand-in player in the hub and a stand-in expert in Memory.
## Checks: an unfinished expert is the region's first goal; a still player sends the Helper to
## Guide toward that goal with its text; when the expert is done the goal and the Helper move
## on to the repair, and on to the next region once it is repaired; at the goal it stops
## leading.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_helper_objective.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Every _check before the last one; fewer means a script error skipped some.
const EXPECTED_CHECKS := 8
## Game runs this many times faster than real time.
const FAST := 4.0
## Stands in for an ExpertNPC (12.20): what the tracker reads from a node in the "expert" group.
const EXPERT_SOURCE := "extends Node3D\nvar region_id: StringName = &\"memory\"\nvar is_done := false\n"

## Untyped: they name autoloads (Events, RegionState), which do not exist yet when this
## script is compiled (architecture.md, tests).
var failures := 0
var checks := 0
var events: Node
var tracker: Node
var player: CharacterBody3D
var helper: CharacterBody3D
var expert: Node3D


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	events = root.get_node("Events")
	root.get_node("RegionState").reset()
	var world: Node3D = load("res://world/world.tscn").instantiate()
	root.add_child(world)
	root.add_child(load("res://world/navigation/world_navigation.tscn").instantiate())
	var hub := (world.get_node("Navigation/Hub") as Node3D).global_position
	var script := GDScript.new()
	script.source_code = EXPERT_SOURCE
	script.reload()
	expert = Node3D.new()
	expert.set_script(script)
	expert.add_to_group(&"expert")
	world.add_child(expert)
	expert.global_position = (world.get_node("Navigation/Memory") as Node3D).global_position
	tracker = load("res://game/objective_tracker.gd").new()
	tracker.world = world
	root.add_child(tracker)
	player = CharacterBody3D.new()
	player.add_to_group("player")
	player.collision_layer = 2
	root.add_child(player)
	player.global_position = hub + Vector3(6, 0.1, 0)
	helper = load("res://npcs/helper/helper.tscn").instantiate()
	root.add_child(helper)
	helper.global_position = hub + Vector3(6, 0.1, 2)
	await _wait(1.0)
	_check("an unfinished expert is the first goal",
		tracker.current_id == &"memory_expert" and tracker.current_target == expert
		and tracker.current_text == "Talk to the MEMORY expert")
	Engine.time_scale = FAST
	await _test_leads_to_expert()
	await _test_moves_on()
	await _test_arrives()
	Engine.time_scale = 1.0
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _test_leads_to_expert() -> void:
	await _wait(4.5)
	_check("a still player: Guide with the goal's text",
		_state() == &"Guide" and helper.guide_label.text == "> Talk to the MEMORY expert")
	var start := _flat(helper.global_position, expert.global_position)
	await _wait(3.0)
	_check("walks toward the expert", _flat(helper.global_position, expert.global_position) < start - 2.0)


func _test_moves_on() -> void:
	expert.is_done = true
	events.expert_finished.emit(&"memory")
	await _wait(0.5)
	_check("expert finished: the goal is the Memory repair",
		tracker.current_id == &"memory" and tracker.current_text == "Repair MEMORY")
	var guide: Node = helper.state_machine.get_node("Guide")
	_check("the Helper turns to the repair without stopping",
		_state() == &"Guide" and guide.target == tracker.current_target
		and helper.guide_label.text == "> Repair MEMORY")
	events.region_repaired.emit(&"memory")
	await _wait(0.5)
	_check("Memory repaired: it leads on to Network",
		_state() == &"Guide" and guide.target == tracker.current_target
		and helper.guide_label.text == "> Repair NETWORK")


func _test_arrives() -> void:
	var goal: Node3D = tracker.current_target
	player.global_position = goal.global_position + Vector3(2, 0.1, 0)
	await _wait(0.5)
	# The Network PC has enemies around it, so it may hide instead of following: either way
	# guiding is over.
	_check("the player at the goal: guiding ends", _state() != &"Guide" and not helper.guide_label.visible)
	await _wait(5.0)
	_check("standing at the goal: no guiding", _state() != &"Guide")


func _state() -> StringName:
	return helper.state_machine.get_current_name()


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _check(label: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


func _wait(seconds: float) -> void:
	await create_timer(seconds, true, true).timeout
