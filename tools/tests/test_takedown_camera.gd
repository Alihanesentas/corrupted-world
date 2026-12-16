extends SceneTree
## Headless test for the takedown camera (x, 17 Dec 2026): the close-up turns to the side
## that sees the fight line across, a wall between the fight and the camera rules a side
## out, and with both sides walled the view keeps its normal angle.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_takedown_camera.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Everything that touches Events is loaded at run time and kept untyped.

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _wall(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	root.add_child(body)
	body.global_position = at
	return body


func _run() -> void:
	_wall(Vector3(0, -0.5, 0), Vector3(60, 1, 60))
	var player = load("res://player/player.tscn").instantiate()
	root.add_child(player)
	var rig = load("res://camera/camera_rig.tscn").instantiate()
	rig.target = player
	root.add_child(rig)
	for i in 5:
		await physics_frame
	var state = player.get_node("StateMachine/Takedown")
	state._data = load("res://combat/takedown/cleave.tres")
	var yaw: float = state._data.camera_yaw
	var focus := Vector3(0, 0.9, 0)

	# A diagonal fight line (+X+Z): the -yaw turn looks more across it than the +yaw one.
	var sides: Array = state._sides_across(rig, Vector3(1, 0, 1))
	_check("a diagonal line picks the turn that looks across it (%s)" % [sides], sides[0] == -1.0)

	_check("open floor: both sides clear", state._view_clear(rig, focus, yaw, 40.0, 9.0)
			and state._view_clear(rig, focus, -yaw, 40.0, 9.0))
	# A wall on the +yaw camera side only (camera sits toward +X+Z for a +yaw turn).
	var eye_dir := Vector3(0, 0, 1).rotated(Vector3.UP, deg_to_rad(yaw))
	var wall = _wall(focus + eye_dir * 4.0 + Vector3.UP * 2.0, Vector3(3, 6, 0.5))
	wall.look_at(focus + Vector3.UP * 2.0, Vector3.UP)
	await physics_frame
	_check("a wall blocks that side", not state._view_clear(rig, focus, yaw, 40.0, 9.0))
	_check("the other side stays clear", state._view_clear(rig, focus, -yaw, 40.0, 9.0))

	print("DONE, failures: %d" % failures)
	quit(1 if failures > 0 else 0)
