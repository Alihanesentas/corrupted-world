extends SceneTree
## Headless regression test (x, 17 Dec 2026): an enemy in a takedown stays where it is.
## A Bug chasing the player is staggered and taken down; from the window opening to the
## killing blow it must not slide away (its navigation agent's avoidance used to keep
## moving the body although the AI nodes were frozen, so the player struck at air).
## Uses world/interactables/interactable_test.tscn plus the walk map.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_takedown_hold.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Everything that touches Events is loaded at run time and kept untyped.

const SCENE_PATH := "res://world/interactables/interactable_test.tscn"
const NAV_PATH := "res://world/navigation/world_navigation.tscn"
const BUG_PATH := "res://enemies/bug/bug.tscn"

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _run() -> void:
	var scene: Node3D = (load(SCENE_PATH) as PackedScene).instantiate()
	root.add_child(scene)
	root.add_child((load(NAV_PATH) as PackedScene).instantiate())
	var player = scene.get_node(^"Player")
	await _frames(20)
	var bug = (load(BUG_PATH) as PackedScene).instantiate()
	root.add_child(bug)
	bug.global_position = player.global_position + Vector3(0, 0, 6)
	# Let it notice the player and run at them for a moment, so its agent has speed.
	var run_end := Time.get_ticks_msec() + 1200
	while Time.get_ticks_msec() < run_end:
		await physics_frame
	var target = bug.get_node(^"TakedownTarget")
	bug.health.take_damage(bug.health.current_hp - 2)
	await _frames(2)
	_check("the window opens", target.is_open())
	var start: Vector3 = bug.global_position
	var drift_window := 0.0
	var window_end := Time.get_ticks_msec() + 400
	while Time.get_ticks_msec() < window_end:
		await physics_frame
		drift_window = maxf(drift_window, _flat(bug.global_position, start))
	_check("staggered Bug stays put (moved %.2f m)" % drift_window, drift_window < 0.15)

	player.global_position = bug.global_position + Vector3(0, 0, -2.0)
	await _frames(2)
	start = bug.global_position
	_check("the takedown starts", player.takedown.start(target))
	var drift := 0.0
	var end := Time.get_ticks_msec() + 8000
	while player.state_machine.get_current_name() == &"Takedown" and Time.get_ticks_msec() < end:
		await physics_frame
		if target.phase == 2:  # LOCKED: until the killing blow
			drift = maxf(drift, _flat(bug.global_position, start))
	_check("Bug stays put during the takedown (moved %.2f m)" % drift, drift < 0.15)

	print("DONE, failures: %d" % failures)
	quit(1 if failures > 0 else 0)
