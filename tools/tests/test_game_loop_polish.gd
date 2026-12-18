extends SceneTree
## Headless test for the 18 Dec 2026 game-loop decisions (x, all "a"):
## settings saved (volume + fullscreen), gamepad column on the controls screen,
## checkpoints heal on every touch, run stats (play time, deaths) on the victory
## screen, and the empty "learned" block that 12.17 fills later.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_game_loop_polish.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Scripts that name autoloads are loaded at run time and kept untyped.

const TEMP_SETTINGS := "user://test_settings.cfg"

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	await _frames(2)
	await _settings()
	_controls()
	await _checkpoint_heal()
	await _run_stats()
	await _victory_screen()
	print("DONE: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)


func _settings() -> void:
	var settings = root.get_node(^"Settings")
	var real_path: String = settings.path
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_SETTINGS))
	settings.path = TEMP_SETTINGS
	settings.load_settings()
	var music := AudioServer.get_bus_index(&"Music")
	var music_db_before := AudioServer.get_bus_volume_db(music)
	settings.set_volume(&"Music", 0.5)
	_check("music volume applied at once", is_equal_approx(AudioServer.get_bus_volume_db(music), linear_to_db(0.5)))
	_check("slider value reads back", is_equal_approx(settings.get_volume(&"Music"), 0.5))
	settings.set_volume(&"Master", 0.0)
	_check("volume 0 mutes the bus", AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Master")))
	settings.set_fullscreen(true)
	_check("fullscreen choice remembered", settings.is_fullscreen())
	_check("settings file written", FileAccess.file_exists(TEMP_SETTINGS))

	# Undo on the buses, then load from disk: the saved values come back.
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Master"), false)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"Master"), 0.0)
	AudioServer.set_bus_volume_db(music, music_db_before)
	settings.load_settings()
	_check("saved music volume restored on load", is_equal_approx(AudioServer.get_bus_volume_db(music), linear_to_db(0.5)))
	_check("saved mute restored on load", AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Master")))
	_check("saved fullscreen restored on load", settings.saved_value("video", "fullscreen") == true)

	# The menu widgets go through Settings.
	var slider = load("res://ui/menus/volume_slider.gd").new()
	slider.bus_name = &"Music"
	root.add_child(slider)
	await _frames(1)
	_check("volume slider starts at the saved value", is_equal_approx(slider.value, 0.5))
	slider.value = 0.25
	_check("moving the slider saves", is_equal_approx(float(settings.saved_value("audio", "Music")), 0.25))
	slider.queue_free()
	var toggle = load("res://ui/menus/fullscreen_toggle.gd").new()
	root.add_child(toggle)
	await _frames(1)
	_check("fullscreen toggle starts pressed", toggle.button_pressed)
	toggle.button_pressed = false
	_check("toggling off saves", settings.saved_value("video", "fullscreen") == false)
	toggle.queue_free()

	# Back to a clean state so other tests see the bus layout's defaults.
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Master"), false)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"Master"), 0.0)
	AudioServer.set_bus_volume_db(music, music_db_before)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_SETTINGS))
	settings.path = real_path
	settings.load_settings()

	var main_menu := (load("res://ui/menus/main_menu.tscn") as PackedScene).instantiate()
	_check("main menu has a fullscreen toggle", main_menu.find_child("Fullscreen", true, false) is CheckButton)
	main_menu.free()
	var pause_menu := (load("res://ui/menus/pause_menu.tscn") as PackedScene).instantiate()
	_check("pause menu has a fullscreen toggle", pause_menu.find_child("Fullscreen", true, false) is CheckButton)
	pause_menu.free()


func _controls() -> void:
	var controls = load("res://ui/menus/controls_list.gd")
	_check("jump on the pad is A", controls.pad_keys(&"jump") == "A")
	_check("dodge on the pad is B", controls.pad_keys(&"dodge") == "B")
	_check("pause on the pad is Start", controls.pad_keys(&"pause") == "Start")
	_check("keyboard-only action shows a dash", controls.pad_keys(&"skill_5") == "-")
	_check("prompts still get keyboard keys only", controls.action_keys(&"jump") == "Space")
	var list = controls.new()
	list.refresh()
	var skills_line := ""
	for line in list.text.split("\n"):
		if line.begins_with("skills ") and not line.begins_with("skills /"):
			skills_line = line
	_check("skills row lists the d-pad (%s)" % skills_line, skills_line.contains("D-pad"))
	_check("progression screen key listed", list.text.contains("skills / stats"))
	list.free()


func _checkpoint_heal() -> void:
	var player_scene := load("res://player/player.tscn") as PackedScene
	var player := player_scene.instantiate() as Node3D
	root.add_child(player)
	var checkpoint := (load("res://world/interactables/checkpoint/checkpoint.tscn") as PackedScene).instantiate()
	root.add_child(checkpoint)
	await _frames(2)
	_check("checkpoints heal by default", checkpoint.heal_on_touch)
	var health = player.get_node(^"HealthComponent")
	health.invulnerable_time = 0.0
	health.take_damage(40)
	checkpoint._on_body_entered(player)
	_check("first touch fills HP", health.current_hp == health.max_hp)
	_check("first touch activates", checkpoint.is_active)
	health.take_damage(25)
	checkpoint._on_body_entered(player)
	_check("touching an active checkpoint heals again", health.current_hp == health.max_hp)
	checkpoint.queue_free()
	player.queue_free()
	await _frames(2)


func _run_stats() -> void:
	var game_state = root.get_node(^"GameState")
	game_state.reset_run_stats()
	game_state.change_state(game_state.Phase.PLAYING)
	var events = root.get_node(^"Events")
	events.player_died.emit()
	events.player_died.emit()
	_check("deaths counted", game_state.deaths == 2)
	var before: float = game_state.play_seconds
	await _frames(5)
	_check("play time runs while playing", game_state.play_seconds > before)
	game_state.change_state(game_state.Phase.PAUSED)
	before = game_state.play_seconds
	await _frames(5)
	_check("play time stops while paused", is_equal_approx(game_state.play_seconds, before))
	game_state.change_state(game_state.Phase.PLAYING)
	game_state.reset_run_stats()
	_check("new run zeroes the stats", game_state.deaths == 0 and game_state.play_seconds == 0.0)
	_check("duration format m:ss", game_state.format_duration(725.4) == "12:05")
	_check("duration format h:mm:ss", game_state.format_duration(3725.0) == "1:02:05")
	# Let the two respawn timers from the deaths above run out harmlessly.
	game_state.clear_respawn_point()


func _victory_screen() -> void:
	var game_state = root.get_node(^"GameState")
	var screen := (load("res://ui/menus/victory_screen.tscn") as PackedScene).instantiate()
	root.add_child(screen)
	await _frames(1)
	game_state.play_seconds = 754.0
	game_state.deaths = 3
	game_state.change_state(game_state.Phase.VICTORY)
	await _frames(1)
	var stats: Label = screen.get_node("%Stats")
	_check("victory shows play time and deaths (%s)" % stats.text.replace("\n", " | "),
			stats.text.contains("12:34") and stats.text.contains("3"))
	_check("learned block hidden until filled", not screen.get_node("%Learned").visible)
	screen.set_learned(PackedStringArray(["half adder: XOR + AND"]))
	_check("learned block shows its lines", screen.get_node("%Learned").visible and screen.get_node("%Lines").text.contains("XOR"))
	screen.set_learned(PackedStringArray())
	_check("empty list hides it again", not screen.get_node("%Learned").visible)
	game_state.change_state(game_state.Phase.PLAYING)
	paused = false
	screen.queue_free()
	await _frames(1)
