extends SceneTree
## Headless test for the recycle bin room's part of 7.1 on the real map: three deleted files
## (DataShards counted on the room door's ShardLock, one upstairs) and a fake file in a corner that opens by
## itself when the player comes close and wakes the Trojan (TrojanTrigger: only a signal until the
## Trojan enemy exists, 5.6). Files sit on the room's markers and players reach them; taking counts
## on the door's "[E] Locked n/3" prompt; at 3/3 the door waits for "[E] Open", which opens both exits
## (recycle_bin_exit group: the room door and the corridor-side wall piece) and their walk map doors
## and gives signature_acquired once (SignatureReward).
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_recycle_bin_interactions.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Every _check below; fewer means a script error skipped some.
const EXPECTED_CHECKS := 19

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
	await _test_fake_file()
	_test_exits_closed()
	await _test_collect()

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


## The room door works like the quarantine door (ShardLock): its prompt shows only near it and
## reads "[E] Locked n/3" as files are taken; at 3/3 it reads "[E] Open" but stays shut until
## [E]; then it opens with the corridor-side wall piece (recycle_bin_exit) and the signature
## comes once.
func _test_collect() -> void:
	var lock: Node = world.get_node(INTERACTIONS + "CorridorExitDoor/Lock")
	var door_area: Area3D = world.get_node(INTERACTIONS + "CorridorExitDoor/Interactable")
	var room_barrier: Node = world.get_node(INTERACTIONS + "CorridorExitDoor/Barrier")
	var corridor_barrier: Node = world.get_node(^"Navigation/Corridors/Interactions/HiddenExitBarrier")
	var reward: Node = world.get_node(INTERACTIONS + "SignatureReward")
	var counts: Array = []
	var signature: Array = []
	lock.shards_changed.connect(func(n: int, of: int) -> void: counts.append("%d/%d" % [n, of]))
	reward.signature_acquired.connect(func() -> void: signature.append(true))
	var area := func(n: String) -> Area3D:
		return _file(n).get_node(^"Interactable")
	var door_at: Vector3 = (world.get_node(INTERACTIONS + "CorridorExitDoor") as Node3D).global_position
	var body := _player_body()
	body.global_position = _room_middle()
	await _frames(10)
	_check("far from the door: its prompt is not shown", not door_area.is_focused())
	body.global_position = door_at + Vector3(-1.0, 0.0, 0.0)
	await _frames(10)
	_check("near the door: [E] Locked 0/3, every real file says [E] Take, no signature",
		door_area.is_focused() and door_area.action_text == "Locked 0/3" and lock.required_shards == 3
		and area.call("DeletedFile1").action_text == "Take" and not reward.has_signature())
	door_area.interact(actor)
	await _frames(5)
	_check("[E] on the locked door does nothing", not room_barrier.is_open() and signature.is_empty())

	_check("taking file 1: Locked 1/3, it vanishes, a second take does nothing",
		area.call("DeletedFile1").interact(actor) and counts == ["1/3"] and door_area.action_text == "Locked 1/3"
		and not _file("DeletedFile1").visible and not area.call("DeletedFile1").interact(actor) and counts == ["1/3"])
	area.call("DeletedFile2").interact(actor)
	area.call("DeletedFile3").interact(actor)
	await _seconds(room_barrier.open_time + 0.3)
	_check("file 3 (upstairs): 2/3 then 3/3, [E] Open, but the doors stay shut and no signature yet",
		counts == ["1/3", "2/3", "3/3"] and door_area.action_text == "Open" and door_area.enabled
		and not room_barrier.is_open() and not corridor_barrier.is_open() and signature.is_empty())

	_check("[E] Open opens it: signature_acquired once", door_area.interact(actor) and signature.size() == 1
		and reward.has_signature() and not door_area.enabled)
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
