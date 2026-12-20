extends SceneTree
## Needs --fixed-fps 60 for deterministic hold, drain and panel timing, so it runs itself
## again with it (x 19 Dec 2026, same as test_boss_difficulty); a plain run works too:
##   "$GODOT" --headless --path . --script tools/tests/test_network_pc_case.gd
## Since 12.7 (C1) the third cable only boots the PC: the region is repaired by the shell's
## commit, and the GPU point reopens as "[E] Open terminal".

const SELF := "res://tools/tests/test_network_pc_case.gd"
const CHILD_ARG := "--fixed-fps-child"

const POINTS := ["Power", "Data", "GPU"]
const TITLES := ["POWER SUPPLY", "DISK INTERFACE", "GRAPHICS CARD"]
const SUCCESS := ["POWER CONNECTED", "DATA LINK OK", "GPU ONLINE"]
const EXPECTED := 12 + 3 * 8 + 4 * 3
var checks := 0
var failures := 0
var events: Node
var repair: Node
var display: Control
var actor: Node3D
var sent: Array[StringName] = []


func _init() -> void:
	if CHILD_ARG not in OS.get_cmdline_user_args():
		_run_child.call_deferred()
	else:
		_run.call_deferred()


## Runs this test again with --fixed-fps 60 and passes its output and exit code on.
func _run_child() -> void:
	var output: Array = []
	var args := ["--headless", "--fixed-fps", "60", "--path",
		ProjectSettings.globalize_path("res://"), "--script", SELF, "--", CHILD_ARG]
	var code := OS.execute(OS.get_executable_path(), args, output, true)
	for chunk: String in output:
		for line in chunk.split("\n"):
			if line.begins_with("PASS") or line.begins_with("FAIL") or line.contains("passed") \
					or line.contains("SCRIPT ERROR"):
				print(line)
	quit(code)


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS " if ok else "FAIL ") + label)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _press(i: int) -> void:
	Input.action_press(&"interact")
	repair.areas[i].interact(actor)


## Check every vent at each stage, including those still awaiting repair.
func _check_overlays(seated: int) -> void:
	for i in POINTS.size():
		var point: Node = repair.points[i]
		var effect: Node2D = point.overlay
		var expected := i >= seated
		_check("%d/3 %s overlay visible = %s" % [seated, POINTS[i], expected],
			effect.kind == i and effect.is_visible_in_tree() == expected
			and (not expected or (effect.scale.x > 0 and root.get_visible_rect().has_point(effect.position))))


func _run() -> void:
	events = root.get_node("Events")
	var network := (load("res://world/regions/network.tscn") as PackedScene).instantiate()
	root.add_child(network)
	current_scene = network
	var ascii := (load("res://rendering/ascii/ascii_post.tscn") as PackedScene).instantiate() as Node3D
	network.add_child(ascii)
	ascii.show()
	actor = Node3D.new()
	root.add_child(actor)
	var pc: Node3D = network.get_node("Interactions/NetworkPC")
	var camera := Camera3D.new()
	network.add_child(camera)
	camera.look_at_from_position(pc.global_position + Vector3(0, 8, 6),
		pc.global_position + Vector3.UP * 2.6)
	camera.make_current()
	repair = pc.get_node("Repair")
	display = repair.display
	events.region_repaired.connect(func(id: StringName) -> void: sent.append(id))
	await _frames(3)
	_check("tower placement", pc.position.is_equal_approx(Vector3(0, 3, -1)))
	_check("three independent points", repair.points.size() == 3 and repair.holds.size() == 3)
	_check_overlays(0)
	for i in [1, 2]:
		_press(i)
		await _frames(2)
		_check("blocked " + POINTS[i], not repair.holds[i].is_holding() and not display.visible)
		Input.action_release(&"interact")
	var expert = load("res://npcs/expert/network_expert.tscn").instantiate()
	root.add_child(expert)
	expert.restore(true, 0)
	for i in 3:
		if i == 1:
			# The dedicated quest test covers earning this command.
			expert.data_step = expert.DataStep.TERMINAL
		if i == 2:
			await _interruptions()
			expert.gpu_step = expert.GpuStep.TERMINAL
		await _connect_cable(i)
	await _frames(60)
	var routing: Node = repair.shell_panel.get_node(^"%Shell")
	_check("only the routing shell can finish after 3/3", repair.shell_panel.is_shell_open()
		and paused and sent.is_empty() and not repair.is_repaired())
	routing.shell.run("ip route replace 10.0.2.0/24 via 10.0.0.1")
	routing.shell.run("commit")
	repair.repair()
	_check("exactly one Network event even after retry", sent == [&"network"] and repair.is_repaired())
	print("%d/%d passed, expected %d" % [checks - failures, checks, EXPECTED])
	quit(0 if checks == EXPECTED and failures == 0 else 1)


func _interruptions() -> void:
	# Exercise the old timer's drain and cancellation in isolation. It cannot insert a plug.
	var timer: Node = repair.holds[2]
	timer.enabled = true
	_press(2)
	await _frames(171)
	var partial: float = timer.ratio
	Input.action_release(&"interact")
	await _frames(9)
	_check("release closes panel and drains gradually", not display.visible and not timer.is_holding()
		and is_equal_approx(timer.release_time, 0.3) and is_equal_approx(partial, 0.95)
		and is_equal_approx(timer.ratio, partial - 0.5))
	await _frames(9)
	_check("empty within 0.3 seconds", is_zero_approx(timer.ratio) and repair.done == 2)
	_press(2)
	await _frames(20)
	events.player_damaged.emit(70, 100)
	_check("damage interrupts and closes", not timer.is_holding() and not display.visible
		and repair.done == 2 and sent.is_empty())
	Input.action_release(&"interact")
	await _frames(20)
	_press(2)
	await _frames(8)
	events.player_died.emit()
	Input.action_release(&"interact")
	await _frames(20)
	_check("death cancels the GPU hold and preserves 2/3", repair.done == 2 and timer.enabled
		and not timer.is_holding() and not display.visible and sent.is_empty())
	timer.enabled = false


func _connect_cable(i: int) -> void:
	var point: Node = repair.points[i]
	var timer: Node = repair.holds[i]
	var label: String = POINTS[i] + " "
	_check(label + "order and duration", point.name == StringName(POINTS[i]) and point.kind == i
		and not timer.enabled and is_equal_approx(timer.hold_time, 3.0) and repair.done == i)
	_press(i)
	Input.action_release(&"interact")
	var screen: Node = repair.shell_panel.get_node(^"%Shell")
	screen.type_text(["ping gateway", "ip route", "cat /var/log/gpu.log"][i])
	screen.submit()
	await _frames(2)
	var constants: Dictionary = display.get_script().get_script_constant_map()
	_check(label + "dedicated panel", display.visible and display.index == i
		and display.automatic and paused and display.active_hold == null
		and constants["TITLES"][display.index] == TITLES[i] and not display.finished)
	await _frames(176)
	_check(label + "automatic before 3 s", paused and not timer.is_holding()
		and display.fill > 0.97 and not display.finished and sent.is_empty())
	await _frames(5)
	Input.action_release(&"interact")
	_check(label + "completion text", display.visible and display.finished
		and constants["SUCCESS"][display.index] == SUCCESS[i] and display.fill == 1.0)
	await _frames(32)
	_check_overlays(i + 1)
	_check(label + "fault cleared", not point.faulty and point.beacon.light_energy == 0.0
		and not point.fault_sign.visible and not point.indicator.emission_enabled
		and (point.particles == null or (not point.particles.emitting and not point.particles.visible)))
	# The cables never repair the region themselves now: the shell's commit does (12.7).
	_check(label + "event timing", repair.done == i + 1 and sent.is_empty())
	_check(label + "success stays on screen", display.visible and is_equal_approx(display.success_time, 1.0))
	await _frames(32)
	var last := i == POINTS.size() - 1
	_check(label + ("panel closed, point reopens as the terminal" if last
		else "panel closed and cable disabled"), not display.visible
		and (repair.areas[i].enabled == last)
		and (not last or repair.interactable.action_text == repair.shell_action_text))
	if i == 0:
		_press(2)
		await _frames(2)
		_check("GPU still blocked after power", not display.visible and not repair.holds[2].is_holding())
		Input.action_release(&"interact")
		_press(1)
		await _frames(8)
		events.player_died.emit()
		Input.action_release(&"interact")
		await _frames(20)
		_check("death preserves power and data lock", repair.done == 1 and not repair.points[0].faulty
			and not repair.areas[0].enabled and not repair.holds[1].enabled and not repair.holds[1].is_holding()
			and not display.visible and sent.is_empty())
