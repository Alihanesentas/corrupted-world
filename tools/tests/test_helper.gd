extends SceneTree
## Headless test for the Helper (6.2) on the real map with a stand-in player in the hub:
## Follow waits when close, walks after a player who moves away, runs when far behind,
## stays put inside the start distance, and jumps to a player who is hopelessly far.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_helper.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Every _check below; fewer means a script error skipped some.
const EXPECTED_CHECKS := 21
## Walking runs four times faster than real time.
const FAST := 4.0

## Loaded at run time: the world and the helper name autoloads (Events), which do not exist
## yet when this script is compiled (architecture.md, tests).
var failures := 0
var checks := 0
var hub: Vector3
## A spot in another region, far beyond the teleport distance.
var far_spot: Vector3
var player: CharacterBody3D
var helper: CharacterBody3D


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var world: Node3D = load("res://world/world.tscn").instantiate()
	root.add_child(world)
	root.add_child(load("res://world/navigation/world_navigation.tscn").instantiate())
	hub = (world.get_node("Navigation/Hub") as Node3D).global_position
	far_spot = (world.get_node("Navigation/Memory") as Node3D).global_position + Vector3(0, 0.1, 0)
	player = CharacterBody3D.new()
	player.add_to_group("player")
	player.collision_layer = 2
	root.add_child(player)
	player.global_position = hub + Vector3(6, 0.1, 0)
	helper = load("res://npcs/helper/helper.tscn").instantiate()
	root.add_child(helper)
	helper.global_position = hub + Vector3(6, 0.1, 2)
	await _wait(1.0)
	await _test_sense()
	Engine.time_scale = FAST
	await _test_hide()
	player.global_position = hub + Vector3(6, 0.1, 0)
	helper.global_position = hub + Vector3(6, 0.1, 2)
	await _wait(1.0)
	await _test_follow()
	Engine.time_scale = 1.0
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _check(label: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


## Waits game seconds (scaled by Engine.time_scale).
func _wait(seconds: float) -> void:
	await create_timer(seconds, true, true).timeout


func _test_follow() -> void:
	var start := helper.global_position
	await _wait(1.5)
	_check("waits while the player is close", helper.global_position.distance_to(start) < 0.3)

	# Player steps 12 m away: the helper runs, then walks the last metres, then stops close.
	player.global_position = hub + Vector3(-6, 0.1, 0)
	var top_speed := 0.0
	for i in 40:
		await _wait(0.15)
		top_speed = maxf(top_speed, Vector2(helper.velocity.x, helper.velocity.z).length())
	var d: float = helper.distance_to_player()
	_check("caught up with a player 12 m away (%.1f m)" % d, d <= helper.follow_start_distance)
	_check("ran while far behind (top %.1f m/s)" % top_speed, top_speed > helper.walk_speed + 0.5)

	# A small step (inside the start distance) does not make it move.
	var rest := helper.global_position
	player.global_position += Vector3(0, 0, 1.0)
	await _wait(1.5)
	_check("stays put when the player shuffles", helper.global_position.distance_to(rest) < 0.3)

	# Hopelessly far: it appears next to the player.
	player.global_position = far_spot
	await _wait(0.3)
	d = helper.distance_to_player()
	_check("jumps to a player in another region (%.1f m)" % d, d <= helper.follow_distance + 0.5)


## A stand-in enemy: in the "enemy" group on the enemy layer, with health and an alarm.
func _make_enemy(at: Vector3) -> CharacterBody3D:
	var enemy := CharacterBody3D.new()
	enemy.add_to_group("enemy")
	enemy.collision_layer = 4
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.position.y = 0.9
	enemy.add_child(shape)
	var health: Node = load("res://components/health_component.gd").new()
	health.name = "HealthComponent"
	enemy.add_child(health)
	var alarm: Node3D = load("res://ai/enemy_alarm.gd").new()
	alarm.name = "EnemyAlarm"
	enemy.add_child(alarm)
	root.add_child(enemy)
	enemy.global_position = at
	return enemy


func _test_sense() -> void:
	# Only the senses here: the states would make the helper run away from the test enemies.
	helper.state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	helper.navigation.process_mode = Node.PROCESS_MODE_DISABLED
	var sense: Node = helper.threat_sense
	var eye: Vector3 = helper.global_position
	var forward: Vector3 = -helper.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var enemy := _make_enemy(eye + forward * 9.0)
	await _wait(0.5)
	_check("sees an enemy 9 m away in the open", sense.nearest_threat() == enemy and sense.is_alert)
	_check("9 m is not danger yet", not sense.in_danger)

	enemy.global_position = eye + forward * 4.0
	await _wait(0.5)
	_check("an enemy 4 m away is danger", sense.in_danger)

	var wall := StaticBody3D.new()
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	box.shape.size = Vector3(6, 3, 0.4)
	wall.add_child(box)
	root.add_child(wall)
	wall.global_position = eye + forward * 2.0 + Vector3.UP * 1.5
	wall.look_at(wall.global_position + forward)
	await _wait(0.5)
	_check("does not see an enemy behind a wall", sense.visible_threats.is_empty())
	_check("but remembers where it just was", sense.nearest_threat() == enemy and sense.in_danger)
	await _wait(sense.forget_time + 0.3)
	_check("forgets it after forget_time", sense.nearest_threat() == null and not sense.in_danger)
	wall.queue_free()
	await _wait(0.5)

	enemy.get_node("HealthComponent").kill()
	await _wait(0.5)
	_check("ignores a dead enemy", sense.nearest_threat() == null)
	enemy.queue_free()

	# A remembered enemy that is removed from the scene is dropped from every list at once
	# (a freed key in the memory used to error on every check).
	var removed := _make_enemy(eye + forward * 6.0)
	await _wait(0.5)
	var was_seen: bool = sense.nearest_threat() == removed
	removed.queue_free()
	await _wait(0.5)
	_check("a seen enemy removed from the scene is forgotten cleanly",
			was_seen and sense.known_threats.is_empty() and sense._last_seen.is_empty()
			and sense._forget_left.is_empty())

	# Another enemy out of sight (behind the helper, beyond the cone) raises an alarm.
	var caller := _make_enemy(eye - forward * 8.0 + Vector3(0, 0, 0))
	await _wait(0.3)
	sense.sight_angle_deg = 60.0
	caller.get_node("EnemyAlarm").raise(player.global_position)
	await _wait(0.5)
	_check("an enemy alarm makes it alert without seeing anyone", sense.is_alert and sense.nearest_threat() == null)
	await _wait(sense.alarm_memory + 0.5)
	_check("calms down after the alarm memory runs out", not sense.is_alert)
	sense.sight_angle_deg = 220.0
	caller.queue_free()
	await _wait(0.3)
	helper.state_machine.process_mode = Node.PROCESS_MODE_INHERIT
	helper.navigation.process_mode = Node.PROCESS_MODE_INHERIT


func _make_wall(at: Vector3, size: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	box.shape.size = size
	wall.add_child(box)
	root.add_child(wall)
	wall.global_position = at + Vector3.UP * size.y / 2.0
	return wall


func _state() -> StringName:
	return helper.state_machine.get_current_name()


func _test_hide() -> void:
	var finder: Node = helper.hide_finder
	var from: Vector3 = helper.global_position
	# Enemy 8 m east, a wall 6 m west: the best spot is behind the wall (out of sight).
	var enemy := _make_enemy(from + Vector3(8, 0, 0))
	var wall := _make_wall(from + Vector3(-5, 0, 0), Vector3(0.5, 3, 6))
	await _wait(0.3)
	var threats: Array[Node3D] = [enemy]
	var spot: Vector3 = finder.find(from, threats)
	_check("finder picks a spot out of the enemy's sight", finder.is_hidden(spot, threats))
	_check("the spot is away from the enemy (%.1f m)" % spot.distance_to(enemy.global_position),
		spot.distance_to(enemy.global_position) > from.distance_to(enemy.global_position))

	var marker := Marker3D.new()
	marker.add_to_group("hide_spot")
	root.add_child(marker)
	marker.global_position = from + Vector3(-6.5, 0, 2.0)
	spot = finder.find(from, threats)
	_check("prefers a HideSpot marker behind the wall (%.1f m off)" % spot.distance_to(marker.global_position),
		spot.distance_to(marker.global_position) < 1.0)
	marker.queue_free()

	# The enemy walks up to 4 m: the helper hides and ends up out of reach.
	var ahead: Vector3 = -helper.global_basis.z
	ahead.y = 0.0
	enemy.global_position = helper.global_position + ahead.normalized() * 4.0
	await _wait(0.5)
	_check("a close enemy sends it to Hide (state %s)" % _state(), _state() == &"Hide")
	await _wait(4.0)
	var d: float = Vector2(helper.global_position.x - enemy.global_position.x,
		helper.global_position.z - enemy.global_position.z).length()
	var hidden: bool = finder.is_hidden(helper.global_position, threats)
	_check("hid out of reach (%.1f m from the enemy, out of sight %s)" % [d, hidden],
		d > helper.threat_sense.danger_radius)

	enemy.queue_free()
	wall.queue_free()
	await _wait(helper.threat_sense.alarm_memory + 1.0)
	_check("back to Follow when the fight is over (state %s)" % _state(), _state() == &"Follow")

