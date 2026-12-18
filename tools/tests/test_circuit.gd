extends SceneTree
## Headless test for the circuit panel (12.1) and chapter 01's puzzles (12.2): gate logic,
## truth-table tests, slot and gate keys, the panel's circuit mode (pause, keys, solved ->
## committed) and the shell's `circuit` command with its "solved:circuit" goal.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_circuit.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const EXPECTED_CHECKS := 17
const TERMINAL := "res://world/interactables/repair_terminal.tscn"
const NOT_PUZZLE := "res://world/terminal/circuits/logic_not.tres"
const AND_PUZZLE := "res://world/terminal/circuits/logic_and.tres"

var failures := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_gates()
	_test_circuit()
	await _test_panel()
	await _test_shell_command()
	print("circuit: %d checks, %d failed" % [checks, failures])
	if checks != EXPECTED_CHECKS:
		print("FAIL expected %d checks, ran %d" % [EXPECTED_CHECKS, checks])
		failures += 1
	quit(1 if failures > 0 else 0)


func _test_gates() -> void:
	var table := ""
	for kind in ["AND", "OR", "NAND", "NOR", "XOR", "XNOR"]:
		for row in [[false, false], [false, true], [true, false], [true, true]]:
			table += "1" if Circuit.gate(kind, row) else "0"
		table += " "
	_check(table == "0001 0111 1110 1000 0110 1001 ", "two-input gates follow their truth tables (%s)" % table)
	_check(Circuit.gate("NOT", [true]) == false and Circuit.gate("NOT", [false]) == true, "NOT flips one input")


func _test_circuit() -> void:
	var c := Circuit.new(load(AND_PUZZLE))
	_check(c.row_count() == 4 and c.row_inputs(2) == {"A": true, "B": false}, "rows count 00..11 with A most significant")
	_check(c.empty_slots() == PackedStringArray(["G1"]) and not c.is_solved(), "an empty slot is never solved")
	c.cycle(0, 1)
	_check(c.choice.G1 == "OR" and not c.is_solved(), "cycling starts at the first allowed gate (OR is wrong)")
	var rows := c.test()
	_check(rows[1].out and not rows[1].want and not rows[1].ok and rows[3].ok, "the test marks the wrong rows")
	c.cycle(0, -1)
	_check(c.choice.G1 == "NAND", "cycling backwards wraps")
	c.choice.G1 = "AND"
	_check(c.is_solved(), "AND solves the two-key door")
	var chain := CircuitPuzzle.new()
	chain.inputs = PackedStringArray(["A", "B", "C"])
	chain.slots = [{"name": "G1", "in": ["A", "B"]}, {"name": "G2", "in": ["G1", "C"]}]
	chain.expected = "00000001"
	var cc := Circuit.new(chain)
	cc.choice = {"G1": "AND", "G2": "AND"}
	_check(cc.is_solved() and cc.row_count() == 8, "slots chain: (A AND B) AND C opens only on 111")


func _test_panel() -> void:
	root.size = Vector2i(1152, 648)
	var terminal: Node3D = (load(TERMINAL) as PackedScene).instantiate()
	root.add_child(terminal)
	await process_frame
	# Untyped: RepairPanel reaches Events, and typing it here breaks the compile order.
	var panel: Node = terminal.get_node(^"RepairPanel")
	var screen: CircuitScreen = panel.get_node(^"%Circuit")
	var puzzles: Array[CircuitPuzzle] = [load(NOT_PUZZLE), load(AND_PUZZLE)]
	panel.open_circuit(puzzles)
	await process_frame
	_check(panel.is_circuit_open() and paused and screen.visible and not panel.get_node(^"%Shell").visible
		and "CHAPTER 01" in screen.text and "???" in screen.text, "open_circuit pauses and draws the empty slot")
	var keys := [""]
	screen.key_typed.connect(func(k: String) -> void: keys[0] += k)
	screen.run_test()
	_check("empty" in screen.text and keys[0] == "\n", "testing with an empty slot says so; Enter lights the key")
	screen.change(1)
	screen.run_test()
	_check("TEST FAILED" in screen.text and "XX" in screen.text, "a wrong gate fails and the table shows the wrong rows")
	var done := [false]
	panel.committed.connect(func() -> void: done[0] = true)
	screen.change(1)
	screen.change(1)
	screen.run_test()
	_check("(2/2)" in screen.text and not done[0], "NOT passes the first door and the AND circuit follows")
	screen.change(1)
	screen.change(1)
	screen.change(1)
	screen.run_test()
	_check(done[0] and panel.get_node(^"%Status").text == "CIRCUIT VERIFIED", "AND passes the last test: committed")
	await create_timer(panel.complete_time + 0.2, true).timeout
	_check(not panel.visible and not paused, "the panel closes by itself and the game runs again")
	terminal.free()


func _test_shell_command() -> void:
	var terminal: Node3D = (load(TERMINAL) as PackedScene).instantiate()
	root.add_child(terminal)
	await process_frame
	var panel: Node = terminal.get_node(^"RepairPanel")
	var scenario := TerminalScenario.new()
	scenario.circuit = [load(AND_PUZZLE)]
	scenario.goal = PackedStringArray(["solved:circuit"])
	panel.open_shell(scenario)
	var shell_screen: ShellScreen = panel.get_node(^"%Shell")
	var circuit_screen: CircuitScreen = panel.get_node(^"%Circuit")
	shell_screen.type_text("circuit")
	shell_screen.submit()
	var switched: bool = panel.is_circuit_open() and circuit_screen.visible and not shell_screen.visible
	circuit_screen.exited.emit()
	var back: bool = panel.is_shell_open() and shell_screen.visible and "not tested" in shell_screen.text
	_check(switched and back and "rejected" in shell_screen.shell.run("commit"),
		"'circuit' swaps to the panel, Esc comes back, commit still refused")
	shell_screen.type_text("circuit")
	shell_screen.submit()
	circuit_screen.circuit.choice.G1 = "AND"
	circuit_screen.run_test()
	_check(panel.is_shell_open() and "test passed" in shell_screen.text
		and "verified" in shell_screen.shell.run("commit"), "a passed circuit meets solved:circuit, commit verifies")
	panel.close()
	terminal.free()


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1
