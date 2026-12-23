extends SceneTree
## Headless test for the story animation (x 23 Dec 2026, decisions all a): every ASCII drawing
## fits the grid, moves over its panel and draws the same frame for the same moment; the intro
## runs 60-90 s and the outro 30-45 s with shorter cuts; the player types the narrator lines,
## moves panel by panel and can be skipped; the director plays a story in place of a cutscene,
## freezes and hides the game meanwhile and gives it back; a seen story plays its short cut.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_story.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const EXPECTED_CHECKS := 13

var failures := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var art = load("res://cinematics/story/story_art.gd")
	var fits := true
	var moves := true
	var steady := true
	for scene in art.SCENES:
		for t in [0.0, 0.5, 1.0]:
			var rows: PackedStringArray = art.render(scene, t).split("\n")
			fits = fits and rows.size() == art.HEIGHT
			for row in rows:
				fits = fits and row.length() <= art.WIDTH
		if art.render(scene, 0.2) == art.render(scene, 0.8):
			print("  still: ", scene)
			moves = false
		steady = steady and art.render(scene, 0.37) == art.render(scene, 0.37)
	_check("all %d drawings fit %dx%d" % [art.SCENES.size(), art.WIDTH, art.HEIGHT], fits)
	_check("every drawing moves over its panel", moves)
	_check("the same moment draws the same frame", steady)
	var learned: String = art.render(&"learned", 1.0, PackedStringArray(["Memory: ls and cat"]))
	_check("the learned drawing lists what was learned", learned.contains("Memory: ls and cat"))

	var intro = load("res://cinematics/story/intro_story.tres")
	var outro = load("res://cinematics/story/outro_story.tres")
	_check("intro %.0f s (60-90), short %.0f s; outro %.0f s (30-45), short %.0f s"
		% [intro.length(), intro.length(true), outro.length(), outro.length(true)],
		intro.length() >= 60.0 and intro.length() <= 90.0 and intro.length(true) < 30.0
		and outro.length() >= 30.0 and outro.length() <= 45.0 and outro.length(true) < 25.0)
	var known := true
	for reel in [intro, outro]:
		for panel in reel.panels:
			known = known and art.SCENES.has(panel.scene) and not panel.lines.is_empty()
	_check("every panel names a known drawing and has narrator lines", known)

	var director_script = load("res://cinematics/cinematic_director.gd")
	director_script.forget_seen()
	var world := Node3D.new()
	root.add_child(world)
	var player := Node3D.new()
	world.add_child(player)
	var hud := CanvasLayer.new()
	world.add_child(hud)
	var director = director_script.new()
	director.player = player
	director.hud = hud
	director.run_headless = true
	director.story_manual = true
	world.add_child(director)
	await process_frame
	var story = director.story

	var reel = _reel(&"test_story", [[1.0, &"system", false], [1.0, &"birth", true]])
	var ended := []
	director.finished.connect(func(id, skipped) -> void: ended.append([id, skipped]))
	director.play_story(reel)
	story.step(0.1)
	var early: String = story.art_text()
	_check("playing: the game is frozen and the HUD hidden",
		director.is_playing and story.is_playing
		and player.process_mode == Node.PROCESS_MODE_DISABLED and not hud.visible)
	story.step(0.5)
	_check("the drawing moves and the narrator line types out",
		story.art_text() != early and story.story_text().begins_with("first line"))
	story.step(0.5)
	_check("after the first panel the next one plays", story.panel == reel.panels[1])
	story.step(1.1)
	await process_frame
	_check("ends: game running, HUD back, finished once and not skipped, remembered",
		not director.is_playing and player.process_mode == Node.PROCESS_MODE_INHERIT
		and hud.visible and ended == [[&"test_story", false]]
		and director_script.is_seen(&"test_story"))

	director.play_story(reel)
	_check("seen: only the short cut plays", story.is_playing and story.panel == reel.panels[1])
	director.skip()
	await process_frame
	director.intro_story = _reel(&"intro_test", [[30.0, &"title", false]])
	director.play_intro()
	var playing_intro: bool = story.is_playing and story.panel.scene == &"title"
	director.skip()
	await process_frame
	_check("play_intro plays the story reel; skip ends it at once and says so",
		playing_intro and not director.is_playing and ended[-1] == [&"intro_test", true])
	director_script.forget_seen()
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks + 1], checks + 1 == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


## [[seconds, scene, in_short], ...] -> a StoryReel with one narrator line per panel.
func _reel(id: StringName, panels: Array):
	var r = load("res://cinematics/story/story_reel.gd").new()
	r.id = id
	for p in panels:
		var panel = load("res://cinematics/story/story_panel.gd").new()
		panel.duration = p[0]
		panel.scene = p[1]
		panel.in_short = p[2]
		panel.lines = PackedStringArray(["first line of the story"])
		panel.type_speed = 200.0
		r.panels.append(panel)
	return r


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS  " if ok else "FAIL  ") + label)
