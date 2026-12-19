extends SceneTree
## Headless test for the git-like save (x 19 Dec 2026, decisions all a): SaveRepo commits,
## pushes, reloads and checks out; in the real game scene a checkpoint commits a snapshot,
## leaving the scene pushes it, and a checkout brings back the repaired region, level, XP,
## clue cards, the expert's progress and the player at the checkpoint. A shell commit opens a
## repair PR that waits for the region's expert and merges when the expert finishes.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_git_save.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const EXPECTED_CHECKS := 11
const PATH := "user://test_saves/repo.json"

## Untyped: they name autoloads, which do not exist yet when this script is compiled.
var failures := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	_test_repo()
	await _test_game()
	await _test_review()
	await _test_menus()
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _test_repo() -> void:
	SaveRepo.reset(PATH)
	var a := SaveRepo.commit("checkpoint: one", {"n": 1})
	var b := SaveRepo.commit("checkpoint: two", {"n": 2})
	_check("commits get 7-hex hashes, HEAD is the last, 2 unpushed",
		String(a.hash).length() == 7 and SaveRepo.head == b.hash and SaveRepo.unpushed == 2
		and b.parent == a.hash)
	SaveRepo.push()
	SaveRepo.reset(PATH)
	_check("push writes them; a new start reads HEAD and git log back",
		SaveRepo.has_saves() and SaveRepo.head == b.hash
		and SaveRepo.log_entries()[0].message == "checkpoint: two")
	_check("checkout moves HEAD and asks the next scene to restore",
		SaveRepo.checkout(a.hash) and SaveRepo.head == a.hash and SaveRepo.restore_hash == a.hash)
	SaveRepo.reset(PATH)


func _test_game() -> void:
	var game := await _new_game()
	var expert = _expert(&"memory")
	expert.restore(true, 3)
	ClueBook.add(&"memory_cmd")
	game.get_node("SaveController").call("_terminal", &"memory").repair()
	root.get_node("Progression").add_xp(250)
	var spawn := Transform3D(Basis(), Vector3(4, 0, -20))
	root.get_node("Events").checkpoint_reached.emit(&"test_cp", spawn)
	await _frames(3)
	var head := SaveRepo.find(SaveRepo.head)
	_check("a checkpoint commits '%s' with the snapshot" % head.get("message", ""),
		head.get("message", "") == "checkpoint: test_cp" and "memory" in head.state.regions)
	var level: int = root.get_node("Progression").level
	game.queue_free()
	await _frames(3)
	_check("leaving the scene commits and pushes", SaveRepo.unpushed == 0
		and FileAccess.file_exists(PATH))
	root.get_node("RegionState").reset()
	root.get_node("Progression").reset()
	ClueBook.clear()
	SaveRepo.checkout(head.hash)
	game = await _new_game()
	await _frames(5)
	var player: Node3D = game.get_node("Player")
	_check("checkout: Memory repaired, same level, the clue card back",
		root.get_node("RegionState").is_repaired(&"memory")
		and root.get_node("Progression").level == level and level > 1
		and ClueBook.has(&"memory_cmd"))
	_check("checkout: the expert done, the player at the checkpoint",
		_expert(&"memory").is_done and player.global_position.distance_to(spawn.origin) < 0.5)
	game.queue_free()
	await _frames(3)


func _test_review() -> void:
	root.get_node("RegionState").reset()
	var game := await _new_game()
	var terminal = game.get_node("SaveController").call("_terminal", &"memory")
	terminal.call("_on_shell_committed")
	await _frames(2)
	_check("shell commit with the expert unfinished: PR open, not repaired",
		terminal.pr_open and not terminal.is_repaired())
	root.get_node("Events").expert_finished.emit(&"memory")
	await _frames(2)
	_check("the expert finishes: PR merged, region repaired",
		not terminal.pr_open and terminal.is_repaired()
		and root.get_node("RegionState").is_repaired(&"memory"))
	game.queue_free()
	await _frames(3)


func _test_menus() -> void:
	SaveRepo.reset(PATH)
	var menu: Node = load("res://ui/menus/main_menu.tscn").instantiate()
	root.add_child(menu)
	await _frames(2)
	var cont := menu.find_child("Continue", true, false) as Button
	_check("a pushed save shows 'continue (HEAD ...)' in the main menu",
		cont != null and cont.text == "> continue (HEAD %s)" % SaveRepo.head)
	var saves: Node = load("res://ui/menus/saves_panel.gd").new()
	root.add_child(saves)
	saves.refresh()
	await _frames(1)
	var first := saves.get_child(1).get_child(0) as Button
	_check("Saves lists git log with HEAD marked (%s)" % first.text,
		first.text.begins_with("* %s (HEAD) save: leave the game" % SaveRepo.head))
	saves.queue_free()
	menu.queue_free()
	await _frames(2)


func _new_game() -> Node3D:
	var game: Node3D = load("res://game/game.tscn").instantiate()
	root.add_child(game)
	await _frames(6)
	return game


func _expert(region: StringName) -> Node:
	for e in get_nodes_in_group(&"expert"):
		if e.region_id == region:
			return e
	return null


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("PASS  " if ok else "FAIL  ", label)
