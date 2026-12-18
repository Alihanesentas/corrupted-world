class_name Circuit
extends RefCounted
## A CircuitPuzzle being solved (12.1): which gate sits in each slot, the output for any row
## of inputs and the test against the wanted truth table.

const GATES: PackedStringArray = ["AND", "OR", "NOT", "NAND", "NOR", "XOR", "XNOR"]

var puzzle: CircuitPuzzle
## Slot name -> gate name; "" while the slot is empty.
var choice: Dictionary = {}


func _init(p: CircuitPuzzle) -> void:
	puzzle = p
	for slot: Dictionary in p.slots:
		choice[slot.name] = ""


## The output of one gate for its input wires.
static func gate(kind: String, values: Array) -> bool:
	var a: bool = values[0]
	var b: bool = values[1] if values.size() > 1 else a
	match kind:
		"AND":
			return a and b
		"OR":
			return a or b
		"NOT":
			return not a
		"NAND":
			return not (a and b)
		"NOR":
			return not (a or b)
		"XOR":
			return a != b
		"XNOR":
			return a == b
	return false


func row_count() -> int:
	return 1 << puzzle.inputs.size()


## The input values of table row `row`, the first input as the most significant bit.
func row_inputs(row: int) -> Dictionary:
	var values := {}
	var n := puzzle.inputs.size()
	for i in n:
		values[puzzle.inputs[i]] = (row >> (n - 1 - i)) & 1 == 1
	return values


## The value on a wire (an input or a slot's output) for one row of inputs.
func value(wire: String, values: Dictionary) -> bool:
	if values.has(wire):
		return values[wire]
	var slot := _slot(wire)
	var ins: Array = []
	for w: String in slot.get("in", []):
		ins.append(value(w, values))
	var v := gate(choice.get(wire, ""), ins)
	values[wire] = v
	return v


func output(row: int) -> bool:
	return value(String(puzzle.slots.back().name), row_inputs(row))


func wanted(row: int) -> bool:
	return puzzle.expected.substr(row, 1) == "1"


## Every row: {"inputs": "01", "out": bool, "want": bool, "ok": bool}.
func test() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for row in row_count():
		var bits := ""
		for name in puzzle.inputs:
			bits += "1" if row_inputs(row)[name] else "0"
		var out := output(row)
		rows.append({"inputs": bits, "out": out, "want": wanted(row), "ok": out == wanted(row)})
	return rows


func empty_slots() -> PackedStringArray:
	var out: PackedStringArray = []
	for slot: Dictionary in puzzle.slots:
		if choice[slot.name] == "":
			out.append(slot.name)
	return out


func is_solved() -> bool:
	if not empty_slots().is_empty():
		return false
	for row in test():
		if not row.ok:
			return false
	return true


## Steps slot `index` to its next (dir 1) or previous (dir -1) allowed gate.
func cycle(index: int, dir: int) -> String:
	var slot: Dictionary = puzzle.slots[index]
	var gates: Array = slot.get("gates", GATES)
	var at := gates.find(choice[slot.name])
	if at == -1:
		at = 0 if dir > 0 else gates.size() - 1
	else:
		at = posmod(at + dir, gates.size())
	choice[slot.name] = gates[at]
	return gates[at]


func _slot(slot_name: String) -> Dictionary:
	for slot: Dictionary in puzzle.slots:
		if slot.name == slot_name:
			return slot
	return {}
