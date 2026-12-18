extends SceneTree
## Headless test for the Tab screen (7.5) in its test scene (real map, player, HUD, ASCII pass).
## Checks: Progression makes one screen on canvas layer 19 (above the ASCII frame), hidden;
## Tab does nothing with no player; Tab opens it and pauses the tree, Tab closes it; Esc closes
## it without the pause menu's phase; it does not open while PAUSED, over another screen that
## paused the tree, in MENU or with the player dead; a phase change hides it. Points: none to
## place says "no points left"; a placed point shows (+1) and "unsaved" but changes nothing
## until Apply; it can be taken back; Apply spends it through Progression for good (max HP of
## the real player goes up); closing without Apply drops the draft and the next opening says so;
## the same with the keys (move_back / move_right / ui_accept). Level and XP text follow
## add_xp while open. Skills: one line per skill, region skills locked until the region is repaired, total
## cooldown, a skill with no region shows its level. No engine or script error.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_progression_screen.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const SCENE_PATH := "res://progression/screen/progression_screen_test.tscn"
## Scripts that read Events / autoloads are loaded at run time, never preloaded (architecture.md).
const SKILL_LIST_PATH := "res://progression/screen/skill_list.gd"
const SKILL_DATA_PATH := "res://progression/skill_data.gd"
## Every _check below; fewer means a script error skipped some.
const EXPECTED_CHECKS := 44
## StatBlock.Stat values (the enum is not reachable from here without preloading).
const INTEGRITY := 0
const POWER := 1
const CLOCK := 2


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
var progression: Node
var game_state: Node
var events: Node
var screen: CanvasLayer
var scene: Node3D
var player: Node3D


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	OS.add_logger(counter)
	progression = root.get_node(^"Progression")
	game_state = root.get_node(^"GameState")
	events = root.get_node(^"Events")
	await _test_setup()
	await _load_scene()
	await _test_open_close()
	await _test_blocked()
	await _test_points()
	await _test_discard()
	await _test_keys()
	await _test_skills()
	await _test_phase_change()
	await _test_dead()

	_check("no engine or script errors (got %d)" % counter.errors, counter.errors == 0)
	OS.remove_logger(counter)
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _test_setup() -> void:
	print("-- Progression makes the screen")
	var screens := progression.get_children().filter(func(n: Node) -> bool: return n is CanvasLayer)
	_check("exactly one screen under Progression", screens.size() == 1)
	screen = screens[0] if not screens.is_empty() else null
	_check("canvas layer 19, above the ASCII layer (10)", screen.layer == 19 and screen.layer > 10)
	_check("hidden at start", not screen.visible)
	await _press(&"open_progression")
	_check("Tab does nothing with no player", not screen.visible and not paused)


func _test_open_close() -> void:
	print("-- Tab and Esc")
	var opened: Array[int] = [0]
	screen.opened.connect(func() -> void: opened[0] += 1)
	await _press(&"open_progression")
	_check("Tab opens it and pauses the game", screen.visible and paused and opened[0] == 1)
	await _press(&"open_progression")
	_check("Tab again closes it and the game runs", not screen.visible and not paused)
	await _press(&"open_progression")
	await _press(&"pause")
	_check("Esc closes it, the game runs and stays PLAYING",
		not screen.visible and not paused and _phase() == "PLAYING")


func _test_blocked() -> void:
	print("-- when it must not open")
	await _press(&"pause")
	await _press(&"open_progression")
	_check("not while PAUSED (Esc menu)", _phase() == "PAUSED" and not screen.visible)
	await _press(&"pause")
	_check("Esc still unpauses after that", _phase() == "PLAYING" and not paused)
	paused = true  # another screen (inventory, map) paused the game
	await _press(&"open_progression")
	_check("not over another screen that paused the game", not screen.visible)
	paused = false
	game_state.change_state(game_state.Phase.MENU)
	await _press(&"open_progression")
	_check("not in MENU", not screen.visible)
	game_state.change_state(game_state.Phase.PLAYING)


func _test_points() -> void:
	print("-- placing and applying points")
	screen.open()
	_check("no points: placing is refused with 'no points left'",
		not screen.add_point(INTEGRITY) and _warning() == "no points left")
	progression.add_xp(50)
	await _frames(1)
	_check("level and points follow add_xp while open (LV 2, POINTS 1)",
		_text("Level") == "LV 2" and _text("Points") == "POINTS 1")
	_check("XP line shows the new level's need (0/75)", _text("Xp").ends_with(" 0/75"))
	var hp_before: int = player.health.max_hp
	var stats: Resource = progression.stats
	_check("placing a point works", screen.add_point(INTEGRITY))
	_check("placed point shows (+1), POINTS 0 and an unsaved warning",
		_row_points(0).ends_with("(+1)") and _text("Points") == "POINTS 0" and _warning().begins_with("unsaved"))
	_check("nothing is spent before Apply", progression.unspent_points == 1 and stats.integrity == 0)
	_check("a second point is refused (only one)", not screen.add_point(POWER))
	_check("the placed point can be taken back", screen.remove_point(INTEGRITY) and _text("Points") == "POINTS 1")
	screen.add_point(INTEGRITY)
	var applied: Array[int] = [-1]
	screen.applied.connect(func(n: int) -> void: applied[0] = n, CONNECT_ONE_SHOT)
	_check("Apply spends it", screen.apply() == 1 and applied[0] == 1)
	_check("after Apply: no points left, Integrity +1, warning gone",
		progression.unspent_points == 0 and stats.integrity == 1 and not _warning_shown())
	_check("an applied point cannot be taken back", not screen.remove_point(INTEGRITY) and stats.integrity == 1)
	screen.close()
	await _frames(2)
	_check("the real player's max HP went up by 10", player.health.max_hp == hp_before + 10)


func _test_discard() -> void:
	print("-- closing without Apply")
	progression.add_xp(75)
	screen.open()
	screen.add_point(CLOCK)
	screen.close()
	_check("closing drops the draft: point kept, Clock unchanged",
		progression.unspent_points == 1 and progression.stats.clock == 0)
	screen.open()
	_check("the next opening says it was not applied",
		_warning().begins_with("unsaved") and _warning().contains("not applied") and _text("Points") == "POINTS 1")
	screen.add_point(CLOCK)
	_check("placing a new point replaces that message", _warning().contains("placed"))
	screen.remove_point(CLOCK)
	screen.close()  # nothing placed now, so nothing is reported next time
	screen.open()
	_check("the message is gone on the next opening", not _warning_shown())
	screen.close()


func _test_keys() -> void:
	print("-- the same with keys")
	await _press(&"open_progression")
	_check("cursor starts on INTEGRITY", _row_cursor(0) == ">")
	await _press(&"move_back")
	_check("move_back moves the cursor to POWER", _row_cursor(1) == ">" and _row_cursor(0) == " ")
	await _press(&"move_right")
	_check("move_right places a point on POWER", _row_points(1).ends_with("(+1)"))
	await _press(&"move_left")
	_check("move_left takes it back", not _row_points(1).ends_with("(+1)"))
	await _press(&"move_right")
	await _press(&"ui_accept")
	_check("ui_accept applies it (Power +1)", progression.stats.power == 1 and progression.unspent_points == 0)
	await _press(&"move_forward")
	await _press(&"move_forward")
	_check("move_forward wraps around to CLOCK", _row_cursor(2) == ">")
	await _press(&"open_progression")
	_check("Tab closes it again", not screen.visible and not paused)


func _test_skills() -> void:
	print("-- skill list")
	screen.open()
	var lines := _skill_lines()
	_check("one line per skill", lines.size() == progression.skills.size() and lines.size() >= 3)
	var region_locked := true
	for i in lines.size():
		if progression.skills[i].unlock_region != &"" and not lines[i].contains("LOCKED: repair"):
			region_locked = false
	_check("all region skills locked before any repair", region_locked)
	_check("first line: key, name and total cooldown",
		lines[0].contains("Cache Dash") and lines[0].contains("cooldown 4s") and lines[0].begins_with("[1]"))
	screen.close()
	events.region_repaired.emit(&"memory")
	await _frames(2)
	screen.open()
	lines = _skill_lines()
	_check("Memory repaired: Cache Dash ready, Ping still locked",
		lines[0].ends_with("ready") and lines[1].contains("LOCKED: repair NETWORK"))
	screen.close()
	var skill: Resource = (load(SKILL_DATA_PATH) as GDScript).new()
	skill.display_name = "Test"
	skill.cooldown = 2.5
	skill.required_level = 3
	var line: String = (load(SKILL_LIST_PATH) as GDScript).line_text(skill, 3, false)
	_check("a skill with no region shows its level (%s)" % line,
		line.contains("LOCKED: level 3") and line.contains("cooldown 2.5s"))


func _test_phase_change() -> void:
	print("-- phase change")
	screen.open()
	screen.add_point(POWER)  # no point free: refused, draft stays empty
	game_state.change_state(game_state.Phase.VICTORY)
	_check("a new phase hides it", not screen.visible)
	game_state.change_state(game_state.Phase.PLAYING)
	_check("the game runs again in PLAYING", not paused)


func _test_dead() -> void:
	print("-- dead player")
	player.health.kill()
	await _frames(2)
	await _press(&"open_progression")
	_check("does not open while the player is dead", not screen.visible and not paused)


func _load_scene() -> void:
	scene = (load(SCENE_PATH) as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	player = scene.get_node(^"Player")
	await _frames(10)
	_check("test scene loaded with the player", player != null and player.is_inside_tree())


func _phase() -> String:
	return game_state.Phase.keys()[game_state.current]


func _text(node_name: String) -> String:
	return (screen.get_node("%" + node_name) as Label).text


func _warning() -> String:
	return _text("Warning")


func _warning_shown() -> bool:
	return (screen.get_node(^"%Warning") as Label).visible


func _row(index: int) -> Node:
	return screen.get_node("%" + ["IntegrityRow", "PowerRow", "ClockRow"][index])


func _row_points(index: int) -> String:
	return (_row(index).get_node(^"%Points") as Label).text


func _row_cursor(index: int) -> String:
	return (_row(index).get_node(^"%Cursor") as Label).text


func _skill_lines() -> Array[String]:
	var out: Array[String] = []
	for label in screen.get_node(^"%Skills").get_children():
		out.append((label as Label).text)
	return out


func _press(action: StringName) -> void:
	var down := InputEventAction.new()
	down.action = action
	down.pressed = true
	root.push_input(down)
	var up := InputEventAction.new()
	up.action = action
	root.push_input(up)
	await _frames(1)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _check(label: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1
