extends SceneTree
## Headless test for the Helper (6.2) on the real map with a stand-in player in the hub:
## Follow waits when close, walks after a player who moves away, runs when far behind,
## stays put inside the start distance, and jumps to a player who is hopelessly far.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_helper.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Every _check below; fewer means a script error skipped some.
const EXPECTED_CHECKS := 5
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
	Engine.time_scale = FAST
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
