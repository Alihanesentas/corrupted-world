extends SceneTree
## Headless test for the game flow and menus (8.1, 8.3, 8.4): controls text from
## the Input Map, menu -> game (no intro yet) -> pause menu -> victory -> menu,
## with GameState's phase and the tree's pause following each step.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_menus.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Loaded at run time and kept untyped: these scripts name autoloads, which do not
## exist yet when this script is compiled.

var failures := 0
var game_state: Node


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _phase_name() -> String:
	return game_state.Phase.keys()[game_state.current]


func _press(action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _run() -> void:
	game_state = root.get_node(^"GameState")
	var controls = load("res://ui/menus/controls_list.gd")
	_check("jump is Space", controls.action_keys(&"jump") == "Space")
	_check("light attack is the left mouse button", controls.action_keys(&"attack_light") == "LMB")
	_check("unknown action shows a dash", controls.action_keys(&"no_such_action") == "-")

	game_state.go_to_menu()
	await _frames(3)
	_check("menu scene loaded", current_scene != null and current_scene.name == "MainMenu")
	_check("phase MENU", _phase_name() == "MENU")
	var list = current_scene.get_node("%ControlsPanel/List")
	var move_line: String = list.text.get_slice("\n", 1)
	_check("controls list has a keyboard/gamepad header", list.text.get_slice("\n", 0).contains("keyboard") and list.text.get_slice("\n", 0).contains("gamepad"))
	_check("controls list has the move keys and stick (%s)" % move_line, move_line.contains("W A S D") and move_line.ends_with("L stick"))
	_check("controls panel starts hidden", not current_scene.get_node("%ControlsPanel").visible)
	current_scene.get_node("%Controls").pressed.emit()
	_check("controls button opens the panel", current_scene.get_node("%ControlsPanel").visible and not current_scene.get_node("%Buttons").visible)
	_press(&"pause")
	await _frames(1)
	_check("Esc goes back from the controls panel", current_scene.get_node("%Buttons").visible)
	_check("Esc in the menu does not pause", _phase_name() == "MENU" and not paused)

	current_scene.get_node("%Start").pressed.emit()
	await _frames(5)
	_check("start loads the game scene (no intro yet)", current_scene != null and current_scene.name == "Game")
	_check("phase PLAYING", _phase_name() == "PLAYING")
	var pause_menu = current_scene.get_node("PauseMenu")
	_check("pause menu hidden while playing", not pause_menu.visible)

	_press(&"pause")
	await _frames(1)
	_check("Esc pauses: phase PAUSED and tree paused", _phase_name() == "PAUSED" and paused)
	_check("pause menu shows", pause_menu.visible)
	pause_menu.get_node("%Resume").pressed.emit()
	await _frames(1)
	_check("resume unpauses and hides the menu", _phase_name() == "PLAYING" and not paused and not pause_menu.visible)

	root.get_node(^"Events").boss_defeated.emit()
	await _frames(1)
	var victory = current_scene.get_node("VictoryScreen")
	_check("boss defeated shows the victory screen", _phase_name() == "VICTORY" and victory.visible)
	_check("the game stops behind it", paused)
	_press(&"pause")
	await _frames(1)
	_check("Esc does not pause over the victory screen", _phase_name() == "VICTORY")
	victory.get_node("%Menu").pressed.emit()
	await _frames(5)
	_check("back to the menu, unpaused", current_scene.name == "MainMenu" and _phase_name() == "MENU" and not paused)

	print("DONE, failures: %d" % failures)
	quit(1 if failures > 0 else 0)
