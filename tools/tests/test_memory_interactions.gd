extends SceneTree
## Headless test for the Memory part of 7.1 on the real map: region repair flags (RegionState),
## Memory's repair terminal and RAM faults, the hidden wall to the quarantine room (wall, walk
## map door, enemy path), the quarantine shortcut door with its shard lock and data shards, and
## that dying and respawning leave all of it as it was.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_memory_interactions.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Every _check below; fewer means a script error skipped some.
const EXPECTED_CHECKS := 72

const WORLD_PATH := "res://world/world.tscn"
const NAV_PATH := "res://world/navigation/world_navigation.tscn"
const TERMINAL_PATH := "res://world/interactables/repair_terminal.tscn"
## The interactions of each region, under the world's Navigation node.
const MEMORY := "Navigation/Memory/Interactions/"
const DRESS := "Navigation/Memory/Dress/"
const QUARANTINE := "Navigation/Quarantine/Interactions/"
const LOCK_PATH := "res://world/interactables/shard_lock.gd"
const INTERACTABLE_PATH := "res://components/interactable.gd"

## Autoloads, looked up at run time (same as test_bug.gd).
var events: Node
var game_state: Node
var region_state: Node

var world: Node3D
var nav: Node3D
var map: RID
## Stands in for the player when a test calls Interactable.interact() directly.
var actor: Node3D
var _tower_card: Node3D
var _tower_collider: CollisionShape3D
var _tower_bounds: Transform3D
var _tower_size: Vector3
var _tower_clicks: Array = []

var failures := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	events = root.get_node(^"Events")
	game_state = root.get_node(^"GameState")
	region_state = root.get_node(^"RegionState")
	root.get_node(^"Sfx").played.connect(_on_sound)

	# Exercise synthetic repair signals before adding the real terminal and its visuals.
	await _test_region_flags()
	await _test_saved_memory()
	world = (load(WORLD_PATH) as PackedScene).instantiate() as Node3D
	root.add_child(world)
	nav = (load(NAV_PATH) as PackedScene).instantiate() as Node3D
	root.add_child(nav)
	map = (nav.get_node(^"Main") as NavigationRegion3D).get_navigation_map()
	actor = Node3D.new()
	root.add_child(actor)
	await _settle()

	_test_broken_memory()
	await _test_repair_terminal()
	await _test_hidden_wall()
	await _test_shortcut_door()
	await _test_respawn_keeps_everything()
	_test_start_shards()

	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _on_sound(sound: StringName, position: Variant) -> void:
	if sound == &"ui/gen/toggle_1":
		_tower_clicks.append(position)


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


## True if an enemy finds a walk map path from one point to the other.
func _reachable(from: Vector3, to: Vector3) -> bool:
	var start := NavigationServer3D.map_get_closest_point(map, from)
	var goal := NavigationServer3D.map_get_closest_point(map, to)
	var path := NavigationServer3D.map_get_path(map, start, goal, true)
	return not path.is_empty() and path[path.size() - 1].distance_to(goal) < 1.0


## Length of the enemy walk path between two points; INF if there is none.
func _path_length(from: Vector3, to: Vector3) -> float:
	var start := NavigationServer3D.map_get_closest_point(map, from)
	var goal := NavigationServer3D.map_get_closest_point(map, to)
	var path := NavigationServer3D.map_get_path(map, start, goal, true)
	if path.is_empty() or path[path.size() - 1].distance_to(goal) > 1.0:
		return INF
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	return length


## RegionState: one flag per region from Events.region_repaired, all_regions_repaired once,
## kept over a death and respawn, cleared only when a new game loads GAME_SCENE.
func _test_region_flags() -> void:
	region_state.reset()
	var set_flags: Array = []
	var all_done := [0]
	region_state.region_flag_set.connect(func(id: StringName) -> void: set_flags.append(id))
	region_state.all_regions_repaired.connect(func() -> void: all_done[0] += 1)
	_check("starts with no region repaired",
		region_state.repaired_regions().is_empty() and not region_state.all_repaired())

	events.region_repaired.emit(&"memory")
	_check("memory repaired: flag set once", region_state.is_repaired(&"memory") and set_flags == [&"memory"])
	events.region_repaired.emit(&"memory")
	_check("memory again: nothing changes", set_flags == [&"memory"] and region_state.repaired_regions() == [&"memory"])
	events.region_repaired.emit(&"network")
	_check("two of three: not all repaired", not region_state.all_repaired() and all_done[0] == 0)
	events.region_repaired.emit(&"storage")
	_check("all three: all_regions_repaired once", region_state.all_repaired() and all_done[0] == 1)

	# Dying does not reload the level: the respawn signals must leave the flags alone.
	events.respawn_requested.emit()
	events.player_respawned.emit(Vector3.ZERO)
	await _frames(2)
	_check("death and respawn keep the flags", region_state.all_repaired() and region_state.repaired_regions().size() == 3)

	# GameState sends this right before a new game loads (start, intro end, restart).
	game_state.scene_change_started.emit(game_state.MENU_SCENE)
	_check("going to the menu keeps the flags", region_state.all_repaired())
	game_state.scene_change_started.emit(game_state.GAME_SCENE)
	_check("new game clears every flag", region_state.repaired_regions().is_empty())


## Simulate the gap between World's _ready and SaveController replaying the repairs.
func _test_saved_memory() -> void:
	var room := (load("res://world/regions/memory.tscn") as PackedScene).instantiate()
	var dress := room.get_node(^"Dress")
	room.remove_child(dress)
	room.free()
	SaveRepo.load_repo()
	var previous := SaveRepo.restore_hash
	SaveRepo.restore_hash = "test-memory-repaired"
	SaveRepo.commits.append({"hash": SaveRepo.restore_hash, "state": {"regions": ["memory"]}})
	root.add_child(dress)
	SaveRepo.commits.pop_back()
	SaveRepo.restore_hash = previous
	var faults := dress.get_node(^"MemoryFaults")
	var card := dress.get_node(^"Landmark/Card") as Node3D
	_check("saved repair: tower starts upright without a click",
		is_zero_approx(card.rotation.z) and _tower_clicks.is_empty())
	_check("saved repair: no broken frame before the terminal is restored",
		not faults.get_node(^"Warnings").visible and not dress.get_node(^"FallenChips").visible
		and is_zero_approx(faults.fault_amount) and not region_state.is_repaired(&"memory"))
	var light := OmniLight3D.new()
	light.set_script(load("res://world/lighting/region_light.gd"))
	light.set(&"region_id", &"memory")
	root.add_child(light)
	await process_frame
	_check("saved repair: Memory light is calm without replaying the fade",
		light.get(&"repaired") and light.light_color == light.get(&"calm_color"))
	light.free()
	dress.free()


func _test_broken_memory() -> void:
	var dress := world.get_node(DRESS + "MemoryFaults").get_parent()
	var faults := dress.get_node(^"MemoryFaults")
	var leds := faults.get_node(^"Warnings") as RepeatMesh
	var fallen := dress.get_node(^"FallenChips") as RepeatMesh
	var tower := dress.get_node(^"Landmark/Card/Chips") as RepeatMesh
	_tower_card = dress.get_node(^"Landmark/Card")
	_tower_collider = dress.get_node(^"Landmark/CollisionShape3D")
	_tower_bounds = _tower_collider.global_transform
	_tower_size = (_tower_collider.shape as BoxShape3D).size
	_check("broken: tower leans four degrees above its fixed socket",
		absf(_tower_card.rotation_degrees.z - 4.0) < 0.001
		and _tower_card.position.is_equal_approx(Vector3(0, 0.8, 0)) and not _tower_collider.disabled)
	var chip := load("res://world/props/materials/memory/memory_fault_chip.tres") as Material
	var slabs := dress.get_node(^"Slabs").get_children()
	var correct := slabs.size() == 10
	for slab in slabs:
		var chips := slab.get_node(^"Chips") as RepeatMesh
		correct = correct and chips.transforms.size() == 16 and chips.material == chip
	_check("broken: ten slabs of sixteen faulty chips, one LED each",
		correct and leds.visible and leds.transforms.size() == 10 and is_equal_approx(faults.fault_amount, 1.0))
	_check("LEDs have no light sources or collision bodies",
		faults.find_children("*", "Light3D", true, false).is_empty()
		and faults.find_children("*", "CollisionObject3D", true, false).is_empty())
	_check("broken: fifteen fallen chips and tower keep the original material",
		fallen.visible and fallen.transforms.size() == 15 and tower.material == fallen.material
		and tower.material == load("res://world/props/materials/memory/memory_chip.tres"))
	var styles := (load("res://rendering/ascii/ascii_materials.tres") as AsciiMaterialMap).styles
	_check("ASCII: faulty chips keep the original chip glyphs",
		styles.has(chip) and styles.get(chip) == styles.get(tower.material))
	_check("ASCII: warning LEDs use red glow glyphs",
		styles.has(leds.material) and styles[leds.material].glyph_set == 13
		and styles[leds.material].colour.r > styles[leds.material].colour.g)


func _tower_collision_unchanged() -> bool:
	return not _tower_collider.disabled and _tower_collider.global_transform.is_equal_approx(_tower_bounds) \
		and (_tower_collider.shape as BoxShape3D).size.is_equal_approx(_tower_size)


func _test_fault_transitions() -> void:
	var faults := world.get_node(DRESS + "MemoryFaults")
	var leds := faults.get_node(^"Warnings") as RepeatMesh
	var fallen := world.get_node(DRESS + "FallenChips") as RepeatMesh
	_check("repair: faults and floor pieces fade with the room light",
		is_equal_approx(faults.fade_seconds, 2.0) and faults.fault_amount > 0.0
		and faults.fault_amount < 1.0 and fallen.visible and leds.visible)
	# The linear fault amount gives the time remaining on the parallel sine transition.
	var angle := _tower_card.rotation_degrees.z
	var expected := 2.0 * (1.0 - cos(PI * faults.fault_amount))
	_check("repair: tower eases upright over the same two seconds, still silent",
		angle > 0.0 and angle < 4.0 and absf(angle - expected) < 0.01 and _tower_clicks.is_empty())
	_check("repair: tower collision stays fixed during motion", _tower_collision_unchanged())
	await create_timer(2.1, false).timeout
	_check("repaired: tower fully upright, one click at the socket",
		is_zero_approx(_tower_card.rotation.z) and _tower_clicks == [_tower_card.global_position])
	var chips := _tower_card.get_node(^"Chips") as RepeatMesh
	_check("repaired: tower collider and chip material unchanged",
		_tower_collision_unchanged() and chips.material == load("res://world/props/materials/memory/memory_chip.tres"))
	_check("repaired: LEDs and floor pieces gone, chips steady",
		not leds.visible and not fallen.visible and is_zero_approx(faults.fault_amount))
	events.system_event_started.emit(&"network", "NETWORK")
	_check("another region's event leaves Memory calm", not leds.visible and is_zero_approx(faults.fault_amount))
	events.system_event_started.emit(&"memory", "MEMORY LEAK")
	_check("leak: tower stays upright and silent",
		is_zero_approx(_tower_card.rotation.z) and _tower_clicks.size() == 1)
	events.system_event_finished.emit(&"network")
	_check("leak: LEDs and faults return without floor pieces",
		leds.visible and not fallen.visible and is_equal_approx(faults.fault_amount, 1.0))
	events.system_event_finished.emit(&"memory")
	await create_timer(2.1, false).timeout
	_check("leak fixed: Memory calms again",
		not leds.visible and not fallen.visible and is_zero_approx(faults.fault_amount))
	_check("leak fixed: no second tower alignment or click",
		is_zero_approx(_tower_card.rotation.z) and _tower_clicks.size() == 1)


## Memory's repair terminal (12.6, C1): "[E] Open terminal" opens the teaching shell on the
## panel (no hold), commit is refused while virusd runs, a plain kill is ignored, kill -9 and
## commit send region_repaired(memory) once, then the prompt is off and the screen turns olive;
## start_repaired works for any region.
func _test_repair_terminal() -> void:
	region_state.reset()
	var terminal: Node3D = world.get_node(MEMORY + "RepairTerminal")
	var repair: Node = terminal.get_node(^"Repair")
	var area: Area3D = terminal.get_node(^"Interactable")
	var panel: Node = terminal.get_node(^"RepairPanel")
	_check("Memory has a repair terminal for memory, prompt [E] Open terminal, no hold",
		repair.region_id == &"memory" and area.action_text == "Open terminal" and area.enabled
		and repair.scenario != null and not repair.hold.enabled)
	var glow: StandardMaterial3D = repair.screen.material_override
	_check("broken screen glows at screen_energy on its own copy (shared material untouched)",
		glow != null and is_equal_approx(glow.emission_energy_multiplier, repair.screen_energy)
		and is_equal_approx((load("res://world/props/materials/glow_interact.tres") as StandardMaterial3D).emission_energy_multiplier, 2.0))
	var light: OmniLight3D = repair.floor_light
	_check("floor light: white, light_range and light_energy, no shadow",
		light != null and light.light_color == glow.emission and not light.shadow_enabled
		and is_equal_approx(light.omni_range, repair.light_range) and is_equal_approx(light.light_energy, repair.light_energy))
	var sent: Array = []
	var on_repaired := func(id: StringName) -> void: sent.append(id)
	events.region_repaired.connect(on_repaired)

	_check("using it opens the shell and pauses the game",
		area.interact(actor) and panel.is_shell_open() and paused)
	var shell: Shell = (panel.get_node(^"%Shell") as ShellScreen).shell
	var out := shell.run("ps aux")
	_check("ps aux shows virusd (pid 1337) eating the memory", "1337" in out and "virusd" in out)
	out = shell.run("commit")
	_check("commit is refused while virusd runs", "rejected" in out and sent.is_empty())
	_check("a rejected commit leaves RAM broken",
		is_equal_approx(world.get_node(DRESS + "MemoryFaults").fault_amount, 1.0))
	_check("a rejected commit leaves the tower tilted and silent",
		absf(_tower_card.rotation_degrees.z - 4.0) < 0.001 and _tower_clicks.is_empty())
	shell.run("kill 1337")
	_check("a plain kill (SIGTERM) is ignored", shell.sys.has_process("virusd"))
	shell.run("kill -9 1337")
	out = shell.run("commit")
	_check("kill -9 then commit: region_repaired(memory) once, RegionState has the flag",
		"verified" in out and sent == [&"memory"] and region_state.is_repaired(&"memory"))
	var lit: StandardMaterial3D = repair.screen.material_override
	_check("then the prompt is off and the screen glows olive at repaired_energy",
		not area.enabled and repair.is_repaired() and lit != repair.repaired_material
		and lit.emission == repair.repaired_material.emission
		and is_equal_approx(lit.emission_energy_multiplier, repair.repaired_energy))
	_check("floor light turns olive with the screen", light.light_color == repair.repaired_material.emission)
	await create_timer(panel.complete_time + 0.3, true).timeout
	_check("the panel closes by itself and the game runs again", not panel.visible and not paused)
	_check("a second use does nothing", not area.interact(actor) and sent == [&"memory"])
	await _test_fault_transitions()

	var debug_terminal: Node3D = (load(TERMINAL_PATH) as PackedScene).instantiate()
	var debug_repair: Node = debug_terminal.get_node(^"Repair")
	debug_repair.region_id = &"network"
	debug_repair.start_repaired = true
	root.add_child(debug_terminal)
	await _frames(2)
	_check("start_repaired: network flagged on start, prompt off",
		region_state.is_repaired(&"network") and sent == [&"memory", &"network"]
		and not debug_terminal.get_node(^"Interactable").enabled)
	events.region_repaired.disconnect(on_repaired)
	debug_terminal.free()
	region_state.reset()



## Memory's hidden wall: the piece fills the cut and the walk map door is closed; the switch
## ("[E] Pull") sinks it under the floor, then the cut is free, the walk map door is open and
## enemies find a path to the quarantine room. Pulling twice does nothing.
func _test_hidden_wall() -> void:
	var wall: AnimatableBody3D = world.get_node(MEMORY + "HiddenWall")
	var barrier: Node = world.get_node(MEMORY + "HiddenWallBarrier")
	var lever: Node3D = world.get_node(MEMORY + "HiddenWallSwitch")
	var pull: Node = lever.get_node(^"Pull")
	var area: Area3D = lever.get_node(^"Interactable")
	var piece: NavigationRegion3D = nav.get_node(^"Doors/MemoryHiddenWall")
	var from := wall.global_position + Vector3(-1.5, 1.0, 0.0)
	var to := wall.global_position + Vector3(1.5, 1.0, 0.0)
	var memory_side := wall.global_position + Vector3(-3.0, 0.0, 0.0)
	var quarantine: Vector3 = (world.get_node(^"Navigation/Quarantine") as Node3D).global_position
	_check("closed: the wall piece fills the cut", _ray_hits(from, to) == wall)
	_check("switch says [E] Pull and opens this wall; walk map door closed",
		area.action_text == "Pull" and pull.barrier == barrier and not barrier.is_open() and not piece.enabled)
	_check("closed: no enemy path from Memory to the quarantine room", not _reachable(memory_side, quarantine))
	var light: OmniLight3D = pull.floor_light
	var wall_back := wall.global_position.x + 0.25
	_check("switch floor light: white, no shadow, on the room side, not past the wall",
		light != null and light.light_color == pull.ready_color and not light.shadow_enabled
		and light.global_position.x < wall.global_position.x - 0.25
		and light.global_position.x + light.omni_range <= wall_back)
	var knob: Node3D = lever.get_node(^"Lever/Knob")
	var knob_before := knob.global_position
	var opened := [0]
	barrier.opened.connect(func() -> void: opened[0] += 1)

	# The lever stays shut until its region is repaired (WallSwitch.required_region).
	events.region_repaired.emit(&"memory")
	_check("pulling works", area.interact(actor))
	_check("lever pulled, prompt off, wall sliding", pull.is_pulled() and not area.enabled and not barrier.is_open())
	await _seconds(barrier.open_time + 0.3)
	await _settle()
	_check("lever tipped away from the player, toward the wall (knob x %.2f -> %.2f)" % [knob_before.x, knob.global_position.x],
		knob.global_position.x > knob_before.x + 0.1
		and knob.global_position.distance_to(memory_side) > knob_before.distance_to(memory_side))
	var status := (lever.get_node(^"StatusLight") as MeshInstance3D).material_override as StandardMaterial3D
	_check("switch lights turn blue: floor and status light",
		light.light_color == pull.pulled_color and status != null and status.emission == pull.pulled_color
		and is_equal_approx(status.emission_energy_multiplier, pull.status_energy))
	_check("open: wall sank %.2f m, opened once" % -wall.position.y,
		is_equal_approx(wall.position.y, barrier.open_offset.y) and barrier.is_open() and opened[0] == 1)
	_check("open: nothing in the cut", _ray_hits(from, to) == null)
	_check("open: walk map door open, enemies find a path to the quarantine room",
		piece.enabled and _reachable(memory_side, quarantine))
	_check("a second pull does nothing", not area.interact(actor) and opened[0] == 1)


## The quarantine shortcut door: locked 0/3 and E does nothing; each shard vanishes, counts once
## and updates the prompt; at 3/3 the prompt says Open and E lifts the panel: the doorway is
## free, the walk map door is open and the way through is short. It stays open.
func _test_shortcut_door() -> void:
	var door: Node3D = world.get_node(QUARANTINE + "ShortcutDoor")
	var panel: AnimatableBody3D = door.get_node(^"Panel")
	var lock: Node = door.get_node(^"Lock")
	var barrier: Node = door.get_node(^"Barrier")
	var area: Area3D = door.get_node(^"Interactable")
	var piece: NavigationRegion3D = nav.get_node(^"Doors/QuarantineShortcutDoor")
	var shards: Array[Node3D] = []
	for i in 3:
		shards.append(world.get_node(QUARANTINE + "DataShard%d" % (i + 1)))
	var inside := door.global_position + Vector3(0.0, 0.0, -2.0)
	var outside := door.global_position + Vector3(0.0, 0.0, 2.0)
	var from := inside + Vector3(0.0, 1.0, 0.0)
	var to := outside + Vector3(0.0, 1.0, 0.0)
	var counts: Array = []
	lock.shards_changed.connect(func(n: int, _need: int) -> void: counts.append(n))
	var unlocked := [0]
	lock.unlocked.connect(func() -> void: unlocked[0] += 1)

	_check("locked: prompt [E] Locked 0/3, panel in the doorway, walk map door closed",
		area.action_text == "Locked 0/3" and _ray_hits(from, to) == panel and not piece.enabled)
	_check("locked: no short way through the door (%.1f m)" % _path_length(inside, outside),
		_path_length(inside, outside) > 10.0)
	area.interact(actor)
	await _seconds(0.3)
	_check("locked: E does nothing", not barrier.is_open() and panel.position.y == 0.0 and area.enabled)

	var first: Area3D = shards[0].get_node(^"Interactable")
	_check("shard prompt is [E] Take", first.action_text == "Take")
	first.interact(actor)
	_check("shard 1 taken: it vanishes, the door reads Locked 1/3",
		shards[0].is_taken() and not shards[0].visible and not first.enabled and area.action_text == "Locked 1/3")
	_check("a taken shard does not count twice", not first.interact(actor) and lock.collected == 1)
	(shards[1].get_node(^"Interactable") as Area3D).interact(actor)
	_check("two shards: still locked at 2/3", area.action_text == "Locked 2/3" and not lock.is_unlocked() and unlocked[0] == 0)
	(shards[2].get_node(^"Interactable") as Area3D).interact(actor)
	_check("three shards: [E] Open, unlocked once, counts 1-2-3",
		area.action_text == "Open" and lock.is_unlocked() and unlocked[0] == 1 and counts == [1, 2, 3])

	_check("opening works", area.interact(actor) and not area.enabled)
	await _seconds(barrier.open_time + 0.3)
	await _settle()
	_check("open: panel rose %.2f m, doorway free" % panel.position.y,
		is_equal_approx(panel.position.y, barrier.open_offset.y) and _ray_hits(from, to) == null)
	_check("open: walk map door open, short way through (%.1f m)" % _path_length(inside, outside),
		piece.enabled and _path_length(inside, outside) < 6.0)
	_check("open: both ways", _path_length(outside, inside) < 6.0)


## Dying reloads nothing: after the respawn signals the wall and the door stay open, the shards
## stay taken, the count and the region flag stay.
func _test_respawn_keeps_everything() -> void:
	var door: Node3D = world.get_node(QUARANTINE + "ShortcutDoor")
	events.region_repaired.emit(&"memory")
	events.respawn_requested.emit()
	events.player_respawned.emit(Vector3.ZERO)
	await _frames(5)
	await _settle()
	var shards_gone := true
	for i in 3:
		shards_gone = shards_gone and world.get_node(QUARANTINE + "DataShard%d" % (i + 1)).is_taken()
	_check("after respawn: wall and door open, walk map doors open",
		world.get_node(MEMORY + "HiddenWallBarrier").is_open() and door.get_node(^"Barrier").is_open()
		and (nav.get_node(^"Doors/MemoryHiddenWall") as NavigationRegion3D).enabled
		and (nav.get_node(^"Doors/QuarantineShortcutDoor") as NavigationRegion3D).enabled)
	_check("after respawn: shards taken, lock 3/3, memory flag set",
		shards_gone and door.get_node(^"Lock").collected == 3 and region_state.is_repaired(&"memory"))
	_check("after respawn: the repaired RAM stays clean",
		not world.get_node(DRESS + "FallenChips").visible
		and not world.get_node(DRESS + "MemoryFaults/Warnings").visible)
	_check("after respawn: tower stays upright without another click",
		is_zero_approx(_tower_card.rotation.z) and _tower_clicks.size() == 1)


## Debug: a lock with start_shards = required starts unlocked with [E] Open.
func _test_start_shards() -> void:
	var area := Area3D.new()
	area.set_script(load(INTERACTABLE_PATH))
	var lock := Node.new()
	lock.set_script(load(LOCK_PATH))
	lock.interactable = area
	lock.start_shards = 3
	root.add_child(area)
	root.add_child(lock)
	_check("start_shards 3: unlocked, [E] Open", lock.is_unlocked() and area.action_text == "Open")
	lock.queue_free()
	area.queue_free()
