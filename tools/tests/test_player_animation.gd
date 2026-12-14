extends SceneTree
## Headless test for the player animation (4.3): each state shows the right
## AnimationTree input, speed drives the locomotion blend, landing, hit and
## the dodge clip fitted to the dodge length.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_player_animation.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Loaded at run time and kept untyped: compiling it with this script would happen
## before the Events autoload exists.
const PLAYER_PATH := "res://player/player.tscn"

var failures := 0
var player  # Player
var animator  # PlayerAnimator
var tree: AnimationTree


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


func _blend() -> float:
	return tree.get(&"parameters/Locomotion/blend_position")


## Waits for the given state (or gives up after max_frames).
func _until_state(state: StringName, max_frames: int = 120) -> void:
	var n := 0
	while _state() != state and n < max_frames:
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
	animator = player.get_node("PlayerAnimator")
	tree = player.get_node("PlayerModel/AnimationTree")
	await _frames(40)  # past the start-up Land clip

	_check("tree is active", tree.active)
	_check("Idle shows Locomotion", _state() == &"Idle" and animator.current_anim() == &"Locomotion")
	_check("standing still blends at 0", is_zero_approx(_blend()))

	var dodge_clip := (tree.tree_root as AnimationNodeBlendTree).get_node(&"Dodge") as AnimationNodeAnimation
	_check("Roll is fitted to dodge_duration", is_equal_approx(dodge_clip.timeline_length, player.dodge_duration))

	# Running: blend follows the real speed up to max_speed.
	_press(&"move_right", true)
	await _frames(2)
	var early := _blend()
	await _frames(45)  # 0.18 s accel + blend and lean settle
	_check("Move shows Locomotion", _state() == &"Move" and animator.current_anim() == &"Locomotion")
	_check("blend rises while accelerating", early > 0.0 and early < player.max_speed)
	_check("blend trails the speed at the start", early < Vector2(player.velocity.x, player.velocity.z).length())
	_check("blend reaches run speed", absf(_blend() - player.max_speed) < 0.1)

	# Lean: none running straight, into the turn when turning left (+X to -Z).
	var lean = player.get_node("BodyLean")
	_check("no lean running straight", absf(lean.lean_degrees()) < 0.5)
	_press(&"move_forward", true)
	_press(&"move_right", false)
	await _frames(6)
	var model: Node3D = player.get_node("PlayerModel")
	_check("leans left into a left turn", lean.lean_degrees() > 2.0)
	_check("model top tips toward the turn", model.global_basis.y.dot(player.global_basis.x) > 0.02)
	_check("lean stays within max", lean.lean_degrees() <= lean.max_lean_deg + 0.01)
	await _frames(40)
	_check("lean settles after the turn", absf(lean.lean_degrees()) < 0.5)
	_press(&"move_forward", false)
	_press(&"move_right", true)
	player.global_position = Vector3(-8, 0.05, 0)  # room to run and jump
	await _frames(40)

	# Landing while running skips Land.
	_press(&"jump", true)
	await _frames(2)
	_check("Jump shows JumpStart", _state() == &"Jump" and animator.current_anim() == &"JumpStart")
	_press(&"jump", false)
	await _until_state(&"Fall")
	await _frames(2)
	_check("Fall shows Air", animator.current_anim() == &"Air")
	await _until_state(&"Move")
	await _frames(2)
	_check("landing while running goes straight to Locomotion", animator.current_anim() == &"Locomotion")
	_press(&"move_right", false)
	await _frames(30)

	# Landing without input plays Land, then returns to Locomotion.
	player.global_position = Vector3(0, 0.05, 0)
	await _frames(5)
	_press(&"jump", true)
	await _frames(2)
	_press(&"jump", false)
	await _until_state(&"Idle")
	await _frames(2)
	_check("landing still plays Land", animator.current_anim() == &"Land")
	await _frames(40)  # Land is 0.5 s
	_check("Land hands back to Locomotion", animator.current_anim() == &"Locomotion")

	# Dodge.
	_press(&"dodge", true)
	_press(&"dodge", false)
	await _frames(2)
	_check("Dodge shows Dodge", _state() == &"Dodge" and animator.current_anim() == &"Dodge")
	await _until_state(&"Idle")
	await _frames(2)
	_check("after the dodge back to Locomotion", animator.current_anim() == &"Locomotion")
	await _frames(30)

	# Damage fires the Hit one-shot.
	_check("hit is idle before damage", not tree.get(&"parameters/Hit/active"))
	player.health.take_damage(5)
	await _frames(2)
	_check("damage plays the Hit one-shot", tree.get(&"parameters/Hit/active"))
	await _frames(40)  # Hit_Chest is 0.33 s
	_check("Hit one-shot ends", not tree.get(&"parameters/Hit/active"))

	print("animation: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
