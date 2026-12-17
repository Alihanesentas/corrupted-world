extends SceneTree
## Headless test for the AI debug view (3.8) in the Worm test scene (3 Worms + 1 Bug, real map,
## player and camera). Checks: the debug_ai key steps OFF -> LABELS -> FULL -> OFF; while off
## nothing is shown and no drawer is made; a head label follows state, suspicion and swarm
## changes; a killed or removed enemy takes its label with it; no engine or script error.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_debug_tools.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const SCENE_PATH := "res://enemies/worm/worm_test.tscn"
## Every _check below; fewer means a script error skipped some.
const EXPECTED_CHECKS := 30
## DebugAI.Level values (the autoload is looked up at run time, see _run).
const OFF := 0
const LABELS := 1
const FULL := 2


## Counts every error the engine reports while the test runs (warnings are not counted).
class ErrorCounter:
	extends Logger
	var errors: int = 0
	var _mutex := Mutex.new()

	func _log_error(_function: String, _file: String, _line: int, _code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		_mutex.lock()
		errors += 1
		_mutex.unlock()
		print("  engine error: ", rationale)


var failures := 0
var checks := 0
var counter := ErrorCounter.new()
var debug: Node
var scene: Node3D
var labels: Control
var bug: Node3D
var worm: Node3D
var swarm: Node3D
## Enemies in the test scene when it starts (every one has a Perception).
var enemy_count: int = 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	OS.add_logger(counter)
	# Not compiled with this script: the autoload and enemy classes need Events to exist first.
	debug = root.get_node("DebugAI")
	labels = debug.labels_root
	debug.set_level(OFF)
	scene = (load(SCENE_PATH) as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	bug = scene.get_node("Enemies/Bug")
	worm = scene.get_node("Enemies/Swarm/Worm1")
	swarm = scene.get_node("Enemies/Swarm")
	await _frames(10)
	# The world holds enemies of its own too (the Virus boss in the Core, 9.3).
	enemy_count = get_nodes_in_group(&"enemy").size()

	await _test_off_at_start()
	await _test_key_cycle()
	await _test_label_updates()
	await _test_enemy_removed()

	debug.set_level(OFF)
	_check("no engine or script errors (got %d)" % counter.errors, counter.errors == 0)
	OS.remove_logger(counter)
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _test_off_at_start() -> void:
	print("-- off at start")
	_check("level is OFF", debug.level == OFF)
	_check("overlay hidden", not _overlay().visible)
	_check("no head label made", labels.get_child_count() == 0)
	_check("no perception drawer made", _all(scene, "PerceptionDebug").is_empty())
	_check("FPS timer stopped", _fps_timer().is_stopped())
	_check("alarm and swarm not forced", not bug.alarm.debug_forced and not swarm.debug_forced)


func _test_key_cycle() -> void:
	print("-- key cycle")
	await _press()
	_check("1st press: LABELS", debug.level == LABELS)
	_check("overlay shown, FPS timer running", _overlay().visible and not _fps_timer().is_stopped())
	_check("one label per enemy (%d)" % enemy_count, labels.get_child_count() == enemy_count)
	_check("still no perception drawer", _all(scene, "PerceptionDebug").is_empty())
	await _press()
	_check("2nd press: FULL", debug.level == FULL)
	var drawers := _all(scene, "PerceptionDebug")
	_check("%d perception drawers, all shown" % enemy_count, drawers.size() == enemy_count and drawers.all(func(n: Node) -> bool: return n.is_visible_in_tree()))
	_check("alarm and swarm forced", bug.alarm.debug_forced and swarm.debug_forced)
	await _press()
	_check("3rd press: OFF", debug.level == OFF)
	_check("overlay hidden again", not _overlay().visible and _fps_timer().is_stopped())
	_check("no label shown", labels.get_children().all(func(l: Node) -> bool: return not (l as Label).is_visible_in_tree()))
	_check("no drawer shown", drawers.all(func(n: Node) -> bool: return not n.is_visible_in_tree()))
	_check("alarm and swarm no longer forced", not bug.alarm.debug_forced and not swarm.debug_forced)


func _test_label_updates() -> void:
	print("-- label updates")
	debug.set_level(LABELS)
	await _frames(2)
	_check("Bug label shows its state", _label_of(bug).text.begins_with(String(bug.state_machine.get_current_name())))
	_check("Worm label shows the swarm", _label_of(worm).text.contains("swarm: wandering"))
	bug.state_machine.transition_to(&"Hit")
	await process_frame
	_check("state change shown at once: %s" % _label_of(bug).text.get_slice("\n", 0), _label_of(bug).text.begins_with("Hit <- "))
	# Stop the Bug's own sight checks, which would let suspicion decay meanwhile.
	bug.perception.set_physics_process(false)
	bug.perception.suspicion = 0.5
	bug.perception.suspicion_changed.emit(0.5)
	await _seconds(0.3)
	_check("suspicion shown: %s" % _label_of(bug).text.get_slice("\n", 1), _label_of(bug).text.contains("suspicion 0.50"))
	var player := scene.get_node("Player") as Node3D
	swarm.alert(player.global_position, player)
	await _seconds(0.3)
	_check("swarm mode shown: %s" % _label_of(worm).text.get_slice("\n", 2), _label_of(worm).text.contains("swarm: fighting"))


func _test_enemy_removed() -> void:
	print("-- enemy killed or removed")
	debug.set_level(FULL)
	await _frames(2)
	worm.health.kill()
	await _frames(3)
	_check("killed Worm label shows Dead", _label_of(worm) != null and _label_of(worm).text.begins_with("Dead"))
	await _seconds(2.0)
	_check("Worm gone after its death fade", not is_instance_valid(worm))
	_check("its label went with it (%d left)" % (enemy_count - 1), labels.get_child_count() == enemy_count - 1)
	bug.queue_free()
	await _frames(3)
	_check("freed Bug label went with it (%d left)" % (enemy_count - 2), labels.get_child_count() == enemy_count - 2)
	scene.queue_free()
	await _frames(3)
	_check("scene gone: no labels left", labels.get_child_count() == 0)
	debug.set_level(LABELS)
	await _frames(2)
	_check("switching with no enemies is safe", labels.get_child_count() == 0)


# --- helpers ----------------------------------------------------------------

func _press() -> void:
	var event := InputEventAction.new()
	event.action = &"debug_ai"
	event.pressed = true
	Input.parse_input_event(event)
	await _frames(2)


func _overlay() -> CanvasLayer:
	return debug.get_node("Overlay") as CanvasLayer


func _fps_timer() -> Timer:
	return debug.get_node("Overlay/FpsTimer") as Timer


## EnemyDebug names its label after the enemy.
func _label_of(enemy: Node) -> Label:
	return labels.get_node_or_null("%s_debug" % enemy.name) as Label


## Nodes under from whose script has this class_name (no class is named in this file).
func _all(from: Node, cls: String) -> Array[Node]:
	var found: Array[Node] = []
	for n in from.find_children("*", "", true, false):
		var s := n.get_script() as Script
		if s != null and s.get_global_name() == cls:
			found.append(n)
	return found


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _seconds(t: float) -> void:
	await create_timer(t).timeout


func _check(label: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1
