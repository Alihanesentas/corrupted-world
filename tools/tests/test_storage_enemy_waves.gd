extends SceneTree
## Headless test for Storage's quest enemies (y, 23 Dec 2026, StorageEnemyWaves): no Worms and
## no armed traps at the start; the shard quest (still 3 shards, a Bug each) brings two swarms
## of 3; the solved exercise brings two swarms of 4 on the same spots and arms the 5 fake XP
## traps, and a trap wakes its Trojan. Every spot is on the walk map, reachable from the hub and
## 8 m clear of the expert and the swarms. A respawn changes nothing; a loaded save with the
## expert done brings the second wave and the traps, one in the exercise brings nothing.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_storage_enemy_waves.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const NAV := preload("res://world/navigation/world_navigation.tscn")
const QUEST_ENEMIES := "Navigation/StorageInteractions/QuestEnemies"
const EXPERT_AT := Vector3(-45, 0, 3.5)
const ON_MAP := 0.3
const CLEARANCE := 8.0
const TRAPS := 5
## Checks before the last one (which counts them).
const EXPECTED_CHECKS := 12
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
	await _test_load(true, PHASE_DONE)
	await _test_load(false, PHASE_EXERCISE)
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _test_play_order() -> void:
	var setup := await _setup(true)
	var world: Node3D = setup[0]
	var expert = setup[1]
	var nav: Node3D = setup[2]
	var waves = world.get_node(QUEST_ENEMIES + "/StorageEnemyWaves")
	var traps := _traps(world)

	_test_spots(world, nav, waves, traps)
	_check("start: no Worms, %d traps hidden and frozen" % TRAPS,
		_worms(waves).is_empty() and traps.size() == TRAPS and _armed(traps) == 0)

	expert.start_quest()
	await _frames(3)
	_check("quest started: still 3 shards with a Bug each",
		expert.quest.total == 3 and expert.quest.bugs.size() == 3)
	_check("quest started: 2 swarms of 3 on spots A and B (%s)" % [_sizes(waves)],
		_sizes(waves) == [3, 3] and _on_spots(waves, 0) and _armed(traps) == 0)

	events.respawn_requested.emit()
	events.player_respawned.emit(Vector3.ZERO)
	events.shard_collected.emit(&"storage", 0, 3, "")  # a second start changes nothing
	await _frames(3)
	_check("respawn and a repeated start: still 2 swarms of 3, traps off",
		_sizes(waves) == [3, 3] and _armed(traps) == 0)

	events.expert_finished.emit(&"storage")
	await _frames(3)
	_check("exercise solved: 2 more swarms of 4 on the same spots (%s)" % [_sizes(waves)],
		_sizes(waves) == [3, 3, 4, 4] and _on_spots(waves, 2))
	_check("exercise solved: all %d traps shown and live" % TRAPS, _armed(traps) == TRAPS)
	var fake: Area3D = traps[0].get_node("FakeXp")
	_check("the bait looks like XP but gives none (no script, no touch)",
		fake.get_script() == null and not fake.monitoring and fake.has_node("Visual"))

	traps[0].get_node("TrojanTrigger").trigger()
	await _frames(3)
	var trojan: Node = traps[0].get_node_or_null("StorageTrojan1")
	_check("coming close wakes StorageTrojan1 and hides the bait",
		trojan is Trojan and not fake.visible)
	await _teardown(world, expert, nav)


## A fresh scene, as after Continue: the expert is put back, then the save says so.
func _test_load(done: bool, phase: int) -> void:
	var setup := await _setup(false)
	var world: Node3D = setup[0]
	var expert = setup[1]
	var waves = world.get_node(QUEST_ENEMIES + "/StorageEnemyWaves")
	expert.restore(done, phase)
	events.save_committed.emit("git checkout test")
	await _frames(3)
	var traps := _traps(world)
	if done:
		_check("load, expert done: only the 2 swarms of 4 and the armed traps (%s)" % [_sizes(waves)],
			_sizes(waves) == [4, 4] and _armed(traps) == TRAPS)
	else:
		_check("load in the exercise: no Worms, traps off",
			_worms(waves).is_empty() and _armed(traps) == 0)
	await _teardown(world, expert, null)


func _test_spots(world: Node3D, nav: Node3D, waves, traps: Array) -> void:
	var map := (nav.get_node("Main") as NavigationRegion3D).get_navigation_map()
	var start := (world.get_node("Navigation/Hub/Markers/PlayerStart") as Node3D).global_position
	var spots: Array = waves.swarm_spots.map(func(s: Node3D) -> Vector3: return s.global_position)
	var bad: Array[String] = []
	var all_points: Array = spots + traps.map(func(t: Node3D) -> Vector3: return t.global_position)
	for p: Vector3 in all_points:
		var closest := NavigationServer3D.map_get_closest_point(map, p)
		var path := NavigationServer3D.map_get_path(map, start, closest, true)
		if closest.distance_to(p) > ON_MAP or path.is_empty() \
				or path[path.size() - 1].distance_to(closest) > ON_MAP:
			bad.append(str(p))
	_check("2 swarm spots and %d traps on the walk map and reachable, bad: %s" % [TRAPS, bad],
		bad.is_empty())
	var close: Array[String] = []
	for t: Node3D in traps:
		for other: Vector3 in spots + [EXPERT_AT]:
			if _flat(t.global_position, other) < CLEARANCE:
				close.append("%s near %s" % [t.name, other])
	for s: Vector3 in spots:
		if _flat(s, EXPERT_AT) < CLEARANCE:
			close.append("swarm spot %s near the expert" % s)
	_check("traps 8 m from swarms and expert, swarms 8 m from expert: %s" % [close], close.is_empty())


func _setup(with_nav: bool) -> Array:
	var world: Node3D = load("res://world/world.tscn").instantiate()
	root.add_child(world)
	var nav: Node3D = null
	if with_nav:
		nav = NAV.instantiate() as Node3D
		root.add_child(nav)
		for door: NavigationRegion3D in nav.get_node("Doors").get_children():
			door.enabled = true
	var expert = load("res://npcs/expert/storage_expert.tscn").instantiate()
	root.add_child(expert)
	expert.global_position = EXPERT_AT
	await _frames(3)
	if nav:
		await _settle((nav.get_node("Main") as NavigationRegion3D).get_navigation_map())
	return [world, expert, nav]


func _teardown(world: Node3D, expert: Node, nav: Node3D) -> void:
	world.queue_free()
	expert.queue_free()
	if nav:
		nav.queue_free()
	root.get_node("RegionState").reset()
	await _frames(3)


func _traps(world: Node3D) -> Array:
	var out := []
	for i in TRAPS:
		var trap := world.get_node_or_null("%s/XpTrap%d" % [QUEST_ENEMIES, i + 1])
		if trap:
			out.append(trap)
	return out


## Traps that are on screen and running.
func _armed(traps: Array) -> int:
	var n := 0
	for t: Node3D in traps:
		if t.is_visible_in_tree() and t.can_process():
			n += 1
	return n


func _worms(waves) -> Array:
	var out := []
	for swarm in waves.swarms:
		for child in swarm.get_children():
			if child is Worm:
				out.append(child)
	return out


## Worm count of every swarm made, in order.
func _sizes(waves) -> Array:
	return waves.swarms.map(func(s: Node) -> int:
		return s.get_children().filter(func(c: Node) -> bool: return c is Worm).size())


## The swarms from index `from` on stand on spot A and B in order.
func _on_spots(waves, from: int) -> bool:
	for i in waves.swarm_spots.size():
		var swarm: Node3D = waves.swarms[from + i]
		if _flat(swarm.global_position, waves.swarm_spots[i].global_position) > 0.1:
			return false
	return true


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _settle(map: RID) -> void:
	var it := NavigationServer3D.map_get_iteration_id(map)
	var frames := 0
	while NavigationServer3D.map_get_iteration_id(map) == it and frames < 600:
		await physics_frame
		frames += 1
	for i in 30:
		await physics_frame


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("%s  %s" % ["PASS" if ok else "FAIL", label])
