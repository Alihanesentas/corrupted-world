extends SceneTree
## Headless test for Memory's enemy order (y, 23 Dec 2026, MemoryBugGate): the room starts
## empty, the expert's shard quest brings one Bug per shard, solving the exercise alone wakes
## nothing, and the end of the terminal hint talk wakes the 6 patrol Bugs on their own spots.
## A respawn keeps them asleep; a loaded save with the expert done wakes them, one in the
## exercise does not.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_memory_spawn_order.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const EXPECTED_CHECKS := 9
const PATROL_BUGS := 6
## ExpertNPC.Phase.EXERCISE and DONE (saved as ints).
const PHASE_EXERCISE := 2
const PHASE_DONE := 3

## Untyped: they name autoloads, which do not exist yet when this script is compiled.
var failures := 0
var checks := 0
var events


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	events = root.get_node("Events")
	root.get_node("RegionState").reset()
	ClueBook.clear()
	await _test_play_order()
	await _test_load(true, PHASE_DONE, "a save with the expert done wakes the 6 Bugs", true)
	await _test_load(false, PHASE_EXERCISE, "a save in the exercise keeps them asleep", false)
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _test_play_order() -> void:
	var setup := await _setup()
	var world: Node3D = setup[0]
	var expert = setup[1]
	var gate = world.get_node("Navigation/Memory/MemoryBugGate")
	var bugs := _patrol_bugs(world)
	var spots := bugs.map(func(b: Node3D) -> Vector3: return b.global_position)
	_check("entry: %d patrol Bugs, all hidden and frozen" % PATROL_BUGS,
		bugs.size() == PATROL_BUGS and _active_count(bugs) == 0 and not gate.awake)

	events.respawn_requested.emit()
	events.player_respawned.emit(Vector3.ZERO)
	await _frames(3)
	_check("a respawn keeps them asleep", _active_count(bugs) == 0 and not gate.awake)

	expert.start_quest()
	await _frames(3)
	var guards: Array = expert.quest.bugs
	_check("quest taken: one active Bug beside each of the 3 shards, patrol Bugs asleep",
		guards.size() == 3 and _active_count(guards) == 3 and _beside_shards(expert.quest)
		and _active_count(bugs) == 0)

	events.dialogue_finished.emit(&"memory_expert")  # an earlier talk (intro, quest line)
	events.expert_finished.emit(&"memory")           # exercise solved
	await _frames(3)
	_check("exercise solved, hint not over: still asleep", _active_count(bugs) == 0 and not gate.awake)

	events.dialogue_finished.emit(&"memory_expert")  # the terminal hint ends
	await _frames(1)
	_check("hint over: all %d patrol Bugs awake" % PATROL_BUGS,
		gate.awake and _active_count(bugs) == PATROL_BUGS)
	var same := true
	for i in bugs.size():
		same = same and bugs[i].global_position.distance_to(spots[i]) < 0.05
	_check("each one on the spot it had at the start", same)
	gate.wake()
	_check("a second wake changes nothing", gate.awake and _active_count(bugs) == PATROL_BUGS)
	await _teardown(world, expert)


## A fresh scene, as after Continue: the expert is put back, then the save says so.
func _test_load(done: bool, phase: int, label: String, want_awake: bool) -> void:
	var setup := await _setup()
	var world: Node3D = setup[0]
	var expert = setup[1]
	expert.restore(done, phase)
	events.save_committed.emit("git checkout test")
	await _frames(1)
	var bugs := _patrol_bugs(world)
	_check(label, _active_count(bugs) == (PATROL_BUGS if want_awake else 0))
	await _teardown(world, expert)


func _setup() -> Array:
	var world: Node3D = load("res://world/world.tscn").instantiate()
	root.add_child(world)
	var expert = load("res://npcs/expert/memory_expert.tscn").instantiate()
	root.add_child(expert)
	expert.global_position = Vector3(3.5, 0, -45)
	await _frames(3)
	return [world, expert]


func _teardown(world: Node3D, expert: Node) -> void:
	world.queue_free()
	expert.queue_free()
	root.get_node("RegionState").reset()
	await _frames(3)


func _patrol_bugs(world: Node3D) -> Array:
	var out := []
	for i in PATROL_BUGS:
		var bug := world.get_node_or_null("Navigation/Memory/Enemies/MemoryBug%d" % (i + 1))
		if bug:
			out.append(bug)
	return out


## Bugs that are on screen and run their logic.
func _active_count(bugs: Array) -> int:
	var n := 0
	for bug: Node3D in bugs:
		if is_instance_valid(bug) and bug.is_visible_in_tree() and bug.can_process():
			n += 1
	return n


func _beside_shards(quest) -> bool:
	for i in quest.shards.size():
		if quest.bugs[i].global_position.distance_to(quest.shards[i].global_position) > 2.0:
			return false
	return true


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("%s  %s" % ["PASS" if ok else "FAIL", label])
