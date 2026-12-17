extends SceneTree
## Headless test for the dialogue system (6.1) in the dialogue test scene (real map, player,
## camera, HUD, ASCII pass; a Resident with three branches and a Readme sign).
## Checks: branch choice from the repair flags and level (first usable branch, fallback last);
## E opens the panel on canvas layer 17 with "> RESIDENT.exe [1/3]", hides "[E] Talk" and
## sends dialogue_started once; the line types out; E finishes it, then goes on, and closes on
## the last line without starting the talk again; dialogue_finished once, the prompt returns;
## toggle_ascii during a talk switches the ASCII pass and leaves the panel as it was; a line's
## own speaker shows (KERNEL.exe); one talk at a time; walking past leave_radius, the player
## dying and the NPC being freed all end the talk with one dialogue_finished; no engine or
## script error.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_dialogue.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const SCENE_PATH := "res://npcs/dialogue/dialogue_test.tscn"
## Scripts that read Events / autoloads are loaded at run time, never preloaded (architecture.md).
const TALKER_PATH := "res://npcs/dialogue/dialogue_talker.gd"
const CONDITION_PATH := "res://npcs/dialogue/dialogue_condition.gd"
const BRANCH_PATH := "res://npcs/dialogue/dialogue_branch.gd"
const DIALOGUE_PATH := "res://npcs/dialogue/dialogue.gd"
## Every _check below; fewer means a script error skipped some.
const EXPECTED_CHECKS := 50
## Physics frames for area overlaps to catch up after a teleport.
const SETTLE_FRAMES := 4


## Counts every error the engine reports while the test runs (warnings are not counted).
class ErrorCounter:
	extends Logger
	var errors: int = 0
	var _mutex := Mutex.new()

	func _log_error(_function: String, _file: String, _line: int, _code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		_mutex.lock()
		errors += 1
		_mutex.unlock()
		print("  engine error: ", rationale)


var failures := 0
var checks := 0
var counter := ErrorCounter.new()
var talker_script: GDScript
var events: Node
var region_state: Node
var progression: Node
var scene: Node3D
var player: Node3D
var ascii: Node3D
var resident: Node  # DialogueTalker
var sign_talker: Node
## "start <id>" / "end <id>" in the order Events sent them.
var said: Array[String] = []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	OS.add_logger(counter)
	talker_script = load(TALKER_PATH)
	events = root.get_node(^"Events")
	region_state = root.get_node(^"RegionState")
	progression = root.get_node(^"Progression")
	events.dialogue_started.connect(func(id: StringName) -> void: said.append("start " + id))
	events.dialogue_finished.connect(func(id: StringName) -> void: said.append("end " + id))
	await _load_scene()
	_check("scene has two talkers", resident != null and sign_talker != null)
	_check("no panel before the first talk", resident.get_panel() == null)

	_test_branches()
	await _test_talk_through()
	await _test_ascii_toggle()
	await _test_line_speaker()
	await _test_one_at_a_time()
	await _test_leave()
	await _test_player_died()
	await _test_free_mid_talk()

	_check("no engine or script errors (got %d)" % counter.errors, counter.errors == 0)
	OS.remove_logger(counter)
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _test_branches() -> void:
	print("-- branch choice from the run's state")
	var data: Resource = resident.dialogue
	_check("nothing repaired: fallback branch (3 lines)", data.pick_lines().size() == 3
			and data.pick_branch() == data.branches[2])
	events.region_repaired.emit(&"memory")
	_check("memory repaired: memory branch (2 lines)", data.pick_branch() == data.branches[1])
	events.region_repaired.emit(&"network")
	events.region_repaired.emit(&"storage")
	_check("all repaired: first branch wins", data.pick_branch() == data.branches[0])
	region_state.reset()
	_check("reset: fallback again", data.pick_branch() == data.branches[2])

	var condition: Resource = (load(CONDITION_PATH) as GDScript).new()
	_check("empty condition holds", condition.is_met())
	condition.not_repaired = [&"memory"] as Array[StringName]
	_check("not_repaired holds before the repair", condition.is_met())
	events.region_repaired.emit(&"memory")
	_check("not_repaired fails after it", not condition.is_met())
	region_state.reset()
	condition.not_repaired = [] as Array[StringName]
	condition.min_level = progression.level + 1
	_check("min_level above the player's level fails", not condition.is_met())
	condition.min_level = 1
	_check("min_level 1 holds", condition.is_met())

	var gated: Resource = (load(BRANCH_PATH) as GDScript).new()
	gated.condition = (load(CONDITION_PATH) as GDScript).new()
	gated.condition.all_regions = true
	var only: Resource = (load(DIALOGUE_PATH) as GDScript).new()
	only.branches.append(gated)
	_check("no usable branch: no lines", only.pick_branch() == null and only.pick_lines().is_empty())


func _test_talk_through() -> void:
	print("-- talk to the Resident from the first line to the last")
	said.clear()
	await _put_player(resident, Vector3(0, 0, 1.0))
	_check("[E] Talk shown in reach", _prompt_shown(resident))
	await _press(&"interact")
	var panel: Node = resident.get_panel()
	_check("talking after E", resident.is_talking() and talker_script.active() == resident)
	_check("panel open on canvas layer 17", panel != null and panel.is_open() and panel.layer == 17)
	_check("header > RESIDENT.exe [1/3]", _label(panel, "Header") == "> RESIDENT.exe"
			and _label(panel, "Counter") == "[1/3]")
	_check("dialogue_started(test_resident) once", said == ["start test_resident"])
	_check("[E] Talk hidden while talking", not _prompt_shown(resident))
	_check("first line is typing", panel.is_typing())
	await create_timer(0.3).timeout
	var shown: int = _body(panel).visible_characters
	_check("typewriter shows part of the line (%d chars)" % shown,
			shown > 0 and shown < _body(panel).get_total_character_count())
	await _press(&"interact")
	_check("E finishes the line", not panel.is_typing() and panel.current_index() == 0)
	_check("hint [E] next", _label(panel, "Hint") == "[E] next")
	await _press(&"interact")
	_check("E goes to line 2", panel.current_index() == 1 and _label(panel, "Counter") == "[2/3]")
	await _press(&"interact")
	await _press(&"interact")
	_check("line 3 of 3", panel.current_index() == 2)
	await _press(&"interact")
	_check("last line: hint [E] close", _label(panel, "Hint") == "[E] close")
	await _press(&"interact")
	_check("E on the last line closes", not panel.is_open() and not resident.is_talking())
	_check("dialogue_finished once, talk not started again",
			said == ["start test_resident", "end test_resident"])
	await _frames(SETTLE_FRAMES)
	_check("[E] Talk back after the talk", _prompt_shown(resident))


func _test_ascii_toggle() -> void:
	print("-- F2 (toggle_ascii) during a talk")
	await _press(&"interact")
	var panel: Node = resident.get_panel()
	await _press(&"interact")  # finish typing
	var index: int = panel.current_index()
	var text: String = panel.shown_text()
	var was: bool = ascii.visible
	await _press(&"toggle_ascii")
	_check("toggle_ascii reaches AsciiPost while talking", ascii.visible != was)
	_check("panel still open, same line and text", panel.is_open() and panel.current_index() == index
			and panel.shown_text() == text)
	_check("panel layer unchanged", panel.layer == 17)
	await _press(&"toggle_ascii")
	_check("toggled back", ascii.visible == was and panel.is_open())
	resident.stop()
	_check("stop() closes", not panel.is_open() and not resident.is_talking())


func _test_line_speaker() -> void:
	print("-- memory repaired: other branch, a line with its own speaker")
	events.region_repaired.emit(&"memory")
	await _press(&"interact")
	var panel: Node = resident.get_panel()
	_check("memory branch: [1/2]", _label(panel, "Counter") == "[1/2]"
			and _label(panel, "Header") == "> RESIDENT.exe")
	await _press(&"interact")
	await _press(&"interact")
	_check("line 2 speaker is KERNEL.exe", _label(panel, "Header") == "> KERNEL.exe")
	resident.stop()
	region_state.reset()


func _test_one_at_a_time() -> void:
	print("-- only one talk at a time")
	await _press(&"interact")
	_check("Readme refuses while the Resident talks", not sign_talker.start(player))
	_check("Readme panel never opened", sign_talker.get_panel() == null)
	resident.stop()
	_check("Readme starts once the Resident is done", sign_talker.start(player))
	_check("Readme header > README.exe [1/1]", _label(sign_talker.get_panel(), "Header") == "> README.exe"
			and _label(sign_talker.get_panel(), "Counter") == "[1/1]")
	sign_talker.stop()


func _test_leave() -> void:
	print("-- walk away mid-talk")
	await _put_player(resident, Vector3(0, 0, 1.0))
	said.clear()
	await _press(&"interact")
	_check("talking again", resident.is_talking())
	await _put_player(resident, Vector3(0, 0, resident.leave_radius + 2.0))
	await create_timer(resident.check_interval * 2.0 + 0.1).timeout
	_check("past leave_radius: talk ended", not resident.is_talking() and not resident.get_panel().is_open())
	_check("left: started and finished once each", said == ["start test_resident", "end test_resident"])


func _test_player_died() -> void:
	print("-- player dies mid-talk")
	await _put_player(resident, Vector3(0, 0, 1.0))
	said.clear()
	await _press(&"interact")
	_check("talking before the death", resident.is_talking())
	events.player_died.emit()
	_check("player_died ends the talk", not resident.is_talking() and not resident.get_panel().is_open())
	_check("died: finished once", said == ["start test_resident", "end test_resident"])


func _test_free_mid_talk() -> void:
	print("-- NPC freed mid-talk")
	said.clear()
	_check("Readme talks", sign_talker.start(player))
	sign_talker.get_parent().free()
	_check("freed: finished once", said == ["start test_sign", "end test_sign"])
	_check("freed: no talk open", talker_script.active() == null)
	_check("Resident can talk after that", resident.start(player))
	resident.stop()


# --- helpers ---------------------------------------------------------------

func _load_scene() -> void:
	scene = (load(SCENE_PATH) as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	player = scene.get_node(^"Player")
	ascii = scene.get_node(^"AsciiPost")
	resident = scene.get_node(^"Npcs/Resident/Talker")
	sign_talker = scene.get_node(^"Npcs/Sign/Talker")
	await _frames(10)


## Puts the player next to a talker's NPC (offset from its origin, on the floor).
func _put_player(talker: Node, offset: Vector3) -> void:
	var at: Vector3 = (talker.get_parent() as Node3D).global_position + offset
	at.y = player.global_position.y
	player.global_position = at
	player.velocity = Vector3.ZERO
	await _frames(SETTLE_FRAMES)


func _press(action: StringName) -> void:
	var down := InputEventAction.new()
	down.action = action
	down.pressed = true
	root.push_input(down)
	var up := InputEventAction.new()
	up.action = action
	root.push_input(up)
	await _frames(1)


func _prompt_shown(talker: Node) -> bool:
	var area: Area3D = talker.interactable
	return area.prompt != null and area.prompt.is_shown()


func _label(panel: Node, node_name: String) -> String:
	return (panel.get_node("%" + node_name) as Label).text


func _body(panel: Node) -> Label:
	return panel.get_node(^"%Body") as Label


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(label: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1
