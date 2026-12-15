extends SceneTree
## Headless test for the Attack state (4.5): hit window, hits on a dummy,
## dropped early presses, queued chain, weapon switch link, combo window,
## finisher lock, slow walk, jump not cancelling, dodge cancelling but keeping
## the combo, and the faster lunging hit right after a dodge.
## Left slot = kill blade, right slot = data cable (player.tscn).
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_player_combat.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Loaded at run time and kept untyped: compiling it with this script would happen
## before the Events autoload exists.
const PLAYER_PATH := "res://player/player.tscn"
## Loaded at run time and kept untyped: compiling it with this script would happen
## before the Events autoload exists.
const DUMMY_PATH := "res://combat/training_dummy.tscn"

var failures := 0
var player  # Player
var combat  # PlayerCombat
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


func _current_id() -> StringName:
	return combat.current.id if combat.current else &""


## Waits until the Attack state is left (or gives up).
func _until_not_attacking() -> void:
	var n := 0
	while _state() == &"Attack" and n < 240:
		await physics_frame
		n += 1


## Waits until the current hit changes from `id` (next hit or end).
func _until_hit_changes(id: StringName) -> void:
	var n := 0
	while _current_id() == id and n < 120:
		await physics_frame
		n += 1


## Queues the next light hit as soon as the current one allows it.
func _queue_next_now() -> void:
	await _queue_next(&"attack_light")


## Taps `action` once the current hit is past its active_start (queues it).
func _queue_next(action: StringName) -> void:
	var a: AttackData = combat.current
	await _frames(int(ceil(a.active_start * 60.0)) + 1)
	_tap(action)


func _run() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(160, 1, 160)  # combos travel forward (root motion)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	root.add_child(floor_body)

	player = (load(PLAYER_PATH) as PackedScene).instantiate()
	root.add_child(player)
	player.global_position = Vector3(0, 0.05, 0)
	combat = player.combat
	dummy = (load(DUMMY_PATH) as PackedScene).instantiate()
	root.add_child(dummy)
	dummy.global_position = Vector3(0, 0, 1.5)  # in front (+Z), inside blade reach
	await _frames(30)

	# One hit: active window and damage on the dummy.
	_tap(&"attack_light")
	await _frames(2)
	_check("left click starts Attack", _state() == &"Attack" and _current_id() == &"blade_slash")
	_check("hitbox off before active_start", not combat.hitbox.is_active())
	await _frames(10)  # ~0.2 s, inside 0.15-0.29
	_check("hitbox on in the active window", combat.hitbox.is_active())
	await _frames(4)
	_check("dummy took the blade hit", dummy.hits == 1 and dummy.last_damage == 12)
	_check("dummy hp went down", dummy.health.current_hp == 88)
	dummy.global_position = Vector3(40, 0, -40)  # out of the way: hits carry the body forward

	# A press before active_start is dropped: the combo does not go on.
	await _until_not_attacking()
	_check("hitbox off after the hit", not combat.hitbox.is_active())
	_check("back to Idle after the hit", _state() == &"Idle")
	await _frames(40)  # let the combo window run out
	_tap(&"attack_light")
	await _frames(2)
	_check("expired window starts over at hit 1", _current_id() == &"blade_slash" and combat.tracker.step == 1)
	_tap(&"attack_light")  # too early (t < active_start)
	await _until_not_attacking()
	_check("early press is dropped (no hit 2)", combat.tracker.step == 1)

	# Queued presses walk the chain without leaving Attack.
	await _frames(40)
	_tap(&"attack_light")
	await _frames(1)
	await _queue_next(&"attack_light")
	await _until_hit_changes(&"blade_slash")
	_check("queued press chains to hit 2", _state() == &"Attack" and _current_id() == &"blade_return")

	# Switch weapons after hit 2: the cable's link 2.
	await _queue_next(&"attack_heavy")
	await _until_hit_changes(&"blade_return")
	_check("right click after hit 2 is the cable's link 2", _current_id() == &"cable_spear_dash")

	# Staying on the cable continues its chain at the step (hit 4 = chain[3]).
	await _queue_next(&"attack_heavy")
	await _until_hit_changes(&"cable_spear_dash")
	_check("staying on the cable plays its chain[3]", _current_id() == &"cable_storm_finisher")

	# Chain over: a lock before the next combo.
	await _until_not_attacking()
	_check("combo over resets the tracker", combat.tracker.step == 0)
	_tap(&"attack_light")
	await _frames(2)
	_check("finisher lock blocks an instant new combo", _state() != &"Attack")
	await _frames(20)
	_tap(&"attack_light")
	await _frames(2)
	_check("new combo after the lock", _state() == &"Attack" and _current_id() == &"blade_slash")
	await _until_not_attacking()

	# Combo window: a press shortly after a hit continues from Idle.
	await _frames(2)
	_tap(&"attack_light")
	await _frames(2)
	_check("press inside the combo window continues", _current_id() == &"blade_return")
	await _until_not_attacking()
	await _frames(40)

	# Slow walk while attacking, jump does not cancel.
	_press(&"move_right", true)
	await _frames(20)
	_tap(&"attack_light")
	await _frames(15)
	var flat: float = Vector2(player.velocity.x, player.velocity.z).length()
	_check("walks slowly while attacking", flat > 0.3 and flat <= player.max_speed * combat.move_scale + 0.05)
	_tap(&"jump")
	await _frames(2)
	_check("jump does not cancel a hit", _state() == &"Attack")
	_press(&"move_right", false)
	await _until_not_attacking()
	await _frames(40)

	# Dodge cancels a hit but keeps the combo.
	_tap(&"attack_light")
	await _frames(10)
	_tap(&"dodge")
	await _frames(2)
	_check("dodge cancels the hit", _state() == &"Dodge")
	_check("dodge keeps the combo, hitbox off", combat.tracker.step == 1 and not combat.hitbox.is_active())

	# A press during the dodge: right after it, the combo's next hit, faster and lunging.
	_tap(&"attack_light")
	var lunge_start: Vector3 = player.global_position
	var waited := 0
	while _state() == &"Dodge" and waited < 60:
		await physics_frame
		waited += 1
	await _frames(1)
	_check("press during the dodge chains into hit 2", _state() == &"Attack" and _current_id() == &"blade_return")
	_check("the hit after a dodge is faster", combat.is_dodge_attack() and is_equal_approx(combat.time_scale, combat.dodge_attack_speed))
	lunge_start = player.global_position
	await _frames(12)
	var lunge: float = Vector2(player.global_position.x - lunge_start.x, player.global_position.z - lunge_start.z).length()
	_check("the hit after a dodge lunges forward", lunge > combat.dodge_lunge_distance * 0.7)
	await _until_not_attacking()

	# The bonus is for one hit: the next one in the chain is normal speed.
	_tap(&"dodge")
	await _frames(2)
	while _state() == &"Dodge":
		await physics_frame
	await _frames(int(combat.dodge_window * 60.0) + 20)
	_tap(&"attack_light")
	await _frames(2)
	_check("combo window after a dodge runs out", combat.tracker.step == 1 and _current_id() == &"blade_slash")
	_queue_next_now()  # not awaited: queues the press while we wait below
	await _until_hit_changes(&"blade_slash")
	_check("only the first hit after a dodge is fast", _current_id() == &"blade_return" and is_equal_approx(combat.time_scale, 1.0))

	print("combat: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
