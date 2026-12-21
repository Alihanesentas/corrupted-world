extends SceneTree
## Check the keeper, one-document limit, bin, two rewards and linked exit on the real map.
## The fourth file remains a separate Trojan trap.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_recycle_bin_interactions.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Every _check below; fewer means a script error skipped some.
const EXPECTED_CHECKS := 44

const WORLD_PATH := "res://world/world.tscn"
const NAV_PATH := "res://world/navigation/world_navigation.tscn"
const ROOM := "Navigation/RecycleBin/"
const INTERACTIONS := ROOM + "Interactions/"
## Half the room's inner size (20 x 20 m) minus a corner's reach: beyond it is a corner.
const CORNER := 7.5
## Player body layer (architecture.md: physics layer 2).
const PLAYER_LAYER := 2
## The corridor side of the exit (Corridors scene) and a spot in the south corridor.
const CORRIDOR_DOOR := "Navigation/Corridors/Interactions/HiddenExitDoor"
const CORRIDOR_POINT := Vector3(0.0, 0.0, 38.0)

var world: Node3D
var nav: Node3D
var map: RID
## Stands in for the player when a test calls Interactable.interact() directly.
var actor: Node3D

var failures := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	world = (load(WORLD_PATH) as PackedScene).instantiate() as Node3D
	root.add_child(world)
	nav = (load(NAV_PATH) as PackedScene).instantiate() as Node3D
	root.add_child(nav)
	map = (nav.get_node(^"Main") as NavigationRegion3D).get_navigation_map()
	actor = Node3D.new()
	root.add_child(actor)
	await _settle()

	_test_placement()
	_test_details()
	await _test_fake_file()
	_test_exits_closed()
	await _test_collect()
	await _test_restored_rewards()

	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("%d checks, %d failed" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check(label: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


## Waits until the walk map has taken the latest changes (same as test_bug.gd).
func _settle() -> void:
	var it := NavigationServer3D.map_get_iteration_id(map)
	var frames := 0
	while NavigationServer3D.map_get_iteration_id(map) == it and frames < 600:
		await physics_frame
		frames += 1
	for i in 30:
		await physics_frame


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _seconds(seconds: float) -> void:
	await _frames(ceili(seconds * Engine.physics_ticks_per_second))


## The world collider a ray from `from` to `to` hits first (layer world), or null.
func _ray_hits(from: Vector3, to: Vector3) -> Object:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	return world.get_world_3d().direct_space_state.intersect_ray(query).get("collider")


func _reachable(from: Vector3, to: Vector3) -> bool:
	var start := NavigationServer3D.map_get_closest_point(map, from)
	var goal := NavigationServer3D.map_get_closest_point(map, to)
	var path := NavigationServer3D.map_get_path(map, start, goal, true)
	return not path.is_empty() and path[path.size() - 1].distance_to(goal) < 1.0


func _file(name: String) -> Node3D:
	return world.get_node(INTERACTIONS + name)


func _on_marker(node: Node3D, marker: String) -> bool:
	var spot: Marker3D = world.get_node(ROOM + "Markers/" + marker)
	return node.global_position.is_equal_approx(spot.global_position)


## Files on their markers, one upstairs, real ones off the corners and the fake in one; the
## player can walk to every file from the room's middle (the upper floor by its ramp).
func _test_placement() -> void:
	var names := ["DeletedFile1", "DeletedFile2", "DeletedFile3", "FakeFile"]
	var on_markers := true
	for n: String in names:
		on_markers = on_markers and _on_marker(_file(n), n)
	_check("the files and the Trojan spot stand on the room's markers",
		on_markers and _on_marker(world.get_node(INTERACTIONS + "TrojanSpawn"), "TrojanSpawn"))
	var upstairs := 0
	var real_off_corner := true
	for n: String in ["DeletedFile1", "DeletedFile2", "DeletedFile3"]:
		var at := _file(n).position
		upstairs += 1 if at.y > 2.0 else 0
		real_off_corner = real_off_corner and not (absf(at.x) > CORNER and absf(at.z) > CORNER)
	var fake := _file("FakeFile").position
	_check("one real file upstairs, real files off the corners, the fake one in a corner",
		upstairs == 1 and real_off_corner and absf(fake.x) > CORNER and absf(fake.z) > CORNER)
	var middle: Vector3 = (world.get_node(ROOM) as Node3D).global_position
	var reach_all := true
	for n: String in names:
		reach_all = reach_all and _reachable(middle, _file(n).global_position)
	_check("every file can be walked to from the room's middle", reach_all)


## A body on the player layer (capsule), standing in for the player near the fake file.
func _player_body() -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.collision_layer = PLAYER_LAYER
	body.collision_mask = 0
	body.add_to_group(&"player")
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	shape.shape = capsule
	shape.position = Vector3(0.0, 0.9, 0.0)
	body.add_child(shape)
	root.add_child(body)
	return body


## The fake file opens by itself when the player comes close (no key): it vanishes, its prompt
## is off and the Trojan wakes at its spot, once; standing farther away does nothing.
func _test_fake_file() -> void:
	var trigger: Node = world.get_node(INTERACTIONS + "TrojanTrigger")
	var fake: Node3D = _file("FakeFile")
	var fake_area: Area3D = fake.get_node(^"Interactable")
	var spawn: Node3D = world.get_node(INTERACTIONS + "TrojanSpawn")
	var trojan: Array = []
	trigger.triggered.connect(func(at: Vector3) -> void: trojan.append(at))
	var sense_radius: float = (trigger.sense.get_node(^"Shape").shape as CylinderShape3D).radius
	var reach: float = (fake_area.get_node(^"Reach").shape as CylinderShape3D).radius
	_check("it senses the player (mask = player layer) farther out than its [E] reach (%.1f > %.1f m)"
		% [sense_radius, reach], trigger.sense.collision_mask == PLAYER_LAYER and sense_radius > reach + 0.5)
	var body := _player_body()
	var toward := (fake.global_position - _room_middle()).normalized()
	body.global_position = fake.global_position - toward * (sense_radius + 1.5)
	await _frames(10)
	_check("farther away: nothing happens", trojan.is_empty() and fake.visible and not trigger.is_triggered())
	body.global_position = fake.global_position - toward * (sense_radius - 0.5)
	await _frames(10)
	_check("close: it opens by itself, the Trojan wakes at its spot once, the prompt is off",
		trojan.size() == 1 and (trojan[0] as Vector3).is_equal_approx(spawn.global_position)
		and not fake.visible and not fake_area.enabled)
	body.global_position = _room_middle()
	await _frames(5)
	body.global_position = fake.global_position
	await _frames(10)
	_check("coming back does not wake it twice", trojan.size() == 1)
	body.queue_free()
	await _frames(2)


func _room_middle() -> Vector3:
	return (world.get_node(ROOM) as Node3D).global_position


## Both exits are shut at first: the room door and the wall piece on the south corridor's side
## (which looks like that corridor wall); no walk path from the room to the corridor.
func _test_exits_closed() -> void:
	var door: AnimatableBody3D = world.get_node(INTERACTIONS + "CorridorExitDoor/Panel")
	var wall: AnimatableBody3D = world.get_node(CORRIDOR_DOOR)
	var corridor_wall: CSGBox3D = world.get_node(^"Navigation/Corridors/Geometry/Walls/SouthWallWest")
	var wall_look: Material = (wall.get_node(^"Body") as MeshInstance3D).get_surface_override_material(0)
	_check("the room door stands on its marker and fills the cut",
		_on_marker(world.get_node(INTERACTIONS + "CorridorExitDoor"), "CorridorExitDoor")
		and _ray_hits(door.global_position + Vector3(-1.0, 1.0, 0.0), door.global_position + Vector3(1.0, 1.0, 0.0)) == door)
	var marker: Marker3D = world.get_node(^"Navigation/Corridors/Markers/HiddenExitDoor")
	_check("the corridor side: on its marker, fills the cut, looks like the corridor wall",
		wall.global_position.is_equal_approx(marker.global_position) and wall_look == corridor_wall.material
		and _ray_hits(wall.global_position + Vector3(1.0, 1.0, 0.0), wall.global_position + Vector3(-1.0, 1.0, 0.0)) == wall)
	_check("both walk map doors closed, no path from the room to the corridor",
		not (nav.get_node(^"Doors/RecycleBinCorridorExitDoor") as NavigationRegion3D).enabled
		and not (nav.get_node(^"Doors/CorridorsHiddenExitDoor") as NavigationRegion3D).enabled
		and not _reachable(_room_middle(), CORRIDOR_POINT))


func _talk(keeper: Node3D) -> void:
	actor.global_position = keeper.global_position + Vector3.RIGHT
	keeper.talk.interact(actor)
	_finish_talk(keeper)


func _finish_talk(keeper: Node3D) -> void:
	var panel: Node = keeper.talker.get_panel()
	for i in 10:
		if not panel or not panel.is_open():
			break
		panel.advance()


func _guards_match(group: Node3D, shown: bool, active: bool) -> bool:
	var bugs := 0
	var worms := 0
	for body in group.find_children("*", "CharacterBody3D", true, false):
		# Standalone tests compile before Events exists. Inspect the loaded scripts at runtime.
		var script := body.get_script() as Script
		if script == null:
			continue
		var kind := script.get_global_name()
		if kind == &"Bug":
			bugs += 1
		elif kind == &"Worm":
			worms += 1
		else:
			continue
		if body.is_visible_in_tree() != shown or body.can_process() != active:
			return false
		if body.navigation.movement_enabled != active or body.alarm.enabled != active \
				or body.hurtbox.monitoring != active or (not active and body.hitbox.is_active()):
			return false
		for shape in body.find_children("*", "CollisionShape3D", true, false):
			if shape.disabled == active:
				return false
	return bugs == 2 and worms == 4


func _test_documents(puzzle: Node3D) -> void:
	var first: Node3D = puzzle.documents[0]
	var second: Node3D = puzzle.documents[1]
	var bin: Node3D = puzzle.bin
	_check("talk first; no discarding empty-handed",
		not first.reach.interact(actor) and not bin.reach.interact(actor))
	var guards: Node3D = world.get_node(ROOM + "Enemies")
	var starts: Array[Vector3] = []
	var bodies := guards.find_children("*", "CharacterBody3D", true, false)
	for body in bodies:
		starts.append(body.global_position)
	actor.global_position = puzzle.keeper.global_position + Vector3.RIGHT
	puzzle.keeper.talk.interact(actor)
	_check("the trap and opening dialogue leave all six guards hidden and inert",
		puzzle.keeper.talker.get_panel().is_open() and _guards_match(guards, false, false))
	_finish_talk(puzzle.keeper)
	_check("briefing enables the three document pickups", puzzle.started and first.reach.enabled
		and second.reach.enabled and puzzle.documents[2].reach.enabled)
	root.get_node("Events").noise_emitted.emit(first.global_position, 30.0, actor)
	await _frames(12)
	var waiting := true
	for i in bodies.size():
		waiting = waiting and bodies[i].global_position.is_equal_approx(starts[i]) \
			and not bodies[i].perception.has_heard
	_check("visible after closing, still at spawn despite noise", waiting and _guards_match(guards, true, false))
	root.get_node("Events").player_died.emit()
	root.get_node("Events").player_respawned.emit(actor.global_position)
	_check("respawn before pickup preserves the wait", _guards_match(guards, true, false))
	actor.global_position = first.global_position
	first.reach.interact(actor)
	_check("first pickup starts both patrol chases and the swarm fight",
		_guards_match(guards, true, true) and guards.get_node("WormSwarm").is_fighting
		and guards.get_node("RecycleBinBug1/StateMachine").get_current_name() == &"Chase"
		and guards.get_node("RecycleBinBug2/StateMachine").get_current_name() == &"Chase")
	_check("one document and only a HUD badge", not first.visible and puzzle.badge.visible
		and puzzle.carried == first and not second.reach.interact(actor) and second.visible)
	actor.global_position = _room_middle() + Vector3(-11, 0, -3.5)
	await _frames(2)
	_check("leaving returns the paper", first.visible and puzzle.carried == null
		and not puzzle.badge.visible and puzzle.delivered == 0)
	for i in 3:
		var paper: Node3D = puzzle.documents[i]
		actor.global_position = paper.global_position
		paper.reach.interact(actor)
		if i == 1:
			root.get_node("Events").player_died.emit()
			root.get_node("Events").player_respawned.emit(actor.global_position)
			_check("respawn after pickup keeps combat enabled", _guards_match(guards, true, true))
			_check("death returns only the carried document", second.visible and not first.visible
				and puzzle.delivered == 1 and puzzle.carried == null)
			paper.reach.interact(actor)
		actor.global_position = bin.global_position + Vector3.RIGHT
		_check("one drop for document %d" % i, bin.reach.interact(actor)
			and not bin.reach.interact(actor) and not puzzle.badge.visible and bin._drop.position.y > 2.0)
		await _seconds(bin.duration + 0.1)
		_check("lid closes; lamp and counter advance once for %d" % i,
			puzzle.delivered == i + 1 and puzzle.keeper.count == i + 1 and is_zero_approx(bin.lid.rotation.x)
			and bin.indicators[i].material_override == bin._on and not paper.visible
			and not paper.reach.enabled and puzzle.carried == null)
	_check("no progress stored for a partial quest", puzzle.progress.milestone == 0)


func _test_details() -> void:
	var marks := world.get_node(ROOM + "AsciiDetails")
	_check("normal view hides ASCII-only marks; both ramp edges and five crossbars exist",
		not marks.visible and marks.get_node("Ramp").multimesh.instance_count == 7)
	_check("rails, obstacles, thresholds and borders are visual only",
		marks.has_node("Walkways") and marks.has_node("Obstacles") and marks.has_node("FloorEdges")
		and marks.has_node("ExitFrame") and marks.find_children("*", "CollisionObject3D").is_empty()
		and marks.find_children("*", "Light3D").is_empty())
	for mast in world.get_node(ROOM + "Dress/Relays").get_children():
		var gray: Color = mast.dead_body_material.albedo_color
		_check("%s is grey" % mast.name, is_equal_approx(gray.r, gray.g) and is_equal_approx(gray.g, gray.b))


func _test_collect() -> void:
	var lock: Node = world.get_node(INTERACTIONS + "CorridorExitDoor/Lock")
	var door_area: Area3D = world.get_node(INTERACTIONS + "CorridorExitDoor/Interactable")
	var room_barrier: Node = world.get_node(INTERACTIONS + "CorridorExitDoor/Barrier")
	var corridor_barrier: Node = world.get_node(^"Navigation/Corridors/Interactions/HiddenExitBarrier")
	var reward: Node = world.get_node(INTERACTIONS + "SignatureReward")
	var signature: Array = []
	reward.signature_acquired.connect(func() -> void: signature.append(true))
	var puzzle: Node3D = world.get_node(INTERACTIONS)
	var progression := root.get_node("Progression")
	var xp: int = progression.xp
	var integrity: int = progression.stats.integrity
	var door_at: Vector3 = (world.get_node(INTERACTIONS + "CorridorExitDoor") as Node3D).global_position
	var body := _player_body()
	body.global_position = _room_middle()
	await _frames(10)
	_check("far from the door: its prompt is not shown", not door_area.is_focused())
	body.global_position = door_at + Vector3(-1.0, 0.0, 0.0)
	await _frames(10)
	_check("door requires the keeper's key", door_area.is_focused()
		and door_area.action_text == "Exit key 0/1" and lock.required_shards == 1 and not reward.has_signature())
	door_area.interact(actor)
	_check("the exit is locked", not room_barrier.is_open() and signature.is_empty())
	body.global_position = _room_middle()
	await _test_documents(puzzle)
	door_area.interact(actor)
	_check("three disposals alone do not pay or open either exit", not lock.is_unlocked()
		and not room_barrier.is_open() and not corridor_barrier.is_open() and signature.is_empty()
		and progression.xp == xp)
	_talk(puzzle.keeper)
	_check("the keeper hands over the key and 30 XP before Integrity", lock.is_unlocked()
		and door_area.action_text == "Unlock" and progression.xp == xp + 30
		and progression.stats.integrity == integrity and puzzle.progress.milestone == 1)
	_talk(puzzle.keeper)
	_check("no second XP reward", progression.xp == xp + 30 and not room_barrier.is_open())
	_check("unlock issues one signature and one Integrity point", door_area.interact(actor)
		and signature.size() == 1 and reward.has_signature() and not door_area.enabled
		and progression.stats.integrity == integrity + 1 and puzzle.progress.milestone == 2)
	await _seconds(maxf(room_barrier.open_time, corridor_barrier.open_time) + 0.3)
	await _settle()
	# Rays through the cuts from the fixed door spots (the bodies themselves have moved).
	var wall_at: Vector3 = (world.get_node(^"Navigation/Corridors/Markers/HiddenExitDoor") as Node3D).global_position
	_check("both exits open (room door up, corridor wall piece down), nothing in the cuts",
		room_barrier.is_open() and corridor_barrier.is_open()
		and _ray_hits(door_at + Vector3(-1.0, 1.0, 0.0), door_at + Vector3(1.0, 1.0, 0.0)) == null
		and _ray_hits(wall_at + Vector3(1.0, 1.0, 0.0), wall_at + Vector3(-1.0, 1.0, 0.0)) == null)
	_check("walk map doors open: path from the room to the south corridor",
		(nav.get_node(^"Doors/RecycleBinCorridorExitDoor") as NavigationRegion3D).enabled
		and (nav.get_node(^"Doors/CorridorsHiddenExitDoor") as NavigationRegion3D).enabled
		and _reachable(_room_middle(), CORRIDOR_POINT))
	_check("no second signature, the door's prompt stays off", signature.size() == 1
		and not door_area.interact(actor) and signature.size() == 1)
	body.queue_free()
	await _frames(2)


func _test_restored_rewards() -> void:
	var progression := root.get_node("Progression")
	var xp: int = progression.xp
	var integrity: int = progression.stats.integrity
	for stage in [0, 1, 2]:
		var room := (load("res://world/regions/recycle_bin.tscn") as PackedScene).instantiate()
		root.add_child(room)
		var puzzle: Node = room.get_node("Interactions")
		puzzle.progress.milestone = stage
		puzzle._restore_rewards()
		await _frames(3)
		_check("restore stage %d without repeating rewards" % stage,
			puzzle.documents[0].visible == (stage == 0) and puzzle.lock.is_unlocked() == (stage >= 1)
			and puzzle.signature.has_signature() == (stage == 2)
			and _guards_match(room.get_node("Enemies"), stage >= 1, stage >= 1)
			and progression.xp == xp and progression.stats.integrity == integrity)
		room.queue_free()
		await _frames(2)
