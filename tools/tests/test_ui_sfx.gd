extends SceneTree
## Headless test for the teaching chapters' interface sounds (12.18): every UiSfx role has a
## generated sound in audio/sfx/ui/gen/, play() reaches the Sfx autoload, and switching to the
## kenney set falls back to gen for any role the kenney folder does not have yet.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_ui_sfx.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## UiSfx touches the Sfx autoload, so it is loaded at run time and kept untyped (like test_sfx.gd).

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _run() -> void:
	var sfx = root.get_node(^"Sfx")
	var ui = load("res://audio/ui_sfx.gd")
	var heard: Array = []
	sfx.played.connect(func(sound: StringName, _at: Variant) -> void: heard.append(sound))

	ui.use_set(&"gen")
	for role in ui.ROLES:
		var name: StringName = ui.sound_name(role)
		_check("%s has a generated sound" % role, sfx.variants(name).size() > 0)
	_check("key has 3 variants", sfx.variants(&"ui/gen/key").size() == 3)
	_check("toggle has 2 variants", sfx.variants(&"ui/gen/toggle").size() == 2)
	_check("play() goes through Sfx", ui.play(&"ok") and heard.has(&"ui/gen/ok"))

	ui.use_set(&"kenney")
	for role in ui.ROLES:
		var name: StringName = ui.sound_name(role)
		var has_kenney: bool = not sfx.variants(StringName("ui/kenney/" + role)).is_empty()
		var expected := StringName("ui/%s/%s" % [&"kenney" if has_kenney else &"gen", role])
		_check("kenney set: %s -> %s" % [role, expected], name == expected)
	ui.use_set(ui.DEFAULT_SET)

	print("FAILED %d" % failures if failures > 0 else "ALL PASS")
	quit(1 if failures > 0 else 0)
