extends "res://tools/tests/test_network_quest.gd"
## Continue the power run with the actual expert, hidden files, kills and data shell.

const TRAPS := ["TrojanNW", "TrojanNE", "TrojanSE", "NetworkTrojanTrap"]
const SITES := [Vector3(-11, 0, -17.5), Vector3(17, 0, -9), Vector3(16.5, 0, 17), Vector3(-9, 0, 18.4)]


func _power() -> void:
	expected_checks += 34
	await super()
	await _briefing()
	await _hunt()
	await _terminal()


func _briefing() -> void:
	repair.areas[1].interact(actor)
	_check("data blocked before briefing", "Talk to the Network Expert" in repair.power.get_node("%Text").text
		and not repair.shell_panel.visible and not repair.display.visible)
	expert.talk.interact(actor)
	var dormant := true
	for path in TRAPS:
		var trap: Node3D = room.get_node(path)
		dormant = dormant and not trap.visible and not trap.can_process()
	_check("no ambush during briefing", dormant and expert.talker.dialogue == expert.data_intro)
	_check("masts stay steel until the briefing ends", _antenna_state(AntennaMode.STEEL))
	await _finish_talk()
	_check("red masts and leads with waves but no sparks", _antenna_state(AntennaMode.DATA))
	var progression := root.get_node("Progression")
	_check("guards despawn without XP", room.get_node("Enemies").get_child_count() == 0
		and progression.level == 1 and progression.xp == 0)
	var map := room.get_world_3d().navigation_map
	var start := NavigationServer3D.map_get_closest_point(map, actor.global_position)
	var placed := true
	for i in TRAPS.size():
		var trap: Node3D = room.get_node(TRAPS[i])
		var at := trap.global_position
		var goal := NavigationServer3D.map_get_closest_point(map, at)
		var path := NavigationServer3D.map_get_path(map, start, goal, true)
		placed = placed and trap.position.is_equal_approx(SITES[i]) and trap.can_process() \
			and trap.get_node("FakeFile").is_visible_in_tree() and at.distance_to(goal) < 0.4 \
			and not path.is_empty() and path[-1].distance_to(goal) < 0.4
		for obstacle in ["Interactions/NetworkPC", "Interactions/HiddenWall", "Interactions/HiddenExitDoor",
				"Geometry/Ramps/RampNorth", "Geometry/Ramps/RampSouth", "Markers/PowerFuse",
				"Markers/PowerAdapter", "Markers/VoltageRegulator", "CheckpointEntry"]:
			placed = placed and at.distance_to(room.get_node(obstacle).global_position) > 4.0
	_check("four accessible files clear of obstacles and parts", placed)
	_check("counter without arrow", tracker.current_text == "Eliminate Trojans (0/4)" and tracker.current_target == null)
	expert.talk.interact(actor)
	await _finish_talk()
	repair.areas[1].interact(actor)
	_check("retry keeps the hunt active", not repair.shell_panel.visible and "0/4" in repair.power.get_node("%Text").text
		and expert.talker.dialogue == expert.data_retry)


func _hunt() -> void:
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.position.y = 1.0
	actor.collision_layer = 2
	actor.collision_mask = 0
	actor.add_child(shape)
	var origin := actor.global_position
	var events := root.get_node("Events")
	var waves := room.get_node("Dress/AntennaFX/WaveLayer/Waves")
	events.enemy_killed.emit(&"trojan", 0, Vector3.ZERO)
	_check("unrelated deaths ignored", expert.hunt.count == 0)
	for i in TRAPS.size():
		var trap: Node3D = room.get_node(TRAPS[i])
		actor.global_position = trap.global_position + Vector3.LEFT * 1.2
		await _frames(8)
		var enemy := trap.get_node_or_null(NodePath(trap.enemy_name))
		_check("reveal does not count " + TRAPS[i], enemy != null and expert.hunt.count == i)
		if not enemy:
			return
		var before_kill: float = waves.elapsed
		enemy.health.kill()
		enemy.health.kill()
		actor.global_position = origin
		await _frames(4)
		_check("waves continue through kill %d" % (i + 1),
			waves.elapsed >= before_kill and _antenna_state(AntennaMode.DATA))
		_check("one kill " + TRAPS[i], expert.hunt.count == i + 1
			and (i == 3 or (tracker.current_target == null and tracker.current_text == "Eliminate Trojans (%d/4)" % (i + 1))))
		if i == 1:
			events.player_died.emit()
			await _frames(4)
			_check("death keeps hunt progress", expert.hunt.count == 2 and trap.get_node("TrojanTrigger").is_triggered()
				and tracker.current_text == "Eliminate Trojans (2/4)")
	repair.areas[1].interact(actor)
	_check("four kills point back to expert", tracker.current_target == expert
		and not repair.shell_panel.visible and "Return" in repair.power.get_node("%Text").text)
	expert.talk.interact(actor)
	_check("the expert gives the data command", expert.talker.dialogue == expert.data_hint)
	await _finish_talk()
	expert.talk.interact(actor)
	await _finish_talk()
	var progression := root.get_node("Progression")
	_check("four ordinary kills and no expert rewards", progression.level == 1 and progression.xp == 40
		and ClueBook.count() == 0 and finishes == [&"network"] and tracker.current_target == repair.points[1])


func _terminal() -> void:
	repair.areas[0].interact(actor)
	repair.areas[2].interact(actor)
	_check("other sockets cannot open data", not repair.shell_panel.visible and repair.done == 1)
	repair.areas[1].interact(actor)
	var screen: Node = repair.shell_panel.get_node("%Shell")
	screen.type_text("hint")
	screen.submit()
	_check("data hint without card", "ip route" in screen.text and ClueBook.count() == 0)
	for wrong in ["ping gateway", "commit", "ip route && exit"]:
		screen.type_text(wrong)
		screen.submit()
	_check("old or invalid commands rejected", repair.shell_panel.visible and "ERROR" in screen.text
		and not repair.display.visible and repair.done == 1)
	_check("wrong commands leave waves active", _antenna_state(AntennaMode.DATA))
	screen.type_text("ip route")
	screen.submit()
	_check("automatic data panel", paused and not repair.shell_panel.visible and repair.display.index == 1
		and repair.display.automatic and not repair.holds[1].is_holding())
	await create_timer(1.5, true).timeout
	_check("half sync while paused", paused and absf(repair.display.fill - 0.5) < 0.08)
	_check("waves remain active until the data plug seats", _antenna_state(AntennaMode.DATA))
	await create_timer(2.8, true).timeout
	_check("2/3 sends the player to the expert before GPU access", not paused and repair.done == 2
		and not repair.is_repaired() and not repair.points[1].faulty and not repair.holds[2].enabled
		and tracker.current_target == expert and expert.talker.dialogue == expert.gpu_intro)
	_check("data connected: steel masts, original cables and no waves", _antenna_state(AntennaMode.STEEL))
