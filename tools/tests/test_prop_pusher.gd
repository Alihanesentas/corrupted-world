extends SceneTree
## Headless physics test for pushing props (4.8): walking into y's pushable block
## moves it at the push speed, a heavier block moves slower, standing still pushes
## nothing and the block slides instead of tipping over.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_prop_pusher.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Loaded at run time and kept untyped: the player scripts name autoloads, which do
## not exist yet when this script is compiled.

var failures := 0
var player
var block: RigidBody3D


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


## Places the player at x = 0 and a fresh block in front of it (+X).
func _setup(mass: float) -> void:
	if block:
		block.queue_free()
	block = load("res://world/interactables/pushable_block.tscn").instantiate()
	block.mass = mass
	root.add_child(block)
	block.global_position = Vector3(1.6, 0.6, 0)
	player.global_position = Vector3(0, 0.05, 0)
	player.velocity = Vector3.ZERO
	await _frames(30)


## Walks right for `frames` physics frames, returns how far the block moved.
func _walk(frames: int) -> float:
	var x0 := block.global_position.x
	_press(&"move_right", true)
	await _frames(frames)
	_press(&"move_right", false)
	return block.global_position.x - x0


func _run() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	root.add_child(floor_body)
	player = load("res://player/player.tscn").instantiate()
	root.add_child(player)
	var pusher = player.get_node("PropPusher")

	await _setup(20.0)
	var still_x := block.global_position.x
	await _frames(30)
	_check("standing still pushes nothing", absf(block.global_position.x - still_x) < 0.02)

	var light := await _walk(90)  # 1.5 s
	_check("walking into the block pushes it (%.2f m)" % light, light > 1.5)
	_check("the player followed it", player.global_position.x > 1.0)
	var tilt: float = block.global_transform.basis.y.angle_to(Vector3.UP)
	_check("the block slides, not tips (%.1f°)" % rad_to_deg(tilt), tilt < deg_to_rad(10.0))
	_check("no sideways drift", absf(block.global_position.z) < 0.2)

	await _setup(200.0)
	var heavy := await _walk(90)
	_check("a 10x heavier block moves less (%.2f m vs %.2f m)" % [heavy, light], heavy > 0.05 and heavy < light * 0.6)
	_check("push speed scales with mass", is_equal_approx(pusher.push_speed_for(200.0), pusher.max_push_speed * pusher.strength / 200.0))

	print("DONE, failures: %d" % failures)
	quit(1 if failures > 0 else 0)
