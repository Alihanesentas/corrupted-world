extends SceneTree
## Headless test for the victory screen's "learned" list (12.17): LearnedLog keeps one line per
## chapter in the order solved, a shell `commit` and a solved circuit add their chapter's line,
## a new run clears the list and the victory screen shows (or hides) the block.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_learned_log.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const EXPECTED_CHECKS := 10
const MEMORY := "res://world/terminal/scenarios/memory.tres"
const NOT_PUZZLE := "res://world/terminal/circuits/logic_not.tres"
const AND_PUZZLE := "res://world/terminal/circuits/logic_and.tres"
const VICTORY := "res://ui/menus/victory_screen.tscn"

var failures := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_log()
	_test_shell_commit()
	_test_circuit()
	await _test_victory_screen()
	print("learned_log: %d checks, %d failed" % [checks, failures])
	if checks != EXPECTED_CHECKS:
		print("FAIL expected %d checks, ran %d" % [EXPECTED_CHECKS, checks])
		failures += 1
	quit(1 if failures > 0 else 0)


func _check(ok: bool, what: String) -> void:
	checks += 1
	if ok:
		print("PASS ", what)
	else:
		failures += 1
		print("FAIL ", what)


func _test_log() -> void:
	LearnedLog.clear()
	LearnedLog.add("CHAPTER 06 // NETWORKS", "routes pick the gateway")
	LearnedLog.add("CHAPTER 01 // LOGIC GATES", "NOT flips a bit")
	LearnedLog.add("CHAPTER 06 // NETWORKS", "ping and traceroute")
	LearnedLog.add("CHAPTER 09 // EMPTY", "  ")
	var lines := LearnedLog.lines()
	_check(lines == PackedStringArray(["06 NETWORKS  ping and traceroute", "01 LOGIC GATES  NOT flips a bit"]),
		"one line per chapter in solved order, same chapter replaces its text (%s)" % ", ".join(lines))
	_check(LearnedLog.short_title("Hash check") == "Hash check", "a title without CHAPTER stays as it is")
	LearnedLog.clear()
	_check(LearnedLog.count() == 0 and LearnedLog.lines().is_empty(), "clear empties the list")


func _test_shell_commit() -> void:
	LearnedLog.clear()
	var sh := Shell.new(load(MEMORY))
	sh.run("commit")
	_check(LearnedLog.count() == 0, "a rejected commit records nothing")
	sh.run("kill -9 1337")
	sh.run("commit")
	sh.run("commit")
	var lines := LearnedLog.lines()
	_check(lines.size() == 1 and lines[0].begins_with("05 PROCESSES  ps lists"),
		"the Memory commit records chapter 05 once (%s)" % ", ".join(lines))


func _test_circuit() -> void:
	LearnedLog.clear()
	var screen := CircuitScreen.new()
	root.add_child(screen)
	var puzzles: Array[CircuitPuzzle] = [load(NOT_PUZZLE), load(AND_PUZZLE)]
	screen.start(puzzles)
	for i in 3:
		screen.change(1)
	screen.run_test()
	_check(LearnedLog.lines() == PackedStringArray(["01 LOGIC GATES  NOT flips a bit: 0 becomes 1, 1 becomes 0"]),
		"solving the NOT circuit records chapter 01")
	for i in 3:
		screen.change(1)
	screen.run_test()
	var lines := LearnedLog.lines()
	_check(screen.is_finished() and lines.size() == 1 and lines[0].contains("AND outputs 1"),
		"the AND circuit of the same chapter replaces the line (%s)" % ", ".join(lines))
	screen.queue_free()


func _test_victory_screen() -> void:
	var game_state = root.get_node(^"GameState")
	var victory = load(VICTORY).instantiate()
	root.add_child(victory)
	await process_frame
	var learned: Control = victory.get_node(^"%Learned")
	var text: Label = victory.get_node(^"%Lines")
	LearnedLog.add("CHAPTER 07 // FILES AND PERMISSIONS", "chmod +x")
	victory.set_learned(LearnedLog.lines())
	_check(learned.visible and text.text.count("\n") == 1 and text.text.ends_with("07 FILES AND PERMISSIONS  chmod +x"),
		"the victory screen lists every learned chapter")
	game_state.reset_run_stats()
	_check(LearnedLog.count() == 0, "a new run clears what was learned")
	victory.set_learned(LearnedLog.lines())
	_check(not learned.visible, "with nothing learned the block stays hidden")
	victory.queue_free()
	await process_frame
