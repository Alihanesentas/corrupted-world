## Quarantine interactions, containment, reward milestones and local ASCII visibility.
extends SceneTree

const ROOM := "res://world/regions/quarantine.tscn"

var room: Node3D
var actor: Node3D
var events: Node
var failures: int = 0
var awards: Array[int] = []


func _init() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1


func _wait(seconds: float) -> void:
	for i in ceili(seconds * Engine.physics_ticks_per_second) + 2:
		await physics_frame


func _run() -> void:
	if DisplayServer.get_name() != "headless":
		quit(1)
		return
	events = root.get_node(^"Events")
	var game := Node3D.new()
	root.add_child(game)
	var post := MeshInstance3D.new()
	post.name = "AsciiPost"
	post.hide()
	game.add_child(post)
	var world := Node3D.new()
	game.add_child(world)
	var regions := Node3D.new()
	world.add_child(regions)
	room = (load(ROOM) as PackedScene).instantiate() as Node3D
	regions.add_child(room)
	actor = Node3D.new()
	game.add_child(actor)
	await _wait(0.12)
	var clean: Array[Node3D] = []
	var infected: Array[Node3D] = []
	var kinds: Array[int] = []
	for file: Node3D in room.files:
		if file.infected:
			infected.append(file)
		else:
			clean.append(file)
		if not kinds.has(file.kind):
			kinds.append(file.kind)
		_check("visible tagged file", file.visible and file.has_node("Document/AsciiTag"))
	_check("five different files, split 3/2", kinds.size() == 5 and clean.size() == 3 and infected.size() == 2)
	_check("old pickups gone", not room.has_node("Interactions/DataShard1"))
	_check("no real lamps", room.find_children("*", "Light3D", true, false).is_empty())
	var edges: Node3D = room.get_node("AsciiEdges")
	_check("normal view", not edges.visible)
	post.show()
	_check("ASCII marks both ramp and cover", edges.visible and edges.has_node("RampEdges") and edges.has_node("CoverEdges"))
	post.hide()
	_check("normal view again", not edges.visible)
	for worm: Node3D in room.cells.worms:
		_check("isolated and visible", worm.visible and not worm.can_process()
			and not worm.hurtbox.monitoring and not worm.alarm.enabled
			and worm.state_machine.get_current_name() == &"Contained")
	events.xp_changed.connect(_record)
	await _interruptions(clean[0], infected[0])
	await _deliver(clean[0], 1)
	await _deliver(infected[0], 2)
	await _deliver(infected[1], 3)
	_check("bonus alone leaves door locked", room.lock.collected == 1 and room.deleted == 2 and awards == [10])
	await _deliver(clean[1], 4)
	_check("2/3 stays closed", not room.lock.is_unlocked() and not room.lock.barrier.is_open())
	await _deliver(clean[2], 4)
	await _wait(room.lock.barrier.open_time)
	_check("3/3 automatic door", room.lock.barrier.is_open() and not room.lock.interactable.enabled)
	_check("both awards paid exactly once", awards == [10, 40] and not room.progress.claim(1) and not room.progress.claim(2))
	events.player_died.emit()
	_check("death preserves progress", room.lock.collected == 3 and room.deleted == 2 and room.cells.released == 4)
	_check("Trojan is independent", room.get_node("QuarantineTrojanTrap/FakeFile").lock == null)
	print("Quarantine failures: ", failures)
	quit(1 if failures else 0)


func _record(value: int, _required: int, _level: int) -> void:
	awards.append(value)


func _interruptions(file: Node3D, other: Node3D) -> void:
	actor.global_position = file.global_position
	file.reach.interact(actor)
	_check("single badge, no model", room.hud.badge.visible and not other.reach.interact(actor)
		and actor.get_child_count() == 0 and room.lock.collected == 0)
	room.bin.reach.interact(actor)
	_check("unscanned rejected", room.carried == file and room.hud.notice.text == "SCAN REQUIRED")
	actor.global_position = room.scanner.global_position
	await _wait(0.6)
	_check("first guard targets actor", room.cells.worms[0].target() == actor and room.cells.worms[0].can_process())
	_check("others remain still", not room.cells.worms[1].can_process() and room.cells.released == 1)
	_check("partial scan", room.scanner.elapsed > 0.0 and not file.scanned)
	actor.global_position = file.global_position
	await physics_frame
	await physics_frame
	_check("leaving cancels", room.scanner.elapsed == 0.0 and not file.scanned)
	events.player_died.emit()
	_check("returned on death", file.visible and not room.carried and not room.hud.badge.visible)
	file.reach.interact(actor)
	actor.global_position = room.to_global(Vector3(-9, 0, -4))
	await _wait(0.05)
	_check("room exit returns file, no extra guard", file.visible and not room.carried and room.cells.released == 1)


func _deliver(file: Node3D, breaches: int) -> void:
	actor.global_position = file.global_position
	file.reach.interact(actor)
	_check("limited breaches", room.cells.released == breaches)
	actor.global_position = room.scanner.global_position
	await _wait(room.scanner.duration + 0.05)
	_check("verdict", file.scanned and room.hud.notice.text == ("INFECTED" if file.infected else "CLEAN"))
	var right: Node3D = room.bin if file.infected else room.rack
	var wrong: Node3D = room.rack if file.infected else room.bin
	var before: int = room.lock.collected
	actor.global_position = wrong.global_position
	wrong.reach.interact(actor)
	_check("wrong destination", room.carried == file and room.hud.notice.text.contains("REQUIRED"))
	actor.global_position = right.global_position
	right.reach.interact(actor)
	_check("single delivery in flight", not right.reach.interact(actor))
	await _wait(right.duration + 0.05)
	_check("one delivery", file.delivered and not file.reach.interact(actor) and room.carried == null
		and room.lock.collected == before + (0 if file.infected else 1))
