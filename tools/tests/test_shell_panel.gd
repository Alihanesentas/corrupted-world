extends SceneTree
## Headless test for the shell on the repair panel (12.1, C4, x 18 Dec 2026): open_shell pauses
## the game and shows the shell in place of the self-typing screen, typed keys light the drawn
## keyboard, `commit` reports the finished task, Esc and `exit` close and unpause.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_shell_panel.gd

const EXPECTED_CHECKS := 16
const TERMINAL := "res://world/interactables/repair_terminal.tscn"

var checks := 0
var failures := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1152, 648)
	var terminal: Node3D = (load(TERMINAL) as PackedScene).instantiate()
	root.add_child(terminal)
	await process_frame
	await process_frame
	# Untyped: RepairPanel reaches Events, and typing it here breaks the compile order.
	var panel: Node = terminal.get_node(^"RepairPanel")

	panel.open_shell(_scenario())
	await process_frame
	var screen: ShellScreen = panel.get_node("%Shell")
	var keyboard: Node = panel.get_node("%Keyboard")
	_check(panel.is_shell_open() and paused, "open_shell shows the panel and pauses the game")
	_check(screen.visible and not panel.get_node("%Code").visible and not panel.get_node("%Bar").visible,
		"the shell replaces the self-typing screen and the hold bar")
	var keys := [""]
	screen.key_typed.connect(func(k: String) -> void: keys[0] += k)
	screen.type_text("ls")
	screen.submit()
	_check(keys[0] == "ls\n", "every typed key and Enter reach the keyboard")
	_check(not keyboard.visible, "the shell shows the terminal screen alone, no drawn keyboard")
	_check(screen.screen_lines()[-1] == "repair.sh", "Enter runs the line and prints its output")
	screen.type_text("chmod +x rep")
	screen.complete()
	_check(screen.current_line() == "chmod +x repair.sh ", "Tab completes on the screen")
	await _check_scroll(screen)

	var done := [false]
	panel.committed.connect(func() -> void: done[0] = true)
	screen.submit()
	screen.type_text("./repair.sh")
	screen.submit()
	screen.type_text("commit")
	screen.submit()
	_check(done[0] and panel.get_node("%Status").text == "REPAIR VERIFIED", "commit reports the finished task")
	panel.close()
	_check(not panel.visible and not paused and not screen.is_active(), "closing unpauses and stops the keys")

	panel.open_shell(_scenario())
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.pressed = true
	screen._input(key)
	await process_frame
	_check(not panel.visible and not paused, "Esc closes the shell")
	panel.open_shell(_scenario())
	screen.type_text("exit")
	screen.submit()
	await process_frame
	_check(not panel.visible and not paused, "exit closes the shell")

	print("shell panel: %d checks, %d failed" % [checks, failures])
	if checks != EXPECTED_CHECKS:
		print("FAIL expected %d checks, ran %d" % [EXPECTED_CHECKS, checks])
		failures += 1
	quit(1 if failures > 0 else 0)


## Many lines: the old ones scroll away and the prompt line stays on the monitor.
func _check_scroll(screen: ShellScreen) -> void:
	var typed := screen.current_line()
	for i in 3:
		screen.submit()
	screen.type_text("seq")
	for i in 40:
		screen.submit()
		screen.type_text("echo line %d" % i)
	await process_frame
	await process_frame
	var box := screen.get_parent() as Control
	var bottom := screen.position.y + screen.size.y
	_check(screen.lines_skipped > 0 and bottom <= box.size.y + 1.0,
		"old lines scroll away, the newest stay on the screen (%d skipped, bottom %d of %d)"
		% [screen.lines_skipped, bottom, box.size.y])
	_check_scroll_back(screen)
	screen.stop()
	screen.start(screen.shell.sys.scenario)
	screen.type_text(typed)


## Trackpad, wheel and Page keys, sent through the viewport like real input.
func _check_scroll_back(screen: ShellScreen) -> void:
	screen.scroll_back(0.0)  # refresh: the layout settled after the last typed line
	var newest := screen.lines_skipped
	for i in 12:
		_pan(-0.25)
	_check(screen.lines_skipped == newest - 6, "small trackpad pans add up and show older lines")
	for i in 10:
		_pan(0.5)
	_check(screen.lines_skipped == newest, "panning down returns to the newest line and stops there")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	root.push_input(wheel)
	_check(screen.lines_skipped == newest - screen.wheel_lines, "the mouse wheel scrolls back")
	screen.type_text("x")
	_check(screen.lines_skipped == newest, "typing jumps back to the prompt")
	var page := InputEventKey.new()
	page.keycode = KEY_PAGEUP
	page.pressed = true
	for i in 50:
		root.push_input(page)
	_check(screen.lines_skipped == 0, "Page Up stops at the oldest line")


func _pan(delta_y: float) -> void:
	var pan := InputEventPanGesture.new()
	pan.delta = Vector2(0.0, delta_y)
	root.push_input(pan)


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func _scenario() -> TerminalScenario:
	var s := TerminalScenario.new()
	s.files = {"/home/repair/repair.sh": "restore\n"}
	s.scripts = {"/home/repair/repair.sh": "restored"}
	s.goal = PackedStringArray(["ran:/home/repair/repair.sh"])
	return s
