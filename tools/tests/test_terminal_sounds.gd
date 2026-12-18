extends SceneTree
## Headless test for the terminal's result sounds (12.1): a rejected commit and shell errors play
## "error", a verified commit "ok", an answered ping "ping", plain output nothing; the circuit
## screen plays "toggle" on a gate change, "error" on a failed test and "ok" on a pass; every
## role used resolves to a real UiSfx sound.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_terminal_sounds.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const EXPECTED_CHECKS := 9
const TERMINAL := "res://world/interactables/repair_terminal.tscn"

var failures := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_shell_roles()
	_test_sounds_exist()
	await _test_screens()
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _test_shell_roles() -> void:
	var sh := Shell.new(_scenario())
	_check("unknown command: error",
		TerminalSounds.for_shell("lss", sh.run("lss")) == &"error")
	_check("plain output (ls) stays quiet", TerminalSounds.for_shell("ls", sh.run("ls")) == &"")
	_check("commit before the fix: error",
		TerminalSounds.for_shell("commit", sh.run("commit")) == &"error")
	sh.run("chmod +x repair.sh")
	sh.run("./repair.sh")
	_check("verified commit: ok", TerminalSounds.for_shell("commit", sh.run("commit")) == &"ok")
	var event: SystemEvent = load("res://world/events/event_network.tres")
	var net := Shell.new(event.scenario)
	var ping := net.run("ping -c 2 10.0.9.20")
	_check("ping: 'ping' when answered, 'error' when the route is broken (got %s)"
		% TerminalSounds.for_shell("ping", ping), TerminalSounds.for_shell("ping", ping)
		in [&"ping", &"error"] and TerminalSounds.for_shell("ping", "64 bytes from 1.1.1.1")
		== &"ping")


func _test_sounds_exist() -> void:
	var missing: Array[StringName] = []
	for role in [&"ok", &"error", &"ping", &"toggle", &"open", &"close"]:
		var sfx: Node = root.get_node("Sfx")
		if (sfx.call("variants", UiSfx.sound_name(role)) as Array).is_empty():
			missing.append(role)
	_check("every role has a sound in the gen set (missing: %s)" % [missing], missing.is_empty())


func _test_screens() -> void:
	var terminal: Node3D = (load(TERMINAL) as PackedScene).instantiate()
	root.add_child(terminal)
	await process_frame
	var panel: Node = terminal.get_node(^"RepairPanel")
	panel.open_shell(_scenario())
	await process_frame
	var shell: ShellScreen = panel.get_node("%Shell")
	shell.type_text("cat nothing")
	shell.submit()
	_check("the shell screen remembers the error sound", shell.last_sound == &"error")
	panel.close()
	var circuit: CircuitScreen = panel.get_node("%Circuit")
	var puzzles: Array[CircuitPuzzle] = [load("res://world/terminal/circuits/logic_and.tres")]
	panel.open_circuit(puzzles)
	await process_frame
	circuit.change(1)
	_check("a gate change plays toggle", circuit.last_sound == &"toggle")
	var passed := false
	for i in 6:
		circuit.run_test()
		if circuit.last_sound == &"ok":
			passed = true
			break
		_check_once_error(circuit)
		circuit.change(1)
	_check("a failed test plays error, the right gate plays ok", passed and _saw_error)
	panel.close()
	terminal.queue_free()


var _saw_error := false


func _check_once_error(circuit: CircuitScreen) -> void:
	if circuit.last_sound == &"error":
		_saw_error = true


func _scenario() -> TerminalScenario:
	var s := TerminalScenario.new()
	s.files = {"/home/repair/repair.sh": "restore\n"}
	s.scripts = {"/home/repair/repair.sh": "restored"}
	s.goal = PackedStringArray(["ran:/home/repair/repair.sh"])
	return s


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("PASS  " if ok else "FAIL  ", label)
