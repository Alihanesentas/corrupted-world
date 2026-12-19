extends SceneTree
## Headless test for the Helper's Assist (6.2, x 16 Dec) on the real map, with a stand-in
## player and a real Bug whose AI is switched off (so it stands still). Checks: only the
## player's hits pick the target; the Helper aims, fires a LagBolt and the Bug lags; the
## cooldown holds a second shot back; a wall blocks the shot; a bolt fired into a wall
## fizzles; a target that dies while it aims sends it back without a shot; an enemy coming
## close while it aims sends it to Hide without a shot.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_helper_assist.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Every _check below; fewer means a script error skipped some.
const EXPECTED_CHECKS := 13

## Loaded at run time: they name autoloads (Events), which do not exist yet when this
## script is compiled (architecture.md, tests).
var failures := 0
var checks := 0
var hub: Vector3
var events: Node
var lag: GDScript
var player: CharacterBody3D
var player_hitbox: Area3D
var helper: CharacterBody3D
var bug: CharacterBody3D


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	events = root.get_node("Events")
	lag = load("res://npcs/helper/assist/lag_effect.gd")
	var world: Node3D = load("res://world/world.tscn").instantiate()
	root.add_child(world)
	root.add_child(load("res://world/navigation/world_navigation.tscn").instantiate())
	hub = (world.get_node("Navigation/Hub") as Node3D).global_position
	player = CharacterBody3D.new()
	player.add_to_group("player")
	player.collision_layer = 2
	player_hitbox = load("res://components/hitbox.gd").new()
	player.add_child(player_hitbox)
	root.add_child(player)
	player.global_position = hub + Vector3(6, 0.1, 0)
	helper = load("res://npcs/helper/helper.tscn").instantiate()
	root.add_child(helper)
	helper.global_position = hub + Vector3(6, 0.1, 2)
	bug = load("res://enemies/bug/bug.tscn").instantiate()
	root.add_child(bug)
	bug.global_position = hub + Vector3(6, 0.1, 10)
	# Its AI and walking off: it stands where it was put (LagEffect keeps the mode it found).
	for node_name in ["StateMachine", "EnemyNavigation", "Perception"]:
		bug.get_node(node_name).process_mode = Node.PROCESS_MODE_DISABLED
	await _wait(1.5)
	await _test_target()
	await _test_shot()
	await _test_cooldown()
	await _test_wall()
	await _test_bolt_into_wall()
	await _test_target_lost_while_aiming()
	await _test_danger_while_aiming()
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _test_target() -> void:
	var tracker: Node3D = helper.assist
	_check("no target before any hit", tracker.target == null)
	# The Bug's own hitbox on its own hurtbox: not the player's hit.
	events.hit_landed.emit(bug.get_node("AttackHitbox"), _hurtbox(), false)
	_check("a hit not from the player is ignored", tracker.target == null)
	_check("Helper follows while it has no target", _state() == &"Follow")


func _test_shot() -> void:
	_player_hits_bug()
	_check("the player's hit makes the Bug the target", helper.assist.target == bug)
	var states := await _watch_states(1.5)
	_check("Follow -> Assist -> Follow", states == [&"Follow", &"Assist", &"Follow"])
	await _wait(0.5)
	_check("the bolt reached the Bug: it lags", _effect() != null)
	_check("cooldown started", not helper.assist.is_ready())


func _test_cooldown() -> void:
	_player_hits_bug()
	var states := await _watch_states(2.0)
	_check("no second shot during the cooldown", not states.has(&"Assist"))


func _test_wall() -> void:
	var wall := _make_wall(hub + Vector3(6, 0, 6), Vector3(6, 3, 0.5))
	await _wait(0.2)
	helper.assist._cooldown_left = 0.0
	_player_hits_bug()
	_check("a wall in between: no shootable target", helper.assist.shootable_target() == null)
	var states := await _watch_states(1.0)
	_check("a wall in between: it does not aim", not states.has(&"Assist"))
	wall.queue_free()


func _test_bolt_into_wall() -> void:
	_clear_effect()
	var wall := _make_wall(hub + Vector3(6, 0, 6), Vector3(6, 3, 0.5))
	await _wait(0.2)
	var bolt_scene: PackedScene = load("res://npcs/helper/assist/lag_bolt.tscn")
	var bolt: Node3D = load("res://npcs/helper/assist/lag_bolt.gd").fire(
			bolt_scene, root, helper.global_position + Vector3.UP * 0.9, bug)
	var result: Array = []
	bolt.finished.connect(func(enemy: Node3D) -> void: result.append(enemy))
	await _wait(1.0)
	_check("a bolt into a wall fizzles: no lag", result == [null] and _effect() == null)
	wall.queue_free()
	await _wait(0.2)


## The tracker drops a dead target while its body still lies there (a valid node).
func _test_target_lost_while_aiming() -> void:
	helper.assist._cooldown_left = 0.0
	_player_hits_bug()
	var seen := false
	for i in 30:
		await physics_frame
		if _state() == &"Assist":
			seen = true
			break
	helper.assist._forget()
	for i in 5:
		await physics_frame
	_check("target lost while aiming: back to Follow, no shot",
			seen and _state() == &"Follow" and helper.assist.is_ready())


func _test_danger_while_aiming() -> void:
	helper.assist._cooldown_left = 0.0
	_player_hits_bug()
	var seen := false
	for i in 30:
		await physics_frame
		if _state() == &"Assist":
			seen = true
			break
	var close := _make_enemy(helper.global_position + Vector3(2.5, 0, 0))
	var states := await _watch_states(1.0)
	_check("an enemy close while aiming: Hide, no shot",
			seen and states.has(&"Hide") and helper.assist.is_ready())
	close.queue_free()


func _player_hits_bug() -> void:
	events.hit_landed.emit(player_hitbox, _hurtbox(), false)


func _hurtbox() -> Area3D:
	return bug.get_node("Hurtbox")


## The Helper's states, in order, over the given seconds (repeats left out).
func _watch_states(seconds: float) -> Array[StringName]:
	var seen: Array[StringName] = [_state()]
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await physics_frame
		if _state() != seen.back():
			seen.append(_state())
	return seen


func _effect() -> Node:
	for child in bug.get_children():
		if child.get_script() == lag and not child.is_queued_for_deletion():
			return child
	return null


func _clear_effect() -> void:
	var effect := _effect()
	if effect:
		effect._end()


func _state() -> StringName:
	return helper.state_machine.get_current_name()


func _make_enemy(at: Vector3) -> CharacterBody3D:
	var enemy := CharacterBody3D.new()
	enemy.add_to_group("enemy")
	enemy.collision_layer = 4
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.position.y = 0.9
	enemy.add_child(shape)
	root.add_child(enemy)
	enemy.global_position = at
	return enemy


func _make_wall(at: Vector3, size: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	box.shape.size = size
	wall.add_child(box)
	root.add_child(wall)
	wall.global_position = at + Vector3.UP * size.y / 2.0
	return wall


func _check(label: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


func _wait(seconds: float) -> void:
	await create_timer(seconds, true, true).timeout
