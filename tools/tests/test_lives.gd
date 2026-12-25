extends SceneTree
## Headless test for lives and the game over screen: three deaths end in GAME_OVER, checkpoints
## give no life back, the three buttons, the HUD line and the lives in the save.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_lives.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Loaded at run time and kept untyped: these scripts name autoloads, which do not
## exist yet when this script is compiled.

var failures := 0
var events: Node
var game_state: Node
var respawns := [0]


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _phase_name() -> String:
	return game_state.Phase.keys()[game_state.current]


## One death and the wait for what follows it.
func _die() -> void:
	events.player_died.emit()
	await create_timer(game_state.RESPAWN_DELAY + 0.3, true, false, true).timeout


func _run() -> void:
	events = root.get_node(^"Events")
	game_state = root.get_node(^"GameState")
	events.respawn_requested.connect(func() -> void: respawns[0] += 1)

	# Without the screen (test scenes) deaths cost nothing.
	await _die()
	_check("no screen in the scene: lives stay full", game_state.lives == 3)
	_check("no screen in the scene: respawn asked", respawns[0] == 1)

	var hud = load("res://ui/hud/hud.tscn").instantiate()
	root.add_child(hud)
	var screen = load("res://ui/menus/game_over_screen.tscn").instantiate()
	root.add_child(screen)
	await process_frame
	var label: Label = hud.get_node(^"Root/Bars/Lives")
	_check("HUD starts at 3/3", label.text == "LIVES 3/3")
	_check("screen starts hidden", not screen.visible)

	await _die()
	_check("first death: 2 lives, respawn", game_state.lives == 2 and respawns[0] == 2)
	_check("HUD follows", label.text == "LIVES 2/3")
	events.checkpoint_reached.emit(&"a", Transform3D.IDENTITY)
	_check("a checkpoint gives no life back", game_state.lives == 2)
	await _die()
	_check("second death: 1 life, respawn", game_state.lives == 1 and respawns[0] == 3)
	await _die()
	_check("third death: GAME_OVER", _phase_name() == "GAME_OVER" and game_state.lives == 0)
	_check("no respawn on game over", respawns[0] == 3)
	_check("screen shown, tree paused", screen.visible and paused)
	game_state.toggle_pause()
	_check("pause does nothing here", _phase_name() == "GAME_OVER")

	screen.get_node("%Continue").pressed.emit()
	_check("continue: playing again", _phase_name() == "PLAYING" and not paused and not screen.visible)
	_check("continue: 3 lives and a respawn", game_state.lives == 3 and respawns[0] == 4)
	_check("continue keeps the checkpoint", game_state.checkpoint_id == &"a")

	# The save carries the lives.
	var saver = load("res://save/save_controller.gd").new()
	root.add_child(saver)
	game_state.set_lives(2)
	var state: Dictionary = saver.capture()
	_check("snapshot has the lives", state.get("lives") == 2)
	game_state.set_lives(3)
	saver.apply(state)
	_check("restore puts them back", game_state.lives == 2)
	state["lives"] = 0
	saver.apply(state)
	_check("a save with none left comes back with one", game_state.lives == 1)
	state.erase("lives")
	saver.apply(state)
	_check("an older save has 3", game_state.lives == 3)

	game_state.set_lives(1)
	game_state.reset_run_stats()
	_check("a new run starts with 3", game_state.lives == 3)

	print("DONE, failures: %d" % failures)
	quit(1 if failures > 0 else 0)
