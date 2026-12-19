extends SceneTree
## Headless test for the repair strike's HUD slot (x 19 Dec 2026): the skill strip ends with
## `[F REPAIR]`, counts the cooldown down (`[F REPAIR 5.0]`) and is ready again when it ends.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_repair_slot.gd

const EXPECTED_CHECKS := 4

var failures := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var player = (load("res://player/player.tscn") as PackedScene).instantiate()
	root.add_child(player)
	var bar = (load("res://ui/hud/skill_bar.tscn") as PackedScene).instantiate()
	root.add_child(bar)
	for i in 4:
		await physics_frame
	var strike = player.get_node("RepairStrike")
	_check("ready: '%s'" % bar.repair_text(), bar.repair_text() == "[F REPAIR]")
	strike._cooldown_left = 5.0
	await physics_frame
	_check("cooling: '%s'" % bar.repair_text(), bar.repair_text().begins_with("[F REPAIR 4.9")
		or bar.repair_text().begins_with("[F REPAIR 5.0"))
	strike._cooldown_left = 0.05
	for i in 10:
		await physics_frame
	_check("cooldown over, ready again: '%s'" % bar.repair_text(), bar.repair_text() == "[F REPAIR]")
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks + 1], checks + 1 == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS  " if ok else "FAIL  ") + label)
