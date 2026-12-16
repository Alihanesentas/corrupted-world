extends SceneTree
## Headless test for the Helper's LagEffect (6.2) on real Bugs with the real player: the AI
## hangs, then stutters, then runs again; a second hit restarts it; a takedown window and a
## takedown on a lagging Bug leave its AI running in the end; a normal kill ends it too.
## Uses world/interactables/interactable_test.tscn plus the walk map. Scripts are loaded at run
## time and left untyped: they name autoloads (Events), which do not exist at compile time.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_lag_effect.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const SCENE_PATH := "res://world/interactables/interactable_test.tscn"
const NAV_PATH := "res://world/navigation/world_navigation.tscn"
const BUG_PATH := "res://enemies/bug/bug.tscn"
const EFFECT_PATH := "res://npcs/helper/assist/lag_effect.tscn"
## Every _check below; fewer means a script error skipped some.
const EXPECTED_CHECKS := 12

var failures := 0
var checks := 0
var effect_scene: PackedScene
## lag_effect.gd, for its static apply_to().
var lag: GDScript
var player: Node3D
var spot: Vector3


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	effect_scene = load(EFFECT_PATH)
	lag = load("res://npcs/helper/assist/lag_effect.gd")
	var scene: Node3D = (load(SCENE_PATH) as PackedScene).instantiate()
	root.add_child(scene)
	root.add_child((load(NAV_PATH) as PackedScene).instantiate())
	player = scene.get_node(^"Player")
	spot = Vector3(player.global_position.x, 0, player.global_position.z + 2.0)
	await _frames(10)
	await _test_hang_and_lag()
	await _test_restart()
	await _test_takedown_window()
	await _test_takedown()
	await _test_normal_kill()
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _test_hang_and_lag() -> void:
	var bug := await _spawn_bug()
	var machine: Node = bug.state_machine
	_check("applied to a Bug", lag.apply_to(bug, effect_scene))
	await _frames(2)
	var effect: Node = _effect(bug)
	_check("hang: AI stopped, [HANG]", _stopped(machine) and effect.label.text == "[HANG]")
	await _seconds(effect.hang_time + 0.1)
	# Lag: the AI is sometimes off, sometimes on.
	var off := 0
	var on := 0
	for i in 60:
		await physics_frame
		if _stopped(machine):
			off += 1
		else:
			on += 1
	_check("lag: stutters (off %d, on %d), [LAG]" % [off, on], off > 10 and on > 10 and effect.label.text == "[LAG]")
	await _seconds(effect.lag_time)
	_check("over: AI runs, effect gone", not _stopped(machine) and _effect(bug) == null)
	bug.queue_free()


func _test_restart() -> void:
	var bug := await _spawn_bug()
	lag.apply_to(bug, effect_scene)
	await _seconds(0.8)
	lag.apply_to(bug, effect_scene)
	await _seconds(0.6)
	var effects := bug.get_children().filter(func(c: Node) -> bool: return c.get_script() == lag)
	_check("second hit: one effect, hanging again", effects.size() == 1 and _stopped(bug.state_machine))
	bug.queue_free()


## The window opens on a hanging Bug and closes unused: the AI still runs in the end.
func _test_takedown_window() -> void:
	var bug := await _spawn_bug()
	var target: Node3D = bug.get_node(^"TakedownTarget")
	lag.apply_to(bug, effect_scene)
	await _frames(2)
	bug.health.take_damage(40)  # 50 -> 10 HP: window opens
	await _frames(2)
	_check("no new effect during the window", target.is_open() and not lag.apply_to(bug, effect_scene))
	var effect: Node = _effect(bug)
	await _seconds(target.window + effect.hang_time + effect.lag_time + 0.5)
	_check("window closed unused: AI runs, effect gone", not target.is_open() and not _stopped(bug.state_machine) and _effect(bug) == null)
	bug.queue_free()


## A takedown on a hanging Bug kills it through its own died -> Dead path.
func _test_takedown() -> void:
	var bug := await _spawn_bug()
	var target: Node3D = bug.get_node(^"TakedownTarget")
	var died := [0]
	bug.health.died.connect(func() -> void: died[0] += 1)
	lag.apply_to(bug, effect_scene)
	await _frames(2)
	bug.health.take_damage(40)
	await _frames(2)
	_check("player starts the takedown", player.takedown.start(target))
	var end := Time.get_ticks_msec() + 8000
	while player.state_machine.get_current_name() == &"Takedown" and Time.get_ticks_msec() < end:
		await physics_frame
	await _frames(3)
	_check("takedown: died once, Dead", died[0] == 1 and bug.state_machine.get_current_name() == &"Dead")
	_check("takedown: AI not left stopped, effect gone", not _stopped(bug.state_machine) and _effect(bug) == null)
	if is_instance_valid(bug):
		bug.queue_free()


func _test_normal_kill() -> void:
	var bug := await _spawn_bug()
	lag.apply_to(bug, effect_scene)
	await _frames(2)
	bug.health.kill()
	await _frames(3)
	_check("killed while hanging: Dead", bug.state_machine.get_current_name() == &"Dead")
	_check("killed: AI runs, effect gone", not _stopped(bug.state_machine) and _effect(bug) == null)
	if is_instance_valid(bug):
		bug.queue_free()


func _spawn_bug() -> CharacterBody3D:
	var bug: CharacterBody3D = (load(BUG_PATH) as PackedScene).instantiate()
	root.add_child(bug)
	bug.global_position = spot
	await _frames(5)
	return bug


func _effect(bug: Node) -> Node:
	if not is_instance_valid(bug):
		return null
	for child in bug.get_children():
		if child.get_script() == lag and not child.is_queued_for_deletion():
			return child
	return null


func _stopped(node: Node) -> bool:
	return is_instance_valid(node) and node.process_mode == Node.PROCESS_MODE_DISABLED


func _check(label: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _seconds(seconds: float) -> void:
	await create_timer(seconds, true, true).timeout
