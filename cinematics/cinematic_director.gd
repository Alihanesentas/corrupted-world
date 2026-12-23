class_name CinematicDirector
extends Node
## Plays Cutscenes in the live world (x 19 Dec 2026, cinematics decisions all a): its own camera
## glides through each shot, a terminal log types the lines, titles and glitches sit on top.
## Hold Esc (skip_hold seconds) to skip. A cutscene seen once plays its short version next time
## (user://cinematics.cfg). The player is frozen and the HUD hidden while it runs.
## game.gd plays `intro` on a new game; GameState plays `outro` between the boss's death and
## the victory screen. Off when headless (tests) unless run_headless is set.

signal finished(id: StringName, skipped: bool)

const SEEN_PATH := "user://cinematics.cfg"
const LOG_LINES := 9
const GLYPHS := "#%&@$*+=<>/\\|01"

@export var intro: Cutscene
@export var outro: Cutscene
## The story animations (x 23 Dec 2026, decisions all a): 2D ASCII reels that play in place of
## the intro and outro cutscenes when set. Empty: the 3D cutscenes above play as before.
@export var intro_story: StoryReel
@export var outro_story: StoryReel
## Frozen and hidden by the shots' `player` field; restored at the end.
@export var player: Node3D
## Hidden while a cutscene plays (a CanvasLayer or a CanvasItem: anything with `visible`).
@export var hud: Node
## Seconds Esc must be held to skip.
@export var skip_hold: float = 1.0
## Plays even with no display (tests). Off: play() returns at once when headless.
@export var run_headless: bool = false

var is_playing: bool = false
## Seconds into the current shot; the current shot (tests read both).
var shot_time: float = 0.0
var shot: CutsceneShot
## Plays the story reels (a child made in _ready).
var story: StoryPlayer
## Tests: the story moves only by story.step().
var story_manual: bool = false
var _camera: Camera3D
var _previous_camera: Camera3D
var _skip: bool = false
var _hold: float = 0.0
var _log: PackedStringArray = []
var _player_mode: Node.ProcessMode = Node.PROCESS_MODE_INHERIT
var _hud_visible: bool = true
var _overlay: Control
var _black: ColorRect
var _flash: ColorRect
var _log_label: Label
var _title: Label
var _glitch: Label
var _skip_label: Label
var _typed_sound: int = 0


func _ready() -> void:
	add_to_group(&"cinematics")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_overlay()
	story = StoryPlayer.new()
	story.name = "Story"
	add_child(story)


## True when `cutscene` would really play here (it exists and the director is on).
func wants(cutscene: Cutscene) -> bool:
	return cutscene != null and not cutscene.shots.is_empty() \
		and (run_headless or DisplayServer.get_name() != "headless")


func play_intro() -> void:
	if intro_story:
		await play_story(intro_story)
	else:
		await play(intro)


func play_outro() -> void:
	if outro_story:
		await play_story(outro_story)
	else:
		await play(outro)


## Plays a story reel over the game (hidden and frozen meanwhile); the short cut once seen.
func play_story(reel: StoryReel, full: bool = false) -> void:
	if reel == null or reel.panels.is_empty() or is_playing \
			or not (run_headless or DisplayServer.get_name() != "headless"):
		return
	is_playing = true
	_freeze(true)
	story.skip_hold = skip_hold
	story.extra_lines = LearnedLog.lines()
	var skipped: bool = await story.play(reel, not full and is_seen(reel.id), story_manual)
	_freeze(false)
	mark_seen(reel.id)
	is_playing = false
	finished.emit(reel.id, skipped)


func _freeze(on: bool) -> void:
	if player:
		if on:
			_player_mode = player.process_mode
		player.process_mode = Node.PROCESS_MODE_DISABLED if on else _player_mode
	if hud:
		if on:
			_hud_visible = bool(hud.get(&"visible"))
		hud.set(&"visible", false if on else _hud_visible)


## Plays `cutscene` to its end or until skipped; returns when the game camera is back.
func play(cutscene: Cutscene, full: bool = false) -> void:
	if not wants(cutscene) or is_playing:
		return
	is_playing = true
	_skip = false
	_hold = 0.0
	_log.clear()
	_begin()
	var short := not full and is_seen(cutscene.id)
	for s in cutscene.shots_for(short):
		await _play_shot(s)
		if _skip:
			break
	_end()
	mark_seen(cutscene.id)
	is_playing = false
	finished.emit(cutscene.id, _skip)


## Skips the cutscene now (what holding Esc does).
func skip() -> void:
	_skip = true
	story.skip()


static func is_seen(id: StringName) -> bool:
	var cfg := ConfigFile.new()
	return cfg.load(SEEN_PATH) == OK and bool(cfg.get_value("seen", String(id), false))


static func mark_seen(id: StringName) -> void:
	if id == &"":
		return
	var cfg := ConfigFile.new()
	cfg.load(SEEN_PATH)
	cfg.set_value("seen", String(id), true)
	cfg.save(SEEN_PATH)


static func forget_seen() -> void:
	var cfg := ConfigFile.new()
	cfg.save(SEEN_PATH)


func _process(delta: float) -> void:
	if not is_playing:
		return
	if Input.is_action_pressed(&"ui_cancel") or Input.is_action_pressed(&"pause"):
		_hold += delta
		if _hold >= skip_hold:
			skip()
	else:
		_hold = 0.0
	var filled := int(clampf(_hold / skip_hold, 0.0, 1.0) * 6.0)
	_skip_label.text = "[hold Esc] skip " + "#".repeat(filled) + ".".repeat(6 - filled)


func _play_shot(s: CutsceneShot) -> void:
	shot = s
	shot_time = 0.0
	_camera.fov = s.fov
	_title.text = s.title
	_black.color.a = 1.0 if s.black else 0.0
	var lines := s.lines
	if s.show_learned:
		lines = lines.duplicate()
		lines.append_array(LearnedLog.lines() if LearnedLog.count() > 0
			else PackedStringArray(["(nothing logged this run)"]))
	var done := _log.duplicate()
	if s.flash:
		_flash.color.a = 0.9
		UiSfx.play(&"ping", -6.0)
	if s.glitch > 0.0:
		UiSfx.play(&"glitch", -8.0)
	_apply_player(s.player)
	if s.light_pulse:
		_pulse(s)
	if s.call_group != &"" and s.call_method != &"":
		get_tree().call_group(s.call_group, s.call_method)
	_place_camera(s, 0.0)
	while shot_time < s.duration and not _skip:
		await get_tree().process_frame
		var delta := get_process_delta_time()
		shot_time += delta
		var t := clampf(shot_time / maxf(s.duration, 0.01), 0.0, 1.0)
		_place_camera(s, t)
		_type(done, lines, shot_time * s.type_speed)
		_flash.color.a = maxf(_flash.color.a - delta * 2.5, 0.0)
		_update_glitch(s.glitch)
	_log = done
	_log.append_array(lines)
	while _log.size() > LOG_LINES:
		_log.remove_at(0)


## Eased glide from the shot's start to its end, plus a small shake while it glitches.
func _place_camera(s: CutsceneShot, t: float) -> void:
	var e := t * t * (3.0 - 2.0 * t)
	var pos := s.cam_from.lerp(s.cam_to, e)
	var look := s.look_from.lerp(s.look_to, e)
	if s.glitch > 0.0:
		pos += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0.0) * 0.08 * s.glitch
	_camera.global_position = pos
	if not pos.is_equal_approx(look):
		var up := Vector3.UP if absf((look - pos).normalized().y) < 0.99 else Vector3.FORWARD
		_camera.look_at(look, up)


## The log: earlier lines whole, this shot's lines typed up to `chars` characters.
func _type(done: PackedStringArray, lines: PackedStringArray, chars: float) -> void:
	var shown := done.duplicate()
	var left := int(chars)
	for line in lines:
		if left <= 0:
			break
		shown.append(line.substr(0, left))
		left -= line.length()
	while shown.size() > LOG_LINES:
		shown.remove_at(0)
	var text := "\n".join(shown)
	if text.length() > _log_label.text.length() and text.length() / 3 != _typed_sound:
		_typed_sound = text.length() / 3
		UiSfx.play(&"key", -14.0)
	_log_label.text = text + ("_" if int(shot_time * 3.0) % 2 == 0 else " ")


func _update_glitch(amount: float) -> void:
	if amount <= 0.0 or randf() > amount:
		_glitch.modulate.a = 0.0
		return
	var rows: PackedStringArray = []
	for r in 6:
		var row := ""
		for c in randi_range(8, 40):
			row += GLYPHS[randi() % GLYPHS.length()]
		rows.append(" ".repeat(randi() % 60) + row)
	_glitch.text = "\n\n\n".join(rows)
	_glitch.modulate.a = 0.35 + 0.4 * amount


func _apply_player(mode: String) -> void:
	if player == null:
		return
	if mode == "hide":
		player.visible = false
	elif mode == "spawn":
		player.visible = true
		_flash.color.a = 0.6
		UiSfx.play(&"glitch", -6.0)


## A light that swells and fades at the shot's target.
func _pulse(s: CutsceneShot) -> void:
	var light := OmniLight3D.new()
	light.light_color = s.light_color
	light.omni_range = 22.0
	light.light_energy = 0.0
	add_child(light)
	light.global_position = s.look_to + Vector3(0, 5, 0)
	var tween := create_tween()
	tween.tween_property(light, ^"light_energy", 6.0, s.duration * 0.4)
	tween.tween_property(light, ^"light_energy", 0.0, s.duration * 0.6)
	tween.tween_callback(light.queue_free)


func _begin() -> void:
	_previous_camera = get_viewport().get_camera_3d()
	_camera = Camera3D.new()
	add_child(_camera)
	_camera.make_current()
	if player:
		_player_mode = player.process_mode
		player.process_mode = Node.PROCESS_MODE_DISABLED
	if hud:
		_hud_visible = bool(hud.get(&"visible"))
		hud.set(&"visible", false)
	_overlay.visible = true


func _end() -> void:
	_overlay.visible = false
	if player:
		player.visible = true
		player.process_mode = _player_mode
	if hud:
		hud.set(&"visible", _hud_visible)
	if _previous_camera and is_instance_valid(_previous_camera):
		_previous_camera.make_current()
	_camera.queue_free()
	_camera = null
	shot = null


func _build_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 60
	add_child(layer)
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.theme = load("res://ui/theme/terminal_theme.tres")
	_overlay.visible = false
	layer.add_child(_overlay)
	_black = _rect(Color(0, 0, 0, 0), Control.PRESET_FULL_RECT)
	for top in [true, false]:
		var bar := _rect(Color.BLACK, Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		bar.custom_minimum_size.y = 64.0
		bar.offset_top = 0.0 if top else -64.0
		bar.offset_bottom = 64.0 if top else 0.0
	_glitch = _label(Control.PRESET_FULL_RECT, 16, Color(0.45, 1.0, 0.6))
	_title = _label(Control.PRESET_CENTER, 40, Color(0.85, 1.0, 0.9))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_title.grow_vertical = Control.GROW_DIRECTION_BOTH
	_log_label = _label(Control.PRESET_BOTTOM_LEFT, 18, Color(0.55, 1.0, 0.65))
	_log_label.offset_left = 40.0
	_log_label.offset_top = -300.0
	_log_label.offset_bottom = -80.0
	_log_label.offset_right = 900.0
	_log_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_skip_label = _label(Control.PRESET_BOTTOM_RIGHT, 14, Color(0.6, 0.7, 0.62))
	_skip_label.offset_left = -260.0
	_skip_label.offset_top = -50.0
	_skip_label.offset_right = -24.0
	_skip_label.offset_bottom = -20.0
	_flash = _rect(Color(1, 1, 1, 0), Control.PRESET_FULL_RECT)


func _rect(color: Color, preset: Control.LayoutPreset) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(preset)
	_overlay.add_child(rect)
	return rect


func _label(preset: Control.LayoutPreset, size: int, color: Color) -> Label:
	var label := Label.new()
	label.set_anchors_preset(preset)
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(label)
	return label
