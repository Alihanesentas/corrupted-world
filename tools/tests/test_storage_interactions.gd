extends SceneTree
## Headless test for the Storage part of 7.1 on the real map: Storage's repair terminal stands
## on storage.tscn's Terminal marker (its scene, storage_interactions.tscn, sits on Storage's
## transform) inside the vault; the vault door is shut until the switch in the south-west dead
## end is pulled (wall piece, walk map door, enemy path); the hidden wall fills the cut in the
## south wall until the real player pushes the block in the south-east dead end off the hidden
## floor switch and steps on it (then the wall sinks and the player walks on toward the recycle
## bin); the terminal's shell task (chmod +x, run, commit) sends region_repaired(storage) once,
## and the archive spire stops wobbling after that.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_storage_interactions.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Every _check below; fewer means a script error skipped some.
const EXPECTED_CHECKS := 31

const WORLD_PATH := "res://world/world.tscn"
const NAV_PATH := "res://world/navigation/world_navigation.tscn"
## Storage's own scene (x) and the interactions scene laid over it (y).
const STORAGE := "Navigation/Storage/"
const INTERACTIONS := "Navigation/StorageInteractions/"
const PLAYER_PATH := "res://player/player.tscn"
## Player body layer (architecture.md: physics layer 2).
const PLAYER_LAYER := 2

## Autoloads, looked up at run time (same as test_bug.gd).
var events: Node
var region_state: Node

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
	events = root.get_node(^"Events")
	region_state = root.get_node(^"RegionState")

	world = (load(WORLD_PATH) as PackedScene).instantiate() as Node3D
	root.add_child(world)
	nav = (load(NAV_PATH) as PackedScene).instantiate() as Node3D
	root.add_child(nav)
	map = (nav.get_node(^"Main") as NavigationRegion3D).get_navigation_map()
	actor = Node3D.new()
	root.add_child(actor)
	await _settle()

	_test_placement()
	await _test_checkpoint()
	_test_hidden_wall_closed()
	_test_floor_switch_hidden()
	await _test_push_and_press()
	await _test_vault_door()
	await _test_repair_terminal()

	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("%d checks, %d failed" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check(label: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _seconds(seconds: float) -> void:
	await _frames(ceili(seconds * Engine.physics_ticks_per_second))


## Waits until the walk map has taken the latest changes (same as test_bug.gd).
func _settle() -> void:
	var it := NavigationServer3D.map_get_iteration_id(map)
	var frames := 0
	while NavigationServer3D.map_get_iteration_id(map) == it and frames < 600:
		await physics_frame
		frames += 1
	for i in 30:
		await physics_frame


## The world collider a ray from `from` to `to` hits first (layer world), or null.
func _ray_hits(from: Vector3, to: Vector3) -> Object:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	return world.get_world_3d().direct_space_state.intersect_ray(query).get("collider")


## Where a ray from `from` to `to` first hits the world, or `to`.
func _ray_point(from: Vector3, to: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	return world.get_world_3d().direct_space_state.intersect_ray(query).get("position", to)


func _reachable(from: Vector3, to: Vector3) -> bool:
	var start := NavigationServer3D.map_get_closest_point(map, from)
	var goal := NavigationServer3D.map_get_closest_point(map, to)
	var path := NavigationServer3D.map_get_path(map, start, goal, true)
	return not path.is_empty() and path[path.size() - 1].distance_to(goal) < 1.0


## The interactions scene lies on Storage's transform, so the terminal lands on the Terminal
## marker of storage.tscn, facing the same way, with free floor in front of the screen.
func _test_placement() -> void:
	var region: Node3D = world.get_node(STORAGE)
	var layer: Node3D = world.get_node(INTERACTIONS)
	var marker: Marker3D = world.get_node(STORAGE + "Markers/Terminal")
	var terminal: Node3D = world.get_node(INTERACTIONS + "RepairTerminal")
	_check("StorageInteractions sits on Storage's transform",
		layer.global_transform.is_equal_approx(region.global_transform))
	_check("the terminal stands on Storage's Terminal marker and faces the same way",
		terminal.global_transform.is_equal_approx(marker.global_transform))
	var chest := Vector3(0.0, 1.0, 0.0)
	_check("free floor in front of the screen",
		_ray_hits(terminal.global_position + chest, _terminal_front() + chest) == null)


func _test_checkpoint() -> void:
	var cp: Area3D = world.get_node(INTERACTIONS + "CheckpointEntry")
	_check("Storage checkpoint two metres inside the east entrance",
		cp.id == &"storage_entry" and cp.global_position.is_equal_approx(Vector3(-42, 0, 0)))
	var spawn: Transform3D = cp.spawn_transform()
	_check("spawn faces west into Storage on reachable floor",
		spawn.basis.z.is_equal_approx(Vector3.LEFT)
		and _reachable(spawn.origin, Vector3(-39, 0, 0)))
	var player: Node3D = (load(PLAYER_PATH) as PackedScene).instantiate()
	player.position = spawn.origin
	root.add_child(player)
	player.health.take_damage(8)
	await _frames(5)
	var state := root.get_node(^"GameState")
	_check("walking into Storage heals and records the respawn point",
		cp.is_active and state.checkpoint_id == cp.id and state.respawn_transform.is_equal_approx(spawn)
		and player.health.current_hp == player.health.max_hp)
	player.queue_free()
	await _frames(2)


## Where a player stands to use the terminal.
func _terminal_front() -> Vector3:
	var terminal: Node3D = world.get_node(INTERACTIONS + "RepairTerminal")
	return terminal.global_position + terminal.global_basis.z * 1.2


## The hidden wall to the recycle bin fills the cut in Storage's south wall (on the
## HiddenWall marker), and its walk map door is closed; opening it comes with the floor switch.
func _test_hidden_wall_closed() -> void:
	var wall: AnimatableBody3D = world.get_node(INTERACTIONS + "HiddenWall")
	var barrier: Node = world.get_node(INTERACTIONS + "HiddenWallBarrier")
	var marker: Marker3D = world.get_node(STORAGE + "Markers/HiddenWall")
	var piece: NavigationRegion3D = nav.get_node(^"Doors/StorageHiddenWall")
	var from := wall.global_position + Vector3(0.0, 1.0, -1.5)
	var to := wall.global_position + Vector3(0.0, 1.0, 1.5)
	_check("hidden wall on its marker, fills the cut, closed",
		wall.global_position.is_equal_approx(marker.global_position)
		and _ray_hits(from, to) == wall and not barrier.is_open())
	var storage_side := wall.global_position + Vector3(0.0, 0.0, -3.0)
	var recycle_bin: Vector3 = (world.get_node(^"Navigation/RecycleBin") as Node3D).global_position
	_check("walk map door closed: no enemy path from Storage to the recycle bin",
		not piece.enabled and not _reachable(storage_side, recycle_bin))


## The block stands in the middle of the dead end, clear of the shelves, right on the hidden
## floor switch; the switch is invisible, feels nothing yet and only ever listens to the player.
func _test_floor_switch_hidden() -> void:
	var block: RigidBody3D = world.get_node(INTERACTIONS + "PushableBlock")
	var plate: Node3D = world.get_node(INTERACTIONS + "HiddenFloorSwitch")
	var trigger: Area3D = plate.trigger
	var at := block.global_position + Vector3(0.0, 0.5, 0.0)
	var east := _ray_point(at, at + Vector3(6.0, 0.0, 0.0))
	var west := _ray_point(at, at + Vector3(-6.0, 0.0, 0.0))
	_check("block mid dead end: %.2f m to the shelves, %.2f m to the wall" % [at.x - west.x, east.x - at.x],
		absf((at.x - west.x) - (east.x - at.x)) < 0.1 and at.x - west.x > 2.0)
	var flat := Vector2(block.global_position.x - plate.global_position.x,
		block.global_position.z - plate.global_position.z)
	_check("the block covers the floor switch", flat.length() < 0.05)
	_check("covered: plate invisible, not listening, not pressed",
		not plate.visuals.visible and not trigger.monitoring and not plate.is_revealed() and not plate.is_pressed())
	_check("only the player can press it (trigger mask = player layer)", trigger.collision_mask == PLAYER_LAYER)


## The real player (PropPusher) walks south into the block from the north: a small nudge keeps
## the plate hidden, a full push shows it, stepping on it sinks the hidden wall and opens its walk
## map door, and the player walks on through the cut toward the recycle bin.
func _test_push_and_press() -> void:
	var block: RigidBody3D = world.get_node(INTERACTIONS + "PushableBlock")
	var plate: Node3D = world.get_node(INTERACTIONS + "HiddenFloorSwitch")
	var wall: AnimatableBody3D = world.get_node(INTERACTIONS + "HiddenWall")
	var barrier: Node = world.get_node(INTERACTIONS + "HiddenWallBarrier")
	var piece: NavigationRegion3D = nav.get_node(^"Doors/StorageHiddenWall")
	var player: Node3D = (load(PLAYER_PATH) as PackedScene).instantiate()
	root.add_child(player)
	player.global_position = block.global_position + Vector3(0.0, 0.05, -1.9)
	await _frames(30)
	var start := block.global_position

	var nudged_hidden := true
	var seen_nudge := false
	Input.action_press(&"move_back")
	for i in 180:
		await physics_frame
		var moved := block.global_position.distance_to(start)
		if moved > 0.2 and moved < 0.8:
			seen_nudge = true
			nudged_hidden = nudged_hidden and not plate.is_revealed()
	_check("a small nudge (< 0.8 m) keeps the plate hidden", seen_nudge and nudged_hidden)
	_check("pushed %.2f m: the plate shows up (visible, listening)" % block.global_position.distance_to(start),
		block.global_position.distance_to(start) >= plate.reveal_distance and plate.is_revealed()
		and plate.visuals.visible)
	# The player walked over the plate on the way south, beside the block.
	Input.action_release(&"move_back")
	await _frames(10)
	_check("stepping on it pressed it: light amber", plate.is_pressed()
		and plate.floor_light.light_color == plate.pressed_color)
	await _seconds(barrier.open_time + 0.3)
	await _settle()
	var storage_side := wall.global_position + Vector3(0.0, 0.0, -3.0)
	var recycle_bin: Vector3 = (world.get_node(^"Navigation/RecycleBin") as Node3D).global_position
	_check("the hidden wall sank, its walk map door is open, enemies reach the recycle bin",
		barrier.is_open() and piece.enabled and _reachable(storage_side, recycle_bin))

	Input.action_press(&"move_back")
	await _seconds(3.0)
	Input.action_release(&"move_back")
	_check("the player walks on through the cut (z %.1f, wall at %.1f)" % [player.global_position.z, wall.global_position.z],
		player.global_position.z > wall.global_position.z + 1.5)
	player.queue_free()
	await _frames(2)


## The vault door fills the cut in the vault's east wall; the terminal can't be reached until
## the switch in the south-west dead end ("[E] Pull") is pulled: then the door sinks, the walk
## map door opens and the way from the hub to the terminal is free.
func _test_vault_door() -> void:
	var door: AnimatableBody3D = world.get_node(INTERACTIONS + "VaultDoor")
	var barrier: Node = world.get_node(INTERACTIONS + "VaultDoorBarrier")
	var lever: Node3D = world.get_node(INTERACTIONS + "VaultSwitch")
	var pull: Node = lever.get_node(^"Pull")
	var area: Area3D = lever.get_node(^"Interactable")
	var piece: NavigationRegion3D = nav.get_node(^"Doors/StorageVaultDoor")
	var marker: Marker3D = world.get_node(STORAGE + "Markers/VaultDoor")
	var switch_marker: Marker3D = world.get_node(STORAGE + "Markers/Switch")
	var outside := door.global_position + Vector3(1.5, 1.0, 0.0)
	var inside := door.global_position + Vector3(-1.5, 1.0, 0.0)
	_check("closed: the door on the VaultDoor marker fills the cut, walk map door closed",
		door.global_position.is_equal_approx(marker.global_position)
		and _ray_hits(outside, inside) == door and not piece.enabled and not barrier.is_open())
	_check("closed: no path from the hub to the terminal", not _reachable(Vector3.ZERO, _terminal_front()))
	_check("switch on its marker says [E] Wire the lock, opens the vault door, faces north",
		lever.global_position.is_equal_approx(switch_marker.global_position)
		and area.action_text == "Wire the lock"
		and pull.barrier == barrier and lever.global_basis.z.dot(Vector3.FORWARD) > 0.99)
	_check("players reach the switch from the hub",
		_reachable(Vector3.ZERO, lever.global_position + lever.global_basis.z * 1.2))

	var lock: Node = lever.get_node(^"CircuitLock")
	area.interact(actor)
	await _frames(2)
	_check("12.4: the press opens the adder circuit panel, the lever stays shut",
		lock.panel.is_circuit_open() and not pull.is_pulled() and lock.puzzles.size() == 2)
	lock.panel.close()
	lock.is_solved = true
	await _frames(2)
	_check("once wired, pulling works, prompt off",
		area.interact(actor) and not area.enabled and pull.is_pulled())
	await _seconds(barrier.open_time + 0.3)
	await _settle()
	_check("open: the door sank, nothing in the cut, walk map door open",
		is_equal_approx(door.position.y, barrier.open_offset.y) and barrier.is_open()
		and _ray_hits(outside, inside) == null and piece.enabled)
	_check("open: the hub reaches the terminal; a second pull does nothing",
		_reachable(Vector3.ZERO, _terminal_front()) and not area.interact(actor))


## Storage's terminal (12.8, C1): [E] Open terminal opens the teaching shell; repair.sh will
## not run until chmod +x, and commit wants it executable and run; then region_repaired(storage)
## once, RegionState keeps the flag, a second use does nothing, and the archive spire settles.
func _test_repair_terminal() -> void:
	region_state.reset()
	var terminal: Node3D = world.get_node(INTERACTIONS + "RepairTerminal")
	var repair: Node = terminal.get_node(^"Repair")
	var area: Area3D = terminal.get_node(^"Interactable")
	var panel: Node = terminal.get_node(^"RepairPanel")
	var spire: Node = world.get_node(STORAGE + "Dress/ArchiveSpire")
	var quake: Node = world.get_node(INTERACTIONS + "StorageQuake")
	events.shard_collected.emit(&"storage", 0, 3, "")
	var was_active: bool = quake.active and quake.contents.empty.size() == 3
	_check("a repair terminal for storage, prompt [E] Open terminal, no hold, spire wobbling",
		repair.region_id == &"storage" and area.action_text == "Open terminal" and area.enabled
		and repair.scenario != null and not repair.hold.enabled and is_equal_approx(spire._wobble, 1.0))

	var sent: Array = []
	var on_repaired := func(id: StringName) -> void: sent.append(id)
	events.region_repaired.connect(on_repaired)
	area.interact(actor)
	var shell: Shell = (panel.get_node(^"%Shell") as ShellScreen).shell
	_check("the shell opens", panel.is_shell_open() and shell != null)
	shell.run("cd /srv/archive/tools")
	var out := shell.run("./repair.sh")
	_check("repair.sh without +x: Permission denied, commit refused",
		"Permission denied" in out and "rejected" in shell.run("commit") and sent.is_empty())
	shell.run("chmod +x repair.sh")
	shell.run("./repair.sh")
	out = shell.run("commit")
	_check("the terminal repair stops the tremors and refills the three bare racks",
		was_active and quake.repaired and not quake.active and quake.contents.empty.is_empty())
	_check("chmod +x, ./repair.sh, commit: region_repaired(storage) once, RegionState has storage only; reuse does nothing",
		"verified" in out and sent == [&"storage"] and region_state.is_repaired(&"storage")
		and not region_state.is_repaired(&"memory") and not region_state.is_repaired(&"network")
		and not area.enabled and not area.interact(actor) and sent == [&"storage"])
	await create_timer(panel.complete_time + 0.3, true).timeout
	events.region_repaired.disconnect(on_repaired)

	await _seconds(spire.settle_seconds + 0.3)
	_check("the archive spire has settled (platters run true)", is_zero_approx(spire._wobble))
