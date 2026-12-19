extends SceneTree
## Headless test for the cinematics (x 19 Dec 2026, decisions all a): the intro runs 45-60 s
## and the outro 30-45 s, each with a shorter cut; the director takes the camera, freezes and
## hides the player, hides the HUD, types the log, and gives everything back at the end; a
## played cutscene is remembered and plays its short cut next time; skip() ends it at once;
## the boss's death plays the outro (phase INTRO) before VICTORY.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_cinematics.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const EXPECTED_CHECKS := 11

var failures := 0
var checks := 0
## Untyped: autoloads do not exist when this compiles.
var director
var player: Node3D
var hud: CanvasLayer
var game_camera: Camera3D


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var director_script = load("res://cinematics/cinematic_director.gd")
	director_script.forget_seen()
	var intro = load("res://cinematics/intro.tres")
	var outro = load("res://cinematics/outro.tres")
	_check("intro %.0f s (45-60), short cut %.0f s; outro %.0f s (30-45)"
		% [intro.length(), intro.length(true), outro.length()],
		intro.length() >= 45.0 and intro.length() <= 60.0 and intro.length(true) < 20.0
		and outro.length() >= 30.0 and outro.length() <= 45.0)
	var world := Node3D.new()
	root.add_child(world)
	game_camera = Camera3D.new()
	world.add_child(game_camera)
	game_camera.make_current()
	player = Node3D.new()
	world.add_child(player)
	hud = CanvasLayer.new()
	world.add_child(hud)
	director = director_script.new()
	director.player = player
	director.hud = hud
	world.add_child(director)
	await process_frame
	_check("off when headless unless asked", not director.wants(intro))
	director.run_headless = true

	var cut = _cutscene(&"test_cut", [[0.4, "hide", false], [0.4, "spawn", true]])
	var ended := []
	director.finished.connect(func(id, skipped) -> void: ended.append([id, skipped]))
	director.play(cut)
	await _frames(3)
	_check("playing: its own camera, player frozen and hidden, HUD hidden",
		director.is_playing and get_root().get_camera_3d() != game_camera
		and player.process_mode == Node.PROCESS_MODE_DISABLED and not player.visible
		and not hud.visible)
	await _seconds(0.3)
	_check("the log types the shot's lines", director._log_label.text.contains("line one"))
	await _until(func() -> bool: return not director.is_playing, 3.0)
	_check("ends: game camera back, player running and shown, HUD back",
		get_root().get_camera_3d() == game_camera and player.visible
		and player.process_mode == Node.PROCESS_MODE_INHERIT and hud.visible)
	_check("finished once, not skipped, and remembered as seen",
		ended == [[&"test_cut", false]] and director_script.is_seen(&"test_cut"))

	var started := Time.get_ticks_msec()
	director.play(cut)
	await _until(func() -> bool: return not director.is_playing, 3.0)
	var took := (Time.get_ticks_msec() - started) / 1000.0
	_check("seen: plays only the short shot (%.2f s)" % took, took < 0.75 and took > 0.3)

	var long_cut = _cutscene(&"long", [[30.0, "keep", false]])
	director.play(long_cut)
	await _frames(3)
	director.skip()
	await _until(func() -> bool: return not director.is_playing, 1.0)
	_check("skip ends a 30 s shot at once, finished says skipped",
		not director.is_playing and ended[-1] == [&"long", true])
	_check("the skip line shows how long to hold Esc",
		director._skip_label.text.begins_with("[hold Esc] skip"))

	var state = root.get_node("GameState")
	var events = root.get_node("Events")
	director.outro = _cutscene(&"outro_test", [[0.3, "keep", false]])
	state.change_state(state.Phase.PLAYING)
	var phases := []
	state.state_changed.connect(func(_a, b) -> void: phases.append(b))
	events.boss_defeated.emit()
	await _until(func() -> bool: return state.current == state.Phase.VICTORY, 3.0)
	_check("boss dead: outro plays (INTRO), then VICTORY",
		phases == [state.Phase.INTRO, state.Phase.VICTORY])
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks + 1], checks + 1 == EXPECTED_CHECKS)
	director_script.forget_seen()
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


## [[seconds, player mode, in_short], ...] -> a Cutscene with two log lines per shot.
func _cutscene(id: StringName, shots: Array):
	var c = load("res://cinematics/cutscene.gd").new()
	c.id = id
	for s in shots:
		var shot = load("res://cinematics/cutscene_shot.gd").new()
		shot.duration = s[0]
		shot.player = s[1]
		shot.in_short = s[2]
		shot.lines = PackedStringArray(["line one", "line two"])
		shot.type_speed = 200.0
		shot.cam_from = Vector3(0, 10, 10)
		shot.cam_to = Vector3(0, 12, 14)
		c.shots.append(shot)
	return c


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _seconds(s: float) -> void:
	await create_timer(s, true, false, true).timeout


func _until(done: Callable, limit: float) -> void:
	var start := Time.get_ticks_msec()
	while not done.call() and (Time.get_ticks_msec() - start) / 1000.0 < limit:
		await process_frame


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS  " if ok else "FAIL  ") + label)
