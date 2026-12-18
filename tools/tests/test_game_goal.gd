extends SceneTree
## Headless smoke test for 6.3 in the real game scene (game/game.tscn): the Guide stands on
## the hub's GuideSpot facing the player's start, and the HUD sends the player to the Memory
## expert (12.20) first with the arrow pointing somewhere; the Helper (12.19) starts next to the
## player, following.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_game_goal.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const EXPECTED_CHECKS := 5

var failures := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	root.get_node("RegionState").reset()
	var game: Node3D = load("res://game/game.tscn").instantiate()
	root.add_child(game)
	await _frames(5)
	var guide: Node3D = game.get_node("Guide")
	var spot: Node3D = game.get_node("World/Navigation/Hub/Markers/GuideSpot")
	var start: Node3D = game.get_node("World/Navigation/Hub/Markers/PlayerStart")
	_check("Guide stands on GuideSpot", guide.global_position.distance_to(spot.global_position) < 0.01)
	var to := start.global_position - guide.global_position
	_check("Guide faces the player's start", absf(angle_difference(guide.rotation.y, atan2(to.x, to.z))) < 0.05)
	var indicator: Control = game.get_node("Hud/Root/ObjectiveIndicator")
	_check("HUD goal: Talk to the MEMORY expert", indicator.objective_id == &"memory_expert"
			and (indicator.get_node("%Goal") as Label).text.contains("Talk to the MEMORY expert"))
	_check("the arrow is up", (indicator.get_node("%Arrow") as Label).visible)
	var helper: Node3D = game.get_node("Helper")
	var player: Node3D = game.get_node("Player")
	_check("the Helper starts next to the player, following",
			helper.global_position.distance_to(player.global_position) < 3.0
			and helper.state_machine.get_current_name() == &"Follow")
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS  " if ok else "FAIL  ") + label)
