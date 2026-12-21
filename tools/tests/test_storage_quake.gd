## Headless checks for Storage's rack batches, quest timer, falling damage and cleanup.
extends SceneTree

const STORAGE := "res://world/regions/storage.tscn"
const INTERACTIONS := "res://world/regions/storage_interactions.tscn"

var failures := 0
var events: Node
var room: Node3D
var player: Node3D
var quake: Node
var bug: Node3D


func _init() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


func _run() -> void:
	events = root.get_node(^"Events")
	room = Node3D.new()
	player = (load("res://player/player.tscn") as PackedScene).instantiate()
	bug = (load("res://enemies/bug/bug.tscn") as PackedScene).instantiate()
	room.add_child(player)
	room.add_child(bug)
	room.add_child((load(STORAGE) as PackedScene).instantiate())
	room.add_child((load(INTERACTIONS) as PackedScene).instantiate())
	root.add_child(room)
	quake = room.get_node(^"StorageInteractions/StorageQuake")
	# Drive the clock synchronously without waiting two minutes or running enemy AI.
	_test_setup()
	_test_timer_and_damage()
	_test_waves()
	_test_reload()
	# Let deferred setup finish and the engine release physics and rendering resources.
	room.queue_free()
	await process_frame
	await process_frame
	print("Storage quake: %d failed" % failures)
	quit(1 if failures else 0)


func _test_setup() -> void:
	_check("65 racks with 14 boxes and 40 disk trays each",
		quake.contents.places.size() == 65 and quake.contents.items.size() == 54)
	_check("only three fixed bare racks and no debris before the quest",
		quake.contents.empty == {10: true, 36: true, 26: true} and quake.falling.airborne.is_empty())
	var collisions := room.get_node(^"Storage/Dress/ShelfColliders")
	_check("15 solid rows; quake adds neither physics bodies nor lights",
		collisions.get_child_count() == 15 and quake.find_children("*", "CollisionObject3D").is_empty()
		and quake.find_children("*", "Light3D").is_empty())
	events.shard_collected.emit(&"memory", 0, 3, "")
	events.shard_collected.emit(&"storage", 1, 3, "")
	_check("other regions and pickups do not start the clock", not quake.active)
	quake._rng.seed = 101
	events.shard_collected.emit(&"storage", 0, 3, "")
	_check("assignment starts one shuffled queue", quake.active and quake.remaining.size() == 62)


func _test_timer_and_damage() -> void:
	var place: Transform3D = quake.contents.places[0]
	player.position = place * Vector3(-0.46, 0, -0.85)
	bug.position = player.position
	var hp: int = player.health.current_hp
	var bug_hp: int = bug.health.current_hp
	player.health.invulnerable_time = 0.0
	quake.nearby_radius = 1.0
	quake._physics_process(3.0)
	events.shard_collected.emit(&"storage", 0, 3, "")
	player.position = Vector3(23, 0, 0)
	quake._physics_process(10.0)
	_check("leaving pauses time and repeated assignment does not reset it",
		is_equal_approx(quake.time_left, 5.0) and quake.contents.empty.size() == 3)
	player.position = bug.position
	quake._physics_process(4.99)
	_check("no early release", quake.falling.airborne.is_empty())
	quake._physics_process(0.02)
	_check("first wave includes the nearby rack", quake.contents.empty.has(0)
		and quake.contents.empty.size() == 7 and quake.falling.airborne.size() == 216)
	for frame in 60:
		quake._physics_process(1.0 / 60.0)
	_check("one 8 HP hit even without i-frames; the Bug on the same spot is unharmed",
		player.health.current_hp == hp - 8 and bug.health.current_hp == bug_hp)
	quake._physics_process(1.0)
	_check("landed contents persist without damage or animation", quake.falling.airborne.is_empty()
		and quake.contents.empty.has(0) and player.health.current_hp == hp - 8)


func _test_waves() -> void:
	events.expert_finished.emit(&"storage")
	_check("XOR alone does not repair Storage", quake.active and not quake.repaired)
	for wave in range(2, 17):
		var previous: int = quake.contents.empty.size()
		quake._tick(quake.time_left, player.position)
		var count := 4 if wave <= 14 else 3
		_check("wave %d releases only new racks" % wave,
			quake.contents.empty.size() == previous + count)
		quake.falling.advance(1.0, Vector3.ZERO, null, null, 8)
	quake._tick(7.99, player.position)
	quake._tick(0.02, player.position)
	_check("after 16 waves only camera pulses continue", quake.contents.empty.size() == 65
		and quake.remaining.is_empty() and quake.active and quake._shake_left > 0.0
		and quake.falling.airborne.is_empty())
	events.region_repaired.emit(&"storage")
	_check("terminal restores all racks", quake.contents.empty.is_empty()
		and not quake.active and not quake.is_physics_processing())


func _fresh_layer() -> void:
	room.get_node(^"StorageInteractions").free()
	var layer := (load(INTERACTIONS) as PackedScene).instantiate()
	room.add_child(layer)
	quake = layer.get_node(^"StorageQuake")


func _test_reload() -> void:
	root.get_node(^"RegionState").reset()
	var first_order: Array[int] = []
	for phase in [1, 2, 3]:
		_fresh_layer()
		quake._rng.seed = 100 + phase
		quake._apply_snapshot({"experts": {"storage": {"phase": phase}}})
		_check("unfinished repair resumes from phase %d" % phase,
			quake.active and quake.remaining.size() == 62 and quake.contents.empty.size() == 3)
		if first_order.is_empty():
			first_order.assign(quake.remaining)
		else:
			_check("different seeds change the order", first_order != quake.remaining)
		quake._release_wave(Vector3.ZERO)
		quake._on_repair(&"storage")
		_check("repair during a fall cancels all hits and restores every rack",
			quake.contents.empty.is_empty() and quake.falling.airborne.is_empty())
	_fresh_layer()
	quake._apply_snapshot({"regions": ["storage"], "experts": {"storage": {"done": true}}})
	_check("saved repair wins over quest progress", quake.repaired and not quake.active
		and quake.contents.empty.is_empty())
