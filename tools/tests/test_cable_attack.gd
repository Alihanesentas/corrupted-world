extends SceneTree
## Headless test for cable hits (4.5): the tip reaches out during the active
## window, the hit comes from the cable (a dummy at 3.4 m is hit by the cable,
## not by the short blade; one at 6 m is not hit at all) and the cable goes
## back to its rest length afterwards.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_cable_attack.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Loaded at run time and kept untyped: compiling it with this script would happen
## before the Events autoload exists.
const PLAYER_PATH := "res://player/player.tscn"
## Loaded at run time and kept untyped: compiling it with this script would happen
## before the Events autoload exists.
const DUMMY_PATH := "res://combat/training_dummy.tscn"

var failures := 0
var player  # Player
var rope  # CableRope
var driver  # CableDriver
var dummy  # TrainingDummy


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _tap(action: StringName) -> void:
	for pressed in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = pressed
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## One full hit with `action`, then a pause so the combo window runs out.
func _swing(action: StringName) -> void:
	_tap(action)
	await _frames(2)
	while player.state_machine.get_current_name() == &"Attack":
		await physics_frame
	await _frames(45)


func _run() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(120, 1, 120)  # combos travel (root motion)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	root.add_child(floor_body)

	player = (load(PLAYER_PATH) as PackedScene).instantiate()
	root.add_child(player)
	player.global_position = Vector3(0, 0.05, 0)
	rope = player.get_node("Cable")
	driver = player.get_node("CableDriver")
	dummy = (load(DUMMY_PATH) as PackedScene).instantiate()
	root.add_child(dummy)
	dummy.global_position = Vector3(0, 0, 3.4)  # past blade reach (1.9 m + 0.77 m clip travel + 0.5 m dummy radius)
	await _frames(60)

	_check("cable rests at rest length", is_equal_approx(rope.length, driver.rest_length))
	_check("tip hangs on the hip holster", rope.tip_pinned and rope.tip().distance_to(driver.holster.global_position) < 0.1)

	# Blade (left) is too short for a dummy 3.4 m away.
	await _swing(&"attack_light")
	_check("blade does not reach 3.4 m", dummy.hits == 0)

	# Cable (right): tip goes out to the hit's reach in the active window.
	_tap(&"attack_heavy")
	await _frames(2)
	var attack: AttackData = player.combat.current
	_check("right click is a cable lash", attack != null and attack.cable_move == AttackData.CableMove.LASH_TO_RIGHT)
	var farthest := 0.0
	var pinned_in_window := false
	while player.state_machine.get_current_name() == &"Attack":
		await physics_frame
		farthest = maxf(farthest, _flat_distance(rope.tip(), player.global_position))
		pinned_in_window = pinned_in_window or rope.tip_pinned
	_check("tip is pinned during the hit", pinned_in_window)
	_check("tip reaches about the hit's reach", absf(farthest - attack.reach) < 0.4)
	_check("cable hit the dummy at 3.4 m", dummy.hits == 1 and dummy.last_damage == attack.damage)
	_check("tip let go after the hit", not rope.tip_pinned)
	await _frames(45)
	_check("cable back to rest length", absf(rope.length - driver.rest_length) < 0.05)
	_check("tip hooked back on the holster", rope.tip_pinned and rope.tip().distance_to(driver.holster.global_position) < 0.1)

	# Out of reach: nothing at 6 m is hit.
	player.global_position = Vector3(0, 0.05, 0)
	dummy.global_position = Vector3(0, 0, 6.0)
	await _frames(5)
	var hits_before: int = dummy.hits
	await _swing(&"attack_heavy")
	_check("cable does not hit past its reach", dummy.hits == hits_before)

	# Blade hits still use the box in front (player back at the start: hits travel).
	player.global_position = Vector3(0, 0.05, 0)
	dummy.global_position = Vector3(0, 0, 1.5)
	await _frames(5)
	hits_before = dummy.hits
	await _swing(&"attack_light")
	_check("blade still hits up close", dummy.hits == hits_before + 1)

	# The blade leaves a slash trail during its hit, and none from a cable hit.
	var trail = player.get_node("BladeTrail")
	_tap(&"attack_light")
	await _frames(2)
	var most := 0
	while player.state_machine.get_current_name() == &"Attack":
		await process_frame
		most = maxi(most, trail._samples.size())
	_check("blade hit draws a slash trail", most >= 2)
	await _frames(45)
	_tap(&"attack_heavy")
	await _frames(2)
	most = 0
	while player.state_machine.get_current_name() == &"Attack":
		await process_frame
		most = maxi(most, trail._samples.size())
	_check("cable hit draws no blade trail", most == 0)

	print("cable attack: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
