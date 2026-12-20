extends SceneTree
## Check the live Network scene from the first conversation through the automatic ATX plug.

var checks: int = 0
var expected_checks: int = 23
var failures: int = 0
var room: Node3D
var expert: Node3D
var actor: CharacterBody3D
var repair: Node
var tracker: Node
var finishes: Array[StringName] = []


func _init() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS " if ok else "FAIL ") + label)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _run() -> void:
	ClueBook.clear()
	root.get_node("RegionState").reset()
	root.get_node("Progression").reset()
	root.get_node("Events").expert_finished.connect(func(id: StringName) -> void: finishes.append(id))
	var world: Node3D = load("res://world/world.tscn").instantiate()
	root.add_child(world)
	room = world.get_node("Navigation/Network")
	repair = room.get_node("Interactions/NetworkPC/Repair")
	var nav: Node = load("res://world/navigation/world_navigation.tscn").instantiate()
	root.add_child(nav)
	expert = load("res://npcs/expert/network_expert.tscn").instantiate()
	expert.position = Vector3(45, 0, 3.5)
	root.add_child(expert)
	actor = CharacterBody3D.new()
	actor.position = expert.position + Vector3.RIGHT
	actor.add_to_group(&"player")
	root.add_child(actor)
	tracker = load("res://game/objective_tracker.gd").new()
	tracker.region_order = [&"network"] as Array[StringName]
	tracker.world = world
	root.add_child(tracker)
	await _frames(30)
	await _start()
	_sites(nav.get_node("Main").get_navigation_map())
	await _collect()
	await _power()
	print("%d checks, %d failed" % [checks, failures])
	quit(0 if failures == 0 and checks == expected_checks else 1)


func _finish_talk() -> void:
	for step in 32:
		if not expert.talker.is_talking():
			break
		expert.talker.get_panel().advance()
	await _frames(3)


func _start() -> void:
	var trap: Node3D = room.get_node("NetworkTrojanTrap")
	var enemies := room.get_node("Enemies")
	_check("empty entry and dormant trap", enemies.get_child_count() == 0 and not trap.visible
		and not trap.can_process() and room.find_children("QuestShard*", "", true, false).is_empty())
	repair.areas[0].interact(actor)
	_check("PC points to expert", repair.power.visible and not repair.shell_panel.visible
		and "Talk to the Network Expert first." in repair.power.get_node("%Text").text)
	expert.talk.interact(actor)
	_check("no early spawn during intro", expert.talker.is_talking() and expert.quest == null)
	await _finish_talk()
	_check("three parts and dormant trap", expert.quest.shards.size() == 3 and not trap.visible and not trap.can_process())
	_check("two Bugs and four Worms", expert.quest.bugs.size() == 2
		and enemies.get_node("WormSwarm1").members.size() == 4)
	_check("tracking a part", tracker.current_id == &"network_shards" and tracker.current_target in expert.quest.shards)
	expert.talk.interact(actor)
	await _finish_talk()
	_check("no duplicate guards or reward", enemies.find_children("NetworkBug?", "", true, false).size() == 2
		and enemies.find_children("NetworkWorm?", "", true, false).size() == 4 and finishes.is_empty())


func _sites(map: RID) -> void:
	var clear := true
	var models := true
	var positions: Array[Vector3] = []
	for i in 3:
		var part: Node3D = expert.quest.shards[i]
		positions.append(part.global_position)
		models = models and part.kind == i and part.glyph == "<#>" and part.has_node("AsciiTag")
		var guard: Node3D = room.get_node("Enemies/" + ["NetworkBug1", "WormSwarm1", "NetworkBug2"][i])
		clear = clear and guard.global_position.distance_to(part.global_position) < 3.0
	for guard in room.get_node("Enemies").find_children("*", "CharacterBody3D", true, false):
		positions.append(guard.global_position)
	var start := NavigationServer3D.map_get_closest_point(map, expert.global_position)
	for at in positions:
		var goal := NavigationServer3D.map_get_closest_point(map, at)
		var path := NavigationServer3D.map_get_path(map, start, goal, true)
		clear = clear and goal.distance_to(at) < 0.4 and not path.is_empty() and path[-1].distance_to(goal) < 0.4
		for barrier in ["NetworkPC", "HiddenWall", "HiddenExitDoor", "HiddenWallSwitch"]:
			var obstacle: Node3D = room.get_node("Interactions/" + barrier)
			clear = clear and at.distance_to(obstacle.global_position) > 4.0
	_check("three tagged physical models", models)
	_check("walkable sites clear of the PC and doors", clear and positions.size() == 9)


func _collect() -> void:
	var progression := root.get_node("Progression")
	var level_before: int = progression.level
	var xp_before: int = progression.xp
	var q = expert.quest
	q.shards[2].collect()
	q.shards[2].collect()
	await _frames(3)
	repair.areas[1].interact(actor)
	_check("a part counts once, PC shows progress", q.count == 1 and not repair.shell_panel.visible
		and "1/3" in repair.power.get_node("%Text").text)
	q.shards[0].collect()
	q.shards[1].collect()
	await _frames(3)
	_check("return to expert with guards alive", q.count == 3 and tracker.current_target == expert
		and ClueBook.count() == 0)
	repair.areas[2].interact(actor)
	_check("parts alone do not unlock PC", not repair.shell_panel.visible and not expert.is_done)
	expert.talk.interact(actor)
	_check("answer instead of OR", expert.talker.dialogue == expert.hint and not expert.panel.visible)
	await _finish_talk()
	_check("turn-in gives no power or routing cards", ClueBook.count() == 0
		and tracker.current_id == &"network" and not expert.panel.visible)
	expert.talk.interact(actor)
	await _finish_talk()
	_check("turn-in and repeat talk give no XP and finish once", progression.level == level_before
		and progression.xp == xp_before and finishes == [&"network"] and ClueBook.count() == 0)


func _power() -> void:
	var screen: Node = repair.shell_panel.get_node("%Shell")
	for i in 3:
		repair.areas[i].interact(actor)
		_check("point %d opens maintenance" % i, repair.shell_panel.is_shell_open() and paused and screen.linux == null)
		if i < 2:
			screen.type_text("exit")
			screen.submit()
	screen.type_text("hint")
	screen.submit()
	_check("hint gives the command without a power card", "ping gateway" in screen.text
		and ClueBook.count() == 0)
	for wrong in ["ping core", "commit", "ping gateway && exit"]:
		screen.type_text(wrong)
		screen.submit()
	_check("wrong answers stay in the terminal", "ERROR" in screen.text and repair.shell_panel.visible
		and not repair.display.visible and repair.done == 0)
	screen.type_text("ping gateway")
	screen.submit()
	_check("automatic panel replaces shell", not repair.shell_panel.visible and paused and repair.display.automatic)
	await create_timer(1.5, true).timeout
	_check("half voltage without holding E", paused and absf(repair.display.fill - 0.5) < 0.08)
	await create_timer(2.8, true).timeout
	_check("only power connected, data needs the expert", not paused and repair.done == 1
		and not repair.holds[1].enabled and not repair.holds[2].enabled and not repair.is_repaired()
		and tracker.current_target == expert and ClueBook.count() == 0)
