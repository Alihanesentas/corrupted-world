extends SceneTree
## Headless test for an expert's region task (x 19 Dec 2026, decisions 1a, 2a): in the real
## world, the Memory expert's 3 data shards land on Memory's BugSpawn markers with a Bug each,
## the objective points at a shard and counts them, and the last one gives the command clue
## card and sends the objective back to the expert.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_shard_quest.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const EXPECTED_CHECKS := 5

## Untyped: they name autoloads, which do not exist yet when this script is compiled.
var failures := 0
var checks := 0
var sent: Array = []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var events = root.get_node("Events")
	root.get_node("RegionState").reset()
	ClueBook.clear()
	events.objective_changed.connect(func(id: StringName, text: String, target: Node3D) -> void:
		sent.append([id, text, target]))
	var world: Node3D = load("res://world/world.tscn").instantiate()
	root.add_child(world)
	var expert = load("res://npcs/expert/memory_expert.tscn").instantiate()
	root.add_child(expert)
	expert.global_position = Vector3(3.5, 0, -45)
	var tracker = load("res://game/objective_tracker.gd").new()
	tracker.world = world
	root.add_child(tracker)
	await _frames(3)
	expert.start_quest()
	await _frames(3)
	var quest = expert.quest
	var markers: Node = world.get_node("Navigation/Memory/Markers")
	_check("3 shards, each on one of Memory's BugSpawn markers, a Bug beside each",
		quest.total == 3 and quest.bugs.size() == 3 and _on_markers(quest.shards, markers))
	_check("the goal counts the shards and points at one (%s)" % sent[-1][1],
		sent[-1][0] == &"memory_shards"
		and sent[-1][1] == "Collect data shards (0/3) for the MEMORY expert"
		and sent[-1][2] in quest.shards)
	quest.shards[0].collect()
	await _frames(3)
	_check("one picked up: 1/3", sent[-1][1].begins_with("Collect data shards (1/3)"))
	quest.shards[1].collect()
	quest.shards[2].collect()
	await _frames(3)
	_check("all in: the command card", ClueBook.has(&"memory_cmd"))
	_check("the goal goes back to the expert", sent[-1][0] == &"memory_expert"
		and sent[-1][2] == expert)
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _on_markers(shards: Array, markers: Node) -> bool:
	for shard in shards:
		var hit := false
		for m in markers.get_children():
			if m is Marker3D and String(m.name).begins_with("BugSpawn") \
					and m.global_position.distance_to(shard.global_position) < 0.1:
				hit = true
		if not hit:
			return false
	return true


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("PASS  " if ok else "FAIL  ", label)
