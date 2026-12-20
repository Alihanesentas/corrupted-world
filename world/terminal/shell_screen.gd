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
## Visual lines scrolled back from the newest (0: pinned to the bottom). The mouse wheel, a
## two-finger touchpad swipe and PageUp/PageDown move it; typing or new output goes back down.
var scroll_back: int = 0
## Touchpad swipes come in small fractions of a line; they add up here.
var _pan_rest: float = 0.0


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
	if _scroll_input(event):
		get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed("ui_page_up", true):
		scroll(_page())
		return
	elif event.is_action_pressed("ui_page_down", true):
		scroll(-_page())
		return
	elif event.is_action_pressed("ui_cancel"):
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


## Moves the view `lines` visual lines back (positive, older) or forward (negative, newer).
func scroll(lines: int) -> void:
	scroll_back = maxi(scroll_back + lines, 0)
	_refresh()


## Mouse wheel and touchpad swipe (macOS two-finger pan). True when the event scrolled.
func _scroll_input(event: InputEvent) -> bool:
	var wheel := event as InputEventMouseButton
	if wheel and wheel.pressed:
		var step := maxi(int(roundf(wheel.factor * 3.0)), 1) if wheel.factor > 0.0 else 3
		if wheel.button_index == MOUSE_BUTTON_WHEEL_UP:
			scroll(step)
			return true
		if wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			scroll(-step)
			return true
		return false
	var pan := event as InputEventPanGesture
	if pan:
		# Same sign as Godot's ScrollContainer: positive y moves toward newer lines.
		_pan_rest -= pan.delta.y * 1.5
		var whole := int(_pan_rest)
		if whole != 0:
			_pan_rest -= whole
			scroll(whole)
		return true
	return false


func _page() -> int:
	return maxi(int(_room() / maxf(get_line_height(), 1.0)) - 1, 1)


## Adds characters to the line being typed, one key each.
func type_text(characters: String) -> void:
	scroll_back = 0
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
	scroll_back = 0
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
	_refresh()


## Shows the newest lines, or older ones while scrolled back: the label wraps long lines, so
## whole visual lines are skipped.
func _refresh() -> void:
	if shell == null:
		return
	var all := _lines.duplicate()
	var shown := "" if _busy else prompt()
	all.append(shown + _input_text + (cursor if _cursor_on else " "))
	text = "\n".join(all)
	var fit := _fit_lines(_room())
	if max_lines_visible != fit:  # set only on change: each change resizes the label again
		max_lines_visible = fit
	var bottom := maxi(get_line_count() - fit, 0)
	scroll_back = mini(scroll_back, bottom)
	lines_skipped = bottom - scroll_back


## How many lines fit in `room`. A label of n lines is n font heights, plus line and
## paragraph spacing between them (every line here is a paragraph), plus its style margins;
## a label taller than its box would push the box past the monitor's bottom edge.
func _fit_lines(room: float) -> int:
	var font_height := get_theme_font(&"font").get_height(get_theme_font_size(&"font_size"))
	var gap := float(get_theme_constant(&"line_spacing")) \
			+ float(get_theme_constant(&"paragraph_spacing"))
	var margins := get_theme_stylebox(&"normal").get_minimum_size().y
	return maxi(int((room - margins + gap) / maxf(font_height + gap, 1.0)), 1)


## Height the screen really has: what the parent box leaves after its other rows. The label's
## own size would grow with the text (a Label asks for room for every line), so the newest
## lines would slide below the monitor instead of the old ones scrolling away. The box's height
## is read from the monitor glass it is anchored to, not from the box itself: a box that has
## already grown would let the text grow with it, a little more on every new line.
func _room() -> float:
	var box := get_parent() as BoxContainer
	if box == null:
		return size.y
	var height := box.size.y
	var glass := box.get_parent() as Control
	if glass and box.anchor_top == 0.0 and box.anchor_bottom == 1.0:
		height = glass.size.y - box.offset_top + box.offset_bottom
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
	return maxf(height - used - gap, get_line_height())
