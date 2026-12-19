extends SceneTree
## Headless test for building circuits (12.4, chapter 03): a BuildPuzzle starts with every gate
## and wire empty; the screen moves part by part and cycles each one; a half adder wired
## XOR/AND passes, a wrong wiring fails the table; the Storage vault lever ([E] Wire the lock)
## opens the circuit panel instead of pulling, and after the half and the full adder pass and
## the panel closes, the lever pulls by itself and the chapter line is learned.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_adder_build.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const EXPECTED_CHECKS := 12
const HALF := "res://world/terminal/circuits/storage_half_adder.tres"
const FULL := "res://world/terminal/circuits/storage_full_adder.tres"

var failures := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_circuit()
	await _test_lock()
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


## The circuit alone: fields, wire choices, a wrong and a right half adder, the full adder.
func _test_circuit() -> void:
	var half = load(HALF)
	var c = load("res://world/terminal/build_circuit.gd").new(half)
	_check("half adder: 2 gates x 3 parts + 2 outputs = 8 fields, all empty",
		c.fields().size() == 8 and c.empty_fields().size() == 2 and not c.is_solved())
	_check("G1 wires come from A, B; G2 also from G1; outputs from any gate",
		c.options(["G1", "a"]) == PackedStringArray(["A", "B"])
		and c.options(["G2", "b"]) == PackedStringArray(["A", "B", "G1"])
		and c.options(["S", "src"]) == PackedStringArray(["A", "B", "G1", "G2"]))
	_wire(c, {"G1": ["OR", "A", "B"], "G2": ["AND", "A", "B"]}, {"S": "G1", "C": "G2"})
	var rows: Array = c.test()
	_check("OR for the sum fails only the 1+1 row", not c.is_solved()
		and not rows[3].ok and rows[0].ok and rows[3].got == "11" and rows[3].want == "01")
	c.gates.G1.type = "XOR"
	_check("XOR(A,B) -> S, AND(A,B) -> C is a half adder", c.is_solved())

	var full = load(FULL)
	var f = load("res://world/terminal/build_circuit.gd").new(full)
	_wire(f, {"G1": ["XOR", "A", "B"], "G2": ["XOR", "G1", "Ci"], "G3": ["AND", "A", "B"],
		"G4": ["AND", "G1", "Ci"], "G5": ["OR", "G3", "G4"]}, {"S": "G2", "Co": "G5"})
	_check("two half adders and an OR make the full adder (8 rows)",
		f.is_solved() and f.test().size() == 8)


## The vault lever with its lock and a circuit panel, driven through the screen's keys.
func _test_lock() -> void:
	var lever: Node3D = load("res://world/interactables/wall_switch.tscn").instantiate()
	var pull = lever.get_node(^"Pull")
	var lock = load("res://world/terminal/circuit_lock.gd").new()
	lock.name = "CircuitLock"
	lock.puzzles.append(load(HALF))
	lock.puzzles.append(load(FULL))
	lock.switch = pull
	var panel: Node = load("res://world/interactables/repair_panel/repair_panel.tscn").instantiate()
	lock.panel = panel
	pull.circuit_lock = lock
	lever.add_child(panel)
	lever.add_child(lock)
	root.add_child(lever)
	var actor := CharacterBody3D.new()
	root.add_child(actor)
	await _frames(3)
	var area: Area3D = lever.get_node(^"Interactable")
	_check("locked lever says [E] Wire the lock", area.action_text == "Wire the lock")
	area.interact(actor)
	await _frames(2)
	_check("pressing opens the circuit panel, the lever stays shut",
		panel.is_circuit_open() and paused and not pull.is_pulled())
	var screen = panel.get_node(^"%Circuit")
	_check("the build screen shows empty gates and both outputs",
		screen.build != null and screen.text.contains("G1 =«?   »") and screen.text.contains("C <-"))
	screen.run_test()
	_check("Enter with empty parts names them, no pass", screen.text.contains("is empty")
		and not lock.is_solved)
	_type(screen, ["XOR", "A", "B", "AND", "A", "B", "G1", "G2"])
	screen.run_test()
	_check("the half adder passes, the full adder comes next", screen.text.contains("(2/2)")
		and screen.text.contains("TEST PASSED") and not lock.is_solved)
	_type(screen, ["XOR", "A", "B", "XOR", "G1", "Ci", "AND", "A", "B", "AND", "G1", "Ci",
		"OR", "G3", "G4", "G2", "G5"])
	screen.run_test()
	await _wait(panel.complete_time + 0.3)
	_check("both pass: the panel closes, the lever pulls, prompt back to Pull",
		lock.is_solved and not panel.is_open() and pull.is_pulled() and area.action_text == "Pull"
		and not paused)
	var learned: PackedStringArray = load("res://world/terminal/learned_log.gd").lines()
	_check("chapter 03 is learned once, with the full adder's line",
		learned.size() == 1 and learned[0].contains("full adder"))


## Sets every field in order with the screen's own keys: ↑/↓ until it shows the value, → next.
func _type(screen, values: Array) -> void:
	for v in values:
		var guard := 0
		while screen.build.get_field(screen.build.fields()[screen.slot_index]) != v and guard < 12:
			screen.change(1)
			guard += 1
		screen.select(1)
	screen.slot_index = 0


func _wire(c, gates: Dictionary, outs: Dictionary) -> void:
	for g in gates:
		c.gates[g] = {"type": gates[g][0], "a": gates[g][1], "b": gates[g][2]}
	for o in outs:
		c.outs[o] = outs[o]


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(seconds: float) -> void:
	await create_timer(seconds, true, true).timeout


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS  " if ok else "FAIL  ") + label)
