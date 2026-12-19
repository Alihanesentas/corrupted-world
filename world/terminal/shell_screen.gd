class_name ShellScreen
extends Label
## The fake shell on a terminal's screen (12.1, C4): the player types, Enter runs the line
## through a Shell, the output scrolls up and the newest lines stay in view. Every key goes
## out through key_typed, so the drawn keyboard lights the same key and the click plays.
## Works while the game is paused (the panel pauses it while a shell is open).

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
var _scenario: TerminalScenario
var _lines: PackedStringArray = []
var _input_text: String = ""
var _clock: float = 0.0
var _cursor_on: bool = true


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


func _process(delta: float) -> void:
	_clock += delta
	if _clock >= cursor_blink:
		_clock = 0.0
		_cursor_on = not _cursor_on
		_refresh()


func _input(event: InputEvent) -> void:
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
	_lines.append(shell.prompt() + line)
	var output := shell.run(line)
	last_sound = TerminalSounds.play(TerminalSounds.for_shell(line, output))
	if output != "":
		_lines.append_array(output.split("\n"))
	if _lines.size() > scrollback:
		_lines = _lines.slice(_lines.size() - scrollback)
	_wake_cursor()


## Tab: completes the last word; with several matches they are listed above the prompt.
func complete() -> void:
	var result := ShellCompletion.complete(shell, _input_text)
	var matches: PackedStringArray = result.matches
	if result.line == _input_text and matches.size() > 1:
		_lines.append(shell.prompt() + _input_text)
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


## Shows the newest lines: the label wraps long lines, so whole visual lines are skipped.
func _refresh() -> void:
	if shell == null:
		return
	var all := _lines.duplicate()
	all.append(shell.prompt() + _input_text + (cursor if _cursor_on else " "))
	text = "\n".join(all)
	var fit := maxi(int(_room() / maxf(get_line_height(), 1.0)), 1)
	max_lines_visible = fit
	lines_skipped = maxi(get_line_count() - fit, 0)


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
