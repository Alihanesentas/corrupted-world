extends SceneTree
## Headless test for the secret room polish (7.1): the dead link router's cable panel
## (LinkPanel) opens on the hold, the plug follows the fill, letting go slides it back and
## closes, pausing (Esc) and dying close it, a finished hold says CONNECTED with a click and
## the router only reports the press when the panel closes; a wrong router still says
## CONNECTED, then the sequence puts it dark. The hidden room levers of Memory and Network stay
## shut and say ACCESS DENIED until their region is repaired; Storage's vault lever is free.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_secret_room_polish.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Every _check below; fewer means a script error skipped some.
const EXPECTED_CHECKS := 26

const ROUTER_PATH := "res://world/interactables/link_router.tscn"
const SEQUENCE_SCRIPT := "res://world/interactables/router_sequence.gd"
const SWITCH_PATH := "res://world/interactables/wall_switch.tscn"
const MEMORY_PATH := "res://world/regions/memory.tscn"
const NETWORK_PATH := "res://world/regions/network.tscn"
const STORAGE_PATH := "res://world/regions/storage_interactions.tscn"
const DEAD_LINK_PATH := "res://world/regions/dead_link.tscn"
const DENIED := "ACCESS DENIED. Repair this region's terminal first. Then this passage will open."

## Autoloads, looked up at run time and kept untyped.
var events: Node
var game_state: Node
var region_state: Node

## Untyped: these classes reach Events, and typing them here breaks the compile order.
var router: Node3D
var panel: Node
var hold: Node
var area: Node
var actor: Node3D
var presses: Array = []

var failures := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1152, 648)
	events = root.get_node(^"Events")
	game_state = root.get_node(^"GameState")
	region_state = root.get_node(^"RegionState")
	actor = Node3D.new()
	root.add_child(actor)
	router = (load(ROUTER_PATH) as PackedScene).instantiate()
	router.symbol = &"<"
	root.add_child(router)
	await _frames(2)
	panel = router.panel
	hold = router.hold
	area = router.get_node(^"Interactable")
	router.pressed.connect(func(r: Node) -> void: presses.append(r))

	await _test_open_and_fill()
	await _test_let_go()
	await _test_pause()
	await _test_death()
	await _test_connect()
	router.free()
	await _test_wrong_router()
	_test_lever_lock()
	await _test_notice_fades()
	_test_map_levers()

	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _test_open_and_fill() -> void:
	_check("router has a cable panel, closed before the key goes down", panel != null and not panel.is_open())
	_press(area)
	await _frames(2)
	var cable: Node = panel.get_node(^"%Cable")
	_check("key down: panel open, LINKING, plug pulled back",
		panel.is_open() and (panel.get_node(^"%Status") as Label).text == "LINKING..." and cable.ratio < 0.05)
	await _seconds(1.5)
	var bar: ProgressBar = panel.get_node(^"%Bar")
	_check("bar and plug follow the hold (%.2f ~ %.2f)" % [bar.value, hold.ratio],
		bar.value > 0.3 and is_equal_approx(bar.value, hold.ratio) and is_equal_approx(cable.ratio, hold.ratio))
	var left: float = (1.0 - hold.ratio) * hold.hold_time
	_check("time shows what is left (%s)" % (panel.get_node(^"%Time") as Label).text,
		(panel.get_node(^"%Time") as Label).text == "%.1fs" % left)


func _test_let_go() -> void:
	var cable: Node = panel.get_node(^"%Cable")
	var before: float = cable.ratio
	Input.action_release(&"interact")
	await _frames(3)
	_check("let go: plug sliding back, panel still up", panel.is_open() and cable.ratio < before)
	await _seconds(panel.retract_time + 0.2)
	_check("then closed, plug out, nothing pressed", not panel.is_open() and cable.ratio == 0.0 and presses.is_empty())
	await _seconds(hold.release_time)


func _test_pause() -> void:
	_press(area)
	await _seconds(1.0)
	game_state.toggle_pause()
	await process_frame
	_check("pause (Esc): panel closed at once, hold stopped", not panel.is_open() and not hold.is_holding())
	game_state.toggle_pause()
	await _seconds(0.5)
	_check("unpaused with the key still down: panel stays closed, nothing pressed",
		not panel.is_open() and presses.is_empty())
	Input.action_release(&"interact")
	await _seconds(hold.release_time + 0.1)


func _test_death() -> void:
	_press(area)
	await _seconds(0.5)
	events.player_died.emit()
	await process_frame
	_check("death: panel closed, hold stopped, nothing pressed",
		not panel.is_open() and not hold.is_holding() and presses.is_empty())
	Input.action_release(&"interact")
	await _seconds(hold.release_time + 0.1)


func _test_connect() -> void:
	var click: Node = panel.get_node(^"KeyClick")
	_check("the plug's click is made in code, on the SFX bus", click._wide.size() > 0 and click._players[0].bus == &"SFX")
	_press(area)
	await _seconds(hold.hold_time + 0.15)
	var cable: Node = panel.get_node(^"%Cable")
	_check("held 3 s: CONNECTED, plug seated, LED on",
		panel.is_open() and (panel.get_node(^"%Status") as Label).text == "CONNECTED"
		and cable.ratio == 1.0 and cable.connected)
	_check("router not pressed yet, key off meanwhile", presses.is_empty() and not hold.enabled)
	await _seconds(panel.complete_time)
	_check("about 1 s later: panel closed, router pressed once", not panel.is_open() and presses.size() == 1)
	_check("no sequence answered: key back on", hold.enabled)
	Input.action_release(&"interact")
	await _frames(2)


## Order ">" first; holding "<" first still says CONNECTED, then everything goes dark.
func _test_wrong_router() -> void:
	var wrong := (load(ROUTER_PATH) as PackedScene).instantiate()
	wrong.symbol = &"<"
	var right := (load(ROUTER_PATH) as PackedScene).instantiate()
	right.symbol = &">"
	right.position = Vector3(20.0, 0.0, 0.0)
	var sequence: Node = (load(SEQUENCE_SCRIPT) as Script).new()
	sequence.routers.assign([wrong, right])
	sequence.order.assign([&">", &"<"])
	sequence.barrier_group = &""
	root.add_child(wrong)
	root.add_child(right)
	root.add_child(sequence)
	await _frames(2)
	var failed := [0]
	sequence.failed.connect(func() -> void: failed[0] += 1)
	var wrong_panel: Node = wrong.panel
	_press(wrong.get_node(^"Interactable"))
	await _seconds(wrong.hold.hold_time + 0.15)
	_check("wrong router: CONNECTED too, not judged yet",
		(wrong_panel.get_node(^"%Status") as Label).text == "CONNECTED" and failed[0] == 0)
	await _seconds(wrong_panel.complete_time)
	_check("then dark again, sequence back to 0, key usable",
		failed[0] == 1 and not wrong.is_lit() and sequence.step == 0 and wrong.hold.enabled
		and not wrong_panel.is_open())
	Input.action_release(&"interact")
	await _frames(2)
	for node: Node in [wrong, right, sequence]:
		node.free()


func _test_lever_lock() -> void:
	region_state.reset()
	var lever := _switch(&"memory")
	var pull: Node = lever.get_node(^"Pull")
	var notice: Node = pull.notice
	var lever_area: Node = lever.get_node(^"Interactable")
	var denied := [0]
	pull.denied.connect(func() -> void: denied[0] += 1)
	_check("locked lever still says [E] Pull", lever_area.enabled and lever_area.action_text == "Pull" and pull.is_locked())
	lever_area.interact(actor)
	_check("memory not repaired: not pulled, denied once", not pull.is_pulled() and denied[0] == 1)
	_check("ACCESS DENIED on screen", notice.is_showing() and (notice.get_node(^"%Text") as Label).text == DENIED)
	events.region_repaired.emit(&"network")
	lever_area.interact(actor)
	_check("another region repaired: still shut", not pull.is_pulled() and denied[0] == 2)
	events.region_repaired.emit(&"memory")
	lever_area.interact(actor)
	_check("memory repaired: pulled as before", pull.is_pulled() and not pull.is_locked() and denied[0] == 2)
	lever.free()
	region_state.reset()
	var free_lever := _switch(&"")
	(free_lever.get_node(^"Interactable") as Node).interact(actor)
	_check("no required region: pulls with nothing repaired", free_lever.get_node(^"Pull").is_pulled())
	free_lever.free()


func _test_notice_fades() -> void:
	var lever := _switch(&"network")
	var notice: Node = lever.get_node(^"Pull").notice
	(lever.get_node(^"Interactable") as Node).interact(actor)
	await _seconds(2.5)
	_check("still up at 2.5 s", notice.is_showing())
	await _seconds(notice.duration - 2.5 + notice.fade_time + 0.2)
	_check("gone after about 3 s", not notice.is_showing())
	lever.free()


func _test_map_levers() -> void:
	var memory := (load(MEMORY_PATH) as PackedScene).instantiate()
	var network := (load(NETWORK_PATH) as PackedScene).instantiate()
	var storage := (load(STORAGE_PATH) as PackedScene).instantiate()
	var dead_link := (load(DEAD_LINK_PATH) as PackedScene).instantiate()
	_check("Memory and Network hidden room levers need their region; Storage's vault lever does not",
		memory.get_node(^"Interactions/HiddenWallSwitch/Pull").required_region == &"memory"
		and network.get_node(^"Interactions/HiddenWallSwitch/Pull").required_region == &"network"
		and storage.get_node(^"VaultSwitch/Pull").required_region == &"")
	var routers := ["LinkRouter1", "LinkRouter2", "LinkRouter3"].map(
		func(n: String) -> Node: return dead_link.get_node("Interactions/" + n))
	_check("every dead link router has its cable panel",
		routers.all(func(r: Node) -> bool: return r.panel != null and r.panel.hold == r.hold))
	for node: Node in [memory, network, storage, dead_link]:
		node.free()


func _switch(region: StringName) -> Node3D:
	var lever := (load(SWITCH_PATH) as PackedScene).instantiate() as Node3D
	lever.get_node(^"Pull").required_region = region
	root.add_child(lever)
	return lever


func _press(target: Node) -> void:
	Input.action_press(&"interact")
	target.interact(actor)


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
