extends SceneTree
## Headless test for the enemy HP bar (5.8) in the Worm test scene (3 Worms + 1 Bug, real map,
## player and camera). Checks: hidden at full HP; a hit writes the bar, shows it, turns it red
## under low_ratio and hides it again after visible_time; healing rewrites it and hides it at full
## HP; death hides it at once and the bar goes with the enemy when it is freed; it works with the
## F1 debug view off and sits on its own canvas layer; no engine or script error.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_enemy_health_bar.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const SCENE_PATH := "res://enemies/worm/worm_test.tscn"
## Every _check below; fewer means a script error skipped some.
const EXPECTED_CHECKS := 27
## DebugAI.Level OFF (the autoload is looked up at run time, see _run).
const OFF := 0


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
var scene: Node3D
var bug: Node3D
var worm: Node3D
var other_worm: Node3D


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	OS.add_logger(counter)
	# The bar must not need the debug view.
	root.get_node("DebugAI").set_level(OFF)
	scene = (load(SCENE_PATH) as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	bug = scene.get_node("Enemies/Bug")
	worm = scene.get_node("Enemies/Swarm/Worm1")
	other_worm = scene.get_node("Enemies/Swarm/Worm2")
	await _frames(10)

	await _test_hidden_at_start()
	await _test_damage()
	await _test_heal()
	await _test_hide_after_time()
	await _test_death()
	await _test_enemy_removed()

	_check("no engine or script errors (got %d)" % counter.errors, counter.errors == 0)
	OS.remove_logger(counter)
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _test_hidden_at_start() -> void:
	print("-- full HP: hidden")
	var bar := _bar(bug)
	_check("Bug and Worm each have a bar", bar != null and _bar(worm) != null)
	_check("bar hidden at full HP", not bar.is_shown() and not _bar(worm).is_shown())
	_check("no per-frame work while hidden", not bar.is_processing())
	_check("own canvas layer %d (over ASCII 10, under F1 100)" % _layer(bar).layer, _layer(bar).layer > 10 and _layer(bar).layer < 100)
	_check("written once with the data's max HP: %s" % bar.get_text(), bar.get_text() == "[" + "#".repeat(bar.cells) + "]")


func _test_damage() -> void:
	print("-- damage")
	var bar := _bar(worm)
	var max_hp: int = worm.health.max_hp
	worm.health.take_damage(5)
	await process_frame
	_check("hit shows the bar", bar.is_shown())
	_check("hit runs the follow step", bar.is_processing())
	_check("text follows HP: %s" % bar.get_text(), bar.get_text() == AsciiBar.bar_text(max_hp - 5, max_hp, bar.cells))
	_check("normal colour above low_ratio", bar.get_color() == bar.color)
	_check("only the hit Worm shows a bar", not _bar(other_worm).is_shown() and not _bar(bug).is_shown())
	var low_hp := int(max_hp * bar.low_ratio) - 1
	worm.health.take_damage(worm.health.current_hp - low_hp)
	await process_frame
	_check("low colour under low_ratio (%d/%d)" % [worm.health.current_hp, max_hp], bar.get_color() == bar.low_color)


func _test_heal() -> void:
	print("-- heal")
	var bar := _bar(worm)
	var before := bar.get_text()
	worm.health.heal(4)
	await process_frame
	_check("heal rewrites the bar: %s -> %s" % [before, bar.get_text()], bar.get_text() != before)
	_check("heal above low_ratio: normal colour", bar.get_color() == bar.color)
	_check("still shown below full HP", bar.is_shown())
	worm.health.heal(worm.health.max_hp)
	await process_frame
	_check("full HP again: hidden at once", not bar.is_shown() and not bar.is_processing())


func _test_hide_after_time() -> void:
	print("-- hides after visible_time")
	var bar := _bar(bug)
	bar.visible_time = 0.4
	bug.health.take_damage(5)
	await _seconds(0.25)
	bug.health.take_damage(5)
	await _seconds(0.25)
	_check("a new hit restarts the time (still shown)", bar.is_shown())
	await _seconds(0.3)
	_check("hidden after visible_time", not bar.is_shown())
	_check("no per-frame work after hiding", not bar.is_processing())
	_check("text kept while hidden: %s" % bar.get_text(), bar.get_text() != "[" + "#".repeat(bar.cells) + "]")


func _test_death() -> void:
	print("-- death")
	var bar := _bar(worm)
	worm.health.take_damage(5)
	await process_frame
	_check("shown before the killing hit", bar.is_shown())
	worm.health.take_damage(worm.health.max_hp)
	await process_frame
	_check("killing hit hides it at once", not bar.is_shown() and not bar.is_processing())
	_check("empty bar written: %s" % bar.get_text(), bar.get_text() == "[" + ".".repeat(bar.cells) + "]")
	var layer := _layer(bar)
	# Dead state frees the Worm after remove_delay.
	await _seconds(worm.remove_delay + 0.3)
	_check("Worm freed by its Dead state", not is_instance_valid(worm))
	_check("its bar and layer went with it", not is_instance_valid(bar) and not is_instance_valid(layer))


func _test_enemy_removed() -> void:
	print("-- removed while shown")
	var bar := _bar(other_worm)
	other_worm.health.take_damage(3)
	await process_frame
	_check("shown before removal", bar.is_shown())
	var layer := _layer(bar)
	other_worm.queue_free()
	await _frames(3)
	_check("bar and layer freed with the enemy", not is_instance_valid(bar) and not is_instance_valid(layer))


func _bar(enemy: Node) -> EnemyHealthBar:
	return enemy.get_node_or_null(^"EnemyHealthBar") as EnemyHealthBar


func _layer(bar: EnemyHealthBar) -> CanvasLayer:
	return bar.get_node(^"BarLayer") as CanvasLayer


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
