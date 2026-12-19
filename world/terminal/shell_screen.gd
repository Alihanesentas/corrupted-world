class_name ShellScreen
extends Label
## The fake shell on a terminal's screen (12.1, C4): the player types, Enter runs the line
## through a Shell, the output scrolls up and the newest lines stay in view. Every key goes
## out through key_typed, so the drawn keyboard lights the same key and the click plays.
## Works while the game is paused (the panel pauses it while a shell is open).
## With Docker running, a scenario that a container can show runs on real Linux instead
## (DockerLinux, LinuxSession): typed lines go to a real shell, `hint`, `man`, `commit`,
## `circuit`, `clear` and `exit` stay the game's, and `commit` checks the real machine.

## One typed key: a character, " " for space, "\n" for Enter.
signal key_typed(key: String)
## `exit` or the cancel key: the panel can close.
signal exited
## `commit` found the task done.
signal committed
## `circuit` was typed: the panel shows these puzzles, then comes back with resume().
signal circuit_requested(puzzles: Array[CircuitPuzzle])

@export var cursor: String = "█"
## Seconds the cursor stays on (and off).
@export_range(0.1, 2.0, 0.05) var cursor_blink: float = 0.5
## Lines kept above the prompt; older ones are dropped.
@export_range(20, 500) var scrollback: int = 200
## Lines one mouse wheel notch scrolls.
@export_range(1, 10) var wheel_lines: int = 3
## Lines per unit of trackpad pan. A swipe is many small pans, so fractions add up.
@export_range(0.5, 10.0, 0.5) var pan_lines: float = 2.0

## The last UiSfx role a command played (TerminalSounds), for tests; &"" for none.
var last_sound: StringName = &""
var shell: Shell
## The real Linux on the other end, or null for the built-in shell.
var linux: LinuxSession
## A real command is running: no prompt until its end marker comes back.
var _busy: bool = false
## The real shell's working folder, from the end marker.
var _cwd: String = ""
## "__GOAL__" lines of a real commit check, until its "__COMMIT__" line.
var _goals_left: PackedStringArray = []
var _scenario: TerminalScenario
var _lines: PackedStringArray = []
var _input_text: String = ""
var _clock: float = 0.0
var _cursor_on: bool = true
## Visual lines the view stands above the newest one; 0 follows the output.
var _scroll: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	text = ""
	set_process(false)
	set_process_input(false)
	resized.connect(_refresh)


## Starts a shell on `scenario`. The same scenario again picks up where the player left it
## (files, killed processes, history and screen), so walking away does not undo the work.
func start(scenario: TerminalScenario) -> void:
	if shell and scenario == _scenario:
		_input_text = ""
		set_process(true)
		set_process_input(true)
		_refresh()
		return
	_scenario = scenario
	if linux:
		linux.stop()
		linux = null
	_busy = false
	shell = Shell.new(scenario)
	shell.cleared.connect(func() -> void: _lines.clear())
	shell.exited.connect(exited.emit)
	shell.committed.connect(committed.emit)
	shell.circuit_requested.connect(circuit_requested.emit)
	_lines.clear()
	_input_text = ""
	if scenario.motd != "":
		_lines.append_array(scenario.motd.split("\n"))
	_lines.append("Type 'help' for commands, 'hint' if stuck.")
	_connect_linux(scenario)
	set_process(true)
	set_process_input(true)
	_refresh()


## Takes keys again after the circuit panel, with `note` (if any) printed above the prompt.
func resume(note: String = "") -> void:
	if note != "":
		_lines.append(note)
	set_process(true)
	set_process_input(true)
	_refresh()


## Stops taking keys; the last screen stays until the next start().
func stop() -> void:
	set_process(false)
	set_process_input(false)


func is_active() -> bool:
	return is_processing_input()


## Real Linux when Docker runs and the scenario fits a container; else the built-in shell.
func _connect_linux(scenario: TerminalScenario) -> void:
	if not DockerLinux.can_run(scenario) or not DockerLinux.available():
		return
	var error := DockerLinux.up(scenario)
	var session := LinuxSession.new()
	var cmd := DockerLinux.shell_command(scenario)
	if error == "" and session.start(String(cmd[0]), cmd[1]):
		linux = session
		_cwd = scenario.home
		_lines.append("[connected: real Linux, %s in Docker]" % DockerLinux.IMAGE)
	else:
		_lines.append("[real Linux unavailable (%s): built-in shell]"
			% (error if error != "" else "docker exec failed"))


func _process(delta: float) -> void:
	if linux:
		_read_linux()
	_clock += delta
	if _clock >= cursor_blink:
		_clock = 0.0
		_cursor_on = not _cursor_on
		_refresh()


func _input(event: InputEvent) -> void:
	var lines := _scroll_amount(event)
	if lines != 0.0:
		get_viewport().set_input_as_handled()
		scroll_back(lines)
		return
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed("ui_cancel"):
		exited.emit()
	elif event.is_action_pressed("ui_text_newline"):
		submit()
	elif event.is_action_pressed("ui_text_backspace", true):
		_input_text = _input_text.left(-1)
	elif event.is_action_pressed("ui_focus_next"):
		complete()
	elif event.is_action_pressed("ui_up", true):
		_input_text = shell.history_older()
	elif event.is_action_pressed("ui_down", true):
		_input_text = shell.history_newer()
	elif key.unicode >= 32:
		type_text(char(key.unicode))
		return
	else:
		return
	_wake_cursor()


## Lines `event` scrolls back (negative: towards the newest), or 0 when it is no scroll.
## macOS sends a trackpad swipe as a pan gesture, not as wheel buttons.
func _scroll_amount(event: InputEvent) -> float:
	var pan := event as InputEventPanGesture
	if pan:
		return -pan.delta.y * pan_lines
	var click := event as InputEventMouseButton
	if click and click.pressed:
		match click.button_index:
			MOUSE_BUTTON_WHEEL_UP: return wheel_lines
			MOUSE_BUTTON_WHEEL_DOWN: return -wheel_lines
	if event.is_action_pressed("ui_page_up", true):
		return maxi(max_lines_visible - 1, 1)
	if event.is_action_pressed("ui_page_down", true):
		return -maxi(max_lines_visible - 1, 1)
	return 0.0


## Moves the view `lines` up into the older output; typing jumps back to the prompt.
func scroll_back(lines: float) -> void:
	_scroll += lines
	_refresh()


## Adds characters to the line being typed, one key each.
func type_text(characters: String) -> void:
	for c in characters:
		_input_text += c
		key_typed.emit(c)
	_wake_cursor()


## Enter: the line and its output go up, a new prompt follows.
func submit() -> void:
	key_typed.emit("\n")
	var line := _input_text
	_input_text = ""
	_lines.append(prompt() + line)
	if linux:
		_submit_linux(line)
		_trim()
		_wake_cursor()
		return
	var output := shell.run(line)
	last_sound = TerminalSounds.play(TerminalSounds.for_shell(line, output))
	if output != "":
		_lines.append_array(output.split("\n"))
	_trim()
	_wake_cursor()


func _trim() -> void:
	if _lines.size() > scrollback:
		_lines = _lines.slice(_lines.size() - scrollback)


## The prompt: the built-in shell's, or user@host:folder$ from the real shell's folder.
func prompt() -> String:
	if linux == null:
		return shell.prompt()
	var where := _cwd
	var home := _scenario.home
	if where == home or where.begins_with(home + "/"):
		where = "~" + where.substr(home.length())
	return "%s@%s:%s$ " % [_scenario.user, _scenario.hostname, where]


## The game's own commands stay local; everything else runs on the real machine.
func _submit_linux(line: String) -> void:
	if line.strip_edges() == "":
		return
	if _busy:
		linux.send_raw(line + "\n")
		return
	shell.history.append(line)
	var name := line.strip_edges().get_slice(" ", 0)
	match name:
		"hint":
			_lines.append_array(_real_pids(shell.run(line)).split("\n"))
		"man":
			_lines.append_array(shell.run(line).split("\n"))
		"exit", "logout", "clear", "circuit":
			shell.run(line)
		"commit":
			_goals_left.clear()
			_busy = true
			linux.send_line(DockerLinux.check_line(_scenario, shell.sys.circuit_solved))
		_:
			_busy = true
			linux.send_line(line)


## The scenario's fake PIDs in a hint become the container's real ones.
func _real_pids(text: String) -> String:
	var pids := DockerLinux.pids_for(_scenario)
	for fake: String in pids:
		text = text.replace(fake, String(pids[fake]))
	return text


## What the real shell printed since the last frame; its end marker gives the prompt back.
func _read_linux() -> void:
	if not linux.is_running():
		_lines.append("[connection to real Linux closed: built-in shell]")
		linux = null
		_busy = false
		_refresh()
		return
	var got := linux.read()
	if got.is_empty():
		return
	for line in got:
		var mark := LinuxSession.parse_mark(line)
		if not mark.is_empty():
			_busy = false
			_cwd = mark.cwd
			last_sound = TerminalSounds.play(&"error" if int(mark.status) != 0 else &"")
		elif line.begins_with("__GOAL__ "):
			_goals_left.append(line.substr(9))
		elif line.begins_with("__COMMIT__"):
			_finish_commit()
		else:
			_lines.append(line)
	_trim()
	_refresh()


func _finish_commit() -> void:
	if not _goals_left.is_empty():
		_lines.append("commit: rejected")
		for g in _goals_left:
			_lines.append("  " + g)
		last_sound = TerminalSounds.play(&"error")
		return
	if shell.committed_once:
		_lines.append("commit: nothing to commit, working tree clean")
		return
	shell.committed_once = true
	LearnedLog.add(_scenario.chapter, _scenario.learned)
	_lines.append("[%s %s] repair verified" % [_scenario.hostname,
		String(_scenario.hostname).sha256_text().substr(0, 7)])
	_lines.append(" commit: system restored")
	last_sound = TerminalSounds.play(&"ok")
	committed.emit()


## Tab: completes the last word; with several matches they are listed above the prompt.
func complete() -> void:
	var result := ShellCompletion.complete(shell, _input_text)
	var matches: PackedStringArray = result.matches
	if result.line == _input_text and matches.size() > 1:
		_lines.append(prompt() + _input_text)
		_lines.append("  ".join(matches))
	_input_text = result.line
	_wake_cursor()


func current_line() -> String:
	return _input_text


func screen_lines() -> PackedStringArray:
	return _lines


func _wake_cursor() -> void:
	_cursor_on = true
	_clock = 0.0
	_scroll = 0.0
	_refresh()


## Shows the newest lines, or older ones after scroll_back(): the label wraps long lines, so
## whole visual lines are skipped.
func _refresh() -> void:
	if shell == null:
		return
	var all := _lines.duplicate()
	var shown := "" if _busy else prompt()
	all.append(shown + _input_text + (cursor if _cursor_on else " "))
	text = "\n".join(all)
	var fit := maxi(int(_room() / maxf(get_line_height(), 1.0)), 1)
	max_lines_visible = fit
	var newest := maxi(get_line_count() - fit, 0)
	_scroll = clampf(_scroll, 0.0, newest)
	lines_skipped = newest - int(_scroll)


## Height the screen really has: what the parent box leaves after its other rows. The label's
## own size would grow with the text (a Label asks for room for every line), so the newest
## lines would slide below the monitor instead of the old ones scrolling away.
func _room() -> float:
	var box := get_parent() as BoxContainer
	if box == null:
		return size.y
	var used := 0.0
	var rows := 0
	for child in box.get_children():
		var c := child as Control
		if c == null or not c.visible:
			continue
		rows += 1
		if c != self:
			used += c.size.y
	var gap := float(box.get_theme_constant(&"separation")) * maxf(rows - 1, 0)
	return maxf(box.size.y - used - gap, get_line_height())
