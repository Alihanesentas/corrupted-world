extends SceneTree
## Headless test for the HUD's stats line (x 19 Dec 2026): "[Tab] stats" at the start, "[Tab]
## spend 1 stat point" after a level up (and the level-up toast names the key), back to
## "[Tab] stats" once the point is spent on the Tab screen.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_stats_hint.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const EXPECTED_CHECKS := 5

## Untyped: they name autoloads, which do not exist yet when this script is compiled.
var failures := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var progression = root.get_node("Progression")
	progression.reset()
	var hud: Node = load("res://ui/hud/hud.tscn").instantiate()
	root.add_child(hud)
	await process_frame
	var hint: Label = hud.find_child("StatsHint", true, false)
	_check("start: '%s'" % hint.text, hint != null and hint.text == "[Tab] stats")
	progression.add_xp(progression.xp_to_next())
	await process_frame
	# LV 2 also owes the first perk pick (x 19 Dec 2026), which the hint names first.
	_check("after a level up: '%s'" % hint.text, hint.text == "[Tab] pick a perk, 1 point")
	_check("the level-up toast names the key",
		(hud.get_node("%Toast") as Label).text.ends_with("[Tab] spend the point"))
	PerkBook.pick(PerkBook.offers()[0].id, progression.level)
	progression.stats.emit_changed()
	await process_frame
	_check("perk taken: '%s'" % hint.text, hint.text == "[Tab] spend 1 stat point")
	progression.spend_point(0)
	await process_frame
	_check("point spent: back to '[Tab] stats'", hint.text == "[Tab] stats")
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("PASS  " if ok else "FAIL  ", label)
