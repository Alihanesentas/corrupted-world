extends SceneTree
## Headless test for the Guide NPC (6.3, x 17 Dec 2026) with a stand-in player: Idle at the
## start; the player coming near → Greet (wave clip, turns to the player); talking → Teach
## (dialogue_started, the panel shows the greeting, then step 1/6 with the keys filled in);
## each step finishes only on its own action and the next one follows; after the last step
## the outro, then back to Greet with the panel hidden (dialogue_finished); talking again
## starts over, and walking off past leave_radius stops it.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_guide.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const EXPECTED_CHECKS := 19

## Loaded at run time: they name autoloads (Events), which do not exist yet when this script
## is compiled (architecture.md, tests).
var failures := 0
var checks := 0
var events: Node
var guide: StaticBody3D
var player: CharacterBody3D
var panel: CanvasLayer
var dialogue: Array[String] = []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	events = root.get_node("Events")
	events.dialogue_started.connect(func(id: StringName) -> void: dialogue.append("start " + id))
	events.dialogue_finished.connect(func(id: StringName) -> void: dialogue.append("end " + id))
	var floor_body := StaticBody3D.new()
	root.add_child(floor_body)
	guide = load("res://npcs/guide/guide.tscn").instantiate()
	root.add_child(guide)
	var runner: Node = guide.get_node("TutorialRunner")
	runner.greeting_seconds = 0.2
	runner.done_seconds = 0.1
	runner.outro_seconds = 0.2
	panel = guide.get_node("GuidePanel")
	player = CharacterBody3D.new()
	player.add_to_group("player")
	player.collision_layer = 2
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	shape.shape = capsule
	shape.position.y = 0.9
	player.add_child(shape)
	root.add_child(player)
	player.global_position = Vector3(0, 0, 30)
	await _wait(0.3)

	_check("starts in Idle", _state() == &"Idle")
	_check("idle clip plays", guide.current_clip() == &"Idle")

	player.global_position = Vector3(3, 0, 3)
	await _wait(0.3)
	_check("player near: Greet", _state() == &"Greet")
	_check("waves (greet clip)", guide.current_clip() == &"Interact")
	await _wait(1.0)
	var to_player := atan2(3.0, 3.0)
	_check("turned to the player", absf(angle_difference(guide.rotation.y, to_player)) < 0.3)

	guide.get_node("Talk").interact(player)
	await _wait(0.05)
	_check("talked: Teach", _state() == &"Teach")
	_check("dialogue_started(guide)", dialogue == ["start guide"])
	_check("panel shows the greeting", panel.shown_text().contains("Hey, process"))
	await _wait(0.3)
	_check("step 1/6 with the move keys", panel.shown_text().contains("[1/6]") and panel.shown_text().contains("[W]"))

	_press(&"jump")
	await _wait(0.2)
	_check("a wrong action does not finish the step", panel.shown_text().contains("[1/6]") and not panel.shown_text().contains("[ OK ]"))
	_press(&"move_left")
	await _wait(0.02)
	_check("its action finishes it ([ OK ])", panel.shown_text().contains("[ OK ]"))
	await _wait(0.2)
	_check("then step 2/6", panel.shown_text().contains("[2/6]") and panel.shown_text().contains("[Space]"))

	for action in [&"jump", &"dodge", &"attack_light", &"attack_heavy", &"interact"]:
		_press(action)
		await _wait(0.2)
	_check("after the last step: the outro", panel.shown_text().contains("MEMORY"))
	await _wait(0.4)
	_check("done: back to Greet", _state() == &"Greet")
	_check("panel hidden", panel.shown_text() == "")
	_check("dialogue_finished(guide)", dialogue == ["start guide", "end guide"])

	guide.get_node("Talk").interact(player)
	await _wait(0.4)
	_check("talking again starts over at 1/6", _state() == &"Teach" and panel.shown_text().contains("[1/6]"))
	player.global_position = Vector3(0, 0, 25)
	await _wait(0.3)
	_check("walked off: tutorial stopped, Idle", _state() == &"Idle" and panel.shown_text() == "")

	var step_script: GDScript = load("res://npcs/guide/tutorial_step.gd")
	_check("{jump} becomes the key, unknown names stay", step_script.fill_keys("{jump} {nope}") == "[Space] {nope}")

	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _press(action: StringName) -> void:
	var down := InputEventAction.new()
	down.action = action
	down.pressed = true
	Input.parse_input_event(down)
	var up := InputEventAction.new()
	up.action = action
	up.pressed = false
	Input.parse_input_event(up)


func _state() -> StringName:
	return guide.get_node("StateMachine").get_current_name()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS  " if ok else "FAIL  ") + label)
