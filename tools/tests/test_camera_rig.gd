extends SceneTree
## Headless test for CameraRig (4.2): zoom limits, look-ahead cap, the ground
## point under the screen centre, smooth follow and camera placement.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_camera_rig.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Loaded at run time and kept untyped: compiling it with this script would happen
## before the Events autoload exists.
const RIG_PATH := "res://camera/camera_rig.tscn"

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _press(action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _run() -> void:
	var target := Node3D.new()
	root.add_child(target)
	var rig = (load(RIG_PATH) as PackedScene).instantiate()
	rig.target = target
	rig.look_ahead_ratio = 0.0  # follow checks without the mouse
	root.add_child(rig)
	await process_frame

	# Zoom: 1.5 m per wheel step, clamped to min_distance-max_distance, signal only on change.
	var zooms: Array = []
	rig.zoom_changed.connect(func(d: float) -> void: zooms.append(d))
	_press(&"zoom_in")
	_check("one wheel step zooms in 1.5 m", is_equal_approx(rig.get_target_distance(), 13.5))
	for i in 10:
		_press(&"zoom_in")
	_check("zoom stops at min_distance", is_equal_approx(rig.get_target_distance(), rig.min_distance))
	var count := zooms.size()
	_press(&"zoom_in")
	_check("no signal when already at the limit", zooms.size() == count)
	for i in 20:
		_press(&"zoom_out")
	_check("zoom stops at max_distance", is_equal_approx(rig.get_target_distance(), rig.max_distance))
	rig.set_zoom(15.0)

	# Look-ahead: a quarter of the way to the aim, never more than 2 m, flat.
	rig.look_ahead_ratio = 0.25
	var near: Vector3 = rig.look_ahead_offset(Vector3.ZERO, Vector3(4, 3, 0))
	_check("look-ahead is 25 % of the way", near.is_equal_approx(Vector3(1, 0, 0)))
	var far: Vector3 = rig.look_ahead_offset(Vector3.ZERO, Vector3(0, 0, -20))
	_check("look-ahead capped at 2 m", is_equal_approx(far.length(), 2.0))

	# Follow: after one real second the rig sits on the moved target.
	# (Headless frames run faster than real time, so wait on a timer.)
	rig.look_ahead_ratio = 0.0
	target.global_position = Vector3(5, 0, -3)
	await create_timer(1.0).timeout
	_check("rig follows the target", rig.global_position.distance_to(target.global_position) < 0.05)
	_check("zoom eased to 15 m", absf(rig.distance - 15.0) < 0.05)

	# Camera sits back along the 50 degree line and looks at the rig.
	var p := deg_to_rad(50.0)
	var expected: Vector3 = Vector3(0, sin(p), cos(p)) * rig.distance
	_check("camera placed on the pitch line", rig.camera.position.distance_to(expected) < 0.05)
	var centre: Vector2 = rig.get_viewport().get_visible_rect().size / 2.0
	var hit: Vector3 = rig.ground_point(centre, 0.0)
	_check("screen centre hits the ground at the rig", hit.distance_to(rig.global_position) < 0.1)

	print("DONE, failures: %d" % failures)
	quit(1 if failures > 0 else 0)
