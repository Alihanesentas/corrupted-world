extends SceneTree
## Headless test for the clue cards (1a, 3a, x 19 Dec 2026): a scenario with clue_ids shows a
## hint only when its card is in the ClueBook, points at who knows the rest, and keeps the old
## behaviour (every hint open) when it has no clue_ids.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_clue_book.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const EXPECTED_CHECKS := 7

var failures := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	ClueBook.clear()
	var sh := Shell.new(_scenario())
	_check("no card: hint points at the source",
		sh.run("hint") == "hint: no clues yet. Ask the MEMORY EXPERT how this is fixed.")
	_check("a card is added once", ClueBook.add(&"memory_cmd") and not ClueBook.add(&"memory_cmd"))
	var first := sh.run("hint")
	_check("first card: its hint, with the rest still hidden (%s)" % first,
		first.begins_with("hint 1/2: use ps") and first.contains("1 more clue(s) with the MEMORY EXPERT"))
	ClueBook.add(&"memory_target")
	_check("second card opens the next hint", sh.run("hint").begins_with("hint 2/2: kill -9"))
	var plain := _scenario()
	plain.clue_ids = PackedStringArray()
	ClueBook.clear()
	_check("no clue_ids: every hint is open as before",
		Shell.new(plain).run("hint").begins_with("hint 1/2: use ps"))
	var empty := TerminalScenario.new()
	_check("no hints at all", Shell.new(empty).run("hint") == "No hints here.")
	_check("help and man stay open without cards",
		sh.run("man kill").contains("kill") and sh.run("help").contains("hint"))
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _scenario() -> TerminalScenario:
	var s := TerminalScenario.new()
	s.hints = PackedStringArray(["use ps", "kill -9 the pid"])
	s.clue_ids = PackedStringArray(["memory_cmd", "memory_target"])
	s.clue_source = "the MEMORY EXPERT"
	return s


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("PASS  " if ok else "FAIL  ", label)
