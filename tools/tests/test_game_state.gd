extends SceneTree
## Headless test for the GameState autoload: phases, pause, scene change and
## the boss_defeated -> VICTORY rule.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_game_state.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const TARGET_SCENE := "res://world/world_test.tscn"

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _run() -> void:
	var gs: Node = root.get_node("GameState")
	var events: Node = root.get_node("Events")
	var changes: Array = []
	gs.state_changed.connect(func(a: int, b: int) -> void: changes.append([a, b]))
	var P: Dictionary = gs.Phase

	_check("starts in PLAYING", gs.current == P.PLAYING)
	_check("works while paused", gs.process_mode == Node.PROCESS_MODE_ALWAYS)

	gs.toggle_pause()
	_check("pause enters PAUSED", gs.current == P.PAUSED)
	_check("pause stops the tree", paused)
	gs.toggle_pause()
	_check("unpause returns to PLAYING", gs.current == P.PLAYING and not paused)
	_check("pause emitted two changes", changes.size() == 2)

	gs.change_state(P.PLAYING)
	_check("same phase emits nothing", changes.size() == 2)

	gs.change_state(P.MENU)
	gs.toggle_pause()
	_check("no pause in MENU", gs.current == P.MENU and not paused)

	_check("bad scene path rejected", not gs.change_scene("res://nope.tscn", P.PLAYING))
	_check("bad path keeps phase", gs.current == P.MENU)

	var started: Array = []
	gs.scene_change_started.connect(func(p: String) -> void: started.append(p))
	_check("good scene path accepted", gs.change_scene(TARGET_SCENE, P.PLAYING))
	_check("scene_change_started emitted", started == [TARGET_SCENE])
	_check("phase set by change_scene", gs.current == P.PLAYING)
	await process_frame
	await process_frame
	_check("scene replaced", current_scene != null and current_scene.scene_file_path == TARGET_SCENE)

	events.boss_defeated.emit()
	_check("boss_defeated gives VICTORY", gs.current == P.VICTORY)

	print("DONE, failures: %d" % failures)
	quit(1 if failures > 0 else 0)
