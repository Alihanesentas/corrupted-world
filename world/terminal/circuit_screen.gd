class_name CircuitScreen
extends Label
## The circuit panel on a terminal's screen (12.1): the puzzle's drawing with its gate slots,
## ←/→ picks a slot, ↑/↓ changes its gate, Enter tests every row of the truth table, H shows
## the next hint, Esc leaves. A list of puzzles is solved one after another; `solved` goes out
## after the last. Works while the game is paused, like the shell.

## One pressed key for the drawn keyboard ("\n" for Enter).
signal key_typed(key: String)
signal exited
## Every puzzle passed its test.
signal solved

## The last UiSfx role played: toggle on a gate change, error or ok on a test.
var last_sound: StringName = &""
var circuit: Circuit
var slot_index: int = 0
var _puzzles: Array[CircuitPuzzle] = []
var _step: int = 0
## The last test's rows, or empty before the first test of this puzzle.
var _rows: Array[Dictionary] = []
var _message: String = ""
var _hint_at: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process_input(false)


func start(puzzles: Array[CircuitPuzzle]) -> void:
	_puzzles = puzzles
	_load(0)
	set_process_input(true)


func stop() -> void:
	set_process_input(false)


func is_active() -> bool:
	return is_processing_input()


func is_finished() -> bool:
	return _step >= _puzzles.size()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed("ui_cancel"):
		exited.emit()
	elif event.is_action_pressed("ui_left", true):
		select(-1)
	elif event.is_action_pressed("ui_right", true) or event.is_action_pressed("ui_focus_next"):
		select(1)
	elif event.is_action_pressed("ui_up", true):
		change(-1)
	elif event.is_action_pressed("ui_down", true):
		change(1)
	elif event.is_action_pressed("ui_text_newline") or event.is_action_pressed("ui_accept"):
		run_test()
	elif key.keycode == KEY_H:
		key_typed.emit("h")
		hint()


## Moves the cursor to the previous (-1) or next (1) slot.
func select(dir: int) -> void:
	if is_finished():
		return
	slot_index = posmod(slot_index + dir, circuit.puzzle.slots.size())
	_refresh()


## Puts the previous (-1) or next (1) allowed gate in the selected slot.
func change(dir: int) -> void:
	if is_finished():
		return
	circuit.cycle(slot_index, dir)
	last_sound = TerminalSounds.play(&"toggle")
	_rows.clear()
	_message = ""
	_refresh()


## Enter: tests the whole table; a pass moves on to the next puzzle (or finishes).
func run_test() -> void:
	key_typed.emit("\n")
	if is_finished():
		return
	var empty := circuit.empty_slots()
	if not empty.is_empty():
		_message = "TEST: slot %s is empty. Pick a gate with ↑/↓." % ", ".join(empty)
		last_sound = TerminalSounds.play(&"error")
		_refresh()
		return
	_rows = circuit.test()
	var wrong := 0
	for row in _rows:
		if not row.ok:
			wrong += 1
	if wrong > 0:
		_message = "TEST FAILED: %d of %d rows wrong." % [wrong, _rows.size()]
		last_sound = TerminalSounds.play(&"error")
		_refresh()
		return
	LearnedLog.add(_puzzles[_step].chapter, _puzzles[_step].learned)
	last_sound = TerminalSounds.play(&"ok")
	if _step + 1 < _puzzles.size():
		_load(_step + 1)
		_message = "TEST PASSED. Next circuit."
		_refresh()
		return
	_step = _puzzles.size()
	_message = "TEST PASSED. All %d rows match." % _rows.size()
	_refresh()
	solved.emit()


## H: the current puzzle's next hint.
func hint() -> void:
	if is_finished():
		return
	var hints := circuit.puzzle.hints
	if hints.is_empty():
		_message = "No hints for this one."
	else:
		_message = "HINT: " + hints[mini(_hint_at, hints.size() - 1)]
		_hint_at += 1
	_refresh()


func screen_lines() -> PackedStringArray:
	return text.split("\n")


func _load(step: int) -> void:
	_step = step
	circuit = Circuit.new(_puzzles[step])
	slot_index = 0
	_rows.clear()
	_message = ""
	_hint_at = 0
	_refresh()


func _refresh() -> void:
	if circuit == null:
		return
	var p := circuit.puzzle
	var lines: PackedStringArray = [p.chapter]
	if _puzzles.size() > 1:
		lines[0] += "   (%d/%d)" % [mini(_step + 1, _puzzles.size()), _puzzles.size()]
	lines.append("")
	if p.brief != "":
		lines.append_array(p.brief.split("\n"))
		lines.append("")
	var drawing := p.diagram
	for i in p.slots.size():
		var slot_name := String(p.slots[i].name)
		var gate_name: String = circuit.choice[slot_name]
		var shown := gate_name if gate_name != "" else "???"
		var box := ("«%s»" if i == slot_index and not is_finished() else "[%s]") % (" " + shown).rpad(5)
		drawing = drawing.replace("{%s}" % slot_name, box)
	lines.append_array(drawing.split("\n"))
	lines.append("")
	if not _rows.is_empty():
		lines.append(" ".join(p.inputs) + " | OUT  WANT")
		for row in _rows:
			var bits: PackedStringArray = []
			for c: String in row.inputs:
				bits.append(c)
			lines.append("%s | %s    %s    %s" % [" ".join(bits), int(row.out), int(row.want),
				"ok" if row.ok else "XX"])
		lines.append("")
	if _message != "":
		lines.append(_message)
	lines.append("←/→ slot   ↑/↓ gate   Enter test   H hint   Esc exit")
	text = "\n".join(lines)
