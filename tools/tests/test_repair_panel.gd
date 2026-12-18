extends SceneTree
## Headless test for the repair terminal's panel (7.1): holding the repair key opens a monitor
## and keyboard in front of the game (RepairPanel), the fill bar follows the 7 s hold, the
## screen types the region's lines and the keyboard presses and clicks with them, the Music
## bus fades out and comes back; letting go, pausing (Esc) and dying close it and stop the
## repair; a finished repair says REPAIR COMPLETE and closes; a repaired terminal and the
## routers never open it. Also the key lookup (KeyboardLayout) and the generated clicks.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_repair_panel.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Every _check below; fewer means a script error skipped some.
const EXPECTED_CHECKS := 19

const TERMINAL_PATH := "res://world/interactables/repair_terminal.tscn"
const ROUTER_PATH := "res://world/interactables/link_router.tscn"
const PANEL_SCRIPT := "res://world/interactables/repair_panel/repair_panel.gd"

## Autoloads, looked up at run time and kept untyped.
var events: Node
var game_state: Node

var terminal: Node3D
## Untyped: these classes reach Events, and typing them here breaks the compile order.
var panel: Node
var hold: Node
var area: Node
var actor: Node3D
var music_bus: int
var music_db: float
var keys: Array[String] = []

var failures := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	# Headless runs in a 64 x 64 window: give the panel the game's default size to lay out in.
	root.size = Vector2i(1152, 648)
	events = root.get_node(^"Events")
	game_state = root.get_node(^"GameState")
	music_bus = AudioServer.get_bus_index(&"Music")
	music_db = AudioServer.get_bus_volume_db(music_bus)
	actor = Node3D.new()
	root.add_child(actor)
	terminal = (load(TERMINAL_PATH) as PackedScene).instantiate()
	terminal.get_node(^"Repair").region_id = &"network"
	root.add_child(terminal)
	await _frames(2)
	panel = terminal.get_node(^"RepairPanel")
	hold = panel.hold
	area = terminal.get_node(^"Interactable")
	panel.get_node(^"%Code").key_typed.connect(func(key: String) -> void: keys.append(key))

	_test_key_lookup()
	_test_clicks()
	await _test_open_and_type()
	await _test_let_go()
	await _test_pause()
	await _test_death()
	await _test_complete()
	_test_router_has_none()

	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _test_key_lookup() -> void:
	var q := KeyboardLayout.key_for("Q")
	var star := KeyboardLayout.key_for("*")
	var dash := KeyboardLayout.key_for("-")
	_check("key lookup: Q = q + Shift, * = 8 + Shift, - = - alone",
		q.id == "q" and q.shift and star.id == "8" and star.shift and dash.id == "-" and not dash.shift)
	_check("key lookup: space, Enter, unknown character",
		KeyboardLayout.key_for(" ").id == "space" and KeyboardLayout.key_for("\n").id == "enter"
		and KeyboardLayout.key_for("é").id == "")


func _test_clicks() -> void:
	var click: Node = panel.get_node(^"KeyClick")
	var normal: AudioStreamWAV = click._normal[0]
	var wide: AudioStreamWAV = click._wide[0]
	_check("clicks built in code: %d + %d variants, Space/Enter longer, on the SFX bus" % [
			click._normal.size(), click._wide.size()],
		click._normal.size() == click.variants and click._wide.size() == click.variants
		and wide.data.size() > normal.data.size() and normal.data.size() > 0
		and click._players[0].bus == &"SFX")


func _test_open_and_type() -> void:
	_check("closed before the key goes down", not panel.is_open())
	_press()
	await _frames(2)
	_check("key down: panel open, says the region", panel.is_open()
		and (panel.get_node(^"%Status") as Label).text == "REPAIRING NETWORK")
	await _seconds(1.5)
	var bar: ProgressBar = panel.get_node(^"%Bar")
	_check("bar follows the hold (%.2f ~ %.2f)" % [bar.value, hold.ratio],
		bar.value > 0.1 and is_equal_approx(bar.value, hold.ratio))
	_check("music bus faded out and muted", AudioServer.is_bus_mute(music_bus))
	var code: String = (panel.get_node(^"%Code") as Label).text
	_check("screen types the region's lines, keys go out", code.contains("ifconfig") and keys.size() > 3)
	var label: Label = panel.get_node(^"%Code")
	_check("screen fits several lines once shown (%d)" % label.max_lines_visible, label.max_lines_visible >= 5)


func _test_let_go() -> void:
	Input.action_release(&"interact")
	await _frames(2)
	var keyboard: Node = panel.get_node(^"%Keyboard")
	_check("let go: panel closed, keys up, music back at its volume", not panel.is_open()
		and keyboard.press.is_empty() and not AudioServer.is_bus_mute(music_bus)
		and is_equal_approx(AudioServer.get_bus_volume_db(music_bus), music_db))
	await _seconds(hold.release_time + 0.2)
	_check("let go: fill drained, not repaired", hold.ratio == 0.0 and not panel.terminal.is_repaired())


func _test_pause() -> void:
	_press()
	await _seconds(1.0)
	game_state.toggle_pause()
	await process_frame
	_check("pause (Esc): panel closed, hold stopped, music back",
		not panel.is_open() and not hold.is_holding() and not AudioServer.is_bus_mute(music_bus))
	game_state.toggle_pause()
	await _seconds(0.6)
	_check("unpaused with the key still down: no repair, panel stays closed",
		not panel.is_open() and not hold.is_holding() and hold.ratio == 0.0)
	Input.action_release(&"interact")


func _test_death() -> void:
	_press()
	await _seconds(0.5)
	events.player_died.emit()
	await _frames(1)
	_check("death: panel closed, hold stopped, music back",
		not panel.is_open() and not hold.is_holding() and not AudioServer.is_bus_mute(music_bus))
	Input.action_release(&"interact")
	await _seconds(hold.release_time + 0.2)


func _test_complete() -> void:
	_press()
	await _seconds(hold.hold_time + 0.2)
	var code: String = (panel.get_node(^"%Code") as Label).text
	_check("held 7 s: repaired, REPAIR COMPLETE on screen, still open", panel.terminal.is_repaired()
		and panel.is_open() and code.contains("REPAIR COMPLETE"))
	await _seconds(panel.complete_time + 0.1)
	_check("closes %.0f s later, music back" % panel.complete_time,
		not panel.is_open() and not AudioServer.is_bus_mute(music_bus))
	Input.action_release(&"interact")
	await _frames(2)
	_press()
	await _frames(3)
	_check("repaired terminal: no panel", not panel.is_open())
	Input.action_release(&"interact")


func _test_router_has_none() -> void:
	var router := (load(ROUTER_PATH) as PackedScene).instantiate()
	_check("routers have no panel", _panels_in(router) == 0)
	_check("the terminal has exactly one panel", _panels_in(terminal) == 1)
	router.free()


func _panels_in(node: Node) -> int:
	var is_panel := func(n: Node) -> bool:
		return n.get_script() != null and (n.get_script() as Script).resource_path == PANEL_SCRIPT
	return node.find_children("*", "", true, false).filter(is_panel).size()


func _press() -> void:
	Input.action_press(&"interact")
	area.interact(actor)


func _check(label: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _seconds(seconds: float) -> void:
	await _frames(ceili(seconds * Engine.physics_ticks_per_second))
