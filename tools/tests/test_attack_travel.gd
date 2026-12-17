extends SceneTree
## Headless regression test for the Attack state's travel (x, 16 Dec 2026): a full combo
## mashed into standing Bugs must not throw the player backward. The clip's travel used to
## be subtracted after move_and_slide had already zeroed it on the Bug, which left a big
## backward speed. Now the push-back is only the small bounce (Attack.bounce_speed).
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_attack_travel.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Everything that touches Events is loaded at run time and kept untyped.

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _press() -> void:
	for pressed in [true, false]:
		var event := InputEventAction.new()
		event.action = &"attack_light"
		event.pressed = pressed
		Input.parse_input_event(event)


func _run() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	root.add_child(floor_body)
	var player = load("res://player/player.tscn").instantiate()
	root.add_child(player)
	player.global_position = Vector3(0, 0.05, 0)
	for k in 3:
		var bug = load("res://enemies/bug/bug.tscn").instantiate()
		bug.position = Vector3(k - 1, 0, 1.6 + k * 0.4)
		root.add_child(bug)
		bug.get_node("StateMachine").process_mode = Node.PROCESS_MODE_DISABLED
	for i in 20:
		await physics_frame

	var worst_speed := 0.0  # most backward speed in one frame, m/s
	var back_total := 0.0
	var previous: Vector3 = player.global_position
	for frame in 60 * 5:
		if frame % 9 == 0:
			_press()
		await physics_frame
		var step: Vector3 = player.global_position - previous
		previous = player.global_position
		var along: float = step.dot(player.forward())
		if along < 0.0:
			back_total -= along
			worst_speed = maxf(worst_speed, -along * 60.0)
	_check("no frame flies back fast (worst %.1f m/s)" % worst_speed, worst_speed < 4.0)
	_check("little backward travel in all (%.2f m)" % back_total, back_total < 0.5)

	print("DONE, failures: %d" % failures)
	quit(1 if failures > 0 else 0)
