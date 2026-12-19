class_name BuildCircuit
extends RefCounted
## A BuildPuzzle being built (x 19 Dec 2026): every part the player sets is a field, from
## left to right: each gate's type and its two input wires (G1 type, G1 a, G1 b, G2 type...),
## then each output's source. A wire can be an input or an earlier gate, so the circuit has
## no loops. The test runs every row and compares every output with its wanted column.

var puzzle: BuildPuzzle
## Gate name -> {"type": "", "a": "", "b": ""}; "" is not set yet.
var gates: Dictionary = {}
## Output name -> source wire ("" not wired yet).
var outs: Dictionary = {}


func _init(p: BuildPuzzle) -> void:
	puzzle = p
	for i in p.gate_count:
		gates[gate_name(i)] = {"type": "", "a": "", "b": ""}
	for o in p.outputs:
		outs[o] = ""


static func gate_name(i: int) -> String:
	return "G%d" % (i + 1)


## Every field in cursor order: [gate or output name, part] with part "type", "a", "b" or "src".
func fields() -> Array:
	var out := []
	for i in puzzle.gate_count:
		for part in ["type", "a", "b"]:
			out.append([gate_name(i), part])
	for o in puzzle.outputs:
		out.append([o, "src"])
	return out


## The choices for one field: gate types, or the wires that exist before that gate (inputs
## and earlier gates; an output may take any gate).
func options(field: Array) -> PackedStringArray:
	if field[1] == "type":
		return puzzle.allowed
	var wires: PackedStringArray = puzzle.inputs.duplicate()
	var limit := puzzle.gate_count if field[1] == "src" else int(String(field[0]).substr(1)) - 1
	for i in limit:
		wires.append(gate_name(i))
	return wires


func get_field(field: Array) -> String:
	if field[1] == "src":
		return String(outs[field[0]])
	return String(gates[field[0]][field[1]])


## The previous (-1) or next (1) choice in field number `index`; from empty, the first one.
func cycle(index: int, dir: int) -> String:
	var field: Array = fields()[index]
	var opts := options(field)
	var at := opts.find(get_field(field))
	var next := opts[0] if at < 0 else opts[posmod(at + dir, opts.size())]
	if field[1] == "src":
		outs[field[0]] = next
	else:
		gates[field[0]][field[1]] = next
	return next


## Fields still empty, by name ("G1 a", "C"); a NOT needs only its first wire.
func empty_fields() -> PackedStringArray:
	var out: PackedStringArray = []
	var used := _used_gates()
	for g: String in gates:
		if not g in used:
			continue
		var gate: Dictionary = gates[g]
		for part in ["type", "a", "b"]:
			if part == "b" and gate.type == "NOT":
				continue
			if gate[part] == "":
				out.append("%s %s" % [g, part])
	for o: String in outs:
		if outs[o] == "":
			out.append(o)
	return out


## Gates an output depends on (unused gates may stay empty).
func _used_gates() -> Array:
	var used := []
	var todo: Array = outs.values()
	while not todo.is_empty():
		var w: String = todo.pop_back()
		if gates.has(w) and not w in used:
			used.append(w)
			todo.append(gates[w].a)
			todo.append(gates[w].b)
	return used


func value(wire: String, values: Dictionary) -> bool:
	if values.has(wire):
		return values[wire]
	if not gates.has(wire):
		return false
	var g: Dictionary = gates[wire]
	return Circuit.gate(g.type, [value(g.a, values), value(g.b if g.b != "" else g.a, values)])


func row_inputs(row: int) -> Dictionary:
	var values := {}
	var n := puzzle.inputs.size()
	for i in n:
		values[puzzle.inputs[i]] = (row >> (n - 1 - i)) & 1 == 1
	return values


## Each row: {"inputs": "01", "got": "10", "want": "10", "ok": bool}, outputs in order.
func test() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for row in 1 << puzzle.inputs.size():
		var values := row_inputs(row)
		var bits := ""
		for i in puzzle.inputs:
			bits += "1" if values[i] else "0"
		var got := ""
		var want := ""
		for o in puzzle.outputs:
			got += "1" if value(outs[o], values) else "0"
			want += String(puzzle.targets.get(o, ""))[row]
		rows.append({"inputs": bits, "got": got, "want": want, "ok": got == want})
	return rows


func is_solved() -> bool:
	if not empty_fields().is_empty():
		return false
	for r in test():
		if not r.ok:
			return false
	return true
