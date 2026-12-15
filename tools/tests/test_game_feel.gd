extends SceneTree
## Headless test for game feel (4.7): GameTime requests (slowest wins, ends on
## real time), hitstop from Events.hit_landed with the kill and player-hurt
## multipliers, camera trauma (add, cap, decay) and the player's knockback.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_game_feel.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Everything is loaded at run time and kept untyped: compiling these scripts with
## this one would happen before the Events autoload exists.

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _wait_real(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame


func _game_time() -> Node:
	return root.get_node(^"GameTime")


func _events() -> Node:
	return root.get_node(^"Events")


func _run() -> void:
	var gt := _game_time()

	# Requests: the slowest wins, normal speed returns when all end.
	gt.request(0.5, 0.3)
	var short_id: int = gt.request(0.1, 0.1)
	_check("slowest request wins", is_equal_approx(Engine.time_scale, 0.1))
	gt.cancel(short_id)
	_check("cancel falls back to the other request", is_equal_approx(Engine.time_scale, 0.5))
	await _wait_real(0.4)
	_check("speed returns to 1 after the request ends", is_equal_approx(Engine.time_scale, 1.0))
	_check("no request left", not gt.is_slowed())

	# A speed set from outside (tests, a future fast-forward) survives a hitstop.
	Engine.time_scale = 4.0
	gt.request(0.5, 0.1)
	_check("scales are relative to the outside speed", is_equal_approx(Engine.time_scale, 2.0))
	await _wait_real(0.2)
	_check("outside speed comes back", is_equal_approx(Engine.time_scale, 4.0))
	gt.request(0.5, 0.1)
	Engine.time_scale = 3.0  # changed while slowed
	await _wait_real(0.2)
	_check("a speed changed during the slow-down is kept", is_equal_approx(Engine.time_scale, 3.0))
	Engine.time_scale = 1.0

	# Floor + player + camera for the hit checks.
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20, 1, 20)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	root.add_child(floor_body)
	var player = load("res://player/player.tscn").instantiate()
	root.add_child(player)
	player.global_position = Vector3(0, 0.05, 0)
	var rig = load("res://camera/camera_rig.tscn").instantiate()
	rig.target = player
	rig.look_ahead_ratio = 0.0
	root.add_child(rig)
	for i in 20:
		await physics_frame

	# An enemy-side hitbox 1 m to the -X side of the player.
	var hitbox = load("res://components/hitbox.gd").new()
	hitbox.damage = 1
	hitbox.knockback = 5.0
	hitbox.hit_stop = 0.06
	hitbox.shake = 0.3
	root.add_child(hitbox)
	hitbox.global_position = Vector3(-1, 0.5, 0)

	# A training-dummy hurtbox (not the player) for the plain hitstop length.
	var dummy_hurt = load("res://components/hurtbox.gd").new()
	root.add_child(dummy_hurt)
	var start := Time.get_ticks_msec()
	_events().hit_landed.emit(hitbox, dummy_hurt, false)
	_check("hit_landed starts a hitstop", gt.is_slowed() and Engine.time_scale < 0.1)
	while gt.is_slowed() and Time.get_ticks_msec() - start < 1000:
		await process_frame
	var plain_ms: int = Time.get_ticks_msec() - start
	_check("plain hitstop lasts about hit_stop (%d ms)" % plain_ms, plain_ms >= 50 and plain_ms < 110)

	start = Time.get_ticks_msec()
	_events().hit_landed.emit(hitbox, dummy_hurt, true)
	while gt.is_slowed() and Time.get_ticks_msec() - start < 1000:
		await process_frame
	var kill_ms: int = Time.get_ticks_msec() - start
	_check("killing hit stops longer (%d ms)" % kill_ms, kill_ms > plain_ms + 20)
	gt.clear()

	# Camera trauma: added from the hit, player hurt multiplied, capped at 1, fades.
	rig.trauma = 0.0
	_events().hit_landed.emit(hitbox, dummy_hurt, false)
	_check("hit adds its shake as trauma", is_equal_approx(rig.trauma, 0.3))
	rig.add_trauma(5.0)
	_check("trauma is capped at 1", is_equal_approx(rig.trauma, 1.0))
	gt.clear()
	await _wait_real(0.2)
	_check("camera lens is offset while shaking", absf(rig.camera.h_offset) + absf(rig.camera.v_offset) > 0.0)
	await _wait_real(0.6)
	_check("trauma fades in under a second", rig.trauma == 0.0)
	await process_frame
	_check("lens back in place after the shake", rig.camera.h_offset == 0.0 and rig.camera.v_offset == 0.0)

	# Player hit for real: overlap the player's hurtbox with the active hitbox.
	gt.hit_stop_scale = 1.0  # keep physics running at full speed for the knockback check
	rig.trauma = 0.0
	var x0: float = player.global_position.x
	hitbox.collision_layer = 1 << 5  # enemy_hitbox (6)
	var hit_shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.8
	hit_shape.shape = sphere
	hitbox.add_child(hit_shape)
	hitbox.set_active(true)
	for i in 4:
		await physics_frame
	hitbox.set_active(false)
	_check("player took the hit", player.health.current_hp < player.health.max_hp)
	_check("player hurt shakes harder than the hit's own shake", rig.trauma > 0.3)
	for i in 20:
		await physics_frame
	var pushed: float = player.global_position.x - x0
	_check("player is pushed away from the hitbox (%.2f m)" % pushed, pushed > 0.3)
	_check("knockback fades: player stops", absf(player.velocity.x) < 0.1)
	var x1: float = player.global_position.x
	for i in 10:
		await physics_frame
	_check("no drift after the push", absf(player.global_position.x - x1) < 0.02)

	Engine.time_scale = 1.0
	print("DONE, failures: %d" % failures)
	quit(1 if failures > 0 else 0)
