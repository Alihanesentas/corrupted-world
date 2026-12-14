extends SceneTree
## Headless physics test for the player controller (4.1): speed, stopping,
## facing, jump height, short hop and coyote time.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_player_controller.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Loaded at run time and kept untyped: compiling it with this script would happen
## before the Events autoload exists.
const PLAYER_PATH := "res://player/player.tscn"

var failures := 0
var player  # Player


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _press(action: StringName, pressed: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _state() -> StringName:
	return player.state_machine.get_current_name()


func _speed() -> float:
	return Vector2(player.velocity.x, player.velocity.z).length()


func _run() -> void:
	# 20 x 20 m floor, top at y = 0.
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20, 1, 20)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	root.add_child(floor_body)

	player = (load(PLAYER_PATH) as PackedScene).instantiate()
	root.add_child(player)
	player.global_position = Vector3(0, 0.05, 0)
	await _frames(20)
	_check("starts in Idle on the floor", _state() == &"Idle" and player.is_on_floor())

	# Run right for 0.25 s: top speed is reached in about 0.18 s.
	_press(&"move_right", true)
	await _frames(15)
	_check("Move state while holding input", _state() == &"Move")
	_check("reaches top speed (max_speed)", absf(_speed() - player.max_speed) < 0.1)
	_check("faces the movement direction (+X)", absf(angle_difference(player.rotation.y, PI / 2.0)) < 0.2)
	_press(&"move_right", false)
	await _frames(10)
	_check("stops within ~0.15 s", _speed() < 0.1)
	_check("back to Idle", _state() == &"Idle")

	# Full jump: hold the button, measure the apex.
	var base_y: float = player.global_position.y
	_press(&"jump", true)
	var top := base_y
	var saw_jump := false
	for i in 60:
		await physics_frame
		saw_jump = saw_jump or _state() == &"Jump"
		top = maxf(top, player.global_position.y)
	_press(&"jump", false)
	_check("Jump state entered", saw_jump)
	_check("full jump reaches ~1.2 m", absf((top - base_y) - 1.2) < 0.1)
	await _frames(30)
	_check("lands back in Idle", _state() == &"Idle" and player.is_on_floor())

	# Short hop: release after 3 frames.
	_press(&"jump", true)
	await _frames(3)
	_press(&"jump", false)
	top = base_y
	for i in 50:
		await physics_frame
		top = maxf(top, player.global_position.y)
	_check("short hop is lower than 0.8 m", top - base_y < 0.8 and top - base_y > 0.1)
	await _frames(20)

	# Coyote time: step off the edge, jump right away -> still allowed.
	player.global_position = Vector3(10.4, 0.0, 0)
	await _frames(2)
	_check("off the edge is Fall", _state() == &"Fall")
	_press(&"jump", true)
	await _frames(2)
	_check("coyote jump allowed just after the edge", _state() == &"Jump")
	_press(&"jump", false)

	# After coyote time has passed, a jump press does nothing in the air.
	player.global_position = Vector3(0, 0.05, 0)
	player.velocity = Vector3.ZERO
	await _frames(30)
	player.global_position = Vector3(10.4, 0.0, 0)
	await _frames(15)
	_press(&"jump", true)
	await _frames(2)
	_check("no jump after coyote time", _state() == &"Fall")
	_press(&"jump", false)

	print("DONE, failures: %d" % failures)
	quit(1 if failures > 0 else 0)
