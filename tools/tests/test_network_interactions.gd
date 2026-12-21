extends SceneTree
## Headless test for the Network part of 7.1 on the real map: Network's PC case (and the
## terminals' 7 s hold to repair), and the
## hidden wall to the dead link room with its switch (wall, walk map door, enemy path), and the
## room's routers linked in order (RouterSequence) with the hint plates on its wall, and the
## routers' hold-to-link key (HoldInteract: 3 s, early release cancels, 0 = instant), the two
## exit doors the restored link opens (room door, wall piece on Network's side), and that dying
## and respawning leave all of it as it was.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_network_interactions.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Every _check below; fewer means a script error skipped some.
const EXPECTED_CHECKS := 54

const WORLD_PATH := "res://world/world.tscn"
const NAV_PATH := "res://world/navigation/world_navigation.tscn"
## The interactions of each region, under the world's Navigation node.
const NETWORK := "Navigation/Network/Interactions/"
const DEAD_LINK := "Navigation/DeadLink/Interactions/"
const ROUTER_PATH := "res://world/interactables/link_router.tscn"
const TERMINAL_PATH := "res://world/interactables/repair_terminal.tscn"
const SEQUENCE_PATH := "res://world/interactables/router_sequence.gd"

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

	_test_path_visuals()
	await _test_hold_to_repair()
	await _test_pc_case()
	await _test_hidden_wall()
	await _test_hold_to_link()
	_test_exits_closed()
	await _test_router_sequence()
	await _test_exits_open()
	await _test_respawn_keeps_everything()
	await _test_start_done()

	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _test_path_visuals() -> void:
	var paths := world.get_node(^"Navigation/Network/Dress/PathVisuals") as Node3D
	var slopes := paths.get_node(^"Slopes") as MeshInstance3D
	var decks := paths.get_node(^"Decks") as MeshInstance3D
	var marks := paths.get_node(^"Markings") as MeshInstance3D
	_check("normal view has no Network path overlay", not paths.visible)
	_check("one face per ramp", slopes.mesh.get_faces().size() == 3 * 6)
	_check("four bridges, ledge, tower and three router tops", decks.mesh.get_faces().size() == 9 * 6)
	# Each ramp has two sides, two thresholds, then three pairs of uphill arms.
	var vertices: PackedVector3Array = marks.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var uphill := vertices.size() == 3 * 10 * 6
	if uphill:
		for ramp in 3:
			for arrow in 3:
				var start := (ramp * 10 + 4 + arrow * 2) * 6
				uphill = uphill and vertices[start + 1].y > vertices[start].y \
						and vertices[start + 6].y > vertices[start + 7].y
	_check("both edges, both ends and three uphill chevrons per ramp", uphill)
	_check("path visuals add no lights or collision", paths.find_children("*", "Light3D", true, false).is_empty()
			and paths.find_children("*", "CollisionObject3D", true, false).is_empty())
	# The standalone world has no game camera. Use the same visibility signal as AsciiPost.
	var post := Node3D.new()
	root.add_child(post)
	paths.bind_view(post)
	_check("starting in ASCII shows all three layers", slopes.is_visible_in_tree()
			and decks.is_visible_in_tree() and marks.is_visible_in_tree())
	post.hide()
	_check("leaving ASCII hides the path visuals", not paths.is_visible_in_tree())
	post.free()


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


## True if an enemy finds a walk map path from one point to the other.
func _reachable(from: Vector3, to: Vector3) -> bool:
	var start := NavigationServer3D.map_get_closest_point(map, from)
	var goal := NavigationServer3D.map_get_closest_point(map, to)
	var path := NavigationServer3D.map_get_path(map, start, goal, true)
	return not path.is_empty() and path[path.size() - 1].distance_to(goal) < 1.0


## Complete the real tower case. The dedicated case test covers hold timing.
func _test_pc_case() -> void:
	region_state.reset()
	var pc: Node3D = world.get_node(NETWORK + "NetworkPC")
	var repair: Node = pc.get_node("Repair")
	var pull: Node = world.get_node(NETWORK + "HiddenWallSwitch/Pull")
	_check("Network PC replaces the terminal and remains an objective target",
		not world.has_node(NETWORK + "RepairTerminal") and repair.region_id == &"network"
		and is_instance_of(repair, load("res://world/interactables/repair_terminal.gd")))
	_check("the locked switch directs players to the computer", pull.is_locked()
		and pull.denied_text == "ACCESS DENIED. Repair the computer first. Then this passage will open.")
	var center: Vector3 = world.get_node("Navigation/Network").global_position
	var reachable := true
	for area: Area3D in repair.areas:
		reachable = reachable and _reachable(center + Vector3.LEFT * 15, area.global_position)
	_check("all three cable points reachable from the ground", reachable and repair.areas.size() == 3)
	var sent: Array[StringName] = []
	var on_repaired := func(id: StringName) -> void: sent.append(id)
	events.region_repaired.connect(on_repaired)
	var ordered := true
	var expert = load("res://npcs/expert/network_expert.tscn").instantiate()
	root.add_child(expert)
	expert.restore(true, 0)
	repair.areas[2].interact(actor)
	var prompt: ShellScreen = repair.shell_panel.get_node(^"%Shell")
	prompt.type_text("ping gateway")
	prompt.submit()
	var duration: float = repair.display.automatic_time + repair.display.success_time + 0.2
	await create_timer(duration, true).timeout
	ordered = repair.done == 1 and sent.is_empty() and pull.is_locked() and not paused
	# The hunt itself is exercised in test_network_trojan_quest.gd.
	expert.data_step = expert.DataStep.TERMINAL
	repair.areas[1].interact(actor)
	prompt.type_text("ip route")
	prompt.submit()
	await create_timer(duration, true).timeout
	ordered = ordered and repair.done == 2 and sent.is_empty() and pull.is_locked() and not paused
	# The two waves and OR are covered in test_network_gpu_quest.gd.
	expert.gpu_step = expert.GpuStep.TERMINAL
	repair.areas[2].interact(actor)
	prompt.type_text("cat /var/log/gpu.log")
	prompt.submit()
	await create_timer(duration, true).timeout
	ordered = ordered and repair.done == 3 and not repair.display.visible
	var panel: Node = pc.get_node("RepairPanel")
	await create_timer(repair.boot_time + 0.1, true).timeout
	_check("the third plug boots the PC and opens its shell; nothing repaired yet (12.7)",
		ordered and paused and panel.is_shell_open() and sent.is_empty() and pull.is_locked() and repair.speed > 0.0)
	var shell: Shell = (panel.get_node(^"%Shell") as ShellScreen).shell
	_check("ping core fails, traceroute stops after relay-a, commit is refused",
		"100% packet loss" in shell.run("ping -c 1 core") and "relay-a" in shell.run("traceroute core")
		and "rejected" in shell.run("commit") and sent.is_empty())
	shell.run("route del -net 10.0.2.0/24")
	shell.run("route add -net 10.0.2.0/24 gw 10.0.0.1")
	_check("route through the gateway, then commit unlocks the switch", "verified" in shell.run("commit")
		and not pull.is_locked())
	_check("region_repaired(network) once, RegionState has the flag, memory not",
		sent == [&"network"] and region_state.is_repaired(&"network") and not region_state.is_repaired(&"memory"))
	await create_timer(panel.complete_time + 0.3, true).timeout
	_check("the shell closes and the game runs again", not panel.visible and not paused)
	repair.repair()
	_check("a second repair does nothing", repair.is_repaired() and sent == [&"network"]
		and not repair.areas[2].interact(actor))
	events.region_repaired.disconnect(on_repaired)


## Network's hidden wall in the south wall: the piece fills the cut and the walk map door is
## closed; the switch north of the corner pillar ("[E] Pull") sinks it, the lever tips south
## toward the wall and its lights turn blue; then enemies find a path to the dead link room.
func _test_hidden_wall() -> void:
	var wall: AnimatableBody3D = world.get_node(NETWORK + "HiddenWall")
	var barrier: Node = world.get_node(NETWORK + "HiddenWallBarrier")
	var lever: Node3D = world.get_node(NETWORK + "HiddenWallSwitch")
	var pull: Node = lever.get_node(^"Pull")
	var area: Area3D = lever.get_node(^"Interactable")
	var piece: NavigationRegion3D = nav.get_node(^"Doors/NetworkHiddenWall")
	var from := wall.global_position + Vector3(0.0, 1.0, -1.5)
	var to := wall.global_position + Vector3(0.0, 1.0, 1.5)
	var network_side := wall.global_position + Vector3(0.0, 0.0, -3.0)
	var dead_link: Vector3 = (world.get_node(^"Navigation/DeadLink") as Node3D).global_position
	var light: OmniLight3D = pull.floor_light
	_check("closed: the wall piece fills the cut, walk map door closed",
		_ray_hits(from, to) == wall and not piece.enabled and not barrier.is_open())
	_check("closed: no enemy path from Network to the dead link room", not _reachable(network_side, dead_link))
	_check("switch says [E] Pull, opens this wall, faces north (away from the pillar), white light in front",
		area.action_text == "Pull" and pull.barrier == barrier and lever.global_basis.z.dot(Vector3.FORWARD) > 0.99
		and light.light_color == pull.ready_color and light.global_position.z < lever.global_position.z)
	var knob: Node3D = lever.get_node(^"Lever/Knob")
	var knob_before := knob.global_position

	# The lever stays shut until its region is repaired (WallSwitch.required_region).
	events.region_repaired.emit(&"network")
	_check("pulling works, prompt off", area.interact(actor) and not area.enabled and pull.is_pulled())
	await _seconds(barrier.open_time + 0.3)
	await _settle()
	_check("lever tipped south, toward the wall (knob z %.2f -> %.2f); lights blue" % [knob_before.z, knob.global_position.z],
		knob.global_position.z > knob_before.z + 0.1 and light.light_color == pull.pulled_color)
	_check("open: wall sank %.2f m, nothing in the cut" % -wall.position.y,
		is_equal_approx(wall.position.y, barrier.open_offset.y) and barrier.is_open() and _ray_hits(from, to) == null)
	_check("open: walk map door open, enemies find a path to the dead link room",
		piece.enabled and _reachable(network_side, dead_link))
	_check("a second pull does nothing", not area.interact(actor))


## The dead link room's routers: "<" south-west, ">" south-east, "=" upstairs; the order on the
## wall is > < =. A right press lights a router and a plate; a wrong one puts everything dark
## and starts over; pressing a lit router does nothing; the last one restores the link once,
## then every router stays lit and silent.
func _test_router_sequence() -> void:
	var sequence: Node = world.get_node(DEAD_LINK + "RouterSequence")
	var hint: Node3D = world.get_node(DEAD_LINK + "SequenceHint")
	var routers: Dictionary = {}
	for i in 3:
		var router: Node3D = world.get_node(DEAD_LINK + "LinkRouter%d" % (i + 1))
		routers[router.symbol] = router
	var press := func(symbol: StringName) -> bool:
		return (routers[symbol].get_node(^"Interactable") as Area3D).interact(actor)
	var prompts_on := func() -> Array:
		var on: Array = []
		for symbol: StringName in [&"<", &">", &"="]:
			if (routers[symbol].get_node(^"Interactable") as Area3D).enabled:
				on.append(symbol)
		return on
	var lit := func() -> Array:
		var on: Array = []
		for symbol: StringName in [&"<", &">", &"="]:
			if routers[symbol].is_lit():
				on.append(symbol)
		return on
	var plate_texts: Array = []
	var plate_colors := func() -> Array:
		var colors: Array = []
		for plate: MeshInstance3D in hint.plates:
			colors.append((plate.material_override as StandardMaterial3D).emission)
		return colors
	for plate: MeshInstance3D in hint.plates:
		plate_texts.append((plate.mesh as TextMesh).text)
	var fails := [0]
	sequence.failed.connect(func() -> void: fails[0] += 1)
	var restored := [0]
	sequence.link_restored.connect(func() -> void: restored[0] += 1)
	var router: Node3D = routers[&"<"]
	var dark: Color = router.dark_color
	var amber: Color = router.lit_color
	# The rules, not the key: hold_time 0 acts on the press (the hold has its own test).
	var holds_three := true
	for each: Node3D in routers.values():
		holds_three = holds_three and is_equal_approx(each.hold.hold_time, 3.0)
		each.hold.hold_time = 0.0
	# A finished hold reaches the sequence only after the panel's CONNECTED time.
	var link_wait: float = router.panel.complete_time + 0.1

	_check("three routers < > =, prompt [E] Hold to link, 3 s hold, all dark (white symbol and light)",
		routers.size() == 3 and holds_three and (router.get_node(^"Interactable") as Area3D).action_text == "Hold to link"
		and lit.call().is_empty() and router.floor_light.light_color == dark
		and (router.symbol_mesh.material_override as StandardMaterial3D).emission == dark)
	_check("hint plates read the order > < = (each its own text), all white",
		plate_texts == [">", "<", "="] and sequence.order == [&">", &"<", &"="] and plate_colors.call() == [dark, dark, dark])
	_check("ground routers' floor light stays off the walls behind them",
		_light_inside(routers[&"<"]) and _light_inside(routers[&">"]))
	var room: Vector3 = (world.get_node(^"Navigation/DeadLink") as Node3D).global_position
	_check("players reach every router (the upstairs one by the ramp)",
		_reachable(room + Vector3(0.0, 0.0, 5.0), routers[&"="].global_position + Vector3(-1.2, 0.0, 0.0))
		and _reachable(room + Vector3(0.0, 0.0, 5.0), routers[&"<"].global_position + Vector3(0.0, 0.0, -1.2)))

	press.call(&">")
	await _seconds(link_wait)
	_check("right first (>): it lights amber, plate 1 amber, step 1",
		lit.call() == [&">"] and sequence.step == 1 and routers[&">"].floor_light.light_color == amber
		and plate_colors.call() == [amber, dark, dark])
	_check("the lit router's prompt is off at once, the dark ones keep theirs", prompts_on.call() == [&"<", &"="])
	_check("pressing a lit router does nothing", not press.call(&">") and lit.call() == [&">"] and sequence.step == 1 and fails[0] == 0)
	press.call(&"=")
	await _seconds(link_wait)
	_check("wrong (=): everything dark, plates white, back to step 0, failed once",
		lit.call().is_empty() and sequence.step == 0 and fails[0] == 1 and plate_colors.call() == [dark, dark, dark])
	_check("after the wrong press every prompt is back", prompts_on.call() == [&"<", &">", &"="])
	press.call(&">")
	await _seconds(link_wait)
	press.call(&"<")
	await _seconds(link_wait)
	_check("> then <: two lit (their prompts off), no restore yet",
		lit.call() == [&"<", &">"] and prompts_on.call() == [&"="] and restored[0] == 0)
	press.call(&"=")
	await _seconds(link_wait)
	_check("> < =: link restored once, all three lit, every plate amber",
		restored[0] == 1 and sequence.is_restored() and lit.call().size() == 3 and plate_colors.call() == [amber, amber, amber])
	_check("then every prompt stays off and the routers are silent",
		prompts_on.call().is_empty() and not press.call(&"<") and not press.call(&"=") and restored[0] == 1)


## A router's floor light, flat, does not reach past the dead link room's walls (inner faces
## at +-9 m, wall 0.5 m thick).
func _light_inside(router: Node3D) -> bool:
	var room: Vector3 = (world.get_node(^"Navigation/DeadLink") as Node3D).global_position
	var light: OmniLight3D = router.floor_light
	var p := light.global_position - room
	return absf(p.x) + light.omni_range <= 9.5 and absf(p.z) + light.omni_range <= 10.5


## Debug: start_done restores the link on start (routers lit and silent), no barriers needed.
func _test_start_done() -> void:
	var holder := Node3D.new()
	var routers: Array[Node] = []
	for symbol: StringName in [&"<", &"=", &">"]:
		var router: Node3D = (load(ROUTER_PATH) as PackedScene).instantiate()
		router.symbol = symbol
		holder.add_child(router)
		routers.append(router)
	var sequence := Node.new()
	sequence.set_script(load(SEQUENCE_PATH))
	sequence.routers.assign(routers)
	sequence.start_done = true
	holder.add_child(sequence)
	root.add_child(holder)
	await _frames(2)
	var all_lit := true
	for router: Node in routers:
		all_lit = all_lit and router.is_lit() and not (router.get_node(^"Interactable") as Area3D).enabled
	_check("start_done: restored on start, routers lit and silent", sequence.is_restored() and all_lit)
	holder.queue_free()


## Hold to link on a router of its own: the press alone does nothing; letting go at half the
## time cancels (no link, the fill drains back to white); holding the full 3 s links once and
## the next hold starts empty; the Interactable turning off mid-hold cancels too.
func _test_hold_to_link() -> void:
	var router: Node3D = (load(ROUTER_PATH) as PackedScene).instantiate()
	root.add_child(router)
	await _frames(2)
	var hold: Node = router.hold
	var area: Area3D = router.get_node(^"Interactable")
	var band := func() -> Color:
		return (router.status_light.material_override as StandardMaterial3D).emission
	var presses := [0]
	router.pressed.connect(func(_r: Node) -> void: presses[0] += 1)
	var cancels := [0]
	hold.cancelled.connect(func() -> void: cancels[0] += 1)

	Input.action_press(&"interact")
	area.interact(actor)
	await _frames(2)
	_check("press: the fill starts, nothing linked yet", hold.is_holding() and presses[0] == 0)
	await _seconds(hold.hold_time * 0.5)
	var half_ratio: float = hold.ratio
	var half_color: Color = band.call()
	_check("half way (%.2f): band between white and amber, still not linked" % half_ratio,
		half_ratio > 0.3 and half_ratio < 0.7 and half_color != router.dark_color and half_color != router.lit_color
		and presses[0] == 0)
	Input.action_release(&"interact")
	await _seconds(hold.release_time + 0.2)
	_check("let go early: cancelled, not linked, drained back to white",
		cancels[0] == 1 and presses[0] == 0 and hold.ratio == 0.0 and band.call() == router.dark_color)

	Input.action_press(&"interact")
	area.interact(actor)
	# The router reports the press only after its panel's CONNECTED time.
	await _seconds(hold.hold_time + 0.3 + router.panel.complete_time)
	Input.action_release(&"interact")
	await _frames(2)
	_check("held %.0f s: linked once, the next hold starts empty" % hold.hold_time,
		presses[0] == 1 and not hold.is_holding() and hold.ratio == 0.0)

	Input.action_press(&"interact")
	area.interact(actor)
	await _seconds(0.5)
	area.enabled = false
	await _frames(3)
	Input.action_release(&"interact")
	_check("the Interactable turning off mid-hold cancels", cancels[0] == 2 and presses[0] == 1 and not hold.is_holding())

	router.light_up()
	area.enabled = true
	area.interact(actor)
	_check("a lit router does not start a fill", not hold.is_holding())
	router.queue_free()


## The two ends of the way back: in the room by its exit door, and on Network's ground floor
## by the wall piece.
func _exit_points() -> Array[Vector3]:
	var room_door: Node3D = world.get_node(DEAD_LINK + "CorridorExitDoor")
	var wall: Node3D = world.get_node(NETWORK + "HiddenExitDoor")
	# Floor height (y 0): the wall piece itself sinks when it opens.
	var flat := Vector3(1.0, 0.0, 1.0)
	return [room_door.global_position * flat + Vector3(0.0, 0.0, 2.0), wall.global_position * flat + Vector3(0.0, 0.0, -2.5)]


## Before the link: the room's door panel and the wall piece (Network's wall material) shut the
## way, the shared walk map passage is closed and the way round is long.
func _test_exits_closed() -> void:
	var panel: Node3D = world.get_node(DEAD_LINK + "CorridorExitDoor/Panel")
	var wall: AnimatableBody3D = world.get_node(NETWORK + "HiddenExitDoor")
	var passage: NavigationRegion3D = nav.get_node(^"Doors/DeadLinkReturnPassage")
	var ends := _exit_points()
	var up := Vector3(0.0, 1.0, 0.0)
	var wall_material: Material = (world.get_node(^"Navigation/Network/Geometry/Walls/OuterWallSouth") as CSGBox3D).material
	_check("closed: the room's door panel and the wall piece shut the way back",
		_ray_hits(ends[0] + up, ends[0] + up + Vector3(0.0, 0.0, -3.0)) == panel
		and _ray_hits(ends[1] + up, ends[1] + up + Vector3(0.0, 0.0, 3.0)) == wall)
	_check("the wall piece looks like Network's wall (same material, no seam)",
		(wall.get_node(^"Body") as MeshInstance3D).get_active_material(0) == wall_material and wall.get_child_count() == 2)
	_check("closed: shared walk map passage closed, no short way back (%.1f m)" % _path_length(ends[0], ends[1]),
		not passage.enabled and _path_length(ends[0], ends[1]) > 20.0)


## After the link: both open (panel up, wall piece down), the passage is open and the way from
## the room to Network's ground floor is short, both ways.
func _test_exits_open() -> void:
	await _seconds(1.5)
	await _settle()
	var panel: Node3D = world.get_node(DEAD_LINK + "CorridorExitDoor/Panel")
	var wall: Node3D = world.get_node(NETWORK + "HiddenExitDoor")
	var passage: NavigationRegion3D = nav.get_node(^"Doors/DeadLinkReturnPassage")
	var ends := _exit_points()
	var up := Vector3(0.0, 1.0, 0.0)
	_check("open: panel up %.1f m, wall piece down %.1f m, nothing in the way" % [panel.position.y, -wall.position.y],
		panel.position.y > 2.5 and wall.position.y < -2.5
		and _ray_hits(ends[0] + up, ends[1] + up) == null)
	_check("open: shared passage open, short way back to Network (%.1f m) and in again" % _path_length(ends[0], ends[1]),
		passage.enabled and _path_length(ends[0], ends[1]) < 12.0 and _path_length(ends[1], ends[0]) < 12.0)


## Dying reloads nothing: after the respawn signals the hidden wall, both exits and the routers
## stay as they were and the network flag stays set.
func _test_respawn_keeps_everything() -> void:
	events.respawn_requested.emit()
	events.player_respawned.emit(Vector3.ZERO)
	await _frames(5)
	var all_lit := true
	for i in 3:
		all_lit = all_lit and world.get_node(DEAD_LINK + "LinkRouter%d" % (i + 1)).is_lit()
	_check("after respawn: hidden wall, room door and wall piece open, routers lit, link restored, network flag set",
		world.get_node(NETWORK + "HiddenWallBarrier").is_open()
		and world.get_node(DEAD_LINK + "CorridorExitDoor/Barrier").is_open()
		and world.get_node(NETWORK + "HiddenExitBarrier").is_open()
		and all_lit and world.get_node(DEAD_LINK + "RouterSequence").is_restored()
		and region_state.is_repaired(&"network")
		and (nav.get_node(^"Doors/DeadLinkReturnPassage") as NavigationRegion3D).enabled)


## Hold to repair on a terminal of its own (the scene Memory and Storage share), real 7 s: a
## short press does nothing; letting go half way cancels and the screen and light drain back to
## white; holding the full time repairs once (region_repaired once). RegionState is cleared after.
func _test_hold_to_repair() -> void:
	var terminal: Node3D = (load(TERMINAL_PATH) as PackedScene).instantiate()
	var repair: Node = terminal.get_node(^"Repair")
	repair.region_id = &"storage"
	root.add_child(terminal)
	await _frames(2)
	var hold: Node = repair.hold
	var area: Area3D = terminal.get_node(^"Interactable")
	var light: OmniLight3D = repair.floor_light
	var white: Color = light.light_color
	var target: Color = repair.repaired_material.emission
	var screen := func() -> Color:
		return (repair.screen.material_override as StandardMaterial3D).emission
	var white_screen: Color = screen.call()
	var sent: Array = []
	var on_repaired := func(id: StringName) -> void: sent.append(id)
	events.region_repaired.connect(on_repaired)

	Input.action_press(&"interact")
	area.interact(actor)
	await _frames(3)
	Input.action_release(&"interact")
	await _seconds(hold.release_time + 0.2)
	_check("a short press does nothing (prompt [E] Hold to repair, %.0f s)" % hold.hold_time,
		area.action_text == "Hold to repair" and is_equal_approx(hold.hold_time, 7.0)
		and sent.is_empty() and not repair.is_repaired() and light.light_color == white)

	Input.action_press(&"interact")
	area.interact(actor)
	await _seconds(hold.hold_time * 0.5)
	var half: Color = light.light_color
	_check("half way: screen and light between white and the region colour, not repaired",
		half != white and half != target and screen.call() != white_screen and sent.is_empty())
	Input.action_release(&"interact")
	await _seconds(hold.release_time + 0.2)
	_check("let go early: nothing repaired, drained back to white",
		sent.is_empty() and not repair.is_repaired() and light.light_color == white and screen.call() == white_screen)

	Input.action_press(&"interact")
	area.interact(actor)
	await _seconds(hold.hold_time + 0.3)
	Input.action_release(&"interact")
	await _frames(2)
	_check("held %.0f s: region_repaired once, prompt off, region colour" % hold.hold_time,
		sent == [&"storage"] and repair.is_repaired() and not area.enabled and light.light_color == target)
	_check("holding again does nothing", not area.interact(actor) and sent == [&"storage"])
	events.region_repaired.disconnect(on_repaired)
	terminal.queue_free()
	region_state.reset()
