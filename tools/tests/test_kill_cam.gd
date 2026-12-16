extends SceneTree
## Headless test for the kill cam (4.13, x 16 Dec 2026): only a killing hit by the player
## with a crowd of living enemies near the victim may trigger it, by chance and with a
## cooldown; it slows the game through GameTime for a moment and never moves the camera.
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

	var attack := AttackData.new()
	kill_cam.chance = 1.0  # the dice are checked on their own at the end

	_hit(attack, false)
	_check("a hit that does not kill does nothing", triggers[0] == 0)
	var enemy_hitbox = load("res://components/hitbox.gd").new()
	root.add_child(enemy_hitbox)
	_hit(attack, true, enemy_hitbox)
	_check("a hit that is not the player's does nothing", triggers[0] == 0)
	_hit(attack, true)
	_check("a kill with nobody near does nothing", triggers[0] == 0)

	# A crowd: crowd_min living enemies near the victim.
	var crowd := []
	for i in kill_cam.crowd_min:
		var other := Node3D.new()
		other.add_to_group(&"enemy")
		var health = load("res://components/health_component.gd").new()
		health.name = "HealthComponent"
		other.add_child(health)
		root.add_child(other)
		other.global_position = Vector3(2 + i, 0, 2)
		crowd.append(health)
	crowd[0].kill()
	_hit(attack, true)
	_check("dead enemies do not count toward the crowd", triggers[0] == 0)
	crowd[0].reset()

	var normal_distance: float = rig.distance
	_hit(attack, true)
	_check("triggers on a kill in a crowd", triggers[0] == 1)
	_check("game slows to slow_scale", is_equal_approx(Engine.time_scale, kill_cam.slow_scale))
	_check("no camera close-up", not rig.is_punching())
	await _wait_real(kill_cam.duration + 0.1)
	_check("speed back to normal after duration", is_equal_approx(Engine.time_scale, 1.0))
	_check("camera distance untouched (%.1f m)" % rig.distance, absf(rig.distance - normal_distance) < 0.1)

	# Cooldown: a second crowd kill right after does not trigger again.
	game_time.clear()
	player.combat.current = attack
	events.hit_landed.emit(player.combat.hitbox, dummy_hurt, true)
	_check("cooldown stops a second slow motion right after", triggers[0] == 1)

	# The dice: with chance 0 a crowd kill never slows.
	kill_cam.chance = 0.0
	for i in 20:
		_hit(attack, true)
	_check("chance 0 never triggers", triggers[0] == 1)

	game_time.clear()
	print("DONE, failures: %d" % failures)
	quit(1 if failures > 0 else 0)
