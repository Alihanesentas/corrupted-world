extends SceneTree
## Headless test for death and respawn (4.9): HP and death go out on Events,
## the Dead state ignores input, GameState asks for the respawn after its delay,
## the player comes back at the start (no checkpoint) or at the last checkpoint
## with full HP and i-frames, checkpoints light and dim, the camera snaps, and
## falling out of the map kills.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_death_respawn.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Everything is loaded at run time and kept untyped: compiling these scripts with
## this one would happen before the Events autoload exists.

var failures := 0
var player
var events: Node
var game_state: Node
var log_died := [0]
var log_damaged: Array = []
var log_respawned: Array = []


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


## Waits until the player is back (or `limit` real seconds pass); returns seconds waited.
func _wait_respawn(limit: float) -> float:
	var start := Time.get_ticks_msec()
	while player.health.is_dead() and Time.get_ticks_msec() - start < int(limit * 1000.0):
		await physics_frame
	await _frames(2)
	return (Time.get_ticks_msec() - start) / 1000.0


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _run() -> void:
	events = root.get_node(^"Events")
	game_state = root.get_node(^"GameState")
	events.player_died.connect(func() -> void: log_died[0] += 1)
	events.player_damaged.connect(func(c: int, m: int) -> void: log_damaged.append([c, m]))
	events.player_respawned.connect(func(p: Vector3) -> void: log_respawned.append(p))

	# 40 x 40 m floor, top at y = 0.
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 1, 40)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	root.add_child(floor_body)

	player = load("res://player/player.tscn").instantiate()
	root.add_child(player)
	var start := Vector3(2, 0.05, 3)
	player.global_position = start
	var rig = load("res://camera/camera_rig.tscn").instantiate()
	rig.target = player
	rig.look_ahead_ratio = 0.0
	root.add_child(rig)
	await _frames(20)

	# Damage and death go out on the bus; the body enters Dead.
	player.health.invulnerable_time = 0.0  # back-to-back hits for the test
	player.health.take_damage(30)
	_check("player_damaged carries HP", log_damaged.size() == 1 and log_damaged[0][0] == player.health.max_hp - 30)
	player.health.take_damage(9999)
	_check("player_died emitted once", log_died[0] == 1)
	await _frames(2)
	_check("Dead state", _state() == &"Dead")

	# Input does nothing while dead.
	var dead_pos: Vector3 = player.global_position
	_press(&"move_right", true)
	_press(&"jump", true)
	await _frames(20)
	_press(&"move_right", false)
	_press(&"jump", false)
	_check("no movement while dead", _flat(player.global_position, dead_pos) < 0.05)
	_check("still Dead", _state() == &"Dead")

	# Respawn without a checkpoint: back at the start after the delay.
	var waited := await _wait_respawn(5.0)
	_check("respawn comes after about RESPAWN_DELAY (%.1f s)" % waited, waited > 1.5 and waited < 3.5)
	_check("back where it started", _flat(player.global_position, start) < 0.1)
	_check("full HP", player.health.current_hp == player.health.max_hp)
	_check("back in Idle", _state() == &"Idle")
	_check("player_respawned emitted", log_respawned.size() == 1)
	_check("short i-frames after respawn", not player.health.take_damage(10))
	_check("camera snapped to the player", _flat(rig.global_position, player.global_position) < 0.3)

	# Checkpoints: touching one lights it and sets the respawn point.
	var cp_scene: PackedScene = load("res://world/interactables/checkpoint/checkpoint.tscn")
	var cp_a = cp_scene.instantiate()
	cp_a.id = &"a"
	root.add_child(cp_a)
	cp_a.global_position = Vector3(8, 0, 0)
	var cp_b = cp_scene.instantiate()
	cp_b.id = &"b"
	root.add_child(cp_b)
	cp_b.global_position = Vector3(-8, 0, 0)
	cp_b.rotation.y = PI / 2.0
	await _frames(3)
	_check("checkpoints start dim", not cp_a.is_active and not cp_b.is_active)
	player.global_position = Vector3(8, 0.05, 0)
	await _frames(5)
	_check("touching A lights it", cp_a.is_active)
	_check("GameState remembers A", game_state.has_respawn_point and game_state.checkpoint_id == &"a")
	player.global_position = Vector3(-8, 0.05, 0)
	await _frames(5)
	_check("touching B lights B and dims A", cp_b.is_active and not cp_a.is_active)
	_check("GameState moved to B", game_state.checkpoint_id == &"b")

	# Die away from B: come back at B, facing its way.
	player.global_position = Vector3(0, 0.05, 10)
	await _frames(5)
	player.health.kill()
	await _frames(2)
	_check("kill() works through i-frames", player.health.is_dead() and _state() == &"Dead")
	await _wait_respawn(5.0)
	_check("respawned at checkpoint B", _flat(player.global_position, Vector3(-8, 0, 0)) < 0.1)
	_check("faces the checkpoint's +Z", absf(angle_difference(player.rotation.y, PI / 2.0)) < 0.05)

	# Falling out of the map counts as death.
	await _frames(40)  # i-frames are real time; kill() ignores them anyway
	var deaths_before: int = log_died[0]
	player.global_position = Vector3(30, -50, 30)
	await _frames(3)
	_check("falling below fall_death_height kills", log_died[0] == deaths_before + 1)
	await _wait_respawn(5.0)
	_check("and respawns at B", _flat(player.global_position, Vector3(-8, 0, 0)) < 0.1)

	# HP given back from elsewhere while dead (old test scenes): the player stands up.
	await _frames(40)
	player.health.kill()
	await _frames(2)
	player.health.reset()
	await _frames(2)
	_check("healed while dead stands up in Idle", _state() == &"Idle")
	var pos_up: Vector3 = player.global_position
	var until := Time.get_ticks_msec() + 3000  # past GameState's respawn delay
	while Time.get_ticks_msec() < until:
		await physics_frame
	_check("the later respawn request does nothing", _state() == &"Idle" and _flat(player.global_position, pos_up) < 0.1)

	# A scene change forgets the checkpoint.
	game_state.clear_respawn_point()
	_check("clear_respawn_point forgets it", not game_state.has_respawn_point)

	print("DONE, failures: %d" % failures)
	quit(1 if failures > 0 else 0)
