extends SceneTree
## Headless test for the HUD (8.2): the ASCII bar text, and that every HUD part
## changes only from Events signals (HP, hit flash, death screen, checkpoint
## message, XP bar shown on the first xp_changed).
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_hud.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Loaded at run time and kept untyped: the HUD names Events, which does not exist
## yet when this script is compiled.

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _wait_real(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame


func _run() -> void:
	var bar_script = load("res://ui/hud/ascii_bar.gd")
	_check("full bar", bar_script.bar_text(100, 100, 10) == "[##########]")
	_check("empty bar", bar_script.bar_text(0, 100, 10) == "[..........]")
	_check("half bar", bar_script.bar_text(50, 100, 10) == "[#####.....]")
	_check("1 HP still shows one cell", bar_script.bar_text(1, 100, 10) == "[#.........]")
	_check("99 HP is not a full bar", bar_script.bar_text(99, 100, 10) == "[#########.]")
	_check("over max is clamped", bar_script.bar_text(150, 100, 4) == "[####]")

	var events := root.get_node(^"Events")
	var hud = load("res://ui/hud/hud.tscn").instantiate()
	root.add_child(hud)
	await process_frame
	var health = hud.get_node("%Health")
	var xp = hud.get_node("%Xp")
	var toast = hud.get_node("%Toast")
	var death = hud.get_node("%DeathScreen")

	_check("death screen hidden at start", not death.visible)
	_check("XP bar hidden until progression talks", not xp.visible)
	_check("no message at start", not toast.visible)

	events.player_health_changed.emit(56, 100)
	_check("HP text follows the signal (%s)" % health.text, health.text.ends_with(" 56/100") and health.text.begins_with("INTEGRITY ["))
	_check("normal colour above low_ratio", health.get_theme_color(&"font_color") == health.colour)
	events.player_health_changed.emit(20, 100)
	_check("low colour under low_ratio", health.get_theme_color(&"font_color") == health.low_colour)
	events.player_damaged.emit(20, 100)
	_check("a hit flashes the bar", health.modulate.r > 1.0)

	events.player_died.emit()
	_check("death screen on player_died", death.visible)
	await _wait_real(0.8)
	_check("death screen faded in", death.modulate.a > 0.95)
	events.player_respawned.emit(Vector3.ZERO)
	await _wait_real(0.8)
	_check("death screen gone after the respawn", not death.visible)

	events.checkpoint_reached.emit(&"a", Transform3D.IDENTITY)
	_check("checkpoint message", toast.visible and "checkpoint" in toast.text)
	await _wait_real(hud.toast_seconds + 0.6)
	_check("message fades away", not toast.visible)

	events.xp_changed.emit(30, 120, 2)
	_check("XP bar appears with the level (%s)" % xp.text, xp.visible and xp.text.begins_with("LV2") and xp.text.ends_with(" 30/120"))

	print("DONE, failures: %d" % failures)
	quit(1 if failures > 0 else 0)
