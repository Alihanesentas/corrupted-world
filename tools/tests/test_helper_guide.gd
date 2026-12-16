extends SceneTree
## Headless test for the Helper's Guide (6.2, x 15 Dec) on the real map with a stand-in
## player in the hub and one GuideWaypoint in Memory. Checks: a moving player keeps it in
## Follow; a still player sends it to Guide with the waypoint's label; it walks toward the
## goal, waits when the player falls behind, goes on when the player catches up; a fight
## (alert) ends guiding; the region being repaired ends it; with no open waypoint it stays
## in Follow.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_helper_guide.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Every _check below; fewer means a script error skipped some.
const EXPECTED_CHECKS := 11
## Game runs this many times faster than real time.
const FAST := 4.0

## Loaded at run time: they name autoloads (Events), which do not exist yet when this
## script is compiled (architecture.md, tests).
var failures := 0
var checks := 0
var hub: Vector3
var events: Node
var player: CharacterBody3D
var helper: CharacterBody3D
var waypoint: Marker3D


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	events = root.get_node("Events")
	var world: Node3D = load("res://world/world.tscn").instantiate()
	root.add_child(world)
	root.add_child(load("res://world/navigation/world_navigation.tscn").instantiate())
	hub = (world.get_node("Navigation/Hub") as Node3D).global_position
	player = CharacterBody3D.new()
	player.add_to_group("player")
	player.collision_layer = 2
	root.add_child(player)
	player.global_position = hub + Vector3(6, 0.1, 0)
	helper = load("res://npcs/helper/helper.tscn").instantiate()
	root.add_child(helper)
	helper.global_position = hub + Vector3(6, 0.1, 2)
	waypoint = load("res://npcs/helper/guide_waypoint.gd").new()
	waypoint.region_id = &"memory"
	root.add_child(waypoint)
	waypoint.global_position = (world.get_node("Navigation/Memory") as Node3D).global_position
	await _wait(1.0)
	Engine.time_scale = FAST
	await _test_moving_player()
	await _test_start()
	await _test_wait_and_resume()
	await _test_fight_ends_it()
	await _test_repaired()
	Engine.time_scale = 1.0
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _test_moving_player() -> void:
	# Velocity only: the stand-in does not really move, but counts as walking.
	player.velocity = Vector3(2, 0, 0)
	await _wait(6.0)
	_check("a walking player: no guiding", _state() == &"Follow")
	player.velocity = Vector3.ZERO


func _test_start() -> void:
	await _wait(4.5)
	_check("a player still for 4 s: Guide", _state() == &"Guide")
	_check("label shows the goal", helper.guide_label.visible and helper.guide_label.text == "> MEMORY")


func _test_wait_and_resume() -> void:
	var start := _flat(helper.global_position, waypoint.global_position)
	await _wait(5.0)
	_check("walked toward the goal", _flat(helper.global_position, waypoint.global_position) < start - 2.0)
	var guide: Node = helper.state_machine.get_node("Guide")
	var lead: float = helper.distance_to_player()
	_check("waits when the player is behind", guide.is_waiting() and lead < guide.wait_distance + 1.5)
	_check("stands still while waiting", Vector2(helper.velocity.x, helper.velocity.z).length() < 0.2)
	# The player catches up (stands right behind it).
	var back := (helper.global_position - waypoint.global_position)
	back.y = 0.0
	player.global_position = helper.global_position + back.normalized() * 2.0
	var before := _flat(helper.global_position, waypoint.global_position)
	# Checked soon: a little later it is 6 m ahead again and waits again (as it should).
	await _wait(0.75)
	_check("goes on when the player catches up",
			not guide.is_waiting() and _flat(helper.global_position, waypoint.global_position) < before - 0.5)


func _test_fight_ends_it() -> void:
	# A nearby enemy raises the alarm: a fight is on, so it stops leading.
	helper.get_node("EnemyAlarm").alarm_received.emit(player.global_position, null)
	await _wait(0.5)
	_check("a fight (alarm) ends guiding", _state() == &"Follow" and not helper.guide_label.visible)
	# The alarm fades (4 s), then the still player sends it to Guide again.
	await _wait(9.0)
	_check("after the fight it leads again", _state() == &"Guide")


func _test_repaired() -> void:
	events.region_repaired.emit(&"memory")
	await _wait(0.5)
	_check("region repaired: back to Follow", _state() == &"Follow" and not helper.guide_label.visible)
	await _wait(6.0)
	_check("no open waypoint: stays in Follow", _state() == &"Follow")


func _state() -> StringName:
	return helper.state_machine.get_current_name()


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _check(label: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


## Waits game seconds (scaled by Engine.time_scale).
func _wait(seconds: float) -> void:
	await create_timer(seconds, true, true).timeout
