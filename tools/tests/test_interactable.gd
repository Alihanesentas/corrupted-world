extends SceneTree
## Headless test for Interactable (3.6) and its prompt (6.5) in the interactable test scene
## (real map, player, camera; a terminal, a switch 2 m beside it, a one-shot pickup).
## Checks: nothing focused far away; in reach the prompt shows "[E] Use" on canvas layer 16
## and hides when the player walks off; interact emits interacted (again and again); with two
## in reach the closest is focused and only one prompt shows; enabled=false hides it and the
## key does nothing, true brings it back; one_shot works once; a takedown prompt takes the
## focus and gives it back; freeing the focused one moves the focus without errors; when the
## scene goes the static state is empty (focus, player, takedown flag) and a reloaded scene
## works again; no engine or script error.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_interactable.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const SCENE_PATH := "res://world/interactables/interactable_test.tscn"
## Interactable reads Events, so it is loaded at run time, never preloaded (architecture.md, GameTime).
const INTERACTABLE_PATH := "res://components/interactable.gd"
const TAKEDOWN_TARGET_PATH := "res://combat/takedown/takedown_target.gd"
## Every _check below; fewer means a script error skipped some.
const EXPECTED_CHECKS := 46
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
var interactable_script: GDScript
var events: Node
var scene: Node3D
var player: Node3D
var terminal: Area3D
var switch: Area3D
var pickup: Area3D
## Times each one emitted interacted, by node name of its parent.
var uses := {}
var last_actor: Node3D


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	OS.add_logger(counter)
	interactable_script = load(INTERACTABLE_PATH)
	events = root.get_node(^"Events")
	await _load_scene()
	_check("scene has three Interactables", terminal != null and switch != null and pickup != null)

	await _test_far()
	await _test_near_and_leave()
	await _test_use()
	await _test_closest()
	await _test_enabled()
	await _test_one_shot()
	await _test_takedown()
	await _test_free_focused()
	await _test_reset_with_focus()
	await _test_reset_with_takedown()

	_check("no engine or script errors (got %d)" % counter.errors, counter.errors == 0)
	OS.remove_logger(counter)
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _test_far() -> void:
	print("-- at the start: nothing in reach")
	_check("nothing focused", _focused() == null)
	_check("no prompt shown", not _shown(terminal) and not _shown(switch) and not _shown(pickup))


func _test_near_and_leave() -> void:
	print("-- walk up to the terminal, then away")
	await _put_player(terminal, Vector3(-0.8, 0, 0.8))
	_check("terminal focused", _focused() == terminal and terminal.is_focused())
	_check("terminal prompt shown", _shown(terminal))
	_check("prompt text is [E] Use (got '%s')" % _prompt(terminal).get_text(),
			_prompt(terminal).get_text() == "[E] Use")
	_check("prompt on canvas layer 16", _prompt(terminal).get_canvas_layer().layer == 16)
	_check("prompt is the Interactable's child", _prompt(terminal).get_parent() == terminal)
	await _put_player(terminal, Vector3(0, 0, 5))
	_check("walked off: nothing focused", _focused() == null)
	_check("walked off: prompt hidden", not _shown(terminal))


func _test_use() -> void:
	print("-- interact on the terminal")
	await _put_player(terminal, Vector3(-0.8, 0, 0.8))
	await _press()
	_check("interacted once, by the player", _uses(&"Terminal") == 1 and last_actor == player)
	await _press()
	_check("terminal can be used again", _uses(&"Terminal") == 2)
	_check("still focused after use", _focused() == terminal and _shown(terminal))


func _test_closest() -> void:
	print("-- terminal and switch both in reach")
	await _put_player(terminal, Vector3(0.6, 0, 0.5))
	_check("both in reach", int(_state().near) == 2)
	_check("closer terminal focused", _focused() == terminal)
	_check("only one prompt shown", _shown(terminal) and not _shown(switch))
	await _put_player(terminal, Vector3(1.4, 0, 0.5))
	_check("closer switch focused now", _focused() == switch)
	_check("prompt moved to the switch", _shown(switch) and not _shown(terminal))
	_check("switch prompt is [E] Pull", _prompt(switch).get_text() == "[E] Pull")


func _test_enabled() -> void:
	print("-- enabled off and on")
	await _put_player(switch, Vector3(0.8, 0, 0.5))
	_check("only the switch in reach and focused", int(_state().near) == 1 and _focused() == switch)
	switch.enabled = false
	_check("disabled: nothing focused", _focused() == null)
	_check("disabled: prompt hidden", not _shown(switch))
	await _press()
	_check("disabled: the key does nothing", _uses(&"Switch") == 0)
	_check("interact() refuses too", not switch.interact(player) and _uses(&"Switch") == 0)
	switch.enabled = true
	_check("enabled again: focused and shown", _focused() == switch and _shown(switch))


func _test_one_shot() -> void:
	print("-- one-shot pickup")
	await _put_player(pickup, Vector3(0.5, 0, 0.5))
	_check("pickup focused, [E] Take", _focused() == pickup and _prompt(pickup).get_text() == "[E] Take")
	await _press()
	_check("taken once", _uses(&"Pickup") == 1)
	_check("turned itself off, prompt hidden", not pickup.enabled and _focused() == null and not _shown(pickup))
	await _press()
	_check("second press does nothing", _uses(&"Pickup") == 1)


func _test_takedown() -> void:
	print("-- a takedown prompt wins the key")
	await _put_player(terminal, Vector3(-0.8, 0, 0.8))
	var before := _uses(&"Terminal")
	var target: Node3D = load(TAKEDOWN_TARGET_PATH).new()
	events.takedown_prompt.emit(target, 1.0)
	_check("takedown open: nothing focused", _focused() == null and bool(_state().takedown_open))
	_check("takedown open: prompt hidden", not _shown(terminal))
	await _press()
	_check("takedown open: terminal not used", _uses(&"Terminal") == before)
	events.takedown_prompt.emit(null, 0.0)
	_check("takedown closed: terminal focused and shown", _focused() == terminal and _shown(terminal))
	target.free()


func _test_free_focused() -> void:
	print("-- the focused one is freed")
	await _put_player(terminal, Vector3(0.6, 0, 0.5))
	_check("terminal focused with the switch in reach", _focused() == terminal and int(_state().near) == 2)
	# The world has Interactables of its own (repair terminals, 7.1): count relative to now.
	var before := int(_state().count)
	terminal.get_parent().queue_free()
	await _frames(SETTLE_FRAMES)
	_check("focus moved to the switch", _focused() == switch and _shown(switch))
	_check("freed one left the list", int(_state().near) == 1 and int(_state().count) == before - 1)


func _test_reset_with_focus() -> void:
	print("-- scene goes away with a focus")
	_check("before: focused, player known", _focused() == switch and _state().player == player)
	await _free_scene()
	var state: Dictionary = _state()
	_check("after: no Interactable counted", int(state.count) == 0 and int(state.near) == 0)
	_check("after: focus and player cleared", state.focused == null and state.player == null)
	await _load_scene()
	await _put_player(terminal, Vector3(-0.8, 0, 0.8))
	_check("reloaded: terminal focused and shown", _focused() == terminal and _shown(terminal))
	await _press()
	_check("reloaded: interact works", _uses(&"Terminal") == 1)


func _test_reset_with_takedown() -> void:
	print("-- scene goes away while a takedown prompt is up")
	var target: Node3D = load(TAKEDOWN_TARGET_PATH).new()
	events.takedown_prompt.emit(target, 1.0)
	var state: Dictionary = _state()
	_check("before: takedown flag set, terminal in reach", bool(state.takedown_open) and int(state.near) == 1)
	await _free_scene()
	state = _state()
	_check("after: takedown flag cleared", not bool(state.takedown_open))
	_check("after: everything empty", int(state.count) == 0 and int(state.near) == 0
			and state.focused == null and state.player == null)
	target.free()  # no one says null: the reset alone must clear the flag.
	await _load_scene()
	await _put_player(terminal, Vector3(-0.8, 0, 0.8))
	_check("reloaded: prompt shows without a takedown 'null'", _focused() == terminal and _shown(terminal))


# --- helpers ---------------------------------------------------------------

func _load_scene() -> void:
	scene = (load(SCENE_PATH) as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	player = scene.get_node(^"Player")
	terminal = scene.get_node(^"Items/Terminal/Interactable")
	switch = scene.get_node(^"Items/Switch/Interactable")
	pickup = scene.get_node(^"Items/Pickup/Interactable")
	uses = {}
	for item in [terminal, switch, pickup]:
		var key: StringName = item.get_parent().name
		item.interacted.connect(func(actor: Node3D) -> void:
			uses[key] = int(uses.get(key, 0)) + 1
			last_actor = actor)
	await _frames(10)


func _free_scene() -> void:
	scene.queue_free()
	await _frames(SETTLE_FRAMES)


## Puts the player next to an object (offset from its origin, on the floor) and lets the areas update.
func _put_player(item: Area3D, offset: Vector3) -> void:
	var at: Vector3 = (item.get_parent() as Node3D).global_position + offset
	at.y = player.global_position.y
	player.global_position = at
	player.velocity = Vector3.ZERO
	await _frames(SETTLE_FRAMES)


func _press() -> void:
	var down := InputEventAction.new()
	down.action = &"interact"
	down.pressed = true
	root.push_input(down)
	var up := InputEventAction.new()
	up.action = &"interact"
	root.push_input(up)
	await _frames(1)


func _focused() -> Object:
	return interactable_script.focused()


func _state() -> Dictionary:
	return interactable_script._debug_state()


func _prompt(item: Area3D) -> Node:
	return item.prompt


func _shown(item: Area3D) -> bool:
	return item.prompt != null and item.prompt.is_shown()


func _uses(key: StringName) -> int:
	return int(uses.get(key, 0))


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(label: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1
