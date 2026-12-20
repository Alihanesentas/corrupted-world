extends SceneTree
## Headless test for the Memory expert (12.20, x 18 Dec 2026: U1a, U2a): it is in the
## "expert" group with "!" up, turns to a player within 8 m, [E] Talk runs the intro and
## sends the player for 3 data shards (each Bug-guarded); bringing them gives the command
## clue card, and the next talk opens the circuit panel; closing the panel unsolved leaves
## a retry talk that opens it again; solving NOT and AND gives 50 XP and the target clue
## card, sends Events.expert_finished(memory), drops the "!", tells the hint once the panel
## closes and from then on only the summary. Storage uses XOR. Network now hands over
## its maintenance command directly (test_network_quest.gd).
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_logic_expert.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Every _check before the last one; fewer means a script error skipped some.
const EXPECTED_CHECKS := 17
const EXPERT := "res://npcs/expert/memory_expert.tscn"

## Untyped: they name autoloads (Events, Progression, GameState), which do not exist yet when
## this script is compiled (architecture.md, tests).
var failures := 0
var checks := 0
var expert
var player: CharacterBody3D
var finished: Array[StringName] = []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var progression = root.get_node("Progression")
	progression.reset()
	root.get_node("Events").expert_finished.connect(func(id: StringName) -> void: finished.append(id))
	expert = load(EXPERT).instantiate()
	root.add_child(expert)
	player = CharacterBody3D.new()
	player.add_to_group("player")
	root.add_child(player)
	player.global_position = Vector3(5, 0, 0)
	await _frames(30)
	_check("in the expert group, not done, '!' up",
		expert.is_in_group(&"expert") and not expert.is_done and expert.mark.visible)
	_check("turns to a player within 8 m", absf(angle_difference(expert.rotation.y, PI / 2.0)) < 0.2)
	await _test_intro()
	await _test_retry()
	await _test_solve(progression)
	var network = load("res://npcs/expert/network_expert.tscn").instantiate()
	root.add_child(network)
	network.restore(false, network.Phase.EXERCISE)
	network.open_exercise()
	_check("Network turn-in restores the command dialogue without OR",
		network.talker.dialogue == network.hint and not network.panel.visible and network.puzzles.is_empty())
	_check("Network reserves the original OR puzzle for the GPU",
		network.gpu_circuit == load("res://world/terminal/circuits/network_or.tres")
		and network.gpu_circuit.expected == "0111" and network.gpu_step == network.GpuStep.OFF)
	network.queue_free()
	await _test_other(&"storage", "res://npcs/expert/storage_expert.tscn", "XOR")
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _test_intro() -> void:
	ClueBook.clear()
	expert.talk.interact(player)
	_check("[E] Talk starts the intro",
		expert.talker.is_talking() and expert.talker.dialogue == expert.intro)
	await _finish_talk()
	var quest = expert.quest
	_check("after the intro: the region task, 3 shards each with a Bug, no panel yet",
		expert.phase == expert.Phase.QUEST and quest.total == 3 and quest.bugs.size() == 3
		and not expert.panel.visible and not expert.mark.visible)
	var lines := []
	root.get_node("Events").shard_collected.connect(
		func(_r: StringName, c: int, _t: int, line: String) -> void: if c > 0: lines.append(line))
	for shard in quest.shards.duplicate():
		shard.collect()
	await _frames(2)
	_check("3 shards: their log lines, the command card, the '!' back",
		lines.size() == 3 and ClueBook.has(&"memory_cmd") and not ClueBook.has(&"memory_target")
		and expert.phase == expert.Phase.EXERCISE and expert.mark.visible)
	expert.talk.interact(player)
	await _finish_talk()
	_check("the next talk opens the circuit panel and pauses the game",
		expert.panel.is_circuit_open() and paused and expert.phase == expert.Phase.EXERCISE)


func _test_retry() -> void:
	expert.panel.close()
	await _frames(2)
	_check("closing unsolved keeps the expert waiting", not expert.is_done and not paused)
	expert.talk.interact(player)
	_check("the next talk is the retry line", expert.talker.dialogue == expert.retry)
	await _finish_talk()
	_check("then the panel opens again", expert.panel.is_circuit_open())


func _test_solve(progression) -> void:
	var xp_before: int = progression.xp + progression.level * 1000
	var screen = expert.panel.get_node(^"%Circuit")
	for i in 3:
		screen.change(1)
	screen.run_test()
	for i in 3:
		screen.change(1)
	screen.run_test()
	await _frames(2)
	_check("solving sends expert_finished(memory) once and drops the '!'",
		expert.is_done and finished == [&"memory"] and not expert.mark.visible)
	_check("solving gives XP and the target card",
		progression.xp + progression.level * 1000 > xp_before and ClueBook.has(&"memory_target"))
	await create_timer(expert.panel.complete_time + 0.2, true).timeout
	await _frames(2)
	_check("the panel closes, then the hint starts",
		not expert.panel.visible and expert.talker.is_talking() and expert.talker.dialogue == expert.hint)
	await _finish_talk()
	_check("after the hint: no panel, summary next", not expert.panel.visible
		and expert.talker.dialogue == expert.summary)
	expert.talk.interact(player)
	await _finish_talk()
	_check("a later talk opens no panel", not expert.panel.visible and finished.size() == 1)


## Storage still opens the parity gate.
func _test_other(region: StringName, path: String, gate: String) -> void:
	var other = load(path).instantiate()
	root.add_child(other)
	await _frames(2)
	other.open_exercise()
	var screen = other.panel.get_node(^"%Circuit")
	for i in 3:
		screen.change(1)
	var picked: String = screen.circuit.choice.get("G1", "")
	screen.run_test()
	await _frames(2)
	_check("%s expert: %s solves it and sends expert_finished" % [region, picked],
		picked == gate and other.is_done and finished.has(region) and other.region_id == region)
	other.panel.close()
	other.queue_free()
	await _frames(2)


## Clicks through the open conversation until it ends.
func _finish_talk() -> void:
	for i in 40:
		if not expert.talker.is_talking():
			break
		expert.talker.get_panel().advance()
		await _frames(1)
	await _frames(3)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(label: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1
