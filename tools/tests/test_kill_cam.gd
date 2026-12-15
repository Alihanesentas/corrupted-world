extends SceneTree
## Headless test for the kill cam (4.13): only a killing combo finisher by the
## player with no other living enemy near triggers it; it slows the game through
## GameTime and brings the camera in with punch_in, then both go back to normal.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_kill_cam.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Everything is loaded at run time and kept untyped: compiling these scripts with
## this one would happen before the Events autoload exists.

var failures := 0
var events: Node
var game_time: Node
var player
var kill_cam
var dummy_hurt
var triggers := [0]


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


## Fires a hit the way Hurtbox would, with `attack` as the player's current hit.
func _hit(attack, killed: bool, hitbox = null) -> void:
	kill_cam._ready_at_ms = 0  # ignore the cooldown between checks
	game_time.clear()
	player.combat.current = attack
	events.hit_landed.emit(hitbox if hitbox else player.combat.hitbox, dummy_hurt, killed)


func _run() -> void:
	events = root.get_node(^"Events")
	game_time = root.get_node(^"GameTime")
	game_time.hit_stop_scale = 1.0  # keep hitstop out of the slow-motion checks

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
	player.global_position = Vector3(0, 0.05, 0)
	var rig = load("res://camera/camera_rig.tscn").instantiate()
	rig.target = player
	rig.look_ahead_ratio = 0.0
	root.add_child(rig)
	var dummy = load("res://combat/training_dummy.tscn").instantiate()
	root.add_child(dummy)
	dummy.global_position = Vector3(0, 0, 2)
	dummy_hurt = dummy.get_node("Hurtbox")
	for i in 10:
		await physics_frame
	player.combat.camera_rig = rig
	kill_cam = player.get_node("KillCam")
	kill_cam.triggered.connect(func(_v: Node3D) -> void: triggers[0] += 1)

	var finisher := AttackData.new()  # no next_attack: last hit of a combo
	var opener := AttackData.new()
	opener.next_attack = finisher

	_hit(opener, true)
	_check("a killing hit that is not the finisher does nothing", triggers[0] == 0)
	_hit(finisher, false)
	_check("a finisher that does not kill does nothing", triggers[0] == 0)
	var enemy_hitbox = load("res://components/hitbox.gd").new()
	root.add_child(enemy_hitbox)
	_hit(finisher, true, enemy_hitbox)
	_check("a hit that is not the player's does nothing", triggers[0] == 0)

	# Another living enemy near the victim blocks it; a dead one does not.
	var other := Node3D.new()
	other.add_to_group(&"enemy")
	var other_health = load("res://components/health_component.gd").new()
	other_health.name = "HealthComponent"
	other.add_child(other_health)
	root.add_child(other)
	other.global_position = Vector3(3, 0, 2)
	_hit(finisher, true)
	_check("a living enemy within the radius blocks it", triggers[0] == 0)
	other_health.kill()
	_hit(finisher, true)
	_check("a dead enemy nearby does not block it", triggers[0] == 1)
	game_time.clear()
	other.queue_free()
	await _wait_real(1.2)

	# The real one: slow motion and the close-up, then back to normal.
	var normal_distance: float = rig.distance
	_hit(finisher, true)
	_check("triggers on a killing finisher with nobody near", triggers[0] == 2)
	_check("game slows to slow_scale", is_equal_approx(Engine.time_scale, kill_cam.slow_scale))
	_check("camera is in the close-up", rig.is_punching())
	await _wait_real(0.5)
	_check("camera came in (%.1f m)" % rig.distance, rig.distance < normal_distance - 3.0)
	_check("view moved toward the fight", rig.global_position.z > 0.4)
	await _wait_real(0.6)
	_check("speed back to normal after duration", is_equal_approx(Engine.time_scale, 1.0))
	_check("close-up over", not rig.is_punching())
	await _wait_real(1.0)
	_check("camera back near its normal distance (%.1f m)" % rig.distance, absf(rig.distance - normal_distance) < 1.0)

	# Cooldown: a second kill right after does not trigger again.
	_hit(finisher, true)
	game_time.clear()
	var count: int = triggers[0]
	player.combat.current = finisher
	events.hit_landed.emit(player.combat.hitbox, dummy_hurt, true)
	_check("cooldown stops a second kill cam right after", triggers[0] == count)

	game_time.clear()
	print("DONE, failures: %d" % failures)
	quit(1 if failures > 0 else 0)
