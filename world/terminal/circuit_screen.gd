class_name CircuitScreen
extends Label
## The circuit panel on a terminal's screen (12.1): the puzzle's drawing with its gate slots,
## ←/→ picks a slot, ↑/↓ changes its gate, Enter tests every row of the truth table, H shows
## the next hint, Esc leaves. A list of puzzles is solved one after another; `solved` goes out
## after the last. Works while the game is paused, like the shell. A BuildPuzzle has no
## drawing: the player sets each gate's type and wires and each output's source (BuildCircuit).

## One pressed key for the drawn keyboard ("\n" for Enter).
signal key_typed(key: String)
signal exited
## Every puzzle passed its test.
signal solved

## The last UiSfx role played: toggle on a gate change, error or ok on a test.
var last_sound: StringName = &""
var circuit: Circuit
## Set instead of `circuit` while the current puzzle is a BuildPuzzle.
var build: BuildCircuit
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
	var count := build.fields().size() if build != null else circuit.puzzle.slots.size()
	slot_index = posmod(slot_index + dir, count)
	_refresh()


## Puts the previous (-1) or next (1) allowed gate in the selected slot.
func change(dir: int) -> void:
	if is_finished():
		return
	if build != null:
		build.cycle(slot_index, dir)
	else:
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
	var empty := build.empty_fields() if build != null else circuit.empty_slots()
	if not empty.is_empty():
		_message = "TEST: %s is empty. Set it with ↑/↓." % ", ".join(empty)
		last_sound = TerminalSounds.play(&"error")
		_refresh()
		return
	_rows = build.test() if build != null else circuit.test()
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
	var hints := _puzzles[_step].hints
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
	var p := _puzzles[step]
	build = BuildCircuit.new(p) if p is BuildPuzzle else null
	circuit = null if p is BuildPuzzle else Circuit.new(p)
	slot_index = 0
	_rows.clear()
	_message = ""
	_hint_at = 0
	_refresh()


func _refresh() -> void:
	if circuit == null and build == null:
		return
	var p := _puzzles[mini(_step, _puzzles.size() - 1)]
	var lines: PackedStringArray = [p.chapter]
	if _puzzles.size() > 1:
		lines[0] += "   (%d/%d)" % [mini(_step + 1, _puzzles.size()), _puzzles.size()]
	lines.append("")
	if p.brief != "":
		lines.append_array(p.brief.split("\n"))
		lines.append("")
	if build != null:
		_refresh_build(lines)
		return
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


## The build view: one line per gate, the outputs' wiring, then the table with every output.
func _refresh_build(lines: PackedStringArray) -> void:
	var p: BuildPuzzle = build.puzzle
	var fields := build.fields()
	var cells: Array[String] = []
	for i in fields.size():
		var shown := build.get_field(fields[i])
		shown = shown if shown != "" else "?"
		if fields[i][1] == "type":
			shown = shown.rpad(4)
		var mark := "«%s»" if i == slot_index and not is_finished() else " %s "
		cells.append(mark % shown)
	for g in p.gate_count:
		var at := g * 3
		var wires := "(%s,%s)" % [cells[at + 1], cells[at + 2]]
		if build.gates[BuildCircuit.gate_name(g)].type == "NOT":
			wires = "(%s)" % cells[at + 1]
		lines.append("  %s =%s%s" % [BuildCircuit.gate_name(g), cells[at], wires])
	var outs: PackedStringArray = []
	for o in p.outputs.size():
		outs.append("%s <-%s" % [p.outputs[o], cells[p.gate_count * 3 + o]])
	lines.append("  " + "    ".join(outs))
	lines.append("")
	if not _rows.is_empty():
		var names := "".join(p.outputs)
		lines.append(" ".join(p.inputs) + " | " + names.rpad(4) + " WANT")
		for row in _rows:
			var bits: PackedStringArray = []
			for c: String in row.inputs:
				bits.append(c)
			lines.append("%s | %s %s %s" % [" ".join(bits),
				String(row.got).rpad(4), String(row.want).rpad(4), "ok" if row.ok else "XX"])
		lines.append("")
	if _message != "":
		lines.append(_message)
	lines.append("←/→ part   ↑/↓ change   Enter test   H hint   Esc exit")
	text = "\n".join(lines)
