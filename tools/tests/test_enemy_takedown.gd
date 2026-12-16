extends SceneTree
## Headless test for a takedown on a real Bug with the real player (4.14 on 5.4), next to a
## terminal: the window gives the player the takedown prompt and hides the terminal's [E] Use,
## the player's takedown kills the Bug through its own died -> Dead path, and [E] Use comes back.
## Uses world/interactables/interactable_test.tscn plus the walk map.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_enemy_takedown.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const SCENE_PATH := "res://world/interactables/interactable_test.tscn"
const NAV_PATH := "res://world/navigation/world_navigation.tscn"
const BUG_PATH := "res://enemies/bug/bug.tscn"
## Every _check below; fewer means a script error skipped some.
const EXPECTED_CHECKS := 8

var failures := 0
var checks := 0
var events: Node
## Last target Events.takedown_prompt named (null = prompt gone).
var prompted: Object = null


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	events = root.get_node(^"Events")
	events.takedown_prompt.connect(func(target: Object, _s: float) -> void:
		prompted = target)
	var scene: Node3D = (load(SCENE_PATH) as PackedScene).instantiate()
	root.add_child(scene)
	root.add_child((load(NAV_PATH) as PackedScene).instantiate())
	var player: Node3D = scene.get_node(^"Player")
	var terminal: Area3D = scene.get_node(^"Items/Terminal/Interactable")
	# Beside the terminal, in its reach; the Bug 2 m behind, looking away.
	var spot: Vector3 = terminal.get_parent().global_position + Vector3(-0.8, 0, 0.8)
	player.global_position = Vector3(spot.x, player.global_position.y, spot.z)
	await _frames(30)
	_check("terminal focused, [E] Use shown", terminal.is_focused() and terminal.prompt.is_shown())

	var bug: CharacterBody3D = (load(BUG_PATH) as PackedScene).instantiate()
	root.add_child(bug)
	bug.global_position = Vector3(spot.x, 0, spot.z + 2.0)
	bug.rotation.y = PI
	var target: Node3D = bug.get_node(^"TakedownTarget")
	var died := [0]
	bug.health.died.connect(func() -> void: died[0] += 1)
	var kills: Array = []
	events.enemy_killed.connect(func(id: StringName, _xp: int, _p: Vector3) -> void: kills.append(id))
	await _frames(5)

	bug.health.take_damage(40)  # 50 -> 10 HP (20 %)
	await _frames(3)
	_check("window: the player gets the takedown prompt", target.is_open() and prompted == target)
	_check("window: [E] Use hidden", not terminal.is_focused() and not terminal.prompt.is_shown())
	_check("the player starts the takedown", player.takedown.start(target))
	var end := Time.get_ticks_msec() + 8000
	while player.state_machine.get_current_name() == &"Takedown" and Time.get_ticks_msec() < end:
		await physics_frame
	await _frames(3)
	_check("Bug killed through died: once, Dead", died[0] == 1 and bug.state_machine.get_current_name() == &"Dead")
	_check("enemy_killed once: %s" % str(kills), kills == [&"bug"])
	_check("takedown prompt gone", prompted == null)
	_check("[E] Use back after the takedown", terminal.is_focused() and terminal.prompt.is_shown())

	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _check(label: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
