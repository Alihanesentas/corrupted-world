extends "res://tools/tests/test_network_trojan_quest.gd"
## Play through NET / 03 and verify that only the final routing commit repairs Network.

const GPU_COMMAND := "cat /var/log/gpu.log"


func _power() -> void:
	expected_checks += 37
	await super()
	await _waves()
	await _circuit()
	await _gpu_terminal()
	await _routing()


func _total_xp() -> int:
	var progression: Node = root.get_node("Progression")
	var total: int = progression.xp
	for level in range(1, progression.level):
		total += progression.xp_to_next(level)
	return total


func _smoke_tips() -> bool:
	var layer := room.get_node("Dress/AntennaFX/Sparks")
	var masts := room.get_node("Dress/Masts").get_children()
	if layer.get_child_count() != 5 or layer._points.size() != 5:
		return false
	for i in masts.size():
		var mast := masts[i] as SignalMast
		var tip := mast.to_global(Vector3.UP * (mast.mast_height + 0.3))
		var effect := layer.get_child(i)
		if not tip.is_equal_approx(layer._points[i]) or effect.cloud_count != 12:
			return false
		if not is_equal_approx(effect.elapsed - layer.get_child(0).elapsed, i * 0.3):
			return false
	return true


func _waves() -> void:
	var enemies := room.get_node("Enemies")
	var events := root.get_node("Events")
	repair.areas[2].interact(actor)
	_check("GPU requires briefing", "Talk to the Network Expert" in repair.power.get_node("%Text").text
		and not repair.shell_panel.visible and not repair.holds[2].enabled)
	expert.talk.interact(actor)
	_check("no attack during briefing", expert.talker.dialogue == expert.gpu_intro
		and enemies.get_child_count() == 0)
	_check("no smoke during GPU briefing", _antenna_state(AntennaMode.STEEL))
	await _finish_talk()
	_check("five staggered plumes on steel masts only", _antenna_state(AntennaMode.GPU) and _smoke_tips())
	var layer := room.get_node("Dress/AntennaFX/Sparks")
	var plumes := layer.get_children()
	_check("all eight counted, no arrow", tracker.current_text == "Eliminate remaining enemies (8/8)"
		and tracker.current_target == null)
	_check("north group attacks", _group_ready(1, Vector3(-11, 0, -7), Vector3(12, 0, -8))
		and not enemies.has_node("GpuBug2"))
	events.enemy_killed.emit(&"bug", 0, Vector3.ZERO)
	_check("outside kills ignored", expert.attack.remaining == 8)
	var before := _total_xp()
	var bug: Node = enemies.get_node("GpuBug1")
	var reward: int = bug.data.xp_reward
	bug.health.kill()
	bug.health.kill()
	events.player_died.emit()
	await _frames(3)
	_check("death preserves kills and XP", expert.attack.remaining == 7 and "(7/8)" in tracker.current_text
		and _total_xp() == before + reward and bug.health.is_dead())
	expert.talk.interact(actor)
	await _finish_talk()
	repair.areas[2].interact(actor)
	_check("reminders do not restart or unlock", expert.attack.remaining == 7 and not expert.panel.visible
		and not repair.shell_panel.visible and "remaining: 7" in repair.power.get_node("%Text").text)
	reward += _kill_swarm(1)
	await create_timer(1.7, false).timeout
	_check("second group still pending", not enemies.has_node("GpuBug2") and "(4/8)" in tracker.current_text
		and tracker.current_target == null and is_equal_approx(expert.attack.wave_delay, 2.0))
	await create_timer(0.4, false).timeout
	_check("south group attacks", _group_ready(2, Vector3(-11, 0, 10), Vector3(12, 0, 8)))
	_check("kills and reminders keep the original plumes",
		_antenna_state(AntennaMode.GPU) and layer.get_children() == plumes)
	bug = enemies.get_node("GpuBug2")
	reward += bug.data.xp_reward
	bug.health.kill()
	reward += _kill_swarm(2)
	repair.areas[2].interact(actor)
	_check("all clear points to expert, GPU still locked", expert.attack.remaining == 0
		and tracker.current_target == expert and not repair.shell_panel.visible and expert.mark.visible)
	_check("ordinary kill rewards only", _total_xp() == before + reward and ClueBook.count() == 0)


func _group_ready(number: int, west: Vector3, east: Vector3) -> bool:
	var bug: Node = room.get_node("Enemies/GpuBug%d" % number)
	var swarm: Node = room.get_node("Enemies/GpuSwarm%d" % number)
	return bug.home.is_equal_approx(room.to_global(west)) and swarm.position.is_equal_approx(east) \
		and bug.target() == actor and bug.state_machine.get_current_name() == &"Chase" \
		and swarm.members.size() == 3 and swarm.is_fighting and swarm.target == actor


func _kill_swarm(number: int) -> int:
	var reward := 0
	var swarm: Node = room.get_node("Enemies/GpuSwarm%d" % number)
	for worm in swarm.members.duplicate():
		reward += worm.data.xp_reward
		worm.health.kill()
	return reward


func _circuit() -> void:
	var before := _total_xp()
	expert.talk.interact(actor)
	await _finish_talk()
	var screen: Node = expert.panel.get_node("%Circuit")
	_check("OR exercise after clearing both groups", paused and expert.panel.is_circuit_open()
		and screen.circuit.puzzle == load("res://world/terminal/circuits/network_or.tres"))
	_check("smoke stays through the circuit", _antenna_state(AntennaMode.GPU))
	screen.change(1)
	screen.change(1)
	screen.run_test()
	_check("XOR rejected", not screen.is_finished() and _total_xp() == before and ClueBook.count() == 0)
	screen.exited.emit()
	repair.areas[2].interact(actor)
	_check("escape leaves GPU locked", not paused and not repair.shell_panel.visible and expert.mark.visible)
	expert.talk.interact(actor)
	await _finish_talk()
	_check("retry without another fight", expert.panel.is_circuit_open() and expert.attack.remaining == 0)
	for i in 3:
		screen.change(1)
	screen.run_test()
	_check("OR pays immediately", screen.is_finished() and _total_xp() == before + 50
		and ClueBook.has(&"network_cmd") and ClueBook.has(&"network_target") and ClueBook.count() == 2)
	await create_timer(expert.panel.complete_time + 0.2, true).timeout
	_check("answer and GPU target", expert.talker.is_talking() and expert.talker.dialogue == expert.gpu_hint
		and tracker.current_target == repair.points[2] and not paused)
	_check("solving the circuit leaves smoke active", _antenna_state(AntennaMode.GPU))
	await _finish_talk()
	expert.talk.interact(actor)
	await _finish_talk()
	_check("repeat talk only reminds", not expert.panel.visible and _total_xp() == before + 50
		and finishes == [&"network"] and expert.talker.dialogue == expert.gpu_summary)
	# Recreate the verification with both cards already present, as after loading.
	ClueBook.restore(["network_cmd", "network_target"])
	expert.gpu_step = expert.GpuStep.CIRCUIT
	expert.panel.open_circuit([expert.gpu_circuit] as Array[CircuitPuzzle])
	for i in 3:
		screen.change(1)
	screen.run_test()
	_check("restored cards prevent a second payout", tracker.current_target == repair.points[2]
		and _total_xp() == before + 50 and ClueBook.count() == 2)
	expert.panel.close()
	await _finish_talk()


func _gpu_terminal() -> void:
	repair.areas[0].interact(actor)
	repair.areas[1].interact(actor)
	_check("only GPU opens the diagnostic", not repair.shell_panel.visible)
	repair.areas[2].interact(actor)
	var screen: Node = repair.shell_panel.get_node("%Shell")
	screen.type_text("hint")
	screen.submit()
	_check("GPU hint", GPU_COMMAND in screen.text)
	for wrong in ["ip route", "ping gateway", "commit", "cat /var/log/net.log"]:
		screen.type_text(wrong)
		screen.submit()
	_check("wrong commands stay in terminal", "ERROR" in screen.text and repair.shell_panel.is_shell_open()
		and not repair.display.visible and repair.done == 2)
	_check("wrong commands keep smoke active", _antenna_state(AntennaMode.GPU))
	screen.type_text(GPU_COMMAND)
	screen.submit()
	_check("GPU animation starts", paused and not repair.shell_panel.visible and repair.display.index == 2
		and repair.display.automatic and not repair.holds[2].is_holding())
	await create_timer(1.5, true).timeout
	root.get_node("Events").player_damaged.emit(70, 100)
	_check("automatic and uninterrupted", paused and repair.display.visible and absf(repair.display.fill - 0.5) < 0.08)
	_check("smoke stays until insertion finishes", _antenna_state(AntennaMode.GPU))
	await create_timer(2.2, true).timeout
	_check("3/3 before routing", repair.done == 3 and not repair.points[2].faulty and repair.display.finished
		and paused and not repair.shell_panel.visible and not repair.is_repaired())
	_check("GPU seated: no smoke before routing", _antenna_state(AntennaMode.STEEL))


func _routing() -> void:
	await create_timer(repair.boot_time + 0.6, true).timeout
	var shell = repair.shell_panel.get_node("%Shell").shell
	var before := _total_xp()
	_check("routing shell stays paused with all hints", paused and repair.shell_panel.is_shell_open()
		and shell.sys.scenario == load("res://world/terminal/scenarios/network.tres") and shell.open_hints().size() == 3)
	_check("unreachable core blocks commit", "rejected" in shell.run("commit") and not repair.is_repaired())
	shell.run("ip route replace 10.0.2.0/24 via 10.0.0.1")
	_check("route and commit repair Network", "verified" in shell.run("commit") and repair.is_repaired())
	await create_timer(repair.shell_panel.complete_time + 0.2, true).timeout
	await create_timer(root.get_node("Progression").region_xp_delay + 0.2, true, false, true).timeout
	_check("separate region reward", not paused and _total_xp() == before + 100)
