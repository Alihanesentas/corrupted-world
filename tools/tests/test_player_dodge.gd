extends SceneTree
## Headless physics test for the dodge (4.4): direction, distance, i-frame
## window, cooldown, one air dodge per jump and falling off a ledge.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_player_dodge.gd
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


func _tap(action: StringName) -> void:
	_press(action, true)
	_press(action, false)


func _state() -> StringName:
	return player.state_machine.get_current_name()


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


## Waits until the Dodge state ends; returns how many physics frames it took.
func _until_dodge_ends() -> int:
	var n := 0
	while _state() == &"Dodge" and n < 120:
		await physics_frame
		n += 1
	return n


## Waits until the body stands on the floor again.
func _until_landed() -> void:
	var n := 0
	while not player.is_on_floor() and n < 240:
		await physics_frame
		n += 1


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
	player.global_position = Vector3(0, 0.05, -5)
	await _frames(20)
	_check("starts in Idle on the floor", _state() == &"Idle")

	# No input: dodge goes forward (+Z, rotation 0), about 4 m.
	var start: Vector3 = player.global_position
	_tap(&"dodge")
	await _frames(1)
	_check("dodge press enters Dodge", _state() == &"Dodge")

	# I-frames: a hit early in the dodge is ignored, one after 0.25 s lands.
	var hp: int = player.health.current_hp
	_check("hit during i-frames is ignored", not player.health.take_damage(10))
	await _frames(17)  # ~0.3 s into the 0.35 s dodge
	_check("still dodging after the i-frame window", _state() == &"Dodge")
	_check("hit after the i-frame window lands", player.health.take_damage(10))
	_check("hp went down by exactly one hit", player.health.current_hp == hp - 10)

	await _until_dodge_ends()
	var moved: Vector2 = _flat(player.global_position - start)
	_check("no-input dodge goes forward (+Z)", moved.y > 3.5 and absf(moved.x) < 0.1)
	_check("dodge covers ~4 m", absf(moved.length() - 4.0) < 0.35)
	_check("ends in Idle without input", _state() == &"Idle")
	_check("leaves at most run speed", _flat(player.velocity).length() <= player.max_speed + 0.01)

	# Cooldown: a press inside dodge_cooldown from the last dodge's start does nothing.
	# The cooldown (0.4 s) now ends just after the dodge (0.35 s), so the test pins the
	# start time instead of racing the real clock.
	player._last_dodge_ms = Time.get_ticks_msec()
	_tap(&"dodge")
	await _frames(1)
	_check("cooldown blocks an immediate second dodge", _state() != &"Dodge")
	player._last_dodge_ms = Time.get_ticks_msec() - int(player.dodge_cooldown * 1000.0) - 1
	_tap(&"dodge")
	await _frames(1)
	_check("dodge works again after the cooldown", _state() == &"Dodge")
	await _until_dodge_ends()
	await _frames(40)

	# With input: dodge follows WASD (+X) and the body faces it.
	player.global_position = Vector3(-6, 0.05, 0)
	await _frames(5)
	_press(&"move_right", true)
	await _frames(2)
	start = player.global_position
	_tap(&"dodge")
	await _frames(1)
	_check("dodge from Move", _state() == &"Dodge")
	_check("faces the dodge direction (+X)", absf(angle_difference(player.rotation.y, PI / 2.0)) < 0.05)
	await _until_dodge_ends()
	moved = _flat(player.global_position - start)
	_check("input dodge goes along +X", moved.x > 3.5 and absf(moved.y) < 0.1)
	_check("ends in Move while input is held", _state() == &"Move")
	_press(&"move_right", false)
	await _frames(40)

	# Air dodge: one per jump, gravity keeps working during it.
	player.global_position = Vector3(0, 0.05, 0)
	await _frames(40)
	_press(&"jump", true)
	await _frames(15)
	_press(&"jump", false)
	var vy_before: float = player.velocity.y
	_tap(&"dodge")
	await _frames(1)
	_check("dodge works in the air", _state() == &"Dodge" and not player.is_on_floor())
	await _frames(10)
	_check("gravity bends the air dodge (rise slows)", player.velocity.y < vy_before - 1.0)
	await _until_dodge_ends()
	await _until_landed()
	await _frames(40)

	# Long fall: a second air dodge is refused even after the cooldown.
	player.global_position = Vector3(0, 15.0, 0)
	player.velocity = Vector3.ZERO
	await _frames(3)
	_tap(&"dodge")
	await _frames(1)
	_check("first air dodge in a long fall", _state() == &"Dodge")
	await _until_dodge_ends()
	await _frames(25)  # past the dodge cooldown, still falling
	_tap(&"dodge")
	var saw_second := false
	for i in 5:
		await physics_frame
		saw_second = saw_second or _state() == &"Dodge"
	_check("still in the air for the second press", not player.is_on_floor())
	_check("only one air dodge per jump", not saw_second)
	await _until_landed()
	await _frames(5)
	_tap(&"dodge")
	await _frames(1)
	_check("landing gives the dodge back", _state() == &"Dodge")
	await _until_dodge_ends()
	await _frames(40)

	# Off a ledge: the dodge keeps gravity and hands over to Fall.
	player.global_position = Vector3(8.5, 0.05, 0)
	await _frames(40)
	_press(&"move_right", true)
	await _frames(1)
	_tap(&"dodge")
	await _frames(1)
	await _until_dodge_ends()
	_press(&"move_right", false)
	_check("dodge off a ledge ends in Fall", _state() == &"Fall")

	print("dodge: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
